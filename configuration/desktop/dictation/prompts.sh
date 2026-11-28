# Sourced — by configure up front, so every question is asked before any
# install, and by dictation/install.sh, so a standalone run still asks.
# The license key is what lifts Superwhisper's cloud word limit. It is
# asked for rather than stored: Superwhisper keeps its own record once
# activated, so this only asks on a machine that is not licensed yet, and
# Enter leaves the machine on the free allowance.
superwhisper_is_missing_or_unlicensed() {
  command -v superwhisper >/dev/null || return 0
  local license
  license="$(superwhisper license status 2>/dev/null)" || return 1
  [[ "$license" == *'"state": "unlicensed"'* ]]
}

superwhisper_license_was_already_asked_for() {
  [ -n "${SUPERWHISPER_LICENSE_KEY+asked}" ]
}

someone_is_at_a_terminal() {
  { : </dev/tty; } 2>/dev/null
}

if ! superwhisper_license_was_already_asked_for \
  && superwhisper_is_missing_or_unlicensed \
  && someone_is_at_a_terminal; then
  read -rsp "Superwhisper license key (Enter to stay on the free plan): " SUPERWHISPER_LICENSE_KEY </dev/tty
  echo >/dev/tty
  export SUPERWHISPER_LICENSE_KEY
fi
