/*
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#import <AppKit/AppKit.h>
#import <MediaPlayer/MediaPlayer.h>
#include <glib.h>

typedef void (*TunerMacCommandCallback) (int command, void *user_data);

enum {
    TUNER_MAC_CMD_PLAY = 0,
    TUNER_MAC_CMD_PAUSE = 1,
    TUNER_MAC_CMD_TOGGLE = 2,
    TUNER_MAC_CMD_STOP = 3,
    TUNER_MAC_CMD_NEXT = 4,
    TUNER_MAC_CMD_PREV = 5
};

enum {
    TUNER_MAC_STATE_STOPPED = 0,
    TUNER_MAC_STATE_PLAYING = 1,
    TUNER_MAC_STATE_PAUSED = 2
};

static TunerMacCommandCallback g_cmd_callback = NULL;
static void *g_cmd_user_data = NULL;
static BOOL g_initialized = NO;

typedef struct {
    int command;
} TunerCommandDispatch;

static gboolean dispatch_command_on_main (gpointer data)
{
    TunerCommandDispatch *dispatch = (TunerCommandDispatch *) data;
    if (g_cmd_callback != NULL) {
        g_cmd_callback (dispatch->command, g_cmd_user_data);
    }
    g_free (dispatch);
    return G_SOURCE_REMOVE;
}

static MPRemoteCommandHandlerStatus enqueue_remote_command (int command)
{
    if (g_cmd_callback == NULL)
        return MPRemoteCommandHandlerStatusCommandFailed;

    TunerCommandDispatch *dispatch = g_new (TunerCommandDispatch, 1);
    dispatch->command = command;
    g_main_context_invoke (NULL, dispatch_command_on_main, dispatch);
    return MPRemoteCommandHandlerStatusSuccess;
}

void tuner_macos_now_playing_init (TunerMacCommandCallback callback, void *user_data)
{
    g_cmd_callback = callback;
    g_cmd_user_data = user_data;

    @autoreleasepool {
        MPRemoteCommandCenter *cc = [MPRemoteCommandCenter sharedCommandCenter];

        if (!g_initialized) {
            g_initialized = YES;

            [cc.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus (MPRemoteCommandEvent *event) {
                (void) event;
                return enqueue_remote_command (TUNER_MAC_CMD_PLAY);
            }];
            [cc.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus (MPRemoteCommandEvent *event) {
                (void) event;
                return enqueue_remote_command (TUNER_MAC_CMD_PAUSE);
            }];
            [cc.togglePlayPauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus (MPRemoteCommandEvent *event) {
                (void) event;
                return enqueue_remote_command (TUNER_MAC_CMD_TOGGLE);
            }];
            [cc.stopCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus (MPRemoteCommandEvent *event) {
                (void) event;
                return enqueue_remote_command (TUNER_MAC_CMD_STOP);
            }];
            [cc.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus (MPRemoteCommandEvent *event) {
                (void) event;
                return enqueue_remote_command (TUNER_MAC_CMD_NEXT);
            }];
            [cc.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus (MPRemoteCommandEvent *event) {
                (void) event;
                return enqueue_remote_command (TUNER_MAC_CMD_PREV);
            }];
        }

        cc.playCommand.enabled = YES;
        cc.pauseCommand.enabled = YES;
        cc.togglePlayPauseCommand.enabled = YES;
        cc.stopCommand.enabled = YES;
        cc.nextTrackCommand.enabled = NO;
        cc.previousTrackCommand.enabled = NO;

        cc.changePlaybackPositionCommand.enabled = NO;
        cc.seekForwardCommand.enabled = NO;
        cc.seekBackwardCommand.enabled = NO;
        cc.skipForwardCommand.enabled = NO;
        cc.skipBackwardCommand.enabled = NO;
    }
}

void tuner_macos_now_playing_set_nav (int can_next, int can_prev)
{
    @autoreleasepool {
        MPRemoteCommandCenter *cc = [MPRemoteCommandCenter sharedCommandCenter];
        cc.nextTrackCommand.enabled = can_next ? YES : NO;
        cc.previousTrackCommand.enabled = can_prev ? YES : NO;
    }
}

void tuner_macos_now_playing_update (
    const char *title,
    const char *artist,
    const char *album,
    int playback_state,
    const unsigned char *stream_image,
    unsigned long stream_image_len,
    const char *favicon_path,
    const unsigned char *fallback_png,
    unsigned long fallback_png_len)
{
    @autoreleasepool {
        MPNowPlayingInfoCenter *center = [MPNowPlayingInfoCenter defaultCenter];
        NSMutableDictionary<NSString *, id> *info = [NSMutableDictionary dictionary];

        if (title != NULL && title[0] != '\0') {
            info[MPMediaItemPropertyTitle] = [NSString stringWithUTF8String:title];
        }
        if (artist != NULL && artist[0] != '\0') {
            info[MPMediaItemPropertyArtist] = [NSString stringWithUTF8String:artist];
        }
        if (album != NULL && album[0] != '\0') {
            info[MPMediaItemPropertyAlbumTitle] = [NSString stringWithUTF8String:album];
        }

        info[MPNowPlayingInfoPropertyMediaType] = @(MPNowPlayingInfoMediaTypeAudio);
        info[MPNowPlayingInfoPropertyIsLiveStream] = @YES;
        info[MPNowPlayingInfoPropertyPlaybackRate] = (playback_state == TUNER_MAC_STATE_PLAYING) ? @(1.0) : @(0.0);

        NSImage *image = nil;
        if (stream_image != NULL && stream_image_len > 0) {
            NSData *nsdata = [NSData dataWithBytes:stream_image length:stream_image_len];
            image = [[NSImage alloc] initWithData:nsdata];
        }
        if (image == nil && favicon_path != NULL && favicon_path[0] != '\0') {
            NSString *path = [NSString stringWithUTF8String:favicon_path];
            image = [[NSImage alloc] initWithContentsOfFile:path];
        }
        if (image == nil && fallback_png != NULL && fallback_png_len > 0) {
            NSData *nsdata = [NSData dataWithBytes:fallback_png length:fallback_png_len];
            image = [[NSImage alloc] initWithData:nsdata];
        }
        if (image != nil) {
            NSSize size = [image size];
            if (size.width <= 0 || size.height <= 0)
                size = NSMakeSize (512, 512);
            info[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc]
                initWithBoundsSize:size
                    requestHandler:^NSImage * _Nonnull (CGSize targetSize) {
                        (void) targetSize;
                        return image;
                    }];
        }

        center.nowPlayingInfo = info;

        switch (playback_state) {
            case TUNER_MAC_STATE_PLAYING:
                center.playbackState = MPNowPlayingPlaybackStatePlaying;
                break;
            case TUNER_MAC_STATE_PAUSED:
                center.playbackState = MPNowPlayingPlaybackStatePaused;
                break;
            default:
                center.playbackState = MPNowPlayingPlaybackStateStopped;
                break;
        }
    }
}

void tuner_macos_now_playing_clear (void)
{
    g_cmd_callback = NULL;
    g_cmd_user_data = NULL;

    @autoreleasepool {
        MPNowPlayingInfoCenter *center = [MPNowPlayingInfoCenter defaultCenter];
        center.nowPlayingInfo = nil;
        center.playbackState = MPNowPlayingPlaybackStateStopped;

        MPRemoteCommandCenter *cc = [MPRemoteCommandCenter sharedCommandCenter];
        cc.playCommand.enabled = NO;
        cc.pauseCommand.enabled = NO;
        cc.togglePlayPauseCommand.enabled = NO;
        cc.stopCommand.enabled = NO;
        cc.nextTrackCommand.enabled = NO;
        cc.previousTrackCommand.enabled = NO;
    }
}
