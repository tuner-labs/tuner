/**
 * SPDX-FileCopyrightText: Copyright © 2026 Louis Brauer <louis@openbooking.ch>
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * @file MacNowPlaying.vala
 *
 * @brief Integrates Tuner playback state, track metadata, artwork, and media keys with macOS Now Playing
 *        (Menu Bar, Control Center, Lock Screen) via MediaPlayer.framework.
 */

namespace TunerGtk4
{
    public class MacNowPlaying : Object
    {
        private const int CMD_PLAY = 0;
        private const int CMD_PAUSE = 1;
        private const int CMD_TOGGLE = 2;
        private const int CMD_STOP = 3;
        private const int CMD_NEXT = 4;
        private const int CMD_PREV = 5;

        private const int STATE_STOPPED = 0;
        private const int STATE_PLAYING = 1;
        private const int STATE_PAUSED = 2;

        private const size_t MAX_ART_BYTES = 10 * 1024 * 1024;
        private const string TUNER_ICON_RES = "/io/github/tuner_labs/tuner/gtk4/icons/tuner:tuner-on.svg";
        private const string JUKEBOX_ICON_RES = "/io/github/tuner_labs/tuner/gtk4/icons/tuner:jukebox.svg";

        private delegate void CommandCallback (int command);

        [CCode (cname = "tuner_macos_now_playing_init")]
        private extern static void native_init (CommandCallback callback);

        [CCode (cname = "tuner_macos_now_playing_set_nav")]
        private extern static void native_set_nav (int can_next, int can_prev);

        [CCode (cname = "tuner_macos_now_playing_update")]
        private extern static void native_update (
            string? title,
            string? artist,
            string? album,
            int playback_state,
            [CCode (array_length_type = "unsigned long")] uint8[]? stream_image,
            string? favicon_path,
            [CCode (array_length_type = "unsigned long")] uint8[]? fallback_png);

        [CCode (cname = "tuner_macos_now_playing_clear")]
        private extern static void native_clear ();

        private unowned App _app;
        private Tuner.CoreSession _core;
        private Tuner.Models.Station? _station = null;
        private ulong _favicon_handler = 0;

        private string _title = "";
        private string _artist = "";
        private string _album = "";
        private int _playback_state = STATE_STOPPED;
        private bool _shuffle = false;
        private bool _published = false;

        private string _stream_image_url = "";
        private uint8[]? _stream_image_bytes = null;
        private uint _image_generation = 0;

        private uint8[]? _tuner_png = null;
        private uint8[]? _jukebox_png = null;

        public MacNowPlaying (App app, uint8[]? tuner_icon_png)
        {
            _app = app;
            _core = app.core;
            _tuner_png = tuner_icon_png;

            native_init (on_remote_command);

            _core.events.player_state_changed_sig.connect ((station, state) =>
            {
                if (station != null && station != _station)
                    set_station (station);

                switch (state)
                {
                    case Tuner.Models.StreamPlayer.State.PLAYING:
                    case Tuner.Models.StreamPlayer.State.BUFFERING:
                        _playback_state = STATE_PLAYING;
                        _published = true;
                        break;
                    case Tuner.Models.StreamPlayer.State.PAUSED:
                        _playback_state = STATE_PAUSED;
                        break;
                    default:
                        _playback_state = STATE_STOPPED;
                        break;
                }

                update_nav ();
                push_now_playing ();
            });

            _core.events.station_changed_sig.connect ((station) =>
            {
                set_station (station);
                _published = true;
                update_nav ();
                push_now_playing ();
            });

            _core.events.playback_metadata_changed_sig.connect ((station, metadata) =>
            {
                if (station != _station)
                    set_station (station);

                string raw_title = metadata.title != null ? metadata.title.strip () : "";
                string raw_artist = metadata.artist != null ? metadata.artist.strip () : "";
                string station_name = station.name != null ? station.name.strip () : "";

                string next_title = raw_title != "" ? raw_title : station_name;
                string next_artist;
                string next_album;

                if (raw_artist != "")
                {
                    next_artist = raw_artist;
                    next_album = station_name;
                }
                else if (raw_title != "" && raw_title != station_name)
                {
                    next_artist = station_name;
                    next_album = "";
                }
                else
                {
                    next_artist = "";
                    next_album = "";
                }

                string img_url = metadata.get_image_url ();
                bool art_changed = false;
                if (img_url != _stream_image_url)
                {
                    _stream_image_url = img_url;
                    _stream_image_bytes = null;
                    _image_generation++;
                    art_changed = true;
                    if (img_url != "")
                        fetch_stream_image.begin (img_url, _image_generation);
                }

                if (next_title == _title && next_artist == _artist && next_album == _album && !art_changed)
                    return;

                _title = next_title;
                _artist = next_artist;
                _album = next_album;
                _published = true;
                push_now_playing ();
            });

            _core.events.shuffle_mode_sig.connect ((shuffle) =>
            {
                _shuffle = shuffle;
                update_nav ();
                if (_published && _stream_image_bytes == null && current_favicon_path () == null)
                    push_now_playing ();
            });

            _core.events.connectivity_changed_sig.connect ((is_online) => { update_nav (); });
            _core.history.entry_added_sig.connect ((entry) => { update_nav (); });
            _core.history.entry_removed_sig.connect ((entry) => { update_nav (); });
            _core.history.cleared_sig.connect (() => { update_nav (); });

            update_nav ();
        } // MacNowPlaying

