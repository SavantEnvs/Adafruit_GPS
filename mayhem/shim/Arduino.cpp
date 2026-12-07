// Host Arduino runtime for the fuzz harnesses (see README.md): a virtual clock instead of
// upstream's real one, so timeouts are counted in calls, not wall time.
#include "Arduino.h"

HardwareSerial Serial;

static uint32_t fuzz_clock = 0;

void fuzz_reset_clock() { fuzz_clock = 0; }

uint32_t millis() { return fuzz_clock += 10; }

void delay(uint32_t milliseconds) { fuzz_clock += milliseconds; }

void yield() {}

void unexpectedHardware() {
  fputs("FAIL: hardware access is not supported by host harnesses\n", stderr);
  abort();
}

void pinMode(int, int) { unexpectedHardware(); }
void digitalWrite(int, int) { unexpectedHardware(); }
