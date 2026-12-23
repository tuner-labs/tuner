/**
 * SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file App.vala
 *
 * @brief The GTK4 prototype application: a Host for the core.
 */

namespace TunerGtk4
{
    /**
     * @class App
     * @brief Creates the core, shows the main window, and answers the few requests the core makes (Host).
     */
    public class App : Gtk.Application, Tuner.Host
    {
        /** @brief The functional core: every service comes from here */
        public Tuner.CoreSession core { get; private set; }

        /** @brief The main window, once activated */
        private MainWindow? _window = null;
#if MACOS
        /** @brief macOS Now Playing / Media Keys bridge (Menu Bar & Control Center) */
        private MacNowPlaying? _mac_now_playing = null;
        /** @brief Set when a language change requests an in-place execv restart after clean shutdown */
        public bool restart_requested { get; private set; default = false; }
#endif
        private uint _inhibit_cookie = 0;           // Suspend inhibitor while playing, or 0
        /** @brief A station is playing, so suspend is inhibited when that preference is on */
        private bool _playing = false;
        /** @brief The desktop prefers a dark style */
        private bool _system_prefers_dark = false;
        /** @brief The theme has been applied once, so later changes can follow */
        private bool _theme_ready = false;


        /** @brief Makes the application and its core session, and follows the theme and the playing state */
        public App ()
        {
            // GTK finds icons by name (tuner:...) under the application's resource base path. That is normally derived from the
            // application id, which now varies (app_id), so it is fixed here to where data/tuner-gtk4.gresource.xml puts them
            Object (application_id: APP_ID,
                    resource_base_path: "/io/github/tuner_labs/tuner/gtk4",
                    flags: ApplicationFlags.FLAGS_NONE);
        }


        construct
        {
            // The core downloads favicons; this lets it check that a download really is an image
            Tuner.Models.Favicon.image_check = Images.is_decodable;
            Tuner.UserAgent.configure (APP_VERSION, PACKAGING);     // Before the first request: what the directory sees of this build
            core = new Tuner.CoreSession (this, APP_ID);

            // Language: the saved choice (empty: the system's) must be in the environment before any text is looked up
#if MACOS
            if (core.settings.language != "")
            {
                // GNU libintl ignores LANGUAGE when LANG is C / C.UTF-8 / POSIX
                var env_lang = Environment.get_variable ("LANG");
                if (env_lang == "C" || env_lang == "C.UTF-8" || env_lang == "POSIX")
                {
                    Environment.unset_variable ("LANG");
                    Intl.setlocale (LocaleCategory.ALL, "");
                }
            }
#endif
            Intl.bindtextdomain (GETTEXT_PACKAGE, LOCALEDIR);
            Intl.bind_textdomain_codeset (GETTEXT_PACKAGE, "UTF-8");
            Intl.textdomain (GETTEXT_PACKAGE);
            if (core.settings.language != "")
                Environment.set_variable (Tuner.Locales.ENV_LANG, core.settings.language, true);
            else
                Environment.unset_variable (Tuner.Locales.ENV_LANG);

            // Keep the computer from suspending while a station plays, if the user wants that
            core.events.player_state_changed_sig.connect ((station, state) =>
            {
                _playing = state == Tuner.Models.StreamPlayer.State.PLAYING
                        || state == Tuner.Models.StreamPlayer.State.BUFFERING;
                update_inhibit ();
            });
            core.settings.notify["inhibit-sleep"].connect (() => { update_inhibit (); });
            core.settings.notify["theme-mode"].connect (() => { apply_theme (); });
        }


        /** Choose a language ("" is the system's), then restart, since text is looked up as it is built. */
        public void set_language (string code)
        {
            if (code != "" && !Tuner.Locales.found ().contains (code))
                return;
            if (core.settings.language == code)
                return;
            core.settings.language = code;
            core.settings.save ();
            if (code != "")
                Environment.set_variable (Tuner.Locales.ENV_LANG, code, true);
            else
                Environment.unset_variable (Tuner.Locales.ENV_LANG);
            if (_window != null)
                _window.hide ();
            restart ();
        } // set_language


