# `rrn work` renames the Rex session this terminal is in, as `trn` does
# for a tmux session.
rrn() {
  if [ -z "${1:-}" ]; then
    echo "Usage: rrn NEW_SESSION_NAME"
    return 1
  fi
  if [ -z "${REX_BLOCK:-}" ]; then
    echo "Not in a Rex session!"
    return 1
  fi
  command rex session rename "$1"
}
