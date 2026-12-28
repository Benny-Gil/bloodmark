// Only macOS sends open-document events.
#include <stddef.h>
#include <stdint.h>

void bm_open_listen(void) {}

uint64_t bm_open_take(uint8_t *buf, size_t cap) {
    (void)buf;
    (void)cap;
    return 0;
}
