<!--
Copyright © 2026 Louis Brauer <louis@openbooking.ch>
SPDX-FileCopyrightText: © 2026 Louis Brauer <louis@openbooking.ch>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Tuner GTK4 on macOS — Porting Roadmap & Dev Notes

This document tracks what is already working on the `macos` branch and collects ideas for turning Tuner GTK4 (`3.0`) into a polished, first-class macOS application — while keeping Linux/Flatpak builds completely clean and untouched.

---

## Already Done on `macos`

- **Native macOS build via Homebrew** (`9438275`):
  - Automatic `librsvg-2.0.vapi` generation via `vapigen` from Homebrew's `Rsvg-2.0.gir` in `meson.build`.
  - Portable `date` format in `scripts/check-build.sh` and POSIX-compliant `sed` in `scripts/merge-po.sh`.
  - Build instructions documented in `README.md`.
- **Dynamic initial window sizing** (`ae2d6b1`):
  - Reads primary monitor logical geometry via `Gdk.Display` / `Gdk.Monitor` (`src/windows/MainWindow.vala`).
  - Uses 65% of the primary screen on first launch (clamped to `960×620` .. `1440×960`) instead of the legacy `1040×400` GSettings schema default, while still remembering user-resized dimensions and clamping them to the current display.
- **macOS Dock & ⌘Tab App Icon** (`712296b`):
  - Renders the embedded `tuner:tuner-on.svg` centered into a `512×512` PNG and applies it via AppKit (`src/macos/MacIcon.m`), even when running `./scripts/run.sh` outside an `.app` bundle.
- **macOS Now Playing & Media Keys** (`15a15bf`):
  - Integrates playback state, track metadata, live-stream status, and artwork (stream image → station favicon → Tuner/Jukebox icon) with `MPNowPlayingInfoCenter` (Menu Bar, Control Center, Lock Screen) via `src/macos/MacNowPlaying.m` + `src/macos/MacNowPlaying.vala`.
  - Handles hardware media keys and Control Center buttons via `MPRemoteCommandCenter` (Play/Pause/Stop, Next → Jukebox, Previous → station history).
- **Native macOS San Francisco typography** (`0fb4105`):
  - Uses `.AppleSystemUIFont 13` (matching `NSFont.systemFontSize`) across all GTK4 controls and the QR share card (`src/Style.vala`, `src/windows/ShareStreamWindow.vala`).
  - Adjusts CSS `pt` sizes for macOS 72 DPI, removes Linux negative `letter-spacing` so CoreText optical tracking applies cleanly, and uses tabular numerals (`tnum`) for history timers.
- **Native macOS window controls (Traffic Lights)**:
  - Enables the native AppKit `Close`, `Miniaturize`, and `Zoom` buttons with `NSWindowToolbarStyleUnified` via `src/macos/MacWindow.m`, disables GTK4 CSD title buttons, reserves matching left header-bar space (collapsed in fullscreen), and preserves button visibility across fullscreen transitions.

---

## 1. Native macOS UX & Desktop Integration

### Keyboard Shortcuts (`<Primary>` instead of `<Control>`)
- **Where:** `src/windows/MainWindow.vala` (`add_shortcuts`)
- **Idea:** Replace `<Control>f`, `<Control>p`, `<Control>Up`, `<Control>Down`, `<Control>r`, `<Control>comma`, `<Control>q` with `<Primary>...`.
- GTK4 maps `<Primary>` automatically to `⌘` on macOS and `Ctrl` on Linux/Windows.
- Also add standard macOS shortcuts: `⌘W` (close/hide window) and `⌘H` / `⌘M` (hide/minimize via menu bar).

### Native macOS Menu Bar (`Gtk.Application.menubar`)
- **Where:** `src/App.vala` (and optional `src/macos/MacMenu.vala`)
- **Idea:** Populate the global macOS top menu bar using `GLib.Menu` + `set_menubar()` (GTK4 renders this natively as `NSMenu` on macOS while Linux ignores it unless shown):
  - **Tuner** (App menu): *About Tuner*, *Settings… (`⌘,`)*, *Hide Tuner (`⌘H`)*, *Quit Tuner (`⌘Q`)*
  - **Controls**: *Play / Stop (`⌘P`)*, *Star Station*, *Heart Track*, *Jukebox*, *Volume Up (`⌘↑`)*, *Volume Down (`⌘↓`)*
  - **View**: *Search (`⌘F`)*, *Discover (`⌘R`)*, *Trending*, *Popular*, *Starred*, *History*
  - **Window**: *Minimize (`⌘M`)*, *Zoom*, *Close (`⌘W`)*

### Close-to-Background & Dock Re-open Behavior
- **Where:** `src/windows/MainWindow.vala` (`close_request`), `src/App.vala`
- **Idea:** Match standard macOS audio app behavior (Music, Spotify, Podcasts):
  - When `play-in-background` is enabled (or audio is playing) and the user clicks the red traffic-light close button or presses `⌘W`, hide the window (`set_visible (false)`) while keeping the stream playing.
  - Clicking the Tuner icon in the Dock triggers `activate ()` → re-shows and focuses the window.
  - `⌘Q` or *Dock → Quit* calls `core.quit_cleanly ()` and exits cleanly.
  - Verify `applicationShouldHandleReopen:hasVisibleWindows:` behavior with GTK4's macOS backend.

