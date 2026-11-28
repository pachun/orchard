#!/usr/bin/env bash
# A plain place to write: Omawrite, Omarchy's Markdown writing app (Qt
# Quick). One document per window, shown formatted as it is typed, and
# saved as an ordinary .md file wherever it is put.
#
# It is published only in Omarchy's own package repository, so the
# omarchy-apps feature builds it from that repository's recipe and
# system-update keeps it current.
# Idempotent.
set -euo pipefail
TOOLS="${TOOLS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/tools}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bash "$TOOLS/install-packages.sh" \
  hicolor-icon-theme qt6-base qt6-declarative qt6-wayland \
  xdg-desktop-portal xdg-desktop-portal-gtk

bash "$HERE/../omarchy-apps/install.sh"
bash "$TOOLS/link.sh" "$HERE/omarchy-recipe" "$HOME/.config/omarchy-recipes"
"$HOME/.local/bin/omarchy-apps" install omawrite

bash "$TOOLS/link.sh" "$HERE/launcher" "$HOME/.config/launcher"
