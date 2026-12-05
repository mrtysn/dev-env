#!/bin/zsh
# The fix notes in this folder pass check-fixes.py, and check-fixes.py refuses what it must:
# each kind of private detail, each break of the entry format, and a name on the push denylist
# (a made-up list here, never the real one).
set -u -o pipefail
here=${0:A:h}
tool=$here/check-fixes.py
tmp=${$(mktemp -d):A}
trap 'rm -rf -- "$tmp"' EXIT
pass=0 fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); print -r -- "FAIL: $1"; }

print -r -- 'Example Employer' > $tmp/denylist.txt
export AGENTS_PUSH_DENYLIST=$tmp/denylist.txt

note() {  # $1 name, $2... lines of the note
    local f=$tmp/$1.md; shift
    print -rl -- "$@" > $f
    print -r -- $f
}
good=(
    '## New tabs open next to the current tab'
    '- App: iTerm2'
    '- Fix: Settings → Appearance → Tabs → "New tabs open at end of tab bar"; Cmd+Opt+T opens one at the end'
    '- Key: com.googlecode.iterm2 AddNewTabAtEndOfTabs'
    '- Status: confirmed 2026-12-05, iTerm2 3.7.10'
    ''
    '## No setting hides the dot'
    '- App: Firefox'
    '- Fix: none; the dot marks a background tab whose title changed'
    '- Status: none-exists 2026-11-13'
)
$tool "$(note good $good)" >/dev/null 2>&1 && ok || bad "a well-formed note is refused"

refused() {  # $1 what, $2 the reason expected, $3... lines
    local what=$1 want=$2 out; shift 2
    out=$($tool "$(note case $@)" 2>&1) && { bad "$what: accepted"; return; }
    [[ $out == *$want* ]] && ok || bad "$what: refused, but not for \"$want\": $out"
}
head='## A symptom'
app='- App: Some App'
st='- Status: stated 2026-12-05'
refused "IPv4"            "an IPv4 address"   $head $app '- Fix: adb connect 10.1.2.3' $st
refused "host and port"   "host:port"         $head $app '- Fix: open localhost:8765 in a tab' $st
refused "MAC address"     "a MAC address"     $head $app '- Fix: pair with aa:bb:cc:dd:ee:ff' $st
refused ".local name"     "a .local name"     $head $app '- Fix: ssh to studio.local' $st
refused "email"           "an email address"  $head $app '- Fix: sign in as someone@example.com' $st
refused "link"            "a link"            $head $app '- Fix: see https://example.com/howto' $st
refused "home path"       "a home folder"     $head $app '- Fix: delete /Users/someone/Library/x' $st
refused "denylist name"   "push denylist"     $head $app '- Fix: as set up for example-employer' $st
refused "unknown field"   "not a"             $head $app '- Fix: a switch' '- Notes: during a call' $st
refused "free prose"      "not a"             $head $app '- Fix: a switch' 'It happened while travelling.' $st
refused "missing status"  'no `Status` line'  $head $app '- Fix: a switch'
refused "missing fix"     'no `Fix` line'     $head $app $st
refused "second fix"      'a second `Fix`'    $head $app '- Fix: one' '- Fix: two' $st
refused "bad status"      "Status is"         $head $app '- Fix: a switch' '- Status: probably fine'
refused "long symptom"    "longer than 80"    "## ${(l:90::x:):-}" $app '- Fix: a switch' $st
refused "app with a path" "plain app name"    $head '- App: Some/App_1' '- Fix: a switch' $st
refused "line before entry" "not a"           '- Fix: a switch' $head $app '- Fix: a switch' $st
refused "empty file"      "no entry"          ''

# Version numbers and key chords must not read as addresses.
plain=($head '- App: Opera' '- Fix: update to 141.0.6089 or later; press Ctrl+Opt+Shift+Q; set the value to 0.3; add 127.0.0.1 too' $st)
$tool "$(note plain $plain)" >/dev/null 2>&1 && ok || bad "a three-part version or a key chord is refused"

# The real notes.
real=($here/*.md(N))
if (( ${#real} )); then
    out=$($tool 2>&1) && ok || bad "the notes in fixes/ are refused: $out"
fi

print -r -- "$pass passed, $fail failed"
(( fail == 0 ))
