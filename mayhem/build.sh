#!/usr/bin/env bash
# mayhem/build.sh — Adafruit_GPS fuzz targets + upstream's host regression suite.
# Upstream is an Arduino library with no build system; this compiles src/*.cpp directly, as
# upstream's extras/tests/run_tests.py does. Outputs go to mayhem/out/ (gitignored).
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
: "${SRC:=/mayhem}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"
OUT="$SRC/mayhem/out"
OBJ="$OUT/obj"
mkdir -p "$OBJ" "$OUT/tests"

FUZZ_CXXFLAGS="-std=c++11 -O1 $SANITIZER_FLAGS $DEBUG_FLAGS -I$SRC/mayhem/shim -I$SRC/src"

# 1) The library itself, instrumented (sanitizers + SanCov via -fsanitize=fuzzer-no-link).
LIB_OBJS=()
for f in src/*.cpp mayhem/shim/Arduino.cpp; do
  o="$OBJ/$(basename "${f%.cpp}").o"
  $CXX $FUZZ_CXXFLAGS -fsanitize=fuzzer-no-link -c "$f" -o "$o"
  LIB_OBJS+=("$o")
done
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c mayhem/lsan_off.cc -o "$OBJ/lsan_off.o"
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$OBJ/standalone_main.o"

# 2) Each harness twice: libFuzzer target + standalone reproducer.
for h in fuzz_parse fuzz_stream fuzz_locus fuzz_build; do
  $CXX $FUZZ_CXXFLAGS -fsanitize=fuzzer-no-link -c "mayhem/harnesses/$h.cpp" -o "$OBJ/$h.o"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE "$OBJ/$h.o" "${LIB_OBJS[@]}" \
    "$OBJ/lsan_off.o" -o "$OUT/$h"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS "$OBJ/$h.o" "${LIB_OBJS[@]}" "$OBJ/lsan_off.o" \
    "$OBJ/standalone_main.o" -o "$OUT/$h-standalone"
done

# 3) Upstream's regression suite (extras/tests), with normal flags — the same sources and
#    configurations run_tests.py builds (each .ino with NMEA_EXTRAS=0/1 x float/double, on
#    upstream's extras/test_support shim; each .cpp against Adafruit_NMEA + Adafruit_GNSS).
TEST_FLAGS="-std=c++11 -O0 -g -pthread -Isrc $COVERAGE_FLAGS"
rm -f "$OUT/tests/"*
jobs_file="$OUT/tests/jobs.txt"
: > "$jobs_file"
for t in extras/tests/*/*.ino; do
  n=$(basename "${t%.ino}")
  for extras in 0 1; do
    for ft in float double; do
      echo "$OUT/tests/${n}__extras${extras}_${ft} -Iextras/test_support -DNMEA_EXTRAS=$extras -DNMEA_FLOAT_T=$ft $(ls src/*.cpp | tr '\n' ' ') extras/test_support/Arduino.cpp extras/test_support/sketch_main.cpp -x c++ $t" >> "$jobs_file"
    done
  done
done
for t in extras/tests/*/*.cpp; do
  n=$(basename "${t%.cpp}")
  echo "$OUT/tests/$n src/Adafruit_NMEA.cpp src/Adafruit_GNSS.cpp -x c++ $t" >> "$jobs_file"
done
# shellcheck disable=SC2086
xargs -P "$MAYHEM_JOBS" -L 1 sh -c 'out=$0; exec '"$CXX $TEST_FLAGS"' "$@" -o "$out"' < "$jobs_file"
rm -f "$jobs_file"
ls "$OUT/tests" | wc -l | xargs echo "test binaries:"
