/*
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import <AppKit/AppKit.h>
#import <mach-o/dyld.h>
#import <objc/runtime.h>
#import <gtk/gtk.h>
#import <gdk/macos/gdkmacos.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>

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
                                     NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
                                     [center removeObserver:exitFsToken];
                                     [center removeObserver:deminiToken];
                                     if (closeToken != nil) {
                                         [center removeObserver:closeToken];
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

int tuner_macos_relaunch (void)
{
    @autoreleasepool {
        NSArray<NSString *> *args = [[NSProcessInfo processInfo] arguments];
        NSUInteger count = args.count;

        char raw_path[PATH_MAX];
        uint32_t size = sizeof (raw_path);
        char resolved_path[PATH_MAX];
        const char *exe = NULL;
        if (_NSGetExecutablePath (raw_path, &size) == 0) {
            exe = realpath (raw_path, resolved_path) != NULL ? resolved_path : raw_path;
        }

        NSUInteger argc = count > 0 ? count : 1;
        char **argv = g_new0 (char *, argc + 1);
        if (exe != NULL && exe[0] != '\0') {
            argv[0] = g_strdup (exe);
        } else if (count > 0) {
            argv[0] = g_strdup (args[0].UTF8String);
        } else {
            argv[0] = g_strdup (g_get_prgname ());
        }
        for (NSUInteger i = 1; i < count; i++) {
            argv[i] = g_strdup (args[i].UTF8String);
        }

        fflush (NULL);
        execv (argv[0], argv);
        g_warning ("Restart execv(%s) failed: %s", argv[0], strerror (errno));
        g_strfreev (argv);
        return 0;
    }
}
