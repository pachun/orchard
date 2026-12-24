#!/usr/bin/env bash
# IPU7 (Panther Lake) webcam — Dell XPS only. The camera is Omarchy's
# intel-ipu7-camera package: Intel's out-of-tree processing-system driver
# and proprietary hardware ISP, relayed into /dev/video50 as an ordinary
# webcam called "Hardware ISP Camera", flipped 180° (the sensor is mounted
# inverted). v4l2-relayd powers the sensor only while an app has the webcam
# open. The package's DKMS modules replace the kernel's own intel_ipu7 and
# intel_ipu7_isys and add intel_ipu7_psys, which Arch's kernel doesn't
# have; they take effect on the next boot.
#
# libcamera's software ISP did the same job with no out-of-tree code, at
# the cost of most of a CPU core and a noisier picture.
#
# Background: omacom/omarchy#6000, omacom/omarchy-pkgs intel-ipu7-camera.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

. "$TOOLS/machine.sh"
is_dell || { echo "camera: IPU7 is Dell-only; skipping."; exit 0; }

bash "$TOOLS/install-packages.sh" linux-headers dkms v4l2loopback-dkms
bash "$TOOLS/install-yay.sh"
bash "$TOOLS/aur-install.sh" v4l2-relayd

bash "$HERE/../omarchy-apps/install.sh"
bash "$TOOLS/link.sh" "$HERE/omarchy-recipe" "$HOME/.config/omarchy-recipes"
"$HOME/.local/bin/omarchy-apps" install intel-ipu7-camera

bash "$TOOLS/link.sh" "$HERE/bin" "$HOME/.local/bin"
