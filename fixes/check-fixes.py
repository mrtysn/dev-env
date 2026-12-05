#!/usr/bin/python3 -I
"""Refuse a fix note that could carry private information; this repo is public.

    check-fixes.py [FILE.md ...]     the notes named, or every fixes/*.md when none is

A note file is fixes/<app>.md. It holds entries of this shape and nothing else:

    ## The symptom, in at most 80 characters
    - App: iTerm2
    - Fix: Settings → Appearance → Tabs → "New tabs open at end of tab bar"
    - Key: com.googlecode.iterm2 AddNewTabAtEndOfTabs
    - Status: confirmed 2026-12-05, iTerm2 3.7.10

`App`, `Fix` and `Status` are required, `Key` is optional, each at most once and on one line.
Status is `confirmed` (the user said it worked, or a read-back showed the value), `stated` (an
agent said so, nobody checked) or `none-exists` (no setting does this), then the date, then
optionally a version. There is no field for a device, an account, a server, a person or an
open diagnosis: a note that needs one belongs in the private notes, not here.

Refused anywhere in a note: a network address (IPv4, IPv6, MAC), host:port, a .local name, an
email address, a link, a path under /Users or /home, the login name, this Mac's own names and
its ssh host aliases (read when this runs), and every name on the push denylist. Each refusal
is printed as `file:line: reason`, and the exit status is 1. The refused entry goes to the
private notes instead; the wording is not adjusted until this passes.

    check-fixes.py --private-home    print the private notes folder of this machine

That folder is the one line of fixes/private-home.local, which git ignores (the committed
shape is fixes/private-home.local.example). With no such file the option exits 1 and says so.
"""
import getpass
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FIELDS = ("App", "Fix", "Key", "Status")
REQUIRED = ("App", "Fix", "Status")
MAX_HEADING, MAX_LINE = 80, 300
STATUS = re.compile(r"(confirmed|stated|none-exists) \d{4}-\d{2}-\d{2}(, [\w .()+-]{1,40})?$")
APP = re.compile(r"[A-Za-z0-9][A-Za-z0-9 .+-]{0,39}$")
PATTERNS = [
    # The loopback address is the same on every machine, so it says nothing about this one.
    ("an IPv4 address", re.compile(r"(?<![\w.])(?!127\.0\.0\.1(?![\w.]))\d{1,3}(\.\d{1,3}){3}(?![\w.])")),
    ("a MAC address", re.compile(r"(?i)\b[0-9a-f]{2}([:-][0-9a-f]{2}){5}\b")),
    ("an IPv6 address", re.compile(r"(?i)(?<![\w:])([0-9a-f]{1,4}:){3,7}[0-9a-f]{1,4}(?![\w:])|::[0-9a-f]{1,4}\b")),
    ("host:port", re.compile(r"\b[\w-]+(\.[\w-]+)*:\d{2,5}\b")),
    ("a .local name", re.compile(r"(?i)\b[\w-]+\.local\b")),
    ("an email address", re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+")),
    ("a link", re.compile(r"(?i)\b[a-z][a-z0-9+.-]*://|\bwww\.")),
    ("a path under a home folder", re.compile(r"/(Users|home)/[^/\s]")),
]


def word(name):
    """A name as a whole word, any case; its parts may be joined by space, _ - . or nothing."""
    parts = [re.escape(p) for p in re.split(r"[\s_.-]+", name.strip()) if p]
    return re.compile(r"(?i)(?<![A-Za-z0-9])" + r"[\s_.-]*".join(parts) + r"(?![a-z0-9])") if parts else None


def run(*cmd):
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        return ""
    return out.stdout.strip() if out.returncode == 0 else ""


def machine_names():
    """This Mac's names and ssh aliases. "Unknown" is what a sandboxed scutil prints: not a name."""
    names = {getpass.getuser()}
    for key in ("LocalHostName", "ComputerName", "HostName"):
        names.add(run("scutil", "--get", key))
    try:
        with open(os.path.expanduser("~/.ssh/config")) as f:
            for line in f:
                m = re.match(r"\s*Host\s+(.+)", line, re.I)
                if m:
                    names.update(h for h in m.group(1).split() if not re.search(r"[*?!]", h))
    except OSError:
        pass
    return {n for n in names if len(n) >= 3 and n != "Unknown"}


def denylist():
    """The push denylist's entries as (label, regex); the entries themselves are never printed."""
    path = os.environ.get("AGENTS_PUSH_DENYLIST") or os.path.join(
        os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "agents-shared", "push-denylist.txt")
    found = []
    try:
        with open(path) as f:
            for n, line in enumerate(f, 1):
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                try:
                    rx = re.compile(line[3:], re.I) if line.startswith("re:") else word(line)
                except re.error:
                    continue
                if rx:
                    found.append((f"a name on the push denylist (its line {n})", rx))
    except OSError:
        pass
    return found


def check(path, names):
    bad = []
    say = lambda n, why: bad.append(f"{os.path.relpath(path)}:{n}: {why}")
    try:
        with open(path) as f:
            lines = f.read().split("\n")
    except OSError as e:
        return [f"{path}: unreadable: {e}"]
    seen, heading_line, any_entry = None, 0, False

    def close():
        if seen is not None:
            for field in REQUIRED:
                if field not in seen:
                    say(heading_line, f"the entry has no `{field}` line")

    for n, line in enumerate(lines, 1):
        if not line.strip():
            continue
        if len(line) > MAX_LINE:
            say(n, f"longer than {MAX_LINE} characters")
        for why, rx in names:
            if rx.search(line):
                say(n, f"holds {why}")
        if line.startswith("## "):
            close()
            seen, heading_line, any_entry = set(), n, True
            if len(line) - 3 > MAX_HEADING:
                say(n, f"the symptom is longer than {MAX_HEADING} characters")
            continue
        m = re.match(r"- (\w+): (.+)$", line)
        if seen is None or not m or m.group(1) not in FIELDS:
            say(n, "not a `## symptom` heading or an `- App|Fix|Key|Status: …` line")
            continue
        field, value = m.groups()
        if field in seen:
            say(n, f"a second `{field}` line in one entry")
        seen.add(field)
        if field == "Status" and not STATUS.match(value):
            say(n, "Status is `confirmed|stated|none-exists YYYY-MM-DD[, version]`")
        if field == "App" and not APP.match(value):
            say(n, "App is a plain app name of at most 40 characters")
    close()
    if not any_entry:
        say(1, "no entry")
    return bad


def private_home():
    """The private notes folder named in fixes/private-home.local, or None."""
    try:
        with open(os.path.join(HERE, "private-home.local")) as f:
            lines = [l.strip() for l in f if l.strip() and not l.startswith("#")]
    except OSError:
        return None
    return os.path.expanduser(lines[0]) if lines else None


def main(argv):
    if argv and argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    if argv and argv[0] == "--private-home":
        home = private_home()
        if not home:
            print("no private notes folder: copy fixes/private-home.local.example to fixes/private-home.local and fill it in", file=sys.stderr)
            return 1
        print(home)
        return 0
    files = argv or sorted(os.path.join(HERE, f) for f in os.listdir(HERE) if f.endswith(".md"))
    names = PATTERNS + [(f"this Mac's name or login ({len(n)} characters)", word(n)) for n in sorted(machine_names())] + denylist()
    bad = [line for path in files for line in check(path, names)]
    for line in bad:
        print(line)
    if bad:
        where = private_home() or "the private notes (fixes/private-home.local names the folder; it is missing here)"
        print(f"{len(bad)} refused: move each refused entry, as it is, to {where}", file=sys.stderr)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
