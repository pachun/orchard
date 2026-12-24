#!/usr/bin/env bash
# An installer that has finished, but knows of something optional the
# person may want to set, calls this with one line addressed to them.
# `configure` shows every such line together once all the installers are
# done, since a line printed in the middle of that much output is never
# seen. Run on its own, an installer has no later to wait for, and the
# line is printed where it stands.
set -euo pipefail

suggestion="$1"

if [ -z "${SUGGESTIONS_FOR_THE_END:-}" ]; then
  printf '\n%s\n' "$suggestion"
elif ! grep -qxF -- "$suggestion" "$SUGGESTIONS_FOR_THE_END" 2>/dev/null; then
  printf '%s\n' "$suggestion" >> "$SUGGESTIONS_FOR_THE_END"
fi
