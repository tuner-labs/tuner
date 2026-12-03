/**
 * SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file ScreenshotMode.vala
 *
 * @brief Development-only controls for taking representative screenshots (ported from the GTK3 app).
 */

#if DEBUG_LOCAL

namespace TunerGtk4
{
    /**
     * @brief Puts a local debug build into a known state for Flathub screenshots.
     *
     * Compiled only into local debug builds (DEBUG_LOCAL: debug buildtype, prefix not /app), so it is not in release or
     * Flatpak builds. It is switched on by one environment variable:
     *
     *     TUNER_SCREENSHOT="size=1000x625;theme=light;view=Discover"
     *
     * The value is a list of `key=value` pairs separated by `;`. Keys:
     *
     * | key        | value                              | effect |
     * | :-         | :-                                 | :- |
     * | size       | `WIDTHxHEIGHT`                     | resize the window (Flathub wants about 1000x625) |
     * | theme      | `light`, `dark` or `system`        | theme for this run |
     * | layout     | GTK decoration layout, `:close`    | title-bar buttons; default `:close` leaves only the close button |
     * | offline    | `1`                                | show the offline look |
     * | starred    | station uuids, comma separated     | star these stations (use a clean data directory) |
     * | station    | a station uuid                     | play this station |
     * | view       | side-bar item name, e.g. `Discover`, `Trending`, `Popular`, `Jukebox`, `Starred by You`, `Latest Search` | select it |
     * | history    | station uuids, comma separated     | first thing after start-up: play each of these in turn, then the `station`, so the History list has several tracks. A station is played until it announces a track (history records tracks), then for `history_dwell` ms |
     * | history_random | count                          | like `history`, but with random stations from the jukebox, until the History holds that many tracks |
     * | history_dwell | milliseconds                    | how long each `history` station plays after its track is recorded; default 3000 |
     * | history_timeout | milliseconds                  | give up on a station that announces no track after this long; default 20000 |
     * | activate   | `Jukebox`                          | start the jukebox: it shuffles and picks stations by itself |
     * | activate_wait | milliseconds                    | wait after activating so a station is chosen and plays; default 12000 |
     * | search     | text                               | open the search bar and search for the text |
     * | popover    | `history` or `preferences`         | open that popover last |
     * | delay      | milliseconds                       | wait before the first step; default 1500 |
     * | popover_delay | milliseconds                    | wait before opening the popover, e.g. to let the history fill up; default 0 |
     * | popover_x  | pixels                             | move the popover sideways; negative is left, so it stays inside the window; default -150 |
     *
     * Names are matched against the English labels, so run with LANG=C.
     * scripts/screenshots.sh wraps this: it also uses a throw-away settings store (GSETTINGS_BACKEND=memory) and a
     * throw-away data directory so that nothing from the developer's real favourites, history or settings appears.
     */
    public class ScreenshotMode : GLib.Object
    {
        /** @brief The environment variable that holds the screenshot spec */
        public const string ENV_SPEC = "TUNER_SCREENSHOT";

        /** @brief How long to wait after start-up before the first step, unless the spec says otherwise */
        private const uint DEFAULT_DELAY_MS = 1500u;
        private const uint STEP_SETTLE_MS = 2500u;     // lists and station info need time to load
        /** @brief The window decoration layout: only a close button, as on Flathub's screenshots */
        private const string DEFAULT_LAYOUT = ":close";

        /** @brief The spec, parsed once */
        private static Gee.HashMap<string, string>? _spec = null;


        /** @brief Whether screenshot mode was requested through the environment. */
        public static bool is_active ()
        {
            return spec ().size > 0;
        } // is_active


        /**
         * @brief Applies the settings that must be in place before the window is built: the title-bar layout and
         * theme, and no start-up jingle or auto-play, so nothing starts by itself.
         */
        public static void prepare (App app)
        {
            if (!is_active ())
                return;

            if (Environment.get_variable ("GSETTINGS_BACKEND") != "memory")
                warning ("Screenshot mode without GSETTINGS_BACKEND=memory: changes below are written to your real settings. Use scripts/screenshots.sh");

            Gtk.Settings.get_default ().gtk_decoration_layout = get_value ("layout", DEFAULT_LAYOUT);

            app.core.settings.startup_jingle = false;
            app.core.settings.auto_play = false;

            var theme = get_value ("theme", "");
            if (theme == "dark" || theme == "light" || theme == "system")
                app.core.settings.theme_mode = theme;       // The app applies it when the setting changes

            message ("Screenshot mode: %s", Environment.get_variable (ENV_SPEC));
        } // prepare


