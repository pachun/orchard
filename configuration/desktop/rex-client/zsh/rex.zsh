# `rex framework` opens the Framework's Rex server in Rex Rune, and the
# same for any machine on the tailnet that serves one as <machine>-rex.
# Everything else is the real `rex` command, untouched. A server's
# certificate is issued for its full tailnet name, so the short name
# cannot be the address and is looked up instead.
tailnet_name_of_rex_server_on() {
  tailscale status --json 2>/dev/null \
    | jq -r --arg node "$1-rex" \
      'first(.Peer[] | select(.HostName == $node) | .DNSName | rtrimstr(".")) // empty'
}

rex() {
  local server_name
  if [ $# -eq 1 ] && server_name=$(tailnet_name_of_rex_server_on "$1") && [ -n "$server_name" ]; then
    PATH="$HOME/.local/share/rex-client/link-opener:$PATH" \
      REX_LINKS_COME_FROM="https://$server_name" \
      rex-rune --endpoint "https://$server_name" >/dev/null 2>&1 &!
  else
    command rex "$@"
  fi
}
