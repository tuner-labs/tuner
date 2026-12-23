/**
 * SPDX-FileCopyrightText: Copyright © 2020-2024 Louis Brauer <louis@brauer.family>
 * SPDX-FileCopyrightText: Copyright © 2024 technosf <https://github.com/technosf>
 * SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file Style.vala
 *
 * @brief The look of the window, ported from the GTK3 app's Tuner-system.css.
 */

namespace TunerGtk4
{
    /** @brief The application's CSS, and the station size that the preferences change while Tuner runs */
    public class Style : Object
    {
        /** Point size of the "Tuner" title in the header while nothing is playing */
        private const int IDLE_TITLE_PT = 18;

        /** @brief The application's CSS; @IDLE_TITLE_PT@ is replaced by IDLE_TITLE_PT */
        private const string CSS = """
.station-label { font-weight: 600; font-size: 11.5pt; letter-spacing: -0.05em; }
.station-label.idle { font-size: @IDLE_TITLE_PT@pt; margin-top: 6px; }
.track-info { font-size: 11pt; letter-spacing: -0.06em; opacity: 0.85; }
.stack-label { font-weight: 300; font-size: 18pt; letter-spacing: -0.05em; }

.sidebar-pane { background-color: alpha(currentColor, 0.04); }
.sidebar-heading { font-weight: 700; }
.sidebar-item { padding: 2px 8px; border-radius: 0; min-height: 0; }
dropdown.country-heading > button { padding: 4px 8px; border-radius: 0; min-height: 0; background: none; border: none; box-shadow: none; }
dropdown.country-heading > button:hover { background-color: alpha(currentColor, 0.08); }
dropdown.country-heading > button label { font-weight: 700; }
.sidebar-item.selected { background-color: @theme_selected_bg_color; color: @theme_selected_fg_color; }
headerbar button image { -gtk-icon-size: 24px; }
/* Header bar buttons dim and brighten (going offline and online) over Fade.ONLINE_MS, as the other header bar items do.
   Only colour and opacity: hover, which changes the background, stays quick */
headerbar button, headerbar button image, headerbar button label { transition: color 400ms ease, opacity 400ms ease; }

.station-list { background: transparent; }
.big-search, .big-search text { font-size: 14pt; }
.big-search { min-height: 38px; }
.big-search > text { margin-left: 10px; }
.pref-divider { min-height: 1px; background-color: alpha(black, 0.4); }
.mover-button { min-height: 0; min-width: 0; padding: 0 6px; color: #8a8a8a; }
.pref-button { min-height: 0; padding: 3px 8px; }
.metadata-popover { opacity: 0.85; }
.metadata-popover > contents { background-color: black; }
.metadata-popover label { color: white; }

/* Hover tips, as in the GTK3 app: dark and slightly see-through, with white text */
tooltip, tooltip.background { opacity: 0.75; background-color: black; border-radius: 8px; border: 1px solid black; }

/* Every popover has rounded corners and a black border, as in the GTK3 app */
popover > contents { border-radius: 8px; border: 1px solid black; }
tooltip > box { padding: 4px 8px; }
tooltip label { color: white; }
.drop-over { background-color: alpha(@theme_selected_bg_color, 0.35); border-radius: 6px; }
.station-list > child, .station-list > child:focus, .station-list > child:hover,
.station-list > child:selected { outline: none; box-shadow: none; background: transparent; padding: 0 4px; }
/* The row height is set here, not left to the theme: the desktop theme (Yaru, say) adds space around grid items that the
   Flatpak's Adwaita does not, which crowded the rows there. 74px is the 48px picture with room above and below. */
.station-list { padding: 0; margin-top: 0; margin-bottom: 0; }
.station-list > child { margin: 0; min-height: 0; border: 0 solid transparent; border-radius: 0; }
.pref-strong { font-weight: 600; }   /* the labels of the Theme, Language and Recording folder rows */
.record-active, .record-active image { color: #e01b24; }   /* recording */
.volume-muted, .volume-muted button, .volume-muted button image, .volume-muted image { color: #e01b24; -gtk-icon-style: symbolic; opacity: 1; }   /* the app is muted in the desktop's sound settings */
.station-button { min-height: 74px; margin-top: 0; margin-bottom: 0; }   /* a desktop theme can add 12px above and below */
/* Hover, as in the GTK3 app: the border shows, then the background lights, then the border fades away */
@keyframes station-pop {
  0%   { background-color: alpha(currentColor, 0);    border-color: alpha(currentColor, 0.45); }
  35%  { background-color: alpha(currentColor, 0.08); border-color: alpha(currentColor, 0.45); }
  100% { background-color: alpha(currentColor, 0.08); border-color: alpha(currentColor, 0); }
}
.station-button { font-weight: 500; border-radius: 4px; padding: 0 2px; min-width: 300px;
                  border: 1px solid transparent; transition: background-color 250ms ease, border-color 250ms ease; }
.station-button:hover { background-color: alpha(currentColor, 0.08); animation: station-pop 700ms ease-out; }
.station-button image.station-icon { background-color: alpha(black, 0.25); margin-right: 5px; min-width: 48px; }
/* Behind a transparent picture: half as strong in the light theme, where the dark grey is too heavy.
   The window carries scheme-light while the theme is light (see MainWindow.update_scheme_class) */
.scheme-light .station-button image.station-icon { background-color: alpha(black, 0.125); }

/* The station right-click menu */
popover.station-menu > contents { padding: 8px 0; border-radius: 4px; border: 1px solid black; }
popover.station-menu > contents > box { margin: 0; padding: 0; }
popover.station-menu button.station-menu-item { padding: 0 40px 0 14px; min-height: 0; min-width: 0; margin: 0; border: none; border-radius: 0; }
popover.station-menu button.station-menu-item:last-child { border-radius: 0; }
popover.station-menu button.station-menu-item > label { margin: 0; padding: 0; }
popover.station-menu separator { margin: 3px 8px; min-height: 1px; background-color: alpha(black, 0.4); }     /* as the preferences dividers */
popover.station-menu label.station-menu-head { margin: 0; padding: 0 14px; }
.station-button-description { font-size: 13px; color: gray; background-color: transparent; border: none; }
.tag { border-radius: 5px; min-width: 20px; min-height: 18px; font-size: 11px; font-weight: 400;
       margin-top: 4px; margin-bottom: 1px; padding: 0 8px; background-color: alpha(black, 0.2);
       border: 1px solid alpha(black, 0.7); }

.search-revealer-bg { background-color: alpha(currentColor, 0.1); border: 2px solid alpha(currentColor, 0.1); }

.history-popover > contents { padding: 0; }
.history-summary-box { margin-bottom: 2px; }
.history-summary-tile { background-color: alpha(currentColor, 0.05); border-radius: 6px; padding: 6px 8px; }
.history-summary-box button { padding: 0; border-radius: 6px; }
.history-summary-tile-active { background-color: alpha(@theme_selected_bg_color, 0.35); }
.history-summary-value { font-weight: 700; font-size: 13pt; }
.history-summary-caption { font-size: 8.5pt; opacity: 0.72; }
.history-action-row button { min-width: 32px; }
.history-list { background: transparent; }
.history-row { border-radius: 6px; background-color: alpha(currentColor, 0.03); }
.history-row-alt { background-color: alpha(@theme_selected_bg_color, 0.08); }
.history-row-hearted { background-color: alpha(#c52828, 0.10); border-left: 3px solid alpha(#c52828, 0.70); }
.history-row-station { font-weight: 700; }
.history-row-title { opacity: 0.88; }
.history-row-title-hearted { color: #b61f1f; font-weight: 600; }
.history-heart-badge { color: #c52828; background-color: transparent; border-radius: 0; font-size: 14pt; font-weight: 700; padding: 0; }
.history-play-time, .history-total-time { font-family: monospace; }

.heart-favorited image { color: #d00000; }
.star-favorited image { color: #e5a50a; }
""";

#if MACOS
        /**
         * @brief macOS typography adjustments on top of CSS.
         *
         * GTK4 runs at 72 DPI on macOS (1pt == 1px vs 1.33px at 96 DPI on Linux), and Apple's San Francisco
         * (.AppleSystemUIFont) provides its own optical tracking, so negative letter-spacing compresses glyphs.
         */
        private const string MACOS_CSS = """
* { font-family: ".AppleSystemUIFont", system-ui; }
.station-label { font-weight: 600; font-size: 14px; letter-spacing: 0px; }
.station-label.idle { font-size: 22px; margin-top: 4px; }
.track-info { font-size: 12.5px; letter-spacing: 0px; }
.stack-label { font-weight: 300; font-size: 22px; letter-spacing: 0px; }
.big-search, .big-search text { font-size: 16px; }
.station-button-description { font-size: 12px; }
.tag { font-size: 11px; }
.history-summary-value { font-size: 16px; }
.history-summary-caption { font-size: 11px; }
.history-heart-badge { font-size: 16px; }
.history-play-time, .history-total-time { font-family: ".AppleSystemUIFont", system-ui; font-feature-settings: "tnum"; }
""";
#endif

