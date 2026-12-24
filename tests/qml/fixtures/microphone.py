#!/usr/bin/env python3
"""A stand-in for omarchy-audio-mv7plus --json: a microphone kept in a file.

Usage: microphone.py STATE_FILE ARGS...
It takes the arguments the panel sends and answers as the real helper does:
the whole state for status and preset, else only the setting it changed. A
file named STATE_FILE.refuse makes it refuse changes, .absent unplugs it.
"""
import json
import os
import sys

path, args = sys.argv[1], sys.argv[2:]
NAMES = {
    "mode": "auto_level", "gain": "gain_db", "mute": "mute", "hpf": "hpf", "limiter": "limiter",
    "compressor": "compressor", "denoiser": "denoiser", "popper": "popper_stopper", "tone": "tone_pct",
    "reverb": "reverb_output", "reverb type": "reverb_type", "reverb intensity": "reverb_intensity",
    "reverb monitor": "reverb_monitor", "monitor mic": "mic_level", "monitor playback": "playback_level",
}
WORDS = {"on": 1, "off": 0, "auto": 1, "manual": 0, "75": 1, "150": 2, "light": 1, "medium": 2, "heavy": 3,
         "plate": 0, "hall": 1, "studio": 2}
FACTORY = {name: 0 for name in NAMES.values()} | {
    "auto_level": 1, "gain_db": 28.0, "mic_level": 100, "playback_level": 100}


def answer(**fields):
    """Prints the helper's JSON answer and ends."""
    print(json.dumps(fields))
    sys.exit(0)


if os.path.exists(path + ".absent"):
    answer(connected=False)
state = json.load(open(path)) if os.path.exists(path) else dict(FACTORY)
if args[0] == "status":
    answer(connected=True, state=state)
if os.path.exists(path + ".refuse"):
    answer(connected=True, error="HID device lock busy")
if args[0] == "preset":
    state = dict(FACTORY) if args[1] == "factory" else state | {name: 0 for name in FACTORY if "level" not in name}
    changed = state
else:
    words = [arg for arg in args if arg != "--"]
    name = NAMES[" ".join(words[:-1])]
    word = words[-1]
    number = name in ("gain_db", "tone_pct", "reverb_intensity", "mic_level", "playback_level")
    state[name] = float(word) if number else WORDS[word]
    changed = {name: state[name]}
json.dump(state, open(path, "w"))
with open(path + ".log", "a") as log:
    log.write(" ".join(args) + "\n")
answer(connected=True, state=changed)
