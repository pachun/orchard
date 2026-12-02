#!/usr/bin/env bash
# Discord's own desktop client, from Arch's extra repo. Discord publishes it
# for x86_64 only, so the Apple-silicon Macs go without.
#
# It's an Electron app: env ELECTRON_OZONE_PLATFORM_HINT=auto in hyprland.lua
# puts its window on Wayland rather than a soft XWayland upscale, and screen
# sharing goes through the desktop portal the hyprland feature installs.
# Idempotent.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS="${TOOLS:-$(cd "$HERE/../../../tools" && pwd)}"

source "$TOOLS/machine.sh"
is_apple_silicon && { echo "discord: no build for Apple silicon; skipping."; exit 0; }

bash "$TOOLS/install-packages.sh" discord

bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"
