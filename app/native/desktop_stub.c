// The desktop events and file actions have only a macOS version.
#include <stddef.h>
#include <stdint.h>
#include <string.h>

void bm_open_listen(void) {}

uint64_t bm_open_take(uint8_t *buf, size_t cap) {
    (void)buf;
    (void)cap;
    return 0;
}

void bm_click_listen(void) {}

uint64_t bm_click_take(float *at, size_t n) {
    (void)at;
    (void)n;
    return 0;
}

static int64_t not_here(uint8_t *out, size_t cap) {
    static const char why[] = "this system has no support for it";
    if (cap < sizeof why - 1) return 1;
    memcpy(out, why, sizeof why - 1);
    return (int64_t)(sizeof why - 1);
}

int64_t bm_file_rename(const uint8_t *from, size_t from_n, const uint8_t *to, size_t to_n, uint8_t *out, size_t cap) {
    (void)from;
    (void)from_n;
    (void)to;
    (void)to_n;
    return not_here(out, cap);
}

int64_t bm_file_trash(const uint8_t *path, size_t path_n, uint8_t *out, size_t cap) {
    (void)path;
    (void)path_n;
    return not_here(out, cap);
}
