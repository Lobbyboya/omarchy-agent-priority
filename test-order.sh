#!/bin/bash
# Offline smoke test. All state and commands are isolated from the desktop.
set -euo pipefail
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME=$sandbox XDG_RUNTIME_DIR=$sandbox
mkdir -p "$HOME/.config/omarchy/defaults"
second=$HOME/.config/omarchy/defaults/agent-priority-secondary
function omarchy-default-agent {
  case ${1:-} in
    --installed) return 0 ;;
    --select) echo "$2" > "$HOME/primary" ;;
    *) cat "$HOME/primary" ;;
  esac
}
function hyprctl {
  case $1 in
    clients|monitors) echo '[]' ;;
    dispatch) echo "$2" >> "$HOME/log"; echo ok ;;
  esac
}
export PATH="$sandbox:$PATH"
for cmd in omarchy-default-agent hyprctl; do
  { echo '#!/bin/bash'; declare -f "$cmd"; printf '%s "$@"\n' "$cmd"; } > "$sandbox/$cmd"
  chmod +x "$sandbox/$cmd"
  unset -f "$cmd"
done
echo agy > "$HOME/primary"
for order in 'codex agy claude' 'codex claude agy' 'agy codex claude' 'agy claude codex' 'claude codex agy' 'claude agy codex'; do
  read -r first next last <<< "$order"
  bash switch.sh order "$first" "$next" "$last"
  [[ $(cat "$HOME/primary") == "$first" && $(cat "$second") == "$next" ]]
  bash switch.sh open
  tail -2 "$HOME/log" | grep -q -- "--agent $next "
done
if bash switch.sh order agy agy codex; then exit 1; fi
echo 'All six orders and duplicate rejection passed'