        /**
         * @brief Runs the requested steps once the window is up.
         *
         * Order: size, offline, history, stars, view, station, activate, search, popover. Each step that depends on
         * loaded content waits for it to settle first.
         */
        public static async void apply (App app, MainWindow window)
        {
            if (!is_active ())
                return;

            yield steps (app, window);
            message ("Screenshot mode: done");      // scripts/screenshots.sh waits for this line before it captures
        } // apply


        /**
         * @brief Runs the spec's steps in order: delay, size, offline, history, stars, view, station, activate, search, popover.
         *
         * @param app The application
         * @param window The main window
         */
        private static async void steps (App app, MainWindow window)
        {

            yield pause (get_uint ("delay", DEFAULT_DELAY_MS));

            // The window fades in at start-up from the frame clock, which a virtual display may not run for it:
            // make it opaque now so it is not captured almost transparent
            Fade.cancel (window);
            window.opacity = 1.0;

            // Size
            var size = get_value ("size", "");
            if (size != "")
            {
                var parts = size.split ("x");
                if (parts.length == 2)
                {
                    window.unmaximize ();
                    window.set_default_size (int.parse (parts[0]), int.parse (parts[1]));
                }
                else
                    warning ("Screenshot mode: size must be WIDTHxHEIGHT, got '%s'", size);
            }

            // Offline look
            if (get_value ("offline", "") == "1")
            {
                app.core.debug_set_online (false);
                message ("Screenshot mode: offline");
                return;     // nothing else works offline
            }

            yield pause (STEP_SETTLE_MS);   // the start-up flows load the lists

            // History comes first, so it has time to build: play each station until it announces a track (that is what
            // the history records), stay on it a moment, and go on to the next; the `station` is played last.
            var station_uuid = get_value ("station", "");
            bool station_played = false;
            var history = get_value ("history", "");
            var random_count = get_uint ("history_random", 0u);
            if (random_count > 0)
            {
                // Random stations from the jukebox, until the history has that many tracks
                var dwell = get_uint ("history_dwell", 3000u);
                var timeout = get_uint ("history_timeout", 20000u);
                app.core.jukebox.enable ();
                uint failures = 0;
                while (app.core.history.entries.size < random_count && failures < 2 * random_count)
                {
                    var before = app.core.history.entries.size;
                    uint waited = 0;
                    while (waited < timeout && app.core.history.entries.size == before)
                    {
                        yield pause (250);
                        waited += 250;
                    }
                    if (app.core.history.entries.size > before)
                        yield pause (dwell);
                    else
                    {
                        failures++;
                        message ("Screenshot mode: no track announced within %u ms, shuffling again", timeout);
                    }
                    if (app.core.history.entries.size < random_count)
                        app.core.jukebox.request_shuffle ();
                }
                app.core.jukebox.disable ();
            }
            else if (history != "")
            {
                var dwell = get_uint ("history_dwell", 3000u);
                var timeout = get_uint ("history_timeout", 20000u);
                var uuids = history.split (",");
                if (station_uuid != "")
                    uuids += station_uuid;
                foreach (var uuid in uuids)
                {
                    var past = yield fetch_station (app, uuid.strip ());
                    if (past == null)
                        continue;
                    window.screenshot_play (past);
                    if (yield wait_for_track (app, past, timeout))
                        yield pause (dwell);
                    else
                        message ("Screenshot mode: %s announced no track within %u ms", past.name, timeout);
                }
                station_played = station_uuid != "";
            }

            // Stars
            var starred = get_value ("starred", "");
            if (starred != "")
            {
                foreach (var uuid in starred.split (","))
                {
                    var station = yield fetch_station (app, uuid.strip ());
                    if (station != null)
                    {
                        station.starred = true;
                        app.core.stars.add_station (station);
                    }
                }
            }

            // View
            var view = get_value ("view", "");
            if (view != "" && !window.screenshot_select_view (view))
                warning ("Screenshot mode: no side-bar item named '%s'", view);

            // Station
            if (station_uuid != "" && !station_played)
            {
                var station = yield fetch_station (app, station_uuid);
                if (station != null)
                    window.screenshot_play (station);

                yield pause (STEP_SETTLE_MS);   // title, metadata and artwork arrive after play starts
            }

            // Activate: the jukebox shuffles and picks a station from the directory, which can fail or come back
            // empty: enable it again (that shuffles again) until something is playing.
            var activate = get_value ("activate", "");
            if (activate != "")
            {
                if (activate != "Jukebox")
                    warning ("Screenshot mode: only 'Jukebox' can be activated, got '%s'", activate);
                else
                {
                    var wait = get_uint ("activate_wait", 12000u);
                    for (int attempt = 1; attempt <= 3; attempt++)
                    {
                        window.screenshot_jukebox ();
                        yield pause (wait);
                        if (app.core.player.player_state == Tuner.Models.StreamPlayer.State.PLAYING)
                            break;

                        message ("Screenshot mode: nothing playing after starting the jukebox (attempt %d)", attempt);
                    }
                }
            }

            // Search
            var search = get_value ("search", "");
            if (search != "")
            {
                window.screenshot_search (search);
                yield pause (STEP_SETTLE_MS);
            }

            // Popover
            var popover = get_value ("popover", "");
            if (popover != "")
            {
                yield pause (get_uint ("popover_delay", 0));    // e.g. let the history fill up first
                if (!window.screenshot_open (popover, (int) get_int ("popover_x", -150)))
                    warning ("Screenshot mode: popover must be 'history' or 'preferences', got '%s'", popover);
            }
        } // steps


