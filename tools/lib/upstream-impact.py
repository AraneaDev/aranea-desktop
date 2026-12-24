#!/usr/bin/env python3
"""Says which upstream changes matter to Aranea.

Usage: upstream-impact.py REPO_ROOT CACHE BASE TARGET <entries >entries

Reads the path entries of tools/upstream-drift, one JSON object after another,
and adds "files" to each changed one: every upstream file that changed, with
its impact and why, most pressing first.

For a forked plugin each change is compared with the plugin's own code:
  check  Aranea still has the lines Omarchy changed, or the code around them
  own    Aranea has its own version of this part
  done   Aranea already has the new lines
For the shell modules every plugin builds on:
  break  something Aranea uses is gone
  used   Aranea uses this file
  other  Aranea does not use it
It compares text, so it is a reading order and not a verdict.
"""

import json
import pathlib
import re
import subprocess
import sys

ORDER = ["break", "check", "used", "own", "done", "other"]
CODE = {".qml", ".js", ".sh", ".py", ".json", ".toml", ""}
MEMBER = re.compile(
    r"^\s*(?:readonly |required |default )*"
    r"(?:property\s+(?:alias|list<\w+>|[\w.]+)\s+|function\s+|signal\s+)(\w+)",
    re.M,
)


def git(cache, *args):
    """The output of git in the upstream cache, "" when it fails."""
    done = subprocess.run(
        ["git", "-C", cache, *args], capture_output=True, text=True, errors="replace", check=False
    )
    return done.stdout if done.returncode == 0 else ""


def telling(line):
    """The line without layout, or "" when it says too little to recognise."""
    text = " ".join(line.split())
    if text.startswith(("//", "#", "*", "/*")) or len(re.findall(r"\w", text)) < 8:
        return ""
    return text


def share(lines, known):
    """How much of LINES is in KNOWN, 0 to 1; None without a telling line."""
    lines = [text for text in map(telling, lines) if text]
    return sum(text in known for text in lines) / len(lines) if lines else None


def hunk_impact(hunk, known):
    """Impact of one diff hunk (its lines, with their marks) on a fork."""
    old = share([line[1:] for line in hunk if line.startswith("-")], known)
    new = share([line[1:] for line in hunk if line.startswith("+")], known)
    around = share([line[1:] for line in hunk if line.startswith(" ")], known)
    if new is not None and new >= 0.6:
        return "done"
    if old is not None:
        return "check" if old >= 0.5 else "own"
    if new is None:
        return None
    return "check" if around is not None and around >= 0.5 else "own"


def split_diff(diff):
    """The hunks of a diff by file, as {path: [lines, ...]}."""
    files, hunks = {}, None
    for line in diff.split("\n"):
        if line.startswith("diff --git "):
            hunks = files.setdefault(line.rsplit(" b/", 1)[1], [])
            inside = False
        elif line.startswith("@@") and hunks is not None:
            hunks.append([])
            inside = True
        elif hunks and inside:
            hunks[-1].append(line)
    return files


def fork_files(diff, sources):
    """Impact of a diff on the fork whose own code is SOURCES."""
    known = {telling(line) for text in sources for line in text.split("\n")}
    out = []
    for path, hunks in split_diff(diff).items():
        impacts = [i for i in (hunk_impact(hunk, known) for hunk in hunks) if i]
        impact = min(impacts, key=ORDER.index) if impacts else "own"
        count = impacts.count("check")
        why = f"{count} of {len(impacts)} changes touch code Aranea still has" if count else ""
        out.append({"file": path, "impact": impact, "why": why})
    return out


def platform_files(cache, base, target, diff, sources):
    """Impact of a diff to the shell's modules on all of Aranea's code."""
    out = []
    for path in split_diff(diff):
        name = pathlib.PurePath(path).stem
        users = [text for text in sources if re.search(rf"\b{re.escape(name)}\b", text)]
        old, new = (git(cache, "show", f"{ref}:{path}") for ref in (base, target))
        gone = sorted(set(MEMBER.findall(old)) - set(re.findall(r"\w+", new)))
        gone = [m for m in gone if any(re.search(rf"\b{m}\s*[:(]|\.{m}\b", t) for t in users)]
        if old and not new and users:
            out.append({"file": path, "impact": "break", "why": "Aranea uses it and it is gone"})
        elif gone:
            out.append({"file": path, "impact": "break", "why": "gone: " + ", ".join(gone)})
        else:
            out.append({"file": path, "impact": "used" if users else "other", "why": ""})
    return out


def read_sources(folder):
    """The text of every code file under FOLDER."""
    return [
        path.read_text(errors="replace")
        for path in sorted(folder.rglob("*"))
        if path.is_file() and path.suffix in CODE
    ]


def main():
    """Adds the files of every changed entry on stdin."""
    root, cache, base, target = sys.argv[1:5]
    plugins = pathlib.Path(root) / "plugins"
    everything = None
    decoder, text, at = json.JSONDecoder(), sys.stdin.read().strip(), 0
    while at < len(text):
        entry, at = decoder.raw_decode(text, at)
        at += len(text[at:]) - len(text[at:].lstrip())
        if entry["status"] == "changed":
            diff = git(cache, "diff", "--no-renames", base, target, "--", entry["upstream"])
            if entry["kind"] == "fork":
                files = fork_files(diff, read_sources(plugins / entry["plugin"]))
            else:
                everything = everything or read_sources(plugins)
                files = platform_files(cache, base, target, diff, everything)
            entry["files"] = sorted(files, key=lambda f: (ORDER.index(f["impact"]), f["file"]))
        json.dump(entry, sys.stdout)
        sys.stdout.write("\n")


if __name__ == "__main__":
    main()
