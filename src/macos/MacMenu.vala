/**
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file MacMenu.vala
 *
 * @brief Native macOS global menu bar (Controls, View, Window) plus app-menu actions (About, Settings, Quit).
 */

namespace TunerGtk4
{
    public class MacMenu : Object
    {
        [CCode (cname = "tuner_macos_polish_app_menu")]
        private extern static void native_polish_app_menu ();

        /**
         * @brief Installs app-level actions, Command (⌘) accelerators, and the native macOS menu bar.
         *
         * GTK4's macOS backend automatically builds the Application menu (About, Settings…, Services, Hide, Quit)
         * from `app.about`, `app.preferences`, and `app.quit`.
         */
        public static void setup (App app)
        {
            var about_action = new SimpleAction ("about", null);
            about_action.activate.connect (() => { app.show_about (); });
            app.add_action (about_action);

            var prefs_action = new SimpleAction ("preferences", null);
            prefs_action.activate.connect (() => { app.open_preferences (); });
            app.add_action (prefs_action);

            var quit_action = new SimpleAction ("quit", null);
            quit_action.activate.connect (() => { app.core.quit_cleanly ("quit menu"); });
            app.add_action (quit_action);

            // Application menu accelerators (GTK4 maps <Meta> to ⌘ on macOS)
            app.set_accels_for_action ("app.preferences", { "<Meta>comma" });
            app.set_accels_for_action ("app.quit", { "<Meta>q" });

            // Window menu accelerators
            app.set_accels_for_action ("win.play", { "<Meta>p" });
            app.set_accels_for_action ("win.star", { "<Meta>l" });
            app.set_accels_for_action ("win.heart", { "<Shift><Meta>l" });
            app.set_accels_for_action ("win.jukebox", { "<Meta>j" });
            app.set_accels_for_action ("win.volume-up", { "<Meta>Up" });
            app.set_accels_for_action ("win.volume-down", { "<Meta>Down" });

            app.set_accels_for_action ("win.search", { "<Meta>f" });
            app.set_accels_for_action ("win.discover", { "<Meta>r" });
            app.set_accels_for_action ("win.trending", { "<Meta>1" });
            app.set_accels_for_action ("win.popular", { "<Meta>2" });
            app.set_accels_for_action ("win.starred", { "<Meta>3" });
            app.set_accels_for_action ("win.saved-searches", { "<Meta>4" });
            app.set_accels_for_action ("win.history", { "<Meta>y" });
            app.set_accels_for_action ("win.fullscreen", { "<Control><Meta>f" });

            app.set_accels_for_action ("win.minimize", { "<Meta>m" });
            app.set_accels_for_action ("win.close", { "<Meta>w" });

            var bar = new GLib.Menu ();

            // Controls menu
            var controls = new GLib.Menu ();
            var playback_sec = new GLib.Menu ();
            playback_sec.append (_("Play / Stop"), "win.play");
            playback_sec.append (_("Star Station"), "win.star");
            playback_sec.append (_("Heart Track"), "win.heart");
            controls.append_section (null, playback_sec);

            var jukebox_sec = new GLib.Menu ();
            jukebox_sec.append (_("Jukebox"), "win.jukebox");
            controls.append_section (null, jukebox_sec);

            var volume_sec = new GLib.Menu ();
            volume_sec.append (_("Increase Volume"), "win.volume-up");
            volume_sec.append (_("Decrease Volume"), "win.volume-down");
            controls.append_section (null, volume_sec);
            bar.append_submenu (_("Controls"), controls);

            // View menu
            var view = new GLib.Menu ();
            var search_sec = new GLib.Menu ();
            search_sec.append (_("Search Stations"), "win.search");
            view.append_section (null, search_sec);

            var nav_sec = new GLib.Menu ();
            nav_sec.append (_("Discover"), "win.discover");
            nav_sec.append (_("Trending"), "win.trending");
            nav_sec.append (_("Popular"), "win.popular");
            nav_sec.append (_("Starred by You"), "win.starred");
            nav_sec.append (_("Saved Searches"), "win.saved-searches");
            view.append_section (null, nav_sec);

            var history_sec = new GLib.Menu ();
            history_sec.append (_("History"), "win.history");
            view.append_section (null, history_sec);

            var fs_sec = new GLib.Menu ();
            fs_sec.append (_("Toggle Full Screen"), "win.fullscreen");
            view.append_section (null, fs_sec);
            bar.append_submenu (_("View"), view);

            // Window menu
            var window_menu = new GLib.Menu ();
            var win_size_sec = new GLib.Menu ();
            win_size_sec.append (_("Minimize"), "win.minimize");
            win_size_sec.append (_("Zoom"), "win.zoom");
            window_menu.append_section (null, win_size_sec);

            var win_close_sec = new GLib.Menu ();
            win_close_sec.append (_("Close"), "win.close");
            window_menu.append_section (null, win_close_sec);
            bar.append_submenu (_("Window"), window_menu);

            app.set_menubar (bar);
            polish ();
        } // setup

        /** @brief Replaces the unbundled binary name ("tuner-gtk4") with "Tuner" in the Application menu items. */
        public static void polish ()
        {
            native_polish_app_menu ();
        } // polish
    } // MacMenu
} // TunerGtk4
