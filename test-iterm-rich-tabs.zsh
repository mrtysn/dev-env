#!/bin/zsh
# export.sh skips an iTerm2 profile installed from this repo, all but its tab layout. Runs export.sh's own
# iTerm2 step on a made-up plist and repo in a temporary home; the real preferences are not read.
# Run: ./test-iterm-rich-tabs.zsh
emulate -L zsh
here=${0:A:h}
tmp=${$(mktemp -d):A}
trap 'command rm -rf -- "$tmp"' EXIT
python3 - "$here" "$tmp" <<'PY'
import json, os, plistlib, re, subprocess, sys
here, tmp = sys.argv[1:]
step = re.search(r"python3 << 'PYTHON_EOF'\n(.*?)\nPYTHON_EOF\n", open(f"{here}/export.sh").read(), re.S).group(1)
os.makedirs(f"{tmp}/Library/Preferences")
os.makedirs(f"{tmp}/iterm-profiles")
target = f"{tmp}/iterm-profiles/hotkey-window.json"
fails = 0

def check(what, good):
    global fails
    print(("ok   " if good else "FAIL ") + what)
    fails += not good

def run(live, repo):
    live = {"Name": "Hotkey Window", "Guid": "G", "Is Dynamic Profile": True,
            "Dynamic Profile Filename": f"{tmp}/x.json", **live}
    with open(f"{tmp}/Library/Preferences/com.googlecode.iterm2.plist", "wb") as f:
        plistlib.dump({"New Bookmarks": [live]}, f)
    with open(target, "w") as f:
        json.dump({"Profiles": [{"Name": "Hotkey Window", "Guid": "G", **repo}]}, f)
    out = subprocess.run([sys.executable, "-c", step], cwd=tmp, capture_output=True, text=True,
                         env={**os.environ, "HOME": tmp, "DEV_ENV_DIR": here})
    if out.returncode:
        print(out.stdout, out.stderr)
    return json.load(open(target))["Profiles"][0], out

lay, old = [{"id": "builtin.title", "size": "regular"}], [{"id": "builtin.job", "size": "small"}]
got, out = run({"Tab Content Layout": lay, "Show Rich Tab Content": True, "Columns": 99}, {"Tab Content Layout": old, "Columns": 80})
check("an edited tab layout reaches the repo", got.get("Tab Content Layout") == lay and got.get("Show Rich Tab Content") is True)
check("nothing else of the profile does", got["Columns"] == 80 and "Dynamic Profile Filename" not in got and out.returncode == 0)
got, _ = run({"Show Rich Tab Content": True}, {"Tab Content Layout": old})
check("a profile with no layout of its own leaves the repo's alone", got.get("Tab Content Layout") == old and "Show Rich Tab Content" not in got)
got, _ = run({"Tab Content Layout": lay}, {"Tab Content Layout": lay, "Tab Content Maximum Lines": 2})
check("a line limit taken off is taken off in the repo", "Tab Content Maximum Lines" not in got)
got, _ = run({"Guid": "OTHER", "Tab Content Layout": lay}, {"Tab Content Layout": old})
check("a profile with another Guid is not touched", got.get("Tab Content Layout") == old)
sys.exit(bool(fails))
PY
