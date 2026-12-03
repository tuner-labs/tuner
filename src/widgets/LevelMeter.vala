/**
 * SPDX-FileCopyrightText: Copyright © 2026 technosf <https://github.com/technosf>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file LevelMeter.vala
 *
 * @brief A small stereo level meter for the header bar: two vertical bars of segments, green at the bottom, amber in
 * the middle and red at the top.
 */

namespace TunerGtk4
{
    /**
     * @brief A small stereo level meter for the header bar: a bar of segments for each channel, green at the bottom, then amber, then red at the top
     */
    public class LevelMeter : Gtk.DrawingArea
    {
        /** @brief How many segments each bar has */
        private const int SEGMENTS = 10;
        private const int AMBER_FROM = 6;            // segments from this one up are amber
        private const int RED_FROM = 8;              // and from this one up red
        private const double FLOOR_DB = -50.0;       // the bottom of the scale; the top is 0 dB
        private const double RELEASE = 0.08;         // how far a bar falls per update (a tenth of a second) of the full scale
        /** @brief The width of each bar */
        private const int BAR_WIDTH_PX = 5;
        /** @brief The space between the bars */
        private const int GAP_PX = 2;
        /** @brief The height of each segment; a pixel separates them */
        private const int SEGMENT_HEIGHT_PX = 2;

        /** @brief The left bar's level, 0.0 to 1.0 */
        private double _left = 0.0;
        /** @brief The right bar's level, 0.0 to 1.0 */
        private double _right = 0.0;

        /** @brief Makes the meter, empty */
        public LevelMeter ()
        {
            valign = Gtk.Align.CENTER;
            set_content_width (2 * BAR_WIDTH_PX + GAP_PX + 2);
            set_content_height (SEGMENTS * (SEGMENT_HEIGHT_PX + 1) - 1);
            sensitive = false;
            tooltip_text = _("Audio level");
            set_draw_func (draw);
        } // constructor


        /** @brief Sets the levels, in dB (0 is full scale). The bars rise at once and fall away smoothly */
        public void set_levels (double left_db, double right_db)
        {
            _left = double.max (to_fraction (left_db), _left - RELEASE);
            _right = double.max (to_fraction (right_db), _right - RELEASE);
            queue_draw ();
        } // set_levels


        /** @brief Empties the bars */
        public void reset ()
        {
            _left = _right = 0.0;
            queue_draw ();
        } // reset


        /**
         * @brief A level in dB as a fraction of the scale.
         *
         * @param db The level, in dB (0 is full scale)
         * @return 0.0 at the floor or below, 1.0 at full scale
         */
        private static double to_fraction (double db)
        {
            return double.min (1.0, double.max (0.0, (db - FLOOR_DB) / -FLOOR_DB));
        } // to_fraction


        /**
         * @brief Draws both bars.
         *
         * @param area The meter
         * @param cr Where to draw
         * @param width The width, in pixels
         * @param height The height, in pixels
         */
        private void draw (Gtk.DrawingArea area, Cairo.Context cr, int width, int height)
        {
            var text = get_color ();
            draw_bar (cr, text, 0, height, _left);
            draw_bar (cr, text, BAR_WIDTH_PX + GAP_PX, height, _right);
        } // draw


        /**
         * @brief Draws a bar: lit segments in their colours, the rest faint.
         *
         * @param cr Where to draw
         * @param text The theme's text colour, for the unlit segments
         * @param x Where the bar's left edge is
         * @param height The meter's height
         * @param level The level, 0.0 to 1.0
         */
        private void draw_bar (Cairo.Context cr, Gdk.RGBA text, int x, int height, double level)
        {
            int lit = (int) Math.round (level * SEGMENTS);
            for (int i = 0; i < SEGMENTS; i++)
            {
                int y = height - (i + 1) * (SEGMENT_HEIGHT_PX + 1) + 1;
                if (i < lit)
                {
                    if (i >= RED_FROM)
                        cr.set_source_rgb (0.88, 0.11, 0.14);       // red
                    else if (i >= AMBER_FROM)
                        cr.set_source_rgb (0.96, 0.62, 0.07);       // amber
                    else
                        cr.set_source_rgb (0.20, 0.82, 0.48);       // green
                }
                else
                    cr.set_source_rgba (text.red, text.green, text.blue, 0.15);
                cr.rectangle (x, y, BAR_WIDTH_PX, SEGMENT_HEIGHT_PX);
                cr.fill ();
            }
        } // draw_bar
    } // LevelMeter
} // TunerGtk4
