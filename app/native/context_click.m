// Reports a right click or a Control-click. The view of `pkg/ui` has only `mouseDown:`, so
// these clicks do not reach the app without this monitor.
#import <AppKit/AppKit.h>
#include <stddef.h>
#include <stdint.h>

// Only the main thread uses these values.
static id g_monitor;
static BOOL g_waiting;
static NSPoint g_at;

void bm_click_listen(void) {
    if (g_monitor) return;
    g_monitor = [NSEvent
        addLocalMonitorForEventsMatchingMask:NSEventMaskRightMouseDown | NSEventMaskLeftMouseDown
                                     handler:^NSEvent *(NSEvent *event) {
        BOOL control = (event.modifierFlags & NSEventModifierFlagControl) != 0;
        if (event.type == NSEventTypeLeftMouseDown && !control) return event;
        NSView *view = event.window.contentView;
        if (!view || [event.window isKindOfClass:NSPanel.class]) return event;
        NSPoint at = [view convertPoint:event.locationInWindow fromView:nil];
        if (!NSPointInRect(at, view.bounds)) return event;
        if (!view.isFlipped) at.y = view.bounds.size.height - at.y;
        g_at = at;
        g_waiting = YES;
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
        return nil;
    }];
}

// Puts the last click in `at` as x and y in points from the top left. Returns 0 when there is none.
uint64_t bm_click_take(float *at, size_t n) {
    if (!g_waiting || n < 2) return 0;
    g_waiting = NO;
    at[0] = (float)g_at.x;
    at[1] = (float)g_at.y;
    return 1;
}