        /** @brief Starts Tuner again with the same arguments, for a language change, then quits this one */
        private void restart ()
        {
#if MACOS
            save_view_state ();
            restart_requested = true;
#else
            try
            {
                // The arguments as started (NUL separated, so read as bytes), with the real path of the executable
                uint8[] raw;
                FileUtils.get_data ("/proc/self/cmdline", out raw);
                string[] argv = {};
                var part = new StringBuilder ();
                foreach (uint8 b in raw)
                {
                    if (b == 0)
                    {
                        argv += part.str;
                        part = new StringBuilder ();
                    }
                    else
                        part.append_c ((char) b);
                }
                if (argv.length == 0)
                    argv = { Environment.get_prgname () };
                string exe = FileUtils.read_link ("/proc/self/exe");
                if (exe != "")
                    argv[0] = exe;
                Pid pid;
                Process.spawn_async (null, argv, null, SpawnFlags.SEARCH_PATH, null, out pid);
            }
            catch (Error e)
            {
                warning ("Restart failed: %s", e.message);
            }
#endif
            quit ();
        } // restart


        /** @brief Sets up macOS global menu bar during application startup */
        protected override void startup ()
        {
            base.startup ();
#if MACOS
            MacMenu.setup (this);
#endif
        } // startup


        /** @brief Opens the About dialog on the main window */
        public void show_about ()
        {
            if (_window != null)
            {
                _window.present ();
                _window.show_about ();
            }
        } // show_about


        /** @brief Opens the Preferences popover on the main window */
        public void open_preferences ()
        {
            if (_window != null)
            {
                _window.present ();
                _window.open_preferences ();
            }
        } // open_preferences


        /** @brief Shows the main window, building it and starting the core the first time */
        protected override void activate ()
        {
            if (_window == null)
            {
                debug ("Tuner GTK4 %s, built with core %s (running core %s); User-Agent: %s", APP_VERSION, BUILT_WITH_CORE_VERSION, Tuner.CORE_VERSION, Tuner.user_agent ());
#if DEBUG_LOCAL
                ScreenshotMode.prepare (this);      // Development-only: settings and theme for scripts/screenshots.sh
#endif
                apply_theme ();
                Style.load ();
                Gtk.Window.set_default_icon_name ("tuner:tuner-on");
#if MACOS
                macos_theme_watch (on_macos_appearance_changed);
                var dock_png = set_macos_dock_icon ();
                _mac_now_playing = new MacNowPlaying (this, dock_png);
#endif
                _window = new MainWindow (this);
                add_window (_window);
                core.start ();                  // Directory connection, MPRIS, starred stations, start-up flows
#if DEBUG_LOCAL
                if (ScreenshotMode.is_active ())
                    ScreenshotMode.apply.begin (this, _window);
#endif
            }
            _window.present ();
#if MACOS
            MacMenu.polish ();
#endif
        } // activate


        // ----------------------------------------------------------
        // Tuner.Host
        // ----------------------------------------------------------

        /**
         * @brief Host: plays a station, as if chosen in the window.
         *
         * @param station The station
         */
        public void play_station_in_ui (Tuner.Models.Station station)
        {
            core.player.play_station (station);
        }

        /** @brief Host: brings the main window to the front */
        public void present_window ()
        {
            if (_window != null)
                _window.present ();
        }

        /** @brief Host: shows the starred stations */
        public void choose_starred_stations ()
        {
            if (_window != null)
                _window.show_starred ();
        }

        /**
         * @brief Host: renders an icon to a PNG file, for MPRIS. Not needed here.
         *
         * @param resource The icon's resource path
         * @param size_px The size
         * @param png_path Where the PNG goes
         * @return False: nothing rendered
         */
        public bool render_icon (string resource, int size_px, string png_path)
        {
            return false;       // No MPRIS in the prototype, so no stock icon files are needed
        }

