// Receives the files and folders that Finder, the Dock and `open -a` send to the app.
// `pkg/ui` owns the NSApplication delegate and has no open-file method, so AppKit
// refuses each document with an alert. This handler replaces the AppKit handler.
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#include <stdint.h>
#include <string.h>

// Only the main thread uses these values: AppKit delivers Apple events there.
static NSString *g_pending;
static id g_receiver;

@interface BmOpenDocuments : NSObject
@end

@implementation BmOpenDocuments
- (void)install:(NSNotification *)note {
    (void)note;
    [NSAppleEventManager.sharedAppleEventManager setEventHandler:self
                                                     andSelector:@selector(open:reply:)
                                                   forEventClass:kCoreEventClass
                                                      andEventID:kAEOpenDocuments];
}

- (void)open:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply {
    (void)reply;
    NSAppleEventDescriptor *list =
        [[event paramDescriptorForKeyword:keyDirectObject] coerceToDescriptorType:typeAEList];
    // The window shows one note, so the last path wins.
    for (NSInteger i = 1; i <= list.numberOfItems; i++) {
        NSData *data = [[list descriptorAtIndex:i] coerceToDescriptorType:typeFileURL].data;
        NSURL *url = data ? [NSURL URLWithDataRepresentation:data relativeToURL:nil] : nil;
        NSString *path = url.isFileURL ? url.filePathURL.path : nil;
        if (path.length > 0) g_pending = path;
    }
    for (NSWindow *w in NSApp.windows) {
        if (w.miniaturized) [w deminiaturize:nil];
    }
    // The event loop returns to Blood only for an NSEvent.
    NSEvent *wake = [NSEvent otherEventWithType:NSEventTypeApplicationDefined
                                       location:NSZeroPoint
                                  modifierFlags:0
                                      timestamp:0
                                   windowNumber:0
                                        context:nil
                                        subtype:0
                                          data1:0
                                          data2:0];
    if (wake) [NSApp postEvent:wake atStart:NO];
}
@end

// AppKit installs its own handler in finishLaunching, before it posts this notification.
void bm_open_listen(void) {
    if (g_receiver) return;
    g_receiver = [BmOpenDocuments new];
    [NSNotificationCenter.defaultCenter addObserver:g_receiver
                                           selector:@selector(install:)
                                               name:NSApplicationWillFinishLaunchingNotification
                                             object:nil];
}

// Moves the pending path to `buf` as UTF-8. Returns its length, or 0 when there is none.
uint64_t bm_open_take(uint8_t *buf, size_t cap) {
    @autoreleasepool {
        NSData *text = [g_pending dataUsingEncoding:NSUTF8StringEncoding];
        g_pending = nil;
        if (text.length == 0 || text.length > cap) return 0;
        memcpy(buf, text.bytes, text.length);
        return text.length;
    }
}
