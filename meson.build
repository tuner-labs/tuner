# Copyright © 2026 <https://github.com/technosf>
# SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#

# Tuner GTK4: an experimental presentation layer for the Tuner core (tuner-core). It uses only the core's public
# API. It installs its launcher, metadata and icons for packaging (see flatpak/).
project (
    'io.github.tuner_labs.tuner.gtk4',
    'vala', 'c',
    version: '3.0.0-beta.1',
    meson_version: '>= 1.3.2',
)

# The core is a meson subproject: subprojects/tuner-core is a checkout of the tuner-core repository (a symbolic link
# to a neighbouring checkout while developing; see subprojects/README.md).
# The log domain of this app's own messages: run with G_MESSAGES_DEBUG=Tuner for just those (the core uses it too)
add_project_arguments ('-DG_LOG_DOMAIN="Tuner"', language: 'c')

core = subproject ('tuner-core')
core_dep = core.get_variable ('core_dep')
core_version = core.get_variable ('core_version')

# The oldest core this app works with. The core has its own version (semver); a release of this app is built with one
# exact core (the manifest pins it), and says which in its About box and debug log.
core_minimum = '3.0.0'
if not core_version.version_compare ('>=' + core_minimum)
    error ('tuner-gtk4 needs tuner-core @0@ or newer, but found @1@'.format (core_minimum, core_version))
endif

app_id = get_option ('app_id')
version_data = configuration_data ()
version_data.set_quoted ('APP_ID', app_id)
version_data.set_quoted ('APP_VERSION', meson.project_version ())
version_data.set_quoted ('CORE_VERSION', core_version)
version_data.set_quoted ('PACKAGING', get_option ('packaging'))
version_file = configure_file (
    input: 'src/Version.vala.in',
    output: 'Version.vala',
    configuration: version_data
)

gnome = import ('gnome')
i18n = import ('i18n')
fs = import ('fs')

##
## Translations: the same process as tuner-gtk3 (see doc/I18N.md). Weblate delivers the .po files
##
po_script = join_paths (meson.project_source_root (), 'scripts', 'merge-po.sh')
if fs.exists (po_script)
    # application + countries .po merged into po/<lang>.po, po/LINGUAS written. On failure show what the script said
    merged = run_command (po_script, check: false)
    if merged.returncode () != 0
        error ('merge-po.sh failed (status @0@):\n@1@\n@2@'.format (merged.returncode (), merged.stdout (), merged.stderr ()))
    endif
endif
add_project_arguments (
    '-DGETTEXT_PACKAGE="@0@"'.format ('io.github.tuner_labs.tuner'),    # One domain for the app and the core
    language: 'c'
)
subdir ('po')

gtk4_resources = gnome.compile_resources (
    'tuner-gtk4-resources',
    'data/tuner-gtk4.gresource.xml',
    source_dir: 'data',
    c_name: 'tuner_gtk4'
)

gtk4_sources = files (
    'src/App.vala',
    'src/Main.vala',
    'src/ScreenshotMode.vala',
    'src/Style.vala',
    'src/widgets/AnimatedIcons.vala',
    'src/widgets/HistoryButton.vala',
    'src/widgets/Images.vala',
    'src/widgets/LevelMeter.vala',
    'src/widgets/NowPlaying.vala',
    'src/widgets/SlidingLabel.vala',
    'src/widgets/Fade.vala',
    'src/widgets/StationRow.vala',
    'src/windows/MainWindow.vala',
    'src/windows/MetadataImagePopup.vala',
    'src/windows/NoteWindow.vala',
    'src/windows/ShareStreamWindow.vala'
)

rsvg_dep = dependency ('librsvg-2.0', version: '>= 2.52')

# Dev-only language selector in Preferences: local debug builds, or when asked for explicitly (development Flatpak)
gtk4_vala_args = [
    '--pkg',
    'posix',
    '--vapidir',
    join_paths (meson.current_source_dir (), 'vapi')
    ]

