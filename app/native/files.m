// The file actions that `std.sys.Fs` does not have: a rename that never replaces a file, and
// a move to the Trash. Each path is absolute UTF-8.
#import <Foundation/Foundation.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static NSString *text_of(const uint8_t *p, size_t n) {
    return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding];
}

// Puts a reason in `out` and returns its length, which is at least 1.
static int64_t give_reason(NSString *why, uint8_t *out, size_t cap) {
    NSData *text = [why dataUsingEncoding:NSUTF8StringEncoding];
    if (text.length == 0 || text.length > cap) text = [@"unknown error" dataUsingEncoding:NSUTF8StringEncoding];
    if (text.length > cap) return 1;
    memcpy(out, text.bytes, text.length);
    return (int64_t)text.length;
}

// Returns 0 after a move, -1 when `to` exists, or the length of the reason in `out`.
// `RENAME_EXCL` still permits a change of upper case and lower case only.
int64_t bm_file_rename(const uint8_t *from, size_t from_n, const uint8_t *to, size_t to_n, uint8_t *out, size_t cap) {
    @autoreleasepool {
        NSString *a = text_of(from, from_n), *b = text_of(to, to_n);
        if (!a || !b) return give_reason(@"the path is not valid text", out, cap);
        if (renamex_np(a.UTF8String, b.UTF8String, RENAME_EXCL) == 0) return 0;
        if (errno == EEXIST) return -1;
        return give_reason(@(strerror(errno)), out, cap);
    }
}

// Returns 0 after a move, or the length of the reason in `out`.
int64_t bm_file_trash(const uint8_t *path, size_t path_n, uint8_t *out, size_t cap) {
    @autoreleasepool {
        NSString *p = text_of(path, path_n);
        if (!p) return give_reason(@"the path is not valid text", out, cap);
        NSError *error = nil;
        if ([NSFileManager.defaultManager trashItemAtURL:[NSURL fileURLWithPath:p] resultingItemURL:nil error:&error]) return 0;
        return give_reason(error.localizedDescription ?: @"unknown error", out, cap);
    }
}
