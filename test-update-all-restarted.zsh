#!/bin/zsh
# Tests the summary filter _update-all-drop-restarted (.zshrc.base): a "still running the old build (pid N)"
# line stays only while one of its pids runs, so an app that relaunched itself after its install is not
# reported; any other line passes through unchanged. Run: ./test-update-all-restarted.zsh
emulate -L zsh

here=${0:A:h}
base=$here/.zshrc.base
fails=0

check() {  # check <label> <condition...>
  local label=$1; shift
  if "$@"; then print "ok   $label"; else print "FAIL $label"; fails=1; fi
}

body=$(sed -n '/^_update-all-drop-restarted() {$/,/^}$/p' "$base")
[[ -n $body ]] || { print -u2 "_update-all-drop-restarted not found in $base"; exit 1 }
eval "$body"

sleep 30 &
live=$!
sleep 0 &
gone=$!
wait $gone
trap 'kill $live 2>/dev/null' EXIT

out=$(print -r -- "App is still running the old build (pid $live): quit and reopen it" | _update-all-drop-restarted)
check "a line whose pid still runs is kept" test -n "$out"

out=$(print -r -- "App is still running the old build (pid $gone): quit and reopen it" | _update-all-drop-restarted)
check "a line whose pid is gone is dropped" test -z "$out"

out=$(print -r -- "App is still running the old build (pid $gone, $live): quit and reopen it" | _update-all-drop-restarted)
check "a line is kept while any one of its pids runs" test -n "$out"

out=$(print -r -- "Error: App build failed; see this stage's log" | _update-all-drop-restarted)
check "another line passes through unchanged" test "$out" = "Error: App build failed; see this stage's log"

out=$(print -r -- "App is still running the old build: quit and reopen it" | _update-all-drop-restarted)
check "a line with no pid is kept" test -n "$out"

(( fails )) && { print "FAILED"; exit 1 }
print "all passed"
