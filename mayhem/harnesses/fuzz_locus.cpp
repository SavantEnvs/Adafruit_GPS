// Command-reply path: the input is what the receiver sends back while the sketch issues
// PMTK commands. Covers waitForSentence()'s matching, LOCUS_ReadStatus()'s $PMTKLOG field
// parser, LOCUS_StartLogger/StopLogger acknowledgements and standby()/wakeup().
// The shim's virtual clock (mayhem/shim/Arduino.cpp) bounds each wait by call count.
#include "fuzz_common.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  fuzz_reset_clock();
  FuzzStream stream(data, size);
  Adafruit_GPS GPS((Stream *)&stream);
  GPS.LOCUS_ReadStatus();
  GPS.LOCUS_StartLogger();
  GPS.waitForSentence("$PMTK001");
  GPS.LOCUS_StopLogger();
  GPS.standby();
  GPS.wakeup();
  GPS.LOCUS_ReadStatus();
  return 0;
}