        public void clear ()
        {
            disconnect_favicon ();
            _image_generation++;
            _published = false;
            native_clear ();
        } // clear

        private void set_station (Tuner.Models.Station station)
        {
            disconnect_favicon ();
            _station = station;
            _title = station.name != null ? station.name.strip () : "";
            _artist = "";
            _album = "";
            _stream_image_url = "";
            _stream_image_bytes = null;
            _image_generation++;

            _favicon_handler = station.favicon_sig.connect (() =>
            {
                if (_published && _stream_image_bytes == null)
                    push_now_playing ();
            });
        } // set_station

        private void disconnect_favicon ()
        {
            if (_station != null && _favicon_handler != 0)
                _station.disconnect (_favicon_handler);
            _favicon_handler = 0;
        } // disconnect_favicon

        private string? current_favicon_path ()
        {
            if (_station == null || _station.favicon_failing ())
                return null;
            return _station.favicon_image_file ();
        } // current_favicon_path

        private unowned uint8[]? fallback_artwork ()
        {
            if (_shuffle)
            {
                if (_jukebox_png == null)
                    _jukebox_png = App.render_svg_resource_png (JUKEBOX_ICON_RES);
                if (_jukebox_png != null)
                    return _jukebox_png;
            }
            if (_tuner_png == null)
                _tuner_png = App.render_svg_resource_png (TUNER_ICON_RES);
            return _tuner_png;
        } // fallback_artwork

        private void push_now_playing ()
        {
            if (!_published)
                return;

            native_update (
                _title,
                _artist,
                _album,
                _playback_state,
                _stream_image_bytes,
                current_favicon_path (),
                fallback_artwork ()
            );
        } // push_now_playing

        private async void fetch_stream_image (string url, uint generation)
        {
            Uri? uri = null;
            try
            {
                uri = Uri.parse (url, UriFlags.NONE);
            }
            catch (UriError e)
            {
                return;
            }

            uint status_code;
            InputStream? stream = yield Tuner.Services.HttpClient.GETasync (uri, Priority.LOW, out status_code);
            if (generation != _image_generation || stream == null || status_code < 200 || status_code >= 300)
                return;

            try
            {
                var data = new ByteArray ();
                while (data.len < MAX_ART_BYTES)
                {
                    var chunk = yield stream.read_bytes_async (64 * 1024, Priority.LOW);
                    if (generation != _image_generation)
                        return;
                    if (chunk.get_size () == 0)
                        break;
                    data.append (chunk.get_data ());
                }
                if (generation == _image_generation && data.len > 0 && data.len < MAX_ART_BYTES)
                {
                    _stream_image_bytes = data.data;
                    push_now_playing ();
                }
            }
            catch (Error e)
            {
                debug ("MacNowPlaying: could not fetch stream artwork %s: %s", url, e.message);
            }
        } // fetch_stream_image

        private Tuner.Models.Station? find_previous_station ()
        {
            var current = _core.player.station;
            var entries = _core.history.entries;
            for (int index = entries.size - 1; index >= 0; index--)
            {
                var candidate = entries[index].station;
                if (current == null || candidate.stationuuid != current.stationuuid)
                    return candidate;
            }
            return null;
        } // find_previous_station

        private void update_nav ()
        {
            bool can_next = _core.is_online;
            bool can_prev = _core.is_online && find_previous_station () != null;
            native_set_nav (can_next ? 1 : 0, can_prev ? 1 : 0);
        } // update_nav

        private void on_remote_command (int command)
        {
            switch (command)
            {
                case CMD_PLAY:
                    if (_core.player.player_state != Tuner.Models.StreamPlayer.State.PLAYING
                        && _core.player.player_state != Tuner.Models.StreamPlayer.State.BUFFERING)
                        _core.player.play_pause ();
                    break;
                case CMD_PAUSE:
                    if (_core.player.player_state == Tuner.Models.StreamPlayer.State.PLAYING
                        || _core.player.player_state == Tuner.Models.StreamPlayer.State.BUFFERING)
                        _core.player.stop ();
                    break;
                case CMD_TOGGLE:
                    _core.player.play_pause ();
                    break;
                case CMD_STOP:
                    _core.player.stop ();
                    break;
                case CMD_NEXT:
                    if (_core.is_online)
                    {
                        _core.jukebox.enable ();
                        _core.events.shuffle_mode_sig (true);
                    }
                    break;
                case CMD_PREV:
                    if (_core.is_online)
                    {
                        var prev = find_previous_station ();
                        if (prev != null)
                            _app.play_station_in_ui (prev);
                    }
                    break;
            }
        } // on_remote_command
    } // MacNowPlaying
} // TunerGtk4
