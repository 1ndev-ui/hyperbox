#include "window_chrome.h"

#include <QtGui/QWindow>

#import <AppKit/AppKit.h>

// AppKit objects here are owned under ARC only (build.rs sets -fobjc-arc).
#if !__has_feature(objc_arc)
#error "build with -fobjc-arc"
#endif

void hyperbox_app_hide_window_title(QQmlApplicationEngine &engine)
{
    auto *window = qobject_cast<QWindow *>(engine.rootObjects().value(0));
    if (!window || !window->flags().testFlag(Qt::ExpandedClientAreaHint))
        return;
    // The title stays the window's name for Mission Control, the Window menu and VoiceOver; only
    // the title bar stops drawing it over the app.
    NSView *view = (__bridge NSView *)reinterpret_cast<void *>(window->winId());
    view.window.titleVisibility = NSWindowTitleHidden;
}

int hyperbox_app_title_bar_double_click()
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *action = [defaults stringForKey:@"AppleActionOnDoubleClick"];
    if ([action isEqualToString:@"None"])
        return 0;
    if ([action isEqualToString:@"Minimize"])
        return 2;
    // Before macOS 10.11 the setting was a switch for minimize; zoom is the default.
    if (!action && [defaults boolForKey:@"AppleMiniaturizeOnDoubleClick"])
        return 2;
    return 1;
}
