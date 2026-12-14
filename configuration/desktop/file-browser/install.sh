#!/usr/bin/env bash
# The file browser: Folio, Omarchy's file manager (Qt Quick). One quiet
# window driven from the keyboard, with columns, a list and a grid, and a
# full-size preview on Space. Cmd+E opens one beside what you're doing
# (hyprland.lua), and h/j/k/l move around in it (xremap's config).
#
# It is published only in Omarchy's own package repository, so the
# omarchy-apps feature builds it from that repository's recipe and
# system-update keeps it current.
#
# Folio is what everything reaching for "the file browser" gets:
#   - Folders open in it: the default for inode/directory is pinned,
#     because Nautilus claims folders too.
#   - Other apps' "Show in folder" goes to it. A machine may still have
#     Nautilus (GNOME's portal and settings panel depend on it), whose
#     package ships a D-Bus service file that answers "Show in folder",
#     as Folio's does. A copy in the user's own D-Bus services, which
#     outrank the system's, names Folio either way.
#   - Open and Save dialogs are not Folio's. It ships one, but its dialog
#     opens as a window of its own instead of over the app that asked, so
#     the wallpaper feature's portals.conf keeps GTK's.
#
# Folio has no "Set as Wallpaper" of its own; folio-plugins/wallpaper adds
# it to the right-click menu of pictures, calling the wallpaper feature's
# set-wallpaper.
#
# The sidebar is set here so it is the same on every machine.
# ./sidebar-places are its pinned places, which
# bin/render-file-browser-sidebar writes where Folio and GTK's file dialogs
# read them. Folio would also list every folder at the top of the home
# folder above the pins, and Recents below them; neither has a setting, so
# the package is built without them (omarchy-recipe/folio).
# folio-plugins/tailscale replaces the packaged plugin of that name to list
# every machine on the tailnet in the sidebar, where the packaged one lists
# only the machines opened before and keeps the rest behind a Machines row.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ffmpegthumbnailer, glycin and papers draw Folio's video, image and PDF
# thumbnails; gvfs and jq are its browsing of tailnet machines.
# python-gobject is render-file-browser-sidebar's.
bash "$TOOLS/install-packages.sh" \
  glib2 hicolor-icon-theme libarchive xdg-utils zlib \
  qt6-base qt6-declarative qt6-imageformats qt6-multimedia \
  qt6-multimedia-ffmpeg qt6-svg qt6-wayland \
  ffmpegthumbnailer glycin gvfs jq papers python-gobject

bash "$HERE/../omarchy-apps/install.sh"
bash "$TOOLS/link.sh" "$HERE/omarchy-recipe" "$HOME/.config/omarchy-recipes"
"$HOME/.local/bin/omarchy-apps" install folio

# What omarchy-recipe/folio changes only reaches a Folio built with it, and
# `install` leaves an installed Folio alone. So the recipe each build used
# is kept, and a recipe that has changed since builds Folio again.
build_folio_again_when_its_recipe_changed() {
  local recipe="$HERE/omarchy-recipe/folio"
  local recipe_folio_was_built_with="${XDG_STATE_HOME:-$HOME/.local/state}/orchard/folio-recipe"
  if ! cmp -s "$recipe" "$recipe_folio_was_built_with"; then
    "$HOME/.local/bin/omarchy-apps" rebuild folio
    mkdir -p "$(dirname "$recipe_folio_was_built_with")"
    cp "$recipe" "$recipe_folio_was_built_with"
  fi
}
build_folio_again_when_its_recipe_changed

xdg-mime default folio.desktop inode/directory

# Folio opens in columns, which need more room than half of a laptop
# panel: beside its sidebar the current column slides partly out of view.
# The list fits. Folio keeps this file itself and saves the view chosen
# there, so it is only written where Folio has never run.
start_in_list_view_on_a_new_machine() {
  local folio_settings="$HOME/.config/folio/folio.conf"
  if [ ! -f "$folio_settings" ]; then
    mkdir -p "$(dirname "$folio_settings")"
    printf '[General]\nviewMode=list\n' > "$folio_settings"
  fi
}
start_in_list_view_on_a_new_machine

bash "$TOOLS/link.sh" "$HERE/bin" "$HOME/.local/bin"
bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"
bash "$TOOLS/link.sh" "$HERE/folio-plugins" "$HOME/.local/share/folio/plugins"
bash "$TOOLS/link.sh" "$HERE/dbus-services" "$HOME/.local/share/dbus-1/services"

# The session bus reads its service files when it starts; without this,
# "Show in folder" keeps going to Nautilus until the next login.
busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true

"$HOME/.local/bin/render-file-browser-sidebar" "$HERE/sidebar-places"
