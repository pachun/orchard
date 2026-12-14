#!/usr/bin/env bash
# PipeWire audio stack. On Apple silicon we additionally install
# asahi-audio (per-model speaker DSP profiles) and speakersafetyd (the
# daemon the kernel driver needs to un-mute the Mac speakers); both are
# Asahi-only packages with no x86 equivalent.
#
# Also owns audio-menu, the output and microphone picker (Cmd+Shift+A). It's
# what routes sound to an AirPlay speaker: those arrive as ordinary PipeWire sinks via the airplay
# feature, and no application picker can see them — the Spotify web player's
# device list only knows about Spotify Connect and Google Cast — so choosing
# an output has to happen at the OS.
#
# audio-follow-bluetooth, a user service, routes sound to a Bluetooth
# speaker or headphones the moment they connect, so connecting is enough.
# It also starts the music again (through playerctl) after headphones
# finish being a microphone; the script says why that is needed.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

. "$TOOLS/machine.sh"

packages=(wireplumber pipewire-pulse pipewire-alsa playerctl)
if is_apple_silicon; then
  packages+=(asahi-audio speakersafetyd)
fi
bash "$TOOLS/install-packages.sh" "${packages[@]}"

bash "$HERE/../menu/install.sh"
bash "$TOOLS/link.sh" "$HERE/bin" "$HOME/.local/bin"
bash "$TOOLS/link.sh" "$HERE/config" "$HOME/.config"
bash "$TOOLS/link.sh" "$HERE/systemd" "$HOME/.config/systemd/user"
bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"
systemctl --user daemon-reload

systemctl --user enable --now wireplumber.service pipewire-pulse.service
systemctl --user enable --now audio-follow-bluetooth.service
systemctl --user try-restart audio-follow-bluetooth.service
# Re-runs must apply wireplumber.conf.d changes; a restart of the session
# manager alone leaves pipewire and active streams running.
systemctl --user try-restart wireplumber.service
if is_apple_silicon; then
  sudo systemctl enable --now speakersafetyd.service
fi
