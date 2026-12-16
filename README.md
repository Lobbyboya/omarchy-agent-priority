# Agent Priority

Drag an agent to the top of Omarchy's Agents panel to change the default CLI. The second row gets a separate Quake console. The third stays in reserve. Check weekly usage and change the order in the same panel.

![Illustrated preview with example usage](preview.png)

**Beta 0.1.2** by José Renan de Araújo Leitão. Independent fork of the [Omarchy 4.6.1 Agents widget](https://github.com/omacom/omarchy/tree/v4.6.1/shell/plugins/agents). It replaces the stock widget while enabled. Changes to the upstream panel require a manual merge.

## Requirements

Omarchy 4.6.1 with its Lua-based Hyprland configuration, Quickshell, Python 3.10+, Bash, jq, util-linux (flock), coreutils and the standard Omarchy agent commands. The supported setup has exactly one visible subscription each for Codex, Claude Code and Antigravity (agy, displayed as Gemini). Install and sign in to all three first. Choose one as default in Agents before enabling. Multiple accounts and other provider combinations are outside this beta.

## Installation

Review the code first. Omarchy shell plugins run with your user permissions. Save a copy of your current bindings and record your current default with `omarchy-default-agent`. Disable any other Agents clone before installing.

```sh
omarchy plugin add https://github.com/Lobbyboya/omarchy-agent-priority --enable
```

**Manual shortcut setup.** The default primary binding uses Super + keycode 49 (the key above Tab on many keyboards). For the secondary console, review [secondary.lua](secondary.lua). It replaces the stock Super + Shift + keycode 49 action for moving a window to Quake. To keep that action, change the chord in a separate copy of this Lua file. Otherwise add this line to the end of ~/.config/hypr/bindings.lua yourself:

```lua
dofile(os.getenv("HOME") .. "/.config/omarchy/plugins/io.github.lobbyboya.agent-priority/secondary.lua")
```

Run `hyprctl reload` followed by `hyprctl configerrors`. Remove the line if errors appear. The plugin does not edit your bindings automatically.

## Using the panel

Open Agents with Super + Ctrl + X. Drag a dotted handle up or down, or use Ctrl + Up/Down with a row selected. The star moves an agent to first place. You can reorder supported live sessions.

1. Primary opens through the standard Quake console and becomes the system-wide default.
2. Secondary opens through the optional shortcut.
3. Reserve has no shortcut. Drag it higher when another agent reaches a usage limit.

Reordering calls `omarchy-default-agent --select` when the primary changes and writes ~/.config/omarchy/defaults/agent-priority-secondary.

Live migration uses the running CLI's executable, parent, PID and kernel start time under /proc. It checks the Hyprland address, terminal and child identity before moving, then checks every destination. It reads no command arguments or transcripts for this feature. Supported direct children are /usr/bin/agy, /usr/lib/claude-code/claude and /usr/lib/openai-codex/bin/codex. Shared terminal processes, wrappers, multiple children, duplicate agents and mixed consoles block reordering. Move unsupported terminals to a regular workspace before trying again.

The managed special workspaces are qconsole, priority-secondary and priority-<agent>. A parked session keeps running. Promote it to bring it back. If an operation fails, the helper checks actual locations, attempts to restore the original positions and default, and checks again. A red grip has an error tooltip. If recovery is incomplete, check the default and window locations before retrying. Migration is experimental. Save work and avoid moving windows or changing defaults during a reorder.

Run `bash test-order.sh` and `python3 -B test_sessions.py` for isolated tests.

The inherited panel reads local Omarchy usage records and retains upstream refresh, account, launch and optional sync actions. Local model setup, discovery and pairing require the built-in Agents panel. This third-party widget does not query the private Local Models service. The ranking feature adds no network calls. Usage limits never trigger automatic switching.

## Removal

Return any parked sessions to a visible workspace or finish them first. Remove the dofile line from bindings.lua, reload Hyprland and check configerrors. Then run:

```sh
omarchy plugin remove io.github.lobbyboya.agent-priority
omarchy plugin enable omarchy.agents
```

Restore your preferred default with the stock star. You may delete the agent-priority-secondary preference manually. Removing the plugin leaves your subscriptions and usage records in place.

## Credits and license

[MIT](LICENSE). Original Omarchy panel, icons and shared UI helpers from Omarchy by David Heinemeier Hansson and contributors. Priority controls and secondary console integration by José Renan de Araújo Leitão (@Lobbyboya). The preview is an illustration using fictional usage values.
