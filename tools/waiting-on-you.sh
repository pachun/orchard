#!/usr/bin/env bash
# An installer that cannot finish until the person does something calls
# this with what they have to do, as one line addressed to them
# ("Quit Chromium, then update again"), and then exits non-zero.
# update-orchard keeps the line for the end of system-update and the
# updates badge. Run outside update-orchard there is nowhere to keep it,
# and the installer's own error is what the person reads.
set -euo pipefail

what_you_have_to_do="$1"

if [ -n "${WHAT_THIS_INSTALLER_IS_WAITING_FOR:-}" ]; then
  printf '%s\n' "$what_you_have_to_do" >> "$WHAT_THIS_INSTALLER_IS_WAITING_FOR"
fi
