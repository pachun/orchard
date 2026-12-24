#!/usr/bin/env bash
# Mount the always-on Mac mini's iCloud Drive folder
# (~/Library/Mobile Documents/com~apple~CloudDocs) onto this machine
# over SSH so iCloud-stored docs are editable locally. Rides over the
# tailscale link so the mount works on or off the home network.
# connections/icloud sets the mount up; this ensures both transport deps
# are present, the `icloud` script is on PATH, and the mount gives up at
# once while the Mac isn't answering (mount-helper/).
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bash "$HERE/../sshfs/install.sh"
bash "$HERE/../tailscale/install.sh"

bash "$TOOLS/link.sh" "$HERE/bin" "$HOME/.local/bin"

# mount only looks for a filesystem type's helper beside its own.
install_mount_helper() {
  local helper="$HERE/mount-helper/mount.fuse.sshfs-when-reachable"
  local installed_helper="/usr/bin/$(basename "$helper")"
  cmp -s "$helper" "$installed_helper" || sudo install -m 755 "$helper" "$installed_helper"
}
install_mount_helper

mount_folder="$HOME/icloud"
mount_unit="$(systemd-escape -p --suffix=mount "$mount_folder")"
automount_unit="$(systemd-escape -p --suffix=automount "$mount_folder")"
is_in_fstab="[[:space:]]$mount_folder[[:space:]]+fuse\.sshfs"
mounts_with_plain_sshfs="$is_in_fstab[[:space:]]"

# A machine connected before the helper existed mounts with plain sshfs.
mount_through_the_helper() {
  sudo sed -i -E "s|($is_in_fstab)([[:space:]])|\1-when-reachable\2|" /etc/fstab
}

# The helper fails so quickly that a file browser's touches add up to more
# starts than systemd allows a unit in ten seconds. Past that it marks the
# automount failed, and the folder stays empty until someone restarts it.
start_limit_drop_in="/etc/systemd/system/$mount_unit.d/no-start-limit.conf"
allows_any_number_of_mount_attempts() {
  printf '[Unit]\nStartLimitIntervalSec=0\n' | cmp -s - "$start_limit_drop_in"
}
allow_any_number_of_mount_attempts() {
  sudo mkdir -p "$(dirname "$start_limit_drop_in")"
  printf '[Unit]\nStartLimitIntervalSec=0\n' | sudo tee "$start_limit_drop_in" >/dev/null
}

apply_to_the_running_system() {
  sudo systemctl daemon-reload
  sudo systemctl stop "$mount_unit" 2>/dev/null || true
  sudo systemctl reset-failed "$mount_unit" "$automount_unit" 2>/dev/null || true
  sudo systemctl restart "$automount_unit"
}

if grep -qE "$is_in_fstab" /etc/fstab; then
  mount_changed=false
  if grep -qE "$mounts_with_plain_sshfs" /etc/fstab; then
    mount_through_the_helper
    mount_changed=true
  fi
  if ! allows_any_number_of_mount_attempts; then
    allow_any_number_of_mount_attempts
    mount_changed=true
  fi
  if $mount_changed; then apply_to_the_running_system; fi
fi
