"""Reorder only identifiable, single-session Quake terminals."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

AGENTS = ('agy', 'claude', 'codex')
MAIN = 'special:qconsole'
SECOND = 'special:priority-secondary'
PARK = {a: 'special:priority-' + a for a in AGENTS}
SLOTS = {MAIN, SECOND, *PARK.values()}
PREF = Path.home() / '.config/omarchy/defaults/agent-priority-secondary'
EXE = {'/usr/bin/agy': 'agy', '/usr/lib/claude-code/claude': 'claude',
       '/usr/lib/openai-codex/bin/codex': 'codex'}


def run(*args):
    return subprocess.check_output(args, text=True, timeout=8).strip()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def proc(pid):
    path = Path('/proc') / str(pid)
    # Field 22 is the kernel start time. The comm field may contain spaces.
    fields = (path / 'stat').read_text().rsplit(')', 1)[1].split()
    return (pid, fields[19], os.readlink(path / 'exe'), int(fields[1]))


def identify(pid):
    require(type(pid) is int and pid > 0, 'Missing terminal PID')
    terminal = proc(pid)
    tasks = (Path('/proc') / str(pid) / 'task').iterdir()
    children = [int(c) for task in tasks for c in (task / 'children').read_text().split()]
    require(len(children) == 1, 'Ambiguous terminal')
    child = proc(children[0])
    require(child[3] == pid and child[2] in EXE and terminal == proc(pid),
            'Unverified agent process')
    return EXE[child[2]], terminal, child


def snapshot():
    clients = json.loads(run('hyprctl', 'clients', '-j'))
    require(isinstance(clients, list), 'Invalid window list')
    sessions = {}
    for w in clients:
        slot = w['workspace']['name']
        if slot not in SLOTS:
            continue
        addr = w['address']
        require(w['class'] == 'org.omarchy.agent' and w['mapped']
                and re.fullmatch('0x[0-9a-fA-F]+', addr), 'Unmanaged window')
        agent, terminal, child = identify(w['pid'])
        require(agent not in sessions and sum(x['pid'] == w['pid'] for x in clients) == 1,
                'Duplicate session or shared terminal')
        sessions[agent] = ((addr, terminal, child), slot)
    return sessions


def move(identity, slot):
    require(slot in SLOTS, 'Invalid destination')
    cmd = f"hl.dsp.window.move({{ workspace = '{slot}', follow = false, window = 'address:{identity[0]}' }})"
    require(run('hyprctl', 'dispatch', cmd) == 'ok', 'Move rejected')


def default():
    return run('omarchy-default-agent')


def restore(original, old, requested, selected):
    # A failed dispatch can still have moved a window. Observe actual positions.
    for agent in reversed(requested):
        try:
            live = snapshot()
            identity, slot = original[agent]
            if live.get(agent) == (identity, requested[agent]) and slot != requested[agent]:
                move(identity, slot)
        except Exception as error:
            print('Recovery:', error, file=sys.stderr)
    if selected:
        try:
            if default() == selected:
                run('omarchy-default-agent', '--select', old)
        except Exception as error:
            print('Default recovery:', error, file=sys.stderr)
    try:
        actual = snapshot()
        for agent in original.keys() | actual.keys():
            print(agent, actual.get(agent, (None, 'missing'))[1], file=sys.stderr)
        return actual == original and default() == old
    except Exception as error:
        print('Recovery unverified:', error, file=sys.stderr)
        return False


def reorder(first, second, last):
    require({first, second, last} == set(AGENTS), 'Invalid order')
    old = default()
    require(old in AGENTS, 'Unsupported default')
    original = snapshot()
    require(len({s for _, s in original.values()}) == len(original), 'Mixed console')
    dest = {first: MAIN, second: SECOND, last: PARK[last]}
    expected = original.copy()
    requested = {}
    selected = None
    with tempfile.NamedTemporaryFile(dir=PREF.parent, mode='w', delete=False) as out:
        out.write(second + '\n')
    try:
        for agent, slot in dest.items():
            if agent not in original or original[agent][1] == slot:
                continue
            identity = original[agent][0]
            require(snapshot() == expected, 'Session changed before move')
            requested[agent] = slot
            move(identity, slot)
            expected[agent] = (identity, slot)
            require(snapshot() == expected, 'Unexpected destination')
        require(default() == old and snapshot() == expected, 'Concurrent change')
        if first != old:
            selected = first
            run('omarchy-default-agent', '--select', first)
        require(default() == first and snapshot() == expected, 'Final verification failed')
        os.replace(out.name, PREF)
        return 0
    except Exception as error:
        print(error, file=sys.stderr)
        if not restore(original, old, requested, selected):
            print('Incomplete rollback. Check consoles and default.', file=sys.stderr)
            return 3
        return 1
    finally:
        Path(out.name).unlink(missing_ok=True)


if __name__ == '__main__':
    try:
        sys.exit(reorder(*sys.argv[1:]))
    except Exception as error:
        print(error, file=sys.stderr)
        sys.exit(1)
