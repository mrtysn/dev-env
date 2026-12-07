#!/bin/zsh
# Tests the history size report in update-all (_update-all-report-history in .zshrc.base): silent for
# a small file, speaks when the file is large or near the entry limit. Run: ./test-update-all-history.zsh
emulate -L zsh

here=${0:A:h}
fn=$(sed -n '/^_update-all-report-history() *{/,/^}/p' "$here/.zshrc.base")
[[ -n $fn ]] || { print -u2 "_update-all-report-history not found"; exit 1 }
eval "$fn"
tmp=$(mktemp) || exit 1
fails=0
check() {  # check <label> <condition...>
  local label=$1; shift
  if "$@"; then print "ok   $label"; else print "FAIL $label"; fails=1; fi
}

printf 'a\nb\nc\n' > "$tmp"
out=$(HISTFILE=$tmp SAVEHIST=100 _update-all-report-history)
check "small file is silent" test -z "$out"
out=$(HISTFILE=$tmp SAVEHIST=3 _update-all-report-history)
check "near the entry limit speaks" test -n "$out"
out=$(HISTFILE=$tmp SAVEHIST=100 UPDATE_ALL_HISTORY_MAX_MB=0 _update-all-report-history)
check "over the size limit speaks" test -n "$out"
out=$(HISTFILE=$tmp.missing SAVEHIST=100 _update-all-report-history)
check "missing file is silent" test -z "$out"
rm -f "$tmp"
exit $fails
