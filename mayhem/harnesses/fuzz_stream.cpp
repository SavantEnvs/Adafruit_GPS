// Receive path: the input is the serial byte stream from the receiver. Adafruit_GPS::read()
// frames it (Adafruit_NMEA framing/validation), then each received sentence goes through
// lastPosition() (Adafruit_GNSS position decoder), formatCoordinate() and parse().
#include "fuzz_common.h"
#include <Adafruit_GNSS.h>

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  fuzz_reset_clock();
  FuzzStream stream(data, size);
  Adafruit_GPS GPS((Stream *)&stream);
  while (stream.available()) {
    GPS.read();
    if (!GPS.newNMEAreceived())
      continue;
    gnss_position_t position = GPS.lastPosition();
    char text[32];
    Adafruit_GNSS::formatCoordinate(text, sizeof(text), position.latitude);
    Adafruit_GNSS::formatCoordinate(text, sizeof(text), position.longitude);
    GPS.parse(GPS.lastNMEA());
  }
  return 0;
}
