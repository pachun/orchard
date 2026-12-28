#!/usr/bin/env bash
# Rex keeps terminals and coding agents running on a server, so a phone
# or another computer can pick up the same sessions. Every machine runs
# a server from boot and serves it to the tailnet under its own name
# with `-rex` added (`framework-rex`, `xps-rex`), and gets the `rex`
# command, which also reaches the other machines' servers.
#
# Superlogical's own installer would do this, but on Arch it finishes
# with a full `pacman -Syu`, which would step around the update channel
# and anything held back. Its repository is added here instead.
#
# A running server is never restarted: that ends every session on it.
# A changed serving option takes effect the next time the server starts.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

REPOSITORY_NAME=rex
REPOSITORY_SERVER='https://pkgs.superlogical.com/rex/arch/stable/$arch'
SIGNING_KEY_URL=https://pkgs.superlogical.com/rex/keys/rex.asc
# The one unrevoked key in https://pkgs.superlogical.com/rex/keys/rex.asc,
# also quoted in https://pkgs.superlogical.com/rex/install.sh
SIGNING_KEY_FINGERPRINT=E28636AC71905C6DDE40C1EDFAA6B80F641307A7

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

bash "$TOOLS/install-packages.sh" rex jq

bash "$TOOLS/link.sh" "$HERE/config" "$HOME/.config"
bash "$TOOLS/link.sh" "$HERE/bin" "$HOME/.local/bin"
systemctl --user daemon-reload

server_starts_at_boot() {
  systemctl --user is-enabled --quiet rex.socket
}

server_starts_at_boot || rex server install

# Claude Code learns Rex's commands from a skill, and is told at the
# start of each session which pane it is in. The skill is a pointer to
# the guide the installed rex prints, so it stays current by itself. The
# line that starts it is written into Claude Code's settings, which
# orchard already carries, and does nothing on a machine without rex.
rex skill setup --agent claude >/dev/null

# A change to the keys arrives as a new init.lua, which a running server
# does not read again until told to. Reloading leaves its sessions as
# they are; the server is never restarted here, since that would end
# every program running in them.
server_is_running() {
  systemctl --user is-active --quiet rex.service
}

if server_is_running; then
  rex config reload >/dev/null
fi

# Joining the tailnet is the one step that cannot run unattended: a new
# node is approved by signing in, once per machine. The server takes a
# few seconds to be handed its sign-in link, so it is waited for.
tailscale_state() {
  rex server status --json | jq -r '.tailscale.state // empty'
}

tailscale_sign_in_link() {
  rex server status --json | jq -r '.tailscale.auth_url // empty'
}

wait_for_the_sign_in_link() {
  local seconds_waited=0 seconds_to_wait=30
  until [ -n "$(tailscale_sign_in_link)" ]; do
    [ "$seconds_waited" -lt "$seconds_to_wait" ] || return 1
    sleep 1
    seconds_waited=$((seconds_waited + 1))
  done
}

a_desktop_is_showing() {
  [ -n "${WAYLAND_DISPLAY:-}" ] && command -v xdg-open >/dev/null
}

if [ "$(tailscale_state)" = needs_login ]; then
  if wait_for_the_sign_in_link; then
    echo "rex: sign in to put this machine's server on the tailnet: $(tailscale_sign_in_link)"
    if a_desktop_is_showing; then
      xdg-open "$(tailscale_sign_in_link)"
    fi
  else
    echo "rex: the server has no Tailscale sign-in link yet; \`rex server tailscale login\` asks for one" >&2
  fi
fi