        /**
         * @brief Host: the startup jingle.
         *
         * @return Its resource URI
         */
        public string? startup_sound_uri ()
        {
            return "resource:///io/github/tuner_labs/tuner/gtk4/sounds/tuner_startup.mp3";
        }

        /** @brief Host: saves the window's size before quitting */
        public void save_view_state ()
        {
            if (_window != null)
                _window.remember_size ();
        }

        /** Holds a suspend inhibitor while a station plays and the preference is on. */
        private void update_inhibit ()
        {
            bool wanted = _playing && core.settings.inhibit_sleep;
            if (wanted && _inhibit_cookie == 0)
            {
                _inhibit_cookie = inhibit (_window, Gtk.ApplicationInhibitFlags.SUSPEND, _("Playing radio"));
            }
            else if (!wanted && _inhibit_cookie != 0)
            {
                uninhibit (_inhibit_cookie);
                _inhibit_cookie = 0;
            }
        } // update_inhibit


        /** Applies the saved theme: "light", "dark", or "system" for whatever the desktop uses. */
        private void apply_theme ()
        {
            var gtk_settings = Gtk.Settings.get_default ();

            // GTK 4.20 and later: gtk-interface-color-scheme replaces gtk-application-prefer-dark-theme (which now
            // warns). Set by name so that this builds against older GTK, which still has the old property.
            bool new_property = gtk_settings.get_class ().find_property ("gtk-interface-color-scheme") != null;
            const int SCHEME_DEFAULT = 1;       // Gtk.InterfaceColorScheme: follow the desktop
            const int SCHEME_DARK    = 2;
            const int SCHEME_LIGHT   = 3;

#if MACOS
            // GTK4's macOS backend reports gtk-interface-color-scheme as UNSUPPORTED, so resolve system appearance via AppKit
            int mode = 0;
            if (core.settings.theme_mode == "light")
                mode = 1;
            else if (core.settings.theme_mode == "dark")
                mode = 2;
            bool dark = macos_theme_apply (mode) != 0;
            if (new_property)
            {
                gtk_settings.set ("gtk-interface-color-scheme", dark ? SCHEME_DARK : SCHEME_LIGHT);
                return;
            }
            gtk_settings.gtk_application_prefer_dark_theme = dark;
            return;
#else
            if (new_property)
            {
                int scheme;
                switch (core.settings.theme_mode)
                {
                    case "dark":
                        scheme = SCHEME_DARK;
                        break;
                    case "light":
                        scheme = SCHEME_LIGHT;
                        break;
                    default:
                        scheme = SCHEME_DEFAULT;
                        break;
                }
                gtk_settings.set ("gtk-interface-color-scheme", scheme);
                return;
            }

            if (!_theme_ready)
            {
                _system_prefers_dark = gtk_settings.gtk_application_prefer_dark_theme;
                _theme_ready = true;
            }

            switch (core.settings.theme_mode)
            {
                case "dark":
                    gtk_settings.gtk_application_prefer_dark_theme = true;
                    break;
                case "light":
                    gtk_settings.gtk_application_prefer_dark_theme = false;
                    break;
                default:
                    gtk_settings.gtk_application_prefer_dark_theme = _system_prefers_dark;
                    break;
            }
#endif
        } // apply_theme


        /** @brief Host: quits the application */
        public void quit_application ()
        {
            quit ();
        }

        protected override void shutdown ()
        {
#if MACOS
            macos_theme_unwatch ();
            if (_mac_now_playing != null)
                _mac_now_playing.clear ();
#endif
            base.shutdown ();
        }

#if MACOS
        private delegate void MacThemeCallback ();

        [CCode (cname = "tuner_macos_theme_watch")]
        private extern static void macos_theme_watch (MacThemeCallback callback);

