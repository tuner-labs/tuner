/**
 * SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file Main.vala
 *
 * @brief Entry point of the GTK4 prototype.
 */

/**
 * @brief Sets up the locale and GStreamer, and runs the application.
 *
 * @param args The command line
 * @return The exit status
 */
public static int main (string[] args)
{
    Intl.setlocale (LocaleCategory.ALL, "");
    Gst.init (ref args);

    var app = new TunerGtk4.App ();
    int status = app.run (args);
#if MACOS
    if (app.restart_requested)
        TunerGtk4.App.exec_relaunch ();
#endif
    return status;
}
