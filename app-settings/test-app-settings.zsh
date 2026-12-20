#!/bin/zsh
# Import the repo's app settings into an empty home twice, then change one key and import
# again: the second run must load nothing, the third only that key. Needs the apps installed
# (import skips one that is not); the real home is never written.
set -u -o pipefail   # a piped run's exit code is the tool's, not sed's
here=${0:A:h}
tool=$here/app-settings.py
home=${$(mktemp -d):A}   # resolved: defaults treats /var and /private/var as two files
trap 'rm -rf -- "$home"' EXIT
export DEV_ENV_STATE_DIR=$home/state   # never the real applied state
pass=0 fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); print -r -- "FAIL: $1"; }
plain() { sed $'s/\x1b\\[[0-9;]*m//g'; }

# Per machine, on a made-up app with its own record folder (--repo, --apps): every machine syncs to
# the shared copies; c03 keeps only what keeps.json lists (fake's size, the settings file's font_size).
sb=$home/overlay rec=$sb/record
mkdir -p $sb/Fake.app $rec $sb/c02 $sb/c03 $sb/c03-new
print -r -- '{"apps": [
  {"name": "fake", "app": "'$sb/Fake.app'", "file": "Library/Preferences/test.fake.plist", "keys": "size|theme"},
  {"name": "fake-files", "app": "'$sb/Fake.app'", "dir": "Fake/User",
   "files": ["Prefs.sublime-settings", "Keys.sublime-keymap"]}]}' > $sb/apps.json
export DEV_ENV_KEEPS=$sb/keeps.json
print -r -- '{"c03": {"app-settings/fake": ["size"], "app-settings/fake-files/Prefs.sublime-settings": ["font_size"]}}' > $DEV_ENV_KEEPS
ov() { local m=$1; shift; DEV_ENV_STATE_DIR=$sb/state-$m $tool "$@" --label $m --repo $rec --apps $sb/apps.json --ignore-running | plain; }
seed() {  # $1 home, $2 size, $3 font_size, $4 keymap key
    defaults write "$1/Library/Preferences/test.fake.plist" size -int $2
    defaults write "$1/Library/Preferences/test.fake.plist" theme -string dark
    mkdir -p $1/Fake/User
    print -r -- $'{\n\t// font\n\t"font_size": '$3$', // here\n\t"theme": "x",\n}' > $1/Fake/User/Prefs.sublime-settings
    print -r -- '[{"keys": ["'$4'"], "command": "noop"}]' > $1/Fake/User/Keys.sublime-keymap
}
seed $sb/c02 10 26 super+k
ov c02 export --home $sb/c02 >/dev/null
[[ -f $rec/fake.plist && -f $rec/fake-files/Prefs.sublime-settings && ! -e $rec/fake.c02.plist ]] && ok || bad "c02 did not write the shared copies: $(ls -R $rec)"
ov c03 import --home $sb/c03 >/dev/null
ov c03 check --home $sb/c03 >/dev/null && ok || bad "c03 differs after importing the shared copies"
seed $sb/c03 12 21 super+j
out=$(ov c03 export --home $sb/c03)
[[ $(plutil -p $rec/fake.c03.plist) == *size* && $(plutil -p $rec/fake.c03.plist) != *theme* ]] && ok || bad "c03's plist file is not just its kept size: $(plutil -p $rec/fake.c03.plist 2>&1)"
[[ $(/usr/bin/python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])))' $rec/fake-files/Prefs.c03.sublime-settings) == "{'font_size': 21}" ]] && ok || bad "c03's settings file is not just font_size"
[[ $(plutil -p $rec/fake.plist) == *'"size" => 10'* && $(cat $rec/fake-files/Prefs.sublime-settings) == *26* ]] && ok || bad "c03's kept values reached the shared copies"
[[ $(cat $rec/fake-files/Keys.sublime-keymap) == *super+j* && ! -e $rec/fake-files/Keys.c03.sublime-keymap ]] && ok || bad "c03's keymap change was not shared: $out"
ov c03 check --home $sb/c03 >/dev/null && ok || bad "c03 differs from shared + its kept values"
[[ $(ov c03 export --home $sb/c03) == *"already match"* ]] && ok || bad "second c03 export wrote something"
# c02 is behind on the keymap now: refused until it imports, then it gets c03's keymap, not c03's size.
seed $sb/c02 10 26 super+l
[[ $(ov c02 export --home $sb/c02) == *"changed since this Mac last imported it"* && $(cat $rec/fake-files/Keys.sublime-keymap) == *super+j* ]] && ok || bad "a behind export was not refused"
ov c02 import --home $sb/c02 >/dev/null
[[ $(cat $sb/c02/Fake/User/Keys.sublime-keymap) == *super+j* && $(defaults read $sb/c02/Library/Preferences/test.fake.plist size) == 10 ]] && ok || bad "c02 import: wrong keymap or got c03's size"
ov c03 import --home $sb/c03-new >/dev/null
[[ $(defaults read $sb/c03-new/Library/Preferences/test.fake.plist size) == 12 ]] && ok || bad "fresh c03 did not get its kept size"
p=$(/usr/bin/python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["font_size"], d["theme"])' $sb/c03-new/Fake/User/Prefs.sublime-settings)
[[ $p == "21 x" ]] && ok || bad "fresh c03 settings are not shared + kept: $p"
ov c03 check --home $sb/c03-new >/dev/null && ok || bad "fresh c03 differs after import"
unset DEV_ENV_KEEPS

