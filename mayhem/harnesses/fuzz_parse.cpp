// NMEA sentence parser: Adafruit_GPS::check() + parse() on caller-supplied sentences
// (one per input line), as a sketch does with a line it read itself.
// Kept to check()/parse() so it also builds on older library versions.
#include "fuzz_common.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  fuzz_reset_clock();
  Adafruit_GPS GPS; // no-comms constructor: data storage + parser only
  for_each_line(data, size, [&](char *line) {
    GPS.check(line);
    GPS.parse(line);
  });
  return 0;
}
