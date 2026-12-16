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
for id in agy claude codex; do
  if [[ $id != "$primary" && $id != "$secondary" ]]; then reserve=$id; fi
done
clients=$(hyprctl clients -j)
window() {
  jq -er --arg ws "special:$1" '
    map(select(.workspace.name == $ws)) |
    if length == 0 then "empty"
    elif length == 1 and (.[0].class == "org.omarchy.agent") and (.[0].address | test("^0x[0-9a-fA-F]+$"))
    then .[0].address else error("Console occupied") end' <<< "$clients"
}
dispatch() { hyprctl dispatch "$1" | grep -qx ok; }
move() {
  [[ $1 == empty ]] || dispatch "hl.dsp.window.move({ workspace = 'special:$2', follow = false, window = 'address:$1' })"
}
case "$1" in
  open)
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
declare -A src dst win
src[$primary]=qconsole
src[$secondary]=priority-secondary
src[$reserve]=priority-$reserve
dst[$2]=qconsole
dst[$3]=priority-secondary
dst[$4]=priority-$4
if [[ $4 != "$reserve" ]]; then [[ $(window "priority-$4") == empty ]]; fi
for id in "$primary" "$secondary" "$reserve"; do win[$id]=$(window "${src[$id]}"); done
tmp=$(mktemp "$file.XXXXXX")
moved=()
rollback() {
  rm -f "$tmp"
  for id in "${moved[@]}"; do move "${win[$id]}" "${src[$id]}" || true; done
  if [[ $(omarchy-default-agent) != "$primary" ]]; then omarchy-default-agent --select "$primary"; fi
}
trap rollback EXIT
echo "$3" > "$tmp"
if [[ $primary != "$2" ]]; then omarchy-default-agent --select "$2"; fi
for id in "$2" "$3" "$4"; do
  if [[ ${src[$id]} != "${dst[$id]}" && ${win[$id]} != empty ]]; then
    move "${win[$id]}" "${dst[$id]}"
    moved+=("$id")
  fi
done
mv "$tmp" "$file"
trap - EXIT
