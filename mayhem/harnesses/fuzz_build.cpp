// Parse -> build round trip (NMEA_EXTENSIONS): each input line is parsed as in fuzz_parse,
// then build() regenerates the sentence it named from the values the input set, relative
// ('R') and true ('T'). The output buffer is 200 bytes, the size upstream's
// examples/NMEA_EXTENSIONS sketch passes to build().
#include "fuzz_common.h"

static const size_t kBuildBuffer = 200;

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
  fuzz_reset_clock();
  Adafruit_GPS GPS;
  char *out = (char *)malloc(kBuildBuffer);
  for_each_line(data, size, [&](char *line) {
    if (!GPS.parse(line))
      return;
    char source[sizeof(GPS.thisSource)], sentence[sizeof(GPS.thisSentence)];
    memcpy(source, GPS.thisSource, sizeof(source));
    memcpy(sentence, GPS.thisSentence, sizeof(sentence));
    if (GPS.build(out, source, sentence, 'R'))
      GPS.parse(out);
    GPS.build(out, source, sentence, 'T', true);
  });
  free(out);
  return 0;
}
