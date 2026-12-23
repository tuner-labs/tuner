/*
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import <AppKit/AppKit.h>

void tuner_macos_set_app_icon_png (const unsigned char *data, unsigned long length)
{
    if (data == NULL || length == 0)
        return;

    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        NSData *nsdata = [NSData dataWithBytes:data length:length];
        NSImage *image = [[NSImage alloc] initWithData:nsdata];
        if (image != nil) {
            [app setApplicationIconImage:image];
            [[app dockTile] display];
#if !__has_feature(objc_arc)
            [image release];
#endif
        }
    }
}
