#!/usr/bin/env bash
# The terminals and coding agents running on another machine's Rex server,
# opened from this one. Superlogical ships Rex clients for macOS and iOS
# only, so this is Rex Rune, the most used of the unofficial Linux ones.
# It only attaches: closing it leaves the sessions running on the server.
#
# Rex Rune is published in its author's own signed pacman repository
# rather than Arch's or the AUR, so system updates keep it current.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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

bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"
bash "$TOOLS/link.sh" "$HERE/zsh" "$HOME/.config/zsh/zshrc.d/desktop"
