#!/usr/bin/env bash
# Copyright © 2026 <https://github.com/technosf>
# SPDX-FileCopyrightText: © 2026 <https://github.com/technosf>
#
# SPDX-License-Identifier: GPL-3.0-or-later
#
# after-rename.sh - brings the local checkouts in line with the repository rename:
#     tuner  ->  tuner-gtk3        (the original GTK3 app)
#     tuner-gtk4  ->  tuner        (this app)
#
# It changes only references to THIS repository: github.com/<owner>/tuner-gtk4[.git] becomes github.com/<owner>/tuner[.git]
# (CI badges, the screenshot URLs in the metainfo, the Flathub manifest and README, the Flatpak release manifest), and each checkout's git remotes. Links to
# github.com/<owner>/tuner are left alone: after the rename they already point at this app. tuner-core is not renamed.
#
# Usage: scripts/after-rename.sh [-a] [-r ROOT] [-G -o OWNER]
#   (none)   dry run: list what would change
#   -a       apply the changes (to tracked text files, and the git remotes)
#   -r ROOT  the folder holding the checkouts (default: the folder above this repository). Used: this repository,
#            ROOT/tuner-core, and ROOT/io.github.tuner_labs.tuner (the Flathub repository), where they exist
#   -G -o O  also do the GitHub renames, in the right order, with the gh CLI: O/tuner -> O/tuner-gtk3, THEN
#            O/tuner-gtk4 -> O/tuner. Asks you to type "rename" first. Do this BEFORE -a, or let this do both: -G -a
#
# Not done here (see the checklist printed at the end): Weblate, the screenshots, the new local folder name.

set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
root="$(dirname "$repo")"
apply=0
github=0
owner=""

while getopts "ar:Go:" opt; do
    case "$opt" in
        a) apply=1 ;;
        r) root="$OPTARG" ;;
        G) github=1 ;;
        o) owner="$OPTARG" ;;
        *) sed -n '15,23p' "$0"; exit 2 ;;
    esac
done

if [ "$github" -eq 1 ]; then
    [ -n "$owner" ] || { echo "-G needs -o OWNER" >&2; exit 2; }
    command -v gh >/dev/null 2>&1 || { echo "-G needs the gh CLI" >&2; exit 1; }
    echo "About to rename on GitHub:"
    echo "  $owner/tuner       ->  $owner/tuner-gtk3"
    echo "  $owner/tuner-gtk4  ->  $owner/tuner      (only after the first succeeds)"
    read -r -p 'Type "rename" to go ahead: ' answer
    [ "$answer" = "rename" ] || { echo "Cancelled."; exit 1; }
    gh repo rename tuner-gtk3 --repo "$owner/tuner" --yes
    gh repo rename tuner --repo "$owner/tuner-gtk4" --yes
    echo "GitHub renames done."
fi

# Checkouts that exist
checkouts=("$repo")
for name in tuner-core io.github.tuner_labs.tuner; do
    [ -d "$root/$name/.git" ] && checkouts+=("$root/$name")
done

# github.com/<owner>/tuner-gtk4 (optionally .git, a path or a fragment after it) -> .../tuner
pattern='(github(usercontent)?\.com[/:][A-Za-z0-9_.-]+/)tuner-gtk4(\.git|/|\)|"|[[:space:]]|$)'
replace='\1tuner\3'

changed=0
for dir in "${checkouts[@]}"; do
    echo "== $dir"
    while IFS= read -r file; do
        [ -f "$dir/$file" ] || continue
        grep -Iq . "$dir/$file" 2>/dev/null || continue                 # skip binary and empty files
        if grep -Eq "$pattern" "$dir/$file"; then
            changed=$((changed + 1))
            if [ "$apply" -eq 1 ]; then
                sed -E -i "s#$pattern#$replace#g" "$dir/$file"
                echo "  changed  $file"
            else
                echo "  would change  $file"
                grep -En "$pattern" "$dir/$file" | cut -c1-150 | sed 's/^/      /'
            fi
        fi
    done < <(git -C "$dir" ls-files)

    # The git remotes
    for remote in $(git -C "$dir" remote); do
        url="$(git -C "$dir" remote get-url "$remote")"
        new="$(printf '%s' "$url" | sed -E "s#$pattern#$replace#")"
        if [ "$url" != "$new" ]; then
            if [ "$apply" -eq 1 ]; then
                git -C "$dir" remote set-url "$remote" "$new"
                echo "  remote $remote: $new"
            else
                echo "  would set remote $remote: $url -> $new"
            fi
        fi
    done
done

echo
if [ "$apply" -eq 1 ]; then
    echo "Done: $changed file(s) changed. Review with git diff in each checkout; nothing is committed."
else
    echo "Dry run: $changed file(s) would change. Run again with -a to apply."
fi

cat <<'NOTES'

Still to do by hand:
  [ ] GitHub: rename tuner -> tuner-gtk3 FIRST, then tuner-gtk4 -> tuner (or use -G)
  [ ] Weblate: each component's repository URL (and branch) to the new names
  [ ] Screenshots: commit them to screenshots/ (the metainfo URLs, tuner-labs/tuner/main/screenshots/..., then resolve)
  [ ] Flathub fork: update the two commit pins; the old releases' pins (tuner-labs/tuner + commit) now need tuner-gtk3
  [ ] Local folder: rename tuner-gtk4 to tuner (mv), then fix subprojects/tuner-core if it is a relative link
  [ ] Optional once GTK3 is retired: make io.github.tuner_labs.tuner the default of the app_id option
  [ ] tuner-core/doc/RELEASE_STRATEGY.md mentions tuner-gtk4/doc/...: a path, not a link, so it is left as it is
NOTES