        /** @brief Installs the application's CSS for every window */
        public static void load ()
        {
            var css = CSS.replace ("@IDLE_TITLE_PT@", IDLE_TITLE_PT.to_string ());
#if MACOS
            var gtk_settings = Gtk.Settings.get_default ();
            if (gtk_settings != null)
                gtk_settings.gtk_font_name = ".AppleSystemUIFont 13";
            css += "\n" + MACOS_CSS;
#endif
            var provider = new Gtk.CssProvider ();
            provider.load_from_string (css);
            add_provider_for_display (Gdk.Display.get_default (), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
        } // load


        /** @brief The CSS that sets the station size, above the application's own; made when first needed */
        private static Gtk.CssProvider? _row_provider = null;

        private const int ROW_HEIGHT_PX = 74;       // the .station-button size in the CSS above
        /** @brief The station width in the CSS above, at ROW_HEIGHT_PX */
        private const int ROW_WIDTH_PX = 300;

        /** @brief The smallest station height the preferences offer */
        public const int ROW_MIN_PX = 56;
        /** @brief The largest station height the preferences offer */
        public const int ROW_MAX_PX = 80;

        /**
         * @brief Sets the station size: the height, and the width in proportion to `width_basis_px` (a height). The
         * lists lay themselves out again at once. The width decides how many stations fit across, so while the size
         * is being dragged the caller keeps the basis as it was and changes it once the dragging stops.
         */
        public static void set_station_size (int px, int width_basis_px)
        {
            if (_row_provider == null)
            {
                _row_provider = new Gtk.CssProvider ();
                // Above the app's own CSS, so this height wins over the 74px there
                add_provider_for_display (Gdk.Display.get_default (), _row_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1);
            }
            px = px.clamp (ROW_MIN_PX, ROW_MAX_PX);
            int width = (int) Math.round ((double) ROW_WIDTH_PX * width_basis_px.clamp (ROW_MIN_PX, ROW_MAX_PX) / ROW_HEIGHT_PX);
            _row_provider.load_from_string (".station-button { min-height: %dpx; min-width: %dpx; }".printf (px, width));
        } // set_station_size


        /**
         * GTK 4.10 deprecated the whole GtkStyleContext class, but this call, which is how an application
         * installs its CSS for every window, has no replacement (libadwaita still uses it). It is bound here
         * directly so the build is not noisy about it.
         */
        [CCode (cname = "gtk_style_context_add_provider_for_display")]
        private extern static void add_provider_for_display (Gdk.Display display, Gtk.StyleProvider provider, uint priority);
    } // Style
}
