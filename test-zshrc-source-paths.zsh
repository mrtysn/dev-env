#!/bin/zsh
# The zshrc files are installed as plain copies in ~ (import.sh step 8), so a `source` whose path
# is built from the sourcing file's own location (%x, %N, $0) points into ~, not into this repo,
# and breaks every new shell. Shell startup must not depend on the repo (machine-label.sh).
# Code dev-env owns goes into .zshrc.base itself; another tool's file is sourced from a fixed path.
# Run: ./test-zshrc-source-paths.zsh [file...]
emulate -L zsh
here=${0:A:h}
fails=0

# Prints file:line:text for each source line, comments aside, whose path uses %x, %N or $0.
scan() {
  grep -nE '^[^#]*(^|[;&|[:space:]])(source|\.)[[:space:]].*(%x|%N|\$0|\$\{0)' -- "$@" /dev/null
}

# The scanner itself: what it must catch and what it must leave alone.
tmp=$(mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
cat > $tmp/bad.zsh <<'EOF'
source "${${(%):-%x}:A:h}/lib/helper.zsh"
. "${0:A:h}/lib/helper.zsh"
[[ -r x ]] && source "${${(%):-%N}:h}/helper.zsh"
source $0:h/helper.zsh
EOF
cat > $tmp/good.zsh <<'EOF'
# source "${${(%):-%x}:A:h}/lib/helper.zsh"
[[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/tool/env.zsh" ]] && source "${XDG_CONFIG_HOME:-$HOME/.config}/tool/env.zsh"
source /opt/homebrew/share/powerlevel10k/powerlevel10k.zsh-theme
typeset -g POWERLEVEL9K_CONFIG_FILE=${${(%):-%x}:a}
print -r -- "${0:A:h}"
EOF
out=$(scan $tmp/bad.zsh)
if [[ $(print -r -- "$out" | grep -c .) == 4 ]]; then print "ok   catches source lines built from the file's own location"
else print "FAIL catches source lines built from the file's own location"; print -r -- "$out"; fails=1; fi
out=$(scan $tmp/good.zsh)
if [[ -z $out ]]; then print "ok   leaves comments, fixed paths and non-source uses of %x and \$0 alone"
else print "FAIL leaves comments, fixed paths and non-source uses of %x and \$0 alone"; print -r -- "$out"; fails=1; fi

# The repo: every zshrc file import.sh installs.
if (( $# )); then files=($@); else files=($here/.zshrc.base(N) $here/.zshrc.loader(N) $here/.zshrc.c[0-9][0-9](N)); fi
out=$(scan $files)
if [[ -z $out ]]; then print "ok   no zshrc file sources a path built from its own location"
else print "FAIL zshrc files source a path built from their own location (put the code in .zshrc.base, or source a fixed path):"; print -r -- "$out"; fails=1; fi

(( fails == 0 )) && print "all passed" || exit 1
