#!/bin/bash
set -eu -o pipefail
exec 9>"$XDG_RUNTIME_DIR/omarchy-priority.lock"
flock -w 3 9
file="$HOME/.config/omarchy/defaults/agent-priority-secondary"
primary=$(omarchy-default-agent)
secondary=$(cat "$file" 2>/dev/null || echo claude)
valid() { [[ $1 == agy || $1 == claude || $1 == codex ]]; }
valid "$primary" && valid "$secondary" || exit 1
if [[ $primary == "$secondary" ]]; then
  secondary=claude
  [[ $primary != claude ]] || secondary=agy
fi
dispatch() { hyprctl dispatch "$1" | grep -qx ok; }
case "$1" in
  open)
    clients=$(hyprctl clients -j)
    if jq -e 'all(.[]; .workspace.name != "special:priority-secondary")' <<< "$clients" >/dev/null; then
      dispatch "hl.dsp.exec_cmd('omarchy-agent --agent $secondary --app-id=org.omarchy.agent', { workspace = 'special:priority-secondary silent' })"
      if hyprctl monitors -j | jq -e 'any(.[]; .specialWorkspace.name == "special:priority-secondary")' >/dev/null; then exit 0; fi
    fi
    dispatch 'hl.dsp.workspace.toggle_special("priority-secondary")'
    exit ;;
  order) [[ $# == 4 ]] || exit 1 ;;
  *) exit 1 ;;
esac
for id in "$2" "$3" "$4"; do valid "$id" || exit 1; done
[[ $2 != "$3" && $2 != "$4" && $3 != "$4" ]]
omarchy-default-agent --installed "$2"
omarchy-default-agent --installed "$3"
exec python3 "$(dirname "$0")/sessions.py" "$2" "$3" "$4"
