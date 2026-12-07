// Shared pieces of the Adafruit_GPS harnesses.
#ifndef GPS_FUZZ_COMMON_H
#define GPS_FUZZ_COMMON_H

#include <Adafruit_GPS.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

void fuzz_reset_clock();

// A Stream that plays the fuzz input as the bytes a GPS receiver sends; what the library
// writes back (PMTK commands) is discarded.
class FuzzStream : public Stream {
public:
  FuzzStream(const uint8_t *data, size_t size) : data_(data), size_(size), pos_(0) {}
  int available() { return pos_ < size_ ? (int)(size_ - pos_) : 0; }
  int read() { return pos_ < size_ ? data_[pos_++] : -1; }
  int peek() { return pos_ < size_ ? data_[pos_] : -1; }
  void flush() {}
  size_t write(uint8_t) { return 1; }

private:
  const uint8_t *data_;
  size_t size_;
  size_t pos_;
};

// Calls fn(line) for each '\n'-separated line of the input, each in its own exact-size,
// NUL-terminated heap buffer (parse() takes a C string; exact size lets ASan see overreads).
template <typename F> static void for_each_line(const uint8_t *data, size_t size, F fn) {
  size_t start = 0;
  while (start <= size) {
    size_t end = start;
    while (end < size && data[end] != '\n')
      end++;
    size_t len = end - start;
    char *line = (char *)malloc(len + 1);
    memcpy(line, data + start, len);
    line[len] = '\0';
    fn(line);
    free(line);
    start = end + 1;
  }
}

#endif
