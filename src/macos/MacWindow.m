/*
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <gtk/gtk.h>
#import <gdk/macos/gdkmacos.h>

static const char kNativeControlsConfiguredKey = 0;

static void show_traffic_lights (NSWindow *nsw)
{
    if (nsw == nil)
        return;

    nsw.titlebarAppearsTransparent = YES;
    nsw.titleVisibility = NSWindowTitleHidden;

    for (NSWindowButton type = NSWindowCloseButton; type <= NSWindowZoomButton; type++) {
        NSButton *btn = [nsw standardWindowButton:type];
        if (btn != nil) {
            btn.hidden = NO;
            btn.enabled = YES;
        }
    }
}

void tuner_macos_enable_native_window_controls (GtkWindow *window)
{
    if (window == NULL)
        return;

    GdkSurface *surface = gtk_native_get_surface (GTK_NATIVE (window));
    if (surface == NULL || !GDK_IS_MACOS_SURFACE (surface))
        return;

    NSWindow *nsw = (__bridge NSWindow *) gdk_macos_surface_get_native_window (GDK_MACOS_SURFACE (surface));
    if (nsw == nil)
        return;

    @autoreleasepool {
        if (nsw.toolbar == nil) {
            NSToolbar *toolbar = [[NSToolbar alloc] initWithIdentifier:@"TunerMainWindowToolbar"];
            nsw.toolbar = toolbar;
        }
        nsw.toolbarStyle = NSWindowToolbarStyleUnified;
        show_traffic_lights (nsw);
        [nsw layoutIfNeeded];

        if (objc_getAssociatedObject (nsw, &kNativeControlsConfiguredKey) != nil)
            return;
        objc_setAssociatedObject (nsw, &kNativeControlsConfiguredKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        __weak NSWindow *weakWin = nsw;

        id exitFsToken = [nc addObserverForName:NSWindowDidExitFullScreenNotification
                                         object:nsw
                                          queue:[NSOperationQueue mainQueue]
                                     usingBlock:^(NSNotification *note) {
                                         (void) note;
                                         show_traffic_lights (weakWin);
                                     }];
        id deminiToken = [nc addObserverForName:NSWindowDidDeminiaturizeNotification
                                         object:nsw
                                          queue:[NSOperationQueue mainQueue]
                                     usingBlock:^(NSNotification *note) {
                                         (void) note;
                                         show_traffic_lights (weakWin);
                                     }];
        __block id closeToken = nil;
        closeToken = [nc addObserverForName:NSWindowWillCloseNotification
                                     object:nsw
                                      queue:[NSOperationQueue mainQueue]
                                 usingBlock:^(NSNotification *note) {
                                     (void) note;
                                     [nc removeObserver:exitFsToken];
                                     [nc removeObserver:deminiToken];
                                     if (closeToken != nil) {
                                         [nc removeObserver:closeToken];
                                         closeToken = nil;
                                     }
                                 }];
    }
}

void tuner_macos_polish_app_menu (void)
{
    @autoreleasepool {
        NSMenu *mainMenu = [NSApp mainMenu];
        if (mainMenu == nil || mainMenu.itemArray.count == 0)
            return;

        NSMenu *appMenu = mainMenu.itemArray[0].submenu;
        if (appMenu == nil)
            return;

        NSString *procName = [[NSProcessInfo processInfo] processName];
        if (procName == nil || procName.length == 0 || [procName isEqualToString:@"Tuner"])
            return;

        for (NSMenuItem *item in appMenu.itemArray) {
            if (item.title != nil && [item.title containsString:procName]) {
                item.title = [item.title stringByReplacingOccurrencesOfString:procName withString:@"Tuner"];
            }
        }
    }
}
