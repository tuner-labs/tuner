/*
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import <AppKit/AppKit.h>
#include <glib.h>

typedef void (*TunerMacThemeCallback) (void *user_data);

static TunerMacThemeCallback g_theme_callback = NULL;
static void *g_theme_user_data = NULL;
static BOOL g_applying_appearance = NO;

static gboolean dispatch_theme_changed (gpointer data)
{
    (void) data;
    if (g_theme_callback != NULL) {
        g_theme_callback (g_theme_user_data);
    }
    return G_SOURCE_REMOVE;
}

@interface TunerAppearanceObserver : NSObject
@end

@implementation TunerAppearanceObserver

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey, id> *)change
                       context:(void *)context
{
    (void) object;
    (void) change;
    (void) context;

    if ([keyPath isEqualToString:@"effectiveAppearance"] && !g_applying_appearance) {
        g_main_context_invoke (NULL, dispatch_theme_changed, NULL);
    }
}

@end

static TunerAppearanceObserver *g_observer = nil;

void tuner_macos_theme_watch (TunerMacThemeCallback callback, void *user_data)
{
    g_theme_callback = callback;
    g_theme_user_data = user_data;

    @autoreleasepool {
        if (g_observer == nil) {
            NSApplication *app = [NSApplication sharedApplication];
            g_observer = [[TunerAppearanceObserver alloc] init];
            [app addObserver:g_observer
                  forKeyPath:@"effectiveAppearance"
                     options:NSKeyValueObservingOptionNew
                     context:NULL];
        }
    }
}

void tuner_macos_theme_unwatch (void)
{
    g_theme_callback = NULL;
    g_theme_user_data = NULL;

    @autoreleasepool {
        if (g_observer != nil) {
            NSApplication *app = [NSApplication sharedApplication];
            [app removeObserver:g_observer forKeyPath:@"effectiveAppearance"];
            g_observer = nil;
        }
    }
}

/* mode: 0 = system, 1 = light, 2 = dark. Returns 1 if resolved appearance is dark, 0 if light. */
int tuner_macos_theme_apply (int mode)
{
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        g_applying_appearance = YES;
        if (mode == 1) {
            [app setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameAqua]];
        } else if (mode == 2) {
            [app setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
        } else {
            [app setAppearance:nil];
        }
        g_applying_appearance = NO;

        if (mode == 1)
            return 0;
        if (mode == 2)
            return 1;

        NSAppearance *eff = [app effectiveAppearance];
        NSAppearanceName best = [eff bestMatchFromAppearancesWithNames:@[
            NSAppearanceNameAqua,
            NSAppearanceNameDarkAqua
        ]];
        return [best isEqualToString:NSAppearanceNameDarkAqua] ? 1 : 0;
    }
}
