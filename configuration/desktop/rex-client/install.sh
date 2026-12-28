#!/usr/bin/env bash
# The terminals and coding agents running on another machine's Rex server,
# opened from this one. Superlogical ships Rex clients for macOS and iOS
# only, so this is Rex Rune, the most used of the unofficial Linux ones.
# It only attaches: closing it leaves the sessions running on the server.
#
# Rex Rune is published in its author's own signed pacman repository
# rather than Arch's or the AUR, so system updates keep it current.
# It is drawn in Ghostty's font and the active orchard theme's colors,
# so the fonts and themes installers run first whatever order this one
# runs in.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bash "$HERE/../fonts/install.sh"
bash "$HERE/../themes/install.sh"

REPOSITORY_NAME=rex-linux
REPOSITORY_SERVER='https://pkg.shuv.dev/arch/$arch'
SIGNING_KEY_URL=https://pkg.shuv.dev/rex-linux-archive-key.asc
# Committed in the project's packaging/keys/README.md:
# https://github.com/shuv1337/rex-rune/blob/master/packaging/keys/README.md
SIGNING_KEY_FINGERPRINT=4BC4B85F4AF37FA0D834B0B52B192F3817340BAB

pacman_trusts_the_signing_key() {
  pacman-key --list-keys "$SIGNING_KEY_FINGERPRINT" >/dev/null 2>&1
}

primary_fingerprint_of() {
  gpg --show-keys --with-colons "$1" | awk -F: '/^fpr:/ {print $10; exit}'
}

trust_the_signing_key() {
  local downloaded_key
  downloaded_key=$(mktemp)
  curl --proto '=https' --tlsv1.2 -fsSLo "$downloaded_key" "$SIGNING_KEY_URL"
  if [ "$(primary_fingerprint_of "$downloaded_key")" != "$SIGNING_KEY_FINGERPRINT" ]; then
    echo "$SIGNING_KEY_URL is not the key $REPOSITORY_NAME is known to sign with; trusting nothing" >&2
    rm -f "$downloaded_key"
    exit 1
  fi
  sudo pacman-key --add "$downloaded_key"
  sudo pacman-key --lsign-key "$SIGNING_KEY_FINGERPRINT"
  rm -f "$downloaded_key"
}

pacman_knows_the_repository() {
  pacman-conf --repo-list | grep -qxF "$REPOSITORY_NAME"
}

repository_section() {
  printf '[%s]\nSigLevel = Required DatabaseRequired\nServer = %s\n' \
    "$REPOSITORY_NAME" "$REPOSITORY_SERVER"
}

add_the_repository() {
  { echo; repository_section; } | sudo tee -a /etc/pacman.conf >/dev/null
}

package_list_is_downloaded() {
  [ -f "/var/lib/pacman/sync/$REPOSITORY_NAME.db" ]
}

# A plain `pacman -Sy` would refresh Arch's own package lists too, and
# installing against newer lists than the system was upgraded to is a
# partial upgrade. A configuration naming only this repository downloads
# its list and leaves the others as the last full upgrade left them.
download_only_this_package_list() {
  local only_this_repository
  only_this_repository=$(mktemp)
  { printf '[options]\nArchitecture = auto\n\n'; repository_section; } >"$only_this_repository"
  sudo pacman --config "$only_this_repository" -Sy
  rm -f "$only_this_repository"
}

pacman_trusts_the_signing_key || trust_the_signing_key
pacman_knows_the_repository || add_the_repository
package_list_is_downloaded || download_only_this_package_list

bash "$TOOLS/install-packages.sh" rex-rune-bin jq

# Rex Rune reads a theme from any Ghostty-format file in its themes
# folder, and the active orchard theme's palette is one. Linked there,
# it gives Rex Rune the colors Ghostty has. Rex Rune reads it only as it
# starts, so set-theme reopens an open window with restart-rex-rune.
SETTINGS_FOLDER="$HOME/.config/rex-rune"
mkdir -p "$SETTINGS_FOLDER/themes"
ln -sfn "$HOME/.config/orchard-themes/active/palette" "$SETTINGS_FOLDER/themes/orchard.conf"