### Language Switch Restart on macOS
- **Where:** `src/App.vala` (`restart ()`)
- **Problem:** Currently reads Linux-only `/proc/self/cmdline` and `/proc/self/exe`, which fails on macOS.
- **Fix:** Under `#if MACOS`, obtain the executable path via `_NSGetExecutablePath` (or `[[NSBundle mainBundle] executablePath]` / `[[NSProcessInfo processInfo] arguments]`) and re-spawn cleanly (using `open -n <bundle>` if running inside an `.app` bundle).

### Sleep Inhibition Verification (`inhibit-sleep`)
- **Where:** `src/App.vala` (`update_inhibit ()`)
- **Check:** Verify whether GTK4's macOS backend actually creates an IOKit power assertion for `Gtk.Application.inhibit (..., SUSPEND, ...)`.
- **Fallback:** If GTK4's macOS backend treats `SUSPEND` inhibit as a no-op, add a small `IOKit` helper in `src/macos/` using `IOPMAssertionCreateWithName (kIOPMAssertionTypePreventUserIdleSystemSleep, ...)` and `IOPMAssertionRelease`.

### Window Title, Traffic Lights & Appearance Polish
- **Title:** Change `"Tuner (GTK4 prototype)"` to `"Tuner"` (or keep prototype suffix only in debug builds).
- **Theme live switching:** Verify `theme-mode = "system"` follows automatic macOS Light/Dark mode transitions (sunrise/sunset or Control Center toggle) in real time via `gtk-interface-color-scheme`.
- **CSS & Layout polish (`src/Style.vala`):**
  - Check header bar left padding next to macOS traffic-light buttons (close/minimize/zoom).
  - Review tooltip and popover borders (`border: 1px solid black`) against native macOS Light/Dark appearance.
  - Verify `MetadataImagePopup` dragging and `stay_back` behavior under macOS window management.

### Native Dialogs, Links & Clipboard Audit
- Test all desktop interactions on macOS:
  - `Gtk.UriLauncher`: station homepage, MusicBrainz track search, About dialog website links.
  - `Gtk.FileDialog`: export/import starred `.m3u` playlists, choosing the stream recording folder (verify Finder sheet behavior).
  - Clipboard: copy history text, copy stream URI, and copy rendered QR code image (`get_clipboard ().set_texture (...)`) into macOS apps (Messages, Preview, Notes).
  - Drag-and-drop reordering of Starred stations.

---

## 2. Core & Audio Refinements

### Audio Device Switching & GStreamer Reliability
- Test GStreamer `osxaudiosink` when switching macOS audio outputs live (connecting/disconnecting AirPods, Bluetooth speakers, USB DACs, Display audio).
- Test common stream codecs/containers on Homebrew's `gstreamer` bundle: MP3, AAC/AAC+, Ogg Vorbis, Opus, FLAC, HLS (`.m3u8`), HTTPS redirects.
- Check whether macOS system mute / per-device mute behaves cleanly with `LevelMeter` and `show_muted`.
- Verify stream recording (`RECORDING` build flag) works on macOS and defaults to a sensible folder (e.g. `~/Music/Tuner`).

### Suppress Linux D-Bus/MPRIS Warning on macOS (`tuner-core`)
- **Where:** `subprojects/tuner-core/src/Core/CoreSession.vala` (`Services.DBus.initialize (this)`)
- **Idea:** Skip D-Bus/MPRIS initialization on macOS (either compile-time `#if !MACOS` or via a `Host` capability flag), since `MacNowPlaying` replaces MPRIS natively and avoids the startup `Could not acquire name org.mpris.MediaPlayer2...` warning.

### Accurate macOS User-Agent (`tuner-core`)
- **Where:** `subprojects/tuner-core/src/Utils.vala` (`UserAgent.os_id ()`)
- **Problem:** Reads `/etc/os-release` (Linux-only), so macOS currently reports `os: unknown`.
- **Idea:** Detect Darwin/macOS (e.g. `macos`) and support `-Dpackaging=dmg` or `-Dpackaging=homebrew` via Meson's `packaging` option.

### GSettings Storage & App Data Paths
- When running the unbundled binary `./build/tuner-gtk4`, GLib's `GNextstepSettingsBackend` stores settings in `~/Library/Preferences/tuner-gtk4.plist`.
- Inside a `.app` bundle with `CFBundleIdentifier = io.github.tuner_labs.tuner`, `NSUserDefaults` uses `~/Library/Preferences/io.github.tuner_labs.tuner.plist` cleanly.
- Verify where `core.data_dir` (`starred.json`, `hearted.json`) and `core.cache_dir` (favicons) land on macOS (`~/.local/share` vs `~/Library/Application Support`) and make sure backups/migrations are predictable.