# A JSON file carried by key allowlist (Claude Code's ~/.claude.json): only the listed keys travel,
# account state never does, and import merges them into the other machine's file without touching the rest.
jr=$home/json-record jh1=$home/json-h1 jh2=$home/json-h2
mkdir -p $jr $jh1 $jh2
print -r -- '{"apps": [{"name": "jcfg", "json": ".claude.json", "keys": "leftArrowOpensAgents"}]}' > $home/json-apps.json
jt() { DEV_ENV_STATE_DIR=$home/json-state-$1 $tool "$2" --home "$3" --repo $jr --apps $home/json-apps.json --ignore-running | plain; }
print -r -- '{"leftArrowOpensAgents": false, "userID": "secret-id", "oauthAccount": {"emailAddress": "a@b.co"}}' > $jh1/.claude.json
jt a export $jh1 >/dev/null
[[ $(/usr/bin/python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])))' $jr/jcfg.json) == "{'leftArrowOpensAgents': False}" ]] && ok || bad "json export carried more than the allowlisted key: $(cat $jr/jcfg.json 2>&1)"
print -r -- '{"userID": "other-id", "numStartups": 3}' > $jh2/.claude.json
jt b import $jh2 >/dev/null
[[ $(/usr/bin/python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["leftArrowOpensAgents"], d["userID"], d["numStartups"])' $jh2/.claude.json) == "False other-id 3" ]] && ok || bad "json import lost a key or did not set the shared one: $(cat $jh2/.claude.json)"
jt b check $jh2 >/dev/null && ok || bad "json check differs after import"
[[ $(jt a export $jh1) == *"already match"* ]] && ok || bad "second json export wrote something"
print -r -- '{"leftArrowOpensAgents": "/Users/x/y"}' > $jh1/.claude.json
[[ $(jt a export $jh1 | grep -c "home path") == 0 ]] && ok || bad "json export checked a path against the wrong home"

installed=$(/usr/bin/python3 -I -c 'import json,os,sys; print(sum(os.path.isdir(a["app"]) for a in json.load(open(sys.argv[1]))["apps"]))' $here/apps.json)
(( installed > 0 )) || { print "app-settings: $pass passed, $fail failed (no carried app installed: real apps not tested)"; exit $(( fail > 0 )); }

out=$($tool import --home $home --ignore-running | plain)
[[ $out == *"✗"* ]] && bad "first import failed: $out" || ok
$tool check --home $home >/dev/null && ok || bad "after the first import, check still differs"

out=$($tool import --home $home --ignore-running | plain)
n=$(print -r -- $out | grep -c 'already match')
(( n == installed )) && ok || bad "second import loaded something ($n of $installed already matched)"

if [[ -f $here/mos.plist && -d /Applications/Mos.app ]]; then
    defaults write "$home/Library/Preferences/com.caldis.Mos.plist" step -float 99
    out=$($tool import --home $home --ignore-running | plain)
    [[ $out == *"mos: loaded 1 settings"* ]] && ok || bad "a changed key was not the only one loaded: $out"
fi

# `where`: a place is accepted only for a carried key, with a quoted label the app's bundle holds.
wd=$home/where
mkdir -p $wd/Labelled.app/Contents/Resources/en.lproj $wd/record
print -r -- '"size.title" = "Icon size";' > $wd/Labelled.app/Contents/Resources/en.lproj/Localizable.strings
where_case() {  # $1 what, $2 the `where` object, $3 the text expected, $4 exit status expected
    local out code
    print -r -- '{"apps": [{"name": "labelled", "app": "'$wd/Labelled.app'", "file": "Library/Preferences/test.labelled.plist", "keys": "size|theme", "where": '$2'}]}' > $wd/apps.json
    out=$($tool where --repo $wd/record --apps $wd/apps.json | plain); code=$?
    [[ $code == $4 && $out == *$3* ]] && ok || bad "where, $1: exit $code, $out"
}
where_case "a label the app holds"  '{"size": "Settings → \"Icon size\""}'   'labelled size: Settings'      0
where_case "a label it does not"    '{"size": "Settings → \"Icon width\""}'  'quotes "Icon width"'          1
where_case "a key not carried"      '{"colour": "Settings → \"Icon size\""}' 'which the entry does not carry' 1
where_case "no quoted label"        '{"size": "somewhere in Settings"}'       "must quote the app's own label" 1

out=$($tool check --home $home)
[[ $? == 0 ]] && ok || bad "final check differs: $out"

print "app-settings: $pass passed, $fail failed"
(( fail == 0 ))
