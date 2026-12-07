Host Arduino shim for the fuzz harnesses. `Arduino.h`, `Wire.h` and `SPI.h` are copies of
upstream's `extras/test_support/` (kept here so the harnesses build on historical commits that
predate it). `Arduino.cpp` differs from upstream's: `millis()` is a virtual clock that advances
10 ms per call and `delay()` advances it without sleeping, so `waitForSentence()`'s 10 s timeout
ends after a bounded number of reads instead of 10 s of wall time. `fuzz_reset_clock()` resets it
per input.
