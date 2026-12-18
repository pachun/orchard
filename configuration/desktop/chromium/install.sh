#!/usr/bin/env bash
# Chromium browser + DRM module + secret-storage backend, with
# force-installed extensions and a theme policy that follows the
# orchard-themes active symlink.
#
# Packages:
#   chromium — the browser
#   widevine — the DRM module Chromium needs to play encrypted
#     streams (Apple TV+, Netflix, etc.). On x86_64 Chromium fetches
#     it itself via the component updater; on aarch64 it can't, so
#     ~/.config/chromium/WidevineCdm stays empty and DRM video
#     silently fails to start. This package (asahi-alarm repo)
#     installs the CDM and registers it with Chromium and Firefox.
#   gnome-keyring — Secret Service backend chromium uses for password
#     storage. Installed (and unlocked at login) by the keyring feature.
#   ruby — applies browser permissions to existing profiles.
#
# Extension force-install: chromium reads JSON files under
# /etc/chromium/policies/managed/ on every startup and installs
# whatever's listed before the user can even open the browser.
#   - AdGuard AdBlocker — MV3 ad blocker; picked over uBlock Origin
#     Lite (ULL's defaults break sites that rely on third-party
#     scripts).
#   - Privacy.com — virtual cards at checkout.
#   - Vimium C — vim-style browser bindings; owns j/k for smooth
#     per-frame scroll, plus link hints / find-as-you-type.
#
# Theme policy: symlink the active orchard-theme's chromium.json into
# the same managed-policy dir. Active symlink resolves at every read
# so theme switching just needs to swap ~/.config/orchard-themes/active
# and signal chromium to re-read policy.
#
# First-run preferences: tabs on the side, collapsed to icons, so the
# top of the browser is one toolbar row, and the tab-search and
# tab-group buttons off the strip. The VerticalTabs flag in
# chromium-flags.conf only makes the feature exist; whether it is on
# is a profile preference, and there is no policy for it. Chromium
# reads initial_preferences from the directory its binary lives in,
# once, when it creates a profile — so this reaches a fresh install and
# leaves an existing profile's choice alone. The package ships no such
# file, so pacman never touches it.
# Automatic picture-in-picture is blocked in new profiles and applied to
# existing profiles by disable-auto-picture-in-picture.rb after Chromium exits.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

. "$TOOLS/machine.sh"

bash "$HERE/../keyring/install.sh"

packages=(chromium ruby)
if is_apple_silicon; then
  packages+=(widevine)
fi
bash "$TOOLS/install-packages.sh" "${packages[@]}"

bash "$TOOLS/link.sh" "$HERE/config" "$HOME/.config"
bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"

POLICY_DIR="/etc/chromium/policies/managed"
UPDATE_URL="https://clients2.google.com/service/update2/crx"

ADGUARD_ADBLOCKER="bgnkhhnnamicmpeenaelnjfhikgbkllg"
PRIVACY_DOT_COM="hmgpakheknboplhmlicfkkgjipfabmhp"
VIMIUM_C="dbepggeogbaibhgnhhndojpepiihcmeb"

sudo mkdir -p "$POLICY_DIR"
sudo tee "$POLICY_DIR/orchard-extensions.json" >/dev/null <<EOF
{
  "ExtensionInstallForcelist": [
    "$ADGUARD_ADBLOCKER;$UPDATE_URL",
    "$PRIVACY_DOT_COM;$UPDATE_URL",
    "$VIMIUM_C;$UPDATE_URL"
  ]
}
EOF

# Theme policy follows the orchard-themes active symlink.
sudo ln -sfn "$HOME/.config/orchard-themes/active/chromium.json" \
    "$POLICY_DIR/orchard-theme.json"

INITIAL_PREFERENCES="/usr/lib/chromium/initial_preferences"
sudo tee "$INITIAL_PREFERENCES" >/dev/null <<'EOF'
{
  "profile": {
    "default_content_setting_values": { "auto_picture_in_picture": 2 }
  },
  "vertical_tabs": {
    "enabled": true,
    "collapsed_state": true
  },
  "tab_search": { "pinned_to_tabstrip": false },
  "everything_menu": { "pinned_to_tabstrip": false }
}
EOF

EXIT_STATUS_WHEN_CHROMIUM_IS_OPEN=75
ruby "$HERE/disable-auto-picture-in-picture.rb" || {
  why_it_stopped=$?
  if [ "$why_it_stopped" -eq "$EXIT_STATUS_WHEN_CHROMIUM_IS_OPEN" ]; then
    bash "$TOOLS/waiting-on-you.sh" "Quit Chromium, then update again"
  fi
  exit "$why_it_stopped"
}