        /** @brief Fetches one station from the directory by uuid. */
        private static async Tuner.Models.Station? fetch_station (App app, string uuid)
        {
            try
            {
                var page = yield app.core.directory.load_station_uuid (uuid).next_page_async ();
                if (page != null)
                {
                    foreach (var station in page)
                        return station;
                }
            }
            catch (SourceError e)
            {
                warning ("Screenshot mode: could not load station %s: %s", uuid, e.message);
            }
            return null;
        } // fetch_station


        /** @brief Waits until the history has an entry for the station (a track was announced); false on timeout. */
        private static async bool wait_for_track (App app, Tuner.Models.Station station, uint timeout_ms)
        {
            uint waited = 0;
            while (waited < timeout_ms)
            {
                foreach (var entry in app.core.history.entries)
                {
                    if (entry.station == station)
                        return true;
                }
                yield pause (250);
                waited += 250;
            }
            return false;
        } // wait_for_track


        /** @brief Waits without blocking the main loop. */
        private static async void pause (uint ms)
        {
            Timeout.add (ms, pause.callback);
            yield;
        } // pause


        // ------------------------------------------------------------
        // Spec parsing
        // ------------------------------------------------------------

        /**
         * @brief The spec, parsed from the environment variable: key=value pairs separated by semicolons.
         *
         * @return The keys and values
         */
        private static Gee.HashMap<string, string> spec ()
        {
            if (_spec == null)
            {
                _spec = new Gee.HashMap<string, string> ();
                var text = Environment.get_variable (ENV_SPEC);
                if (text != null)
                {
                    foreach (var pair in text.split (";"))
                    {
                        var kv = pair.split ("=", 2);
                        if (kv.length == 2 && kv[0].strip () != "")
                            _spec[kv[0].strip ()] = kv[1].strip ();
                    }
                }
            }
            return _spec;
        } // spec


        /**
         * @brief A key's text.
         *
         * @param key The key
         * @param fallback What to use when the spec does not have it
         * @return The text
         */
        private static string get_value (string key, string fallback)
        {
            var map = spec ();
            return map.has_key (key) ? map[key] : fallback;
        } // get_value


        /**
         * @brief A key's number.
         *
         * @param key The key
         * @param fallback What to use when the spec does not have it
         * @return The number
         */
        private static int64 get_int (string key, int64 fallback)
        {
            var map = spec ();
            return map.has_key (key) ? int64.parse (map[key]) : fallback;
        } // get_int


        /**
         * @brief A key's number, which cannot be negative.
         *
         * @param key The key
         * @param fallback What to use when the spec does not have it
         * @return The number
         */
        private static uint get_uint (string key, uint fallback)
        {
            var map = spec ();
            return map.has_key (key) ? (uint) uint64.parse (map[key]) : fallback;
        } // get_uint
    } // ScreenshotMode
}

#endif
