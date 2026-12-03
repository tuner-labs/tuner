<!--
Copyright © 2026 <https://github.com/technosf>
SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Store screenshots

Flathub wants real window screenshots: just the app window, rounded corners and a drop shadow, about 1000 px wide, in
the light theme first (the default one) and one in the dark theme. They are taken from a **local debug build**
by a screenshot mode that puts the app into a known state. Ported from the GTK3 app.

## Pieces

| File | Role |
| :- | :- |
| `src/ScreenshotMode.vala` | Reads `TUNER_SCREENSHOT` and drives the app: size, theme, view, station, search, popover... Compiled only into local debug builds (`DEBUG_LOCAL`: debug buildtype, prefix not `/app`), so release and Flatpak builds do not have it. |
| `src/windows/MainWindow.vala` (`screenshot_*`) | The few hooks it needs: choose a side-bar entry by its label, play, jukebox, search, open a popover. Also `#if DEBUG_LOCAL`. |
| `scripts/screenshots.sh` | Runs the debug build once per preset on a private virtual display (Xvfb) in a clean sandbox (throw-away settings, data, cache and D-Bus session, stock Adwaita look), captures it and crops to the window. |
| `scripts/process_screenshots.py` | Rounded corners, shadow, scaling to 1000 px, and the metainfo `<screenshots>` block. |
| `screenshots/captions.txt` | One `name.png = Caption` per line, used for the metainfo block. |

## Taking them

```bash
sudo apt install xvfb imagemagick python3-pil      # once
scripts/check-build.sh                              # a debug build in build/
TUNER_SHOT_STARRED=uuid1,uuid2,uuid3 TUNER_SHOT_STATION=uuid1 scripts/screenshots.sh
```

Presets: `discover trending search starred jukebox offline dark history preferences` (`-l` lists them; name some to run only those).
`starred` needs `TUNER_SHOT_STARRED`, `history` and `preferences` need no settings: they first play random jukebox stations until `TUNER_SHOT_HISTORY_COUNT` (default 5) tracks are in the History (or the stations in `TUNER_SHOT_HISTORY`; `TUNER_SHOT_HISTORY_DWELL` ms each, after it announced a track, since History only records tracks) so some history is built. `TUNER_SHOT_POPOVER_X` (default -150) moves the popovers left. Raw captures go to `screenshots/shots/raw`,
the finished images to `screenshots/shots/ready` (both ignored by git). Copy the ones you want to `screenshots/`, check
every one by eye (station names and titles come live from the directory), and put the printed `<screenshots>` block into
`data/tuner-gtk4.metainfo.xml.in`. The environment variables are listed at the top of `scripts/screenshots.sh`.

The virtual display has no GPU, so the script runs GTK with the cairo renderer.