# Homebrew on macOS ships Rsvg-2.0.gir without librsvg-2.0.vapi; generate it on the fly
if host_machine.system () == 'darwin'
    rsvg_prefix = rsvg_dep.get_variable (pkgconfig: 'prefix', default_value: '')
    rsvg_vapi = join_paths (rsvg_prefix, 'share', 'vala', 'vapi', 'librsvg-2.0.vapi')
    rsvg_gir = join_paths (rsvg_prefix, 'share', 'gir-1.0', 'Rsvg-2.0.gir')
    if rsvg_prefix != '' and not fs.exists (rsvg_vapi) and fs.exists (rsvg_gir)
        vapigen = find_program ('vapigen')
        rsvg_gen = run_command (
            vapigen,
            '--library=librsvg-2.0',
            '--pkg=gio-2.0',
            '--pkg=cairo',
            '--pkg=gdk-pixbuf-2.0',
            '--directory=' + meson.current_build_dir (),
            rsvg_gir,
            check: false
        )
        if rsvg_gen.returncode () != 0
            error ('vapigen failed for librsvg-2.0 (status @0@):\n@1@\n@2@'.format (
                rsvg_gen.returncode (), rsvg_gen.stdout (), rsvg_gen.stderr ()
            ))
        endif
        gtk4_vala_args += ['--vapidir', meson.current_build_dir ()]
    endif
endif

# Local debug builds (the same condition as the core's DEBUG_LOCAL): the screenshot mode, see scripts/screenshots.sh
if get_option ('debug') and get_option ('prefix') != '/app'
    gtk4_vala_args += ['--define=DEBUG_LOCAL']
endif
if (get_option ('debug') and get_option ('prefix') != '/app') or get_option ('language_selector')
    gtk4_vala_args += ['--define=LANGUAGE_SELECTOR']
    gtk4_vala_args += ['--define=RECORDING']       # stream recording: native development builds only, for now
endif

gtk4_deps = [
    core_dep,
    dependency ('gtk4'),
    rsvg_dep,
    dependency ('libqrencode')
]
gtk4_extra_sources = []

if host_machine.system () == 'darwin'
    add_languages ('objc', native: false)
    add_project_arguments ('-fobjc-arc', language: 'objc')
    gtk4_extra_sources += files (
        'src/macos/MacIcon.m',
        'src/macos/MacMenu.vala',
        'src/macos/MacNowPlaying.m',
        'src/macos/MacNowPlaying.vala',
        'src/macos/MacTheme.m',
        'src/macos/MacWindow.m'
    )
    gtk4_deps += dependency ('appleframeworks', modules: ['AppKit', 'MediaPlayer'])
    gtk4_vala_args += ['--define=MACOS']
endif

executable (
    'tuner-gtk4',
    gtk4_sources,
    gtk4_extra_sources,
    version_file,
    gtk4_resources,
    dependencies: gtk4_deps,
    # vapi/libqrencode.vapi: libqrencode ships no Vala binding (copied from the GTK3 app)
    vala_args: gtk4_vala_args,
    install: true
)

# Installed for packaging (Flatpak, distribution packages): the launcher, the metadata and the icons.
# The core's subproject installs the settings schema.
# Translated with the po/extra catalogue
desktop_in = configure_file (
    input: 'data/tuner-gtk4.desktop.in',
    output: 'tuner-gtk4.desktop.in',
    configuration: {'APP_ID': app_id}
)
i18n.merge_file (
    input: desktop_in,
    output: app_id + '.desktop',
    po_dir: join_paths (meson.project_source_root (), 'po', 'extra'),
    type: 'desktop',
    install: true,
    install_dir: get_option ('datadir') / 'applications'
)
# The newest <release> takes its version from the project version (as in the GTK3 app), then the text is translated
metainfo_versioned = configure_file (
    input: 'data/tuner-gtk4.metainfo.xml.in',
    output: app_id + '.metainfo.xml.in',      # Keeps the name gettext's AppStream (ITS) rules look for
    configuration: {
        'APP_ID': app_id,
        'VERSION': meson.project_version (),
        'VERSION_DATE': run_command ('date', '+%Y-%m-%d', check: true).stdout ().strip (),
    }
)
i18n.merge_file (
    input: metainfo_versioned,
    output: app_id + '.metainfo.xml',
    po_dir: join_paths (meson.project_source_root (), 'po', 'extra'),
    type: 'xml',
    install: true,
    install_dir: get_option ('datadir') / 'metainfo'
)
install_data ('data/icons/io.github.tuner_labs.tuner-scalable.svg',
    install_dir: get_option ('datadir') / 'icons/hicolor/scalable/apps',
    rename: app_id + '.svg')
install_data ('data/icons/io.github.tuner_labs.tuner-symbolic.svg',
    install_dir: get_option ('datadir') / 'icons/hicolor/symbolic/apps',
    rename: app_id + '-symbolic.svg')