        [CCode (cname = "tuner_macos_theme_unwatch")]
        private extern static void macos_theme_unwatch ();

        [CCode (cname = "tuner_macos_theme_apply")]
        private extern static int macos_theme_apply (int mode);

        [CCode (cname = "tuner_macos_relaunch")]
        private extern static int macos_relaunch ();

        /** @brief Replaces the current process image with a fresh Tuner instance after clean shutdown. */
        public static void exec_relaunch ()
        {
            macos_relaunch ();
        } // exec_relaunch

        private void on_macos_appearance_changed ()
        {
            if (core.settings.theme_mode == "system")
                apply_theme ();
        } // on_macos_appearance_changed

        [CCode (cname = "tuner_macos_set_app_icon_png")]
        private extern static void macos_set_app_icon_png (
            [CCode (array_length_type = "unsigned long")] uint8[] data);

        /**
         * @brief Renders an embedded SVG resource centered into a 512x512 PNG for macOS Dock and Now Playing artwork.
         */
        public static uint8[]? render_svg_resource_png (string resource_path)
        {
            const int ICON_PX = 512;
            const double TARGET_PX = 440.0;     // Visual width/height inside 512px canvas (~86%, matching macOS Dock icons)
            try
            {
                var bytes = resources_lookup_data (resource_path, ResourceLookupFlags.NONE);
                var handle = new Rsvg.Handle.from_data (bytes.get_data ());

                double doc_w, doc_h;
                if (!handle.get_intrinsic_size_in_pixels (out doc_w, out doc_h) || doc_w <= 0.0 || doc_h <= 0.0)
                {
                    doc_w = 128.0;
                    doc_h = 128.0;
                }

                var doc_rect = Rsvg.Rectangle () { x = 0.0, y = 0.0, width = doc_w, height = doc_h };
                Rsvg.Rectangle ink, logical;
                double scale, offset_x, offset_y;
                if (handle.get_geometry_for_layer (null, doc_rect, out ink, out logical)
                    && ink.width > 0.0 && ink.height > 0.0)
                {
                    scale = TARGET_PX / Math.fmax (ink.width, ink.height);
                    offset_x = (ICON_PX - ink.width * scale) / 2.0 - ink.x * scale;
                    offset_y = (ICON_PX - ink.height * scale) / 2.0 - ink.y * scale;
                }
                else
                {
                    scale = TARGET_PX / Math.fmax (doc_w, doc_h);
                    offset_x = (ICON_PX - doc_w * scale) / 2.0;
                    offset_y = (ICON_PX - doc_h * scale) / 2.0;
                }

                var surface = new Cairo.ImageSurface (Cairo.Format.ARGB32, ICON_PX, ICON_PX);
                var cr = new Cairo.Context (surface);
                var viewport = Rsvg.Rectangle ()
                {
                    x = offset_x,
                    y = offset_y,
                    width = doc_w * scale,
                    height = doc_h * scale
                };
                handle.render_document (cr, viewport);
                surface.flush ();

                var png = new ByteArray ();
                surface.write_to_png_stream ((chunk) =>
                {
                    png.append (chunk);
                    return Cairo.Status.SUCCESS;
                });
                if (png.len > 0)
                    return png.data;
            }
            catch (Error e)
            {
                warning ("Could not render SVG icon %s: %s", resource_path, e.message);
            }
            return null;
        } // render_svg_resource_png

        /**
         * @brief Renders the embedded SVG app icon to PNG and sets it as the macOS Dock and Cmd+Tab icon.
         *
         * Works both from a packaged `.app` bundle and when running the raw binary directly via `scripts/run.sh`.
         */
        private static uint8[]? set_macos_dock_icon ()
        {
            var png = render_svg_resource_png ("/io/github/tuner_labs/tuner/gtk4/icons/tuner:tuner-on.svg");
            if (png != null)
                macos_set_app_icon_png (png);
            return png;
        } // set_macos_dock_icon
#endif
    } // App
} // TunerGtk4
