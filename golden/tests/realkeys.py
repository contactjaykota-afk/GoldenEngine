#!/usr/bin/env python3
"""Golden Engine test helper: press the player's notes with REAL X11 keyboard input (xdotool).

The game runs with GOLDEN_TEST_AUTOHIT=watch, which presses nothing and logs
  "player notes: <dir>@<ms>,..."  and  "song clock <ms> ms at unix <seconds>" (several times a second).
This script reads the log, converts each note time to a wall-clock time from the latest clock line, and
sends key down / key up for the arrow key through xdotool at that moment. Timing is as precise as the
operating system allows (a few milliseconds), so judgements are real: sick, good, bad or miss.

Usage: realkeys.py <game log> <max notes> <window id>
Prints one line per press and a summary.
"""
import re, subprocess, sys, time

log, max_notes, win = sys.argv[1], int(sys.argv[2]), sys.argv[3]
KEYS = ['Left', 'Down', 'Up', 'Right']
CLOCK = re.compile(r'song clock (\d+) ms at unix ([0-9.]+)')
ESC = re.compile(r'\x1b\[[0-9;]*m')


def read_log():
    with open(log, errors='replace') as f:
        return ESC.sub('', f.read())


def latest_clock(text):
    m = None
    for m in CLOCK.finditer(text):
        pass
    return (int(m.group(1)), float(m.group(2))) if m else None


# wait for the note list and the first clock line
deadline = time.time() + 120
notes = None
while time.time() < deadline:
    t = read_log()
    m = re.search(r'player notes: ([0-9@,\-]+)', t)
    if m and latest_clock(t):
        notes = [(int(d), int(ms)) for d, ms in (x.split('@') for x in m.group(1).split(',') if x)]
        break
    time.sleep(0.2)
if not notes:
    print('REALKEYS no note list / song clock in the log'); sys.exit(1)

subprocess.run(['xdotool', 'windowactivate', '--sync', win], stderr=subprocess.DEVNULL)
xd = subprocess.Popen(['xdotool', '-'], stdin=subprocess.PIPE, text=True)
pos, unix = latest_clock(read_log())
upcoming = [n for n in sorted(notes, key=lambda n: n[1]) if n[1] > pos + 300][:max_notes]
print(f'REALKEYS {len(notes)} player notes in the chart; pressing {len(upcoming)} with real X11 keys from song position {pos} ms')
pressed = 0
held = {}  # key -> release wall time
for i, (d, ms) in enumerate(upcoming):
    if i % 4 == 0:  # re-sync with the newest clock line
        c = latest_clock(read_log())
        if c: pos, unix = c
    when = unix + (ms - pos) / 1000.0
    # release keys whose hold time is over before the next press
    while True:
        now = time.time()
        for k, rel in list(held.items()):
            if now >= rel:
                xd.stdin.write(f'keyup {k}\n'); xd.stdin.flush(); del held[k]
        if now >= when - 0.001:
            break
        time.sleep(min(0.002, max(0.0, when - now)))
    k = KEYS[d % 4]
    if k in held:  # same direction again before release: release first
        xd.stdin.write(f'keyup {k}\n'); xd.stdin.flush(); del held[k]
    xd.stdin.write(f'keydown {k}\n'); xd.stdin.flush()
    held[k] = time.time() + 0.07
    pressed += 1
    print(f'REALKEYS press {k} for note at {ms} ms (late by {round((time.time() - when) * 1000, 1)} ms)')
time.sleep(0.1)
for k in list(held):
    xd.stdin.write(f'keyup {k}\n')
xd.stdin.close(); xd.wait()
print(f'REALKEYS done: {pressed} real key presses')