# Rex Rune keeps its preferences in the same file as what it remembers
# (saved hosts, the last session, the window's size), so the file cannot
# be linked from here. Only these preferences are set in it: the orchard
# theme for both the window and its terminals, and the font and size
# Ghostty is set to, so the two terminals read the same. Matching the
# system's light or dark appearance is off because it would pick one of
# Rex Rune's own themes over the orchard one.
SETTINGS="$SETTINGS_FOLDER/workspace.json"
GHOSTTY_SETTINGS="$HERE/../ghostty/config/config"

# Ghostty lists its fallback fonts under the same key; the first is the
# one text is drawn in.
ghostty_is_set_to() {
  sed -n "s/^$1 *= *//p" "$GHOSTTY_SETTINGS" 2>/dev/null | head -1 | tr -d '"'
}

THEME_PREFERENCES='{
  chrome_theme: "custom:orchard",
  terminal_theme: "follow_chrome",
  match_system_appearance: false
}'

# Rex Rune can run this machine's Rex keys in a session on another
# machine by relaying each one through this machine's server, and it
# refuses the relay whenever another is in flight or a connection has
# just changed. Every orchard machine has the same keys in its own
# server (cli/rex), so each session's own server runs them instead.
#
# A key that asks a question (the session list) opens it at once only
# outside the ten seconds after one was cancelled; inside them the
# question waits as a chip in the toolbar to be clicked. That wait is
# off, so the key always opens what it asks.
KEY_PREFERENCES='{ local_rex_config: false, prompt_cancel_cooldown: false }'

GHOSTTY_FONT=$(ghostty_is_set_to font-family)
GHOSTTY_FONT_SIZE=$(ghostty_is_set_to font-size)
if [ -n "$GHOSTTY_FONT" ] && [ -n "$GHOSTTY_FONT_SIZE" ]; then
  FONT_PREFERENCES=$(jq -nc --arg font "$GHOSTTY_FONT" --argjson size "$GHOSTTY_FONT_SIZE" \
    '{font_family: $font, font_size: $size, font_size_unit: "pt"}')
else
  FONT_PREFERENCES='{}'
fi

# Pared down to what tmux showed: the terminals and one strip of the
# session's tabs. The toolbar's buttons and each pane's header row are
# hidden; everything they did has a key or is in Commands (Ctrl+Shift+P).
# So is the chip that fades in beside the tabs while Ctrl+A waits for
# its next key.
BARE_WINDOW_PREFERENCES='{
  interface: { hide_toolbar_buttons: true },
  pane_header: "hidden",
  sidebar_open: false,
  terminal: { key_sequence_hints: false }
}'

# Coding agents tell Rex when they are working, done or waiting for you.
# Rex Rune writes that as a word on each tab, each row of the sidebar
# and each row of the session switcher, but leaves "working" out unless
# asked.
AGENT_STATE_PREFERENCES='{
  notifications: { show_in_tabs: true, show_working_in_tabs: true }
}'

PREFERENCES="($THEME_PREFERENCES * $KEY_PREFERENCES * $BARE_WINDOW_PREFERENCES * $AGENT_STATE_PREFERENCES * $FONT_PREFERENCES)"

preferences_are_saved() {
  jq -e ". * $PREFERENCES == ." "$SETTINGS" >/dev/null 2>&1
}

save_the_preferences() {
  local settings_with_the_preferences
  [ -f "$SETTINGS" ] || echo '{}' >"$SETTINGS"
  settings_with_the_preferences=$(mktemp "$SETTINGS.XXXXXX")
  jq ". * $PREFERENCES" "$SETTINGS" >"$settings_with_the_preferences"
  mv "$settings_with_the_preferences" "$SETTINGS"
}

preferences_are_saved || save_the_preferences

bash "$TOOLS/link.sh" "$HERE/bin" "$HOME/.local/bin"
bash "$TOOLS/link.sh" "$HERE/link-opener" "$HOME/.local/share/rex-client/link-opener"
bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"
bash "$TOOLS/link.sh" "$HERE/zsh" "$HOME/.config/zsh/zshrc.d/desktop"

# Super+Enter opens Rex on this machine's own server until another
# machine is named (see bin/open-rex). An empty file says this machine
# is the one, which is also what stops the suggestion.
MAIN_MACHINE_RECORD="$HOME/.config/orchard-private/main-rex-machine"

[ -e "$MAIN_MACHINE_RECORD" ] || bash "$TOOLS/suggest-at-the-end.sh" \
  "Choose where Super+Enter opens Rex: write the name of the machine you work on (framework, say) to $MAIN_MACHINE_RECORD, or leave that file empty to keep opening it on this machine."