### Optional: Native macOS Notifications
- Optional `UNUserNotificationCenter` notification on track change (opt-in preference), once packaged as a signed `.app` bundle.

---

## 3. Packaging, Bundling & Distribution

### Standalone `Tuner.app` Bundle (`scripts/macos-bundle.sh`)
Goal: produce a drag-and-drop `Tuner.app` that runs on any Apple Silicon (or Intel) Mac **without** requiring Homebrew.

Checklist for a self-contained GTK4 + GStreamer `.app` bundle:
1. **Bundle layout:**
   - `Tuner.app/Contents/Info.plist` (`CFBundleIdentifier = io.github.tuner_labs.tuner`, `CFBundleName = Tuner`, `CFBundleDisplayName = Tuner`, `CFBundleIconFile = Tuner`, `LSApplicationCategoryType = public.app-category.music`, `NSHighResolutionCapable = true`, `LSMinimumSystemVersion = 13.0`).
   - `Tuner.app/Contents/Resources/Tuner.icns` generated from `data/icons/io.github.tuner_labs.tuner-scalable.svg` via `rsvg-convert` + `iconutil` (16/32/64/128/256/512/1024 px, centered cleanly).
   - `Tuner.app/Contents/MacOS/tuner-gtk4` (plus a tiny launcher wrapper or runtime env setup).
2. **Relocating dynamic libraries & plugins:**
   - Bundle and rewrite `@rpath` / `@executable_path/../Frameworks` for all Homebrew `.dylib` dependencies (`gtk4`, `glib`, `cairo`, `pango`, `librsvg`, `libsoup`, `json-glib`, `libgee`, `libqrencode`, `gstreamer`, etc.).
   - Bundle only the needed GStreamer audio/network plugins (rather than the entire 230 MB Homebrew GStreamer tree with video/X11/OpenEXR plugins!) plus `gst-plugin-scanner` — keeps the `.app` slim (~40–60 MB instead of 300+ MB).
   - Bundle `glib-networking` TLS backend (`libgiognutls.so` / `libgioopenssl.so`) and CA certificates so HTTPS radio streams and `radio-browser.info` work without Homebrew.
   - Bundle `gdk-pixbuf` loaders + relocated `loaders.cache` (PNG, JPEG, ICO, WebP, SVG).
   - Bundle `gschemas.compiled`, compiled `.mo` locale catalogs, and required `adwaita-icon-theme` symbolic icons + `hicolor` icon index.
3. **Runtime environment inside the launcher:**
   - Set `GSETTINGS_SCHEMA_DIR`, `GST_PLUGIN_SYSTEM_PATH_1_0`, `GST_PLUGIN_SCANNER`, `GIO_EXTRA_MODULES`, `GDK_PIXBUF_MODULE_FILE`, `XDG_DATA_DIRS`, `GTK_EXE_PREFIX`, and `LOCALEDIR` relative to `Tuner.app/Contents/Resources`.
   - Ship a pre-warmed or fast-scanning GStreamer plugin set so first launch is snappy.

### DMG Disk Image
- Build a clean `Tuner-<version>-arm64.dmg` (e.g. via `hdiutil` or `create-dmg`) with an `Applications` symlink and custom volume icon.

### Code Signing & Notarization
- **Local testing:** Ad-hoc sign (`codesign --deep --force --sign - Tuner.app`) so Apple Silicon executes relocated binaries cleanly.
- **Public releases:** Sign all bundled dylibs, plugins, and the app binary with an Apple Developer ID certificate (`--options runtime`), add minimal entitlements (e.g. `com.apple.security.network.client` if hardened), and notarize via `xcrun notarytool submit --wait` + `xcrun stapler staple`.

### CI & Distribution Channels
- **GitHub Actions (`.github/workflows/macos.yml`):**
  - Build on `macos-15` (ARM64) on pushes/PRs to verify compilation and bundle creation.
  - Upload `.dmg` artifacts on tagged releases.
  - Optional Intel (`x86_64`) or Universal2 build if needed.
- **Homebrew Cask:**
  - Create a `homebrew-tuner` tap (or submit to `homebrew-cask` once signed releases exist) so users can install with `brew install --cask tuner`.

---

## 4. Upstreaming Strategy

To keep `macos` easy to maintain alongside `development`:
- Keep macOS-only Objective-C and Vala bridges isolated in `src/macos/`, compiled strictly under `if host_machine.system () == 'darwin'` and `#if MACOS`.
- Upstream cross-platform improvements as small, focused PRs to `development`:
  1. Portable `scripts/check-build.sh` & `scripts/merge-po.sh` + automatic `vapigen` fallback in `meson.build`.
  2. Dynamic initial window sizing in `src/windows/MainWindow.vala`.
  3. `<Primary>` keyboard shortcuts in `src/windows/MainWindow.vala`.
  4. Platform-guarded `tuner-core` MPRIS init and `os_id ()` macOS detection.
