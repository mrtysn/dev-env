#!/bin/zsh
# Tests when update-all's local-builds stage rebuilds an app (_update-all-local-builds in .zshrc.base):
# only when a commit touched the paths its build reads (apps.txt's build-inputs column, else its whole
# folder), and not when the last good build or the installed app already holds that commit. Real git
# repos in a temp dir, a made-up own-apps, and a build command that only drops a marker file: nothing
# is built or installed. Run: ./test-update-all-local-builds.zsh
emulate -L zsh

here=${0:A:h}
base=$here/.zshrc.base
fails=0

check() {  # check <label> <condition...>
  local label=$1; shift
  if "$@"; then print "ok   $label"; else print "FAIL $label"; fails=1; fi
}

body=$(sed -n '/^_update-all-local-builds() {$/,/^}$/p' "$base")
[[ -n $body ]] || { print -u2 "_update-all-local-builds not found in $base"; exit 1 }
eval "$body"

tmp=$(mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
export HOME=$tmp/home XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
mkdir -p $HOME/bin $HOME/Applications $XDG_STATE_HOME $XDG_CONFIG_HOME $tmp/dev
git init -q --bare -b main $tmp/origin.git
git clone -q $tmp/origin.git $tmp/dev/app 2>/dev/null
git -C $tmp/dev/app symbolic-ref HEAD refs/heads/main
mkdir -p $tmp/dev/app/src $tmp/dev/app/docs

commit() {  # commit <file> : change a file and push it
  print -r -- "$RANDOM" >| $tmp/dev/app/$1
  git -C $tmp/dev/app add -A && git -C $tmp/dev/app commit -q -m "change $1" \
    && git -C $tmp/dev/app push -q -u origin main 2>/dev/null
}
head12() { git -C $tmp/dev/app rev-parse --short=12 HEAD }
last() { git -C $tmp/dev/app log -1 --format=%H -- "$@" }

# own-apps prints one row; its inputs column is $INPUTS.
cat > $HOME/bin/own-apps <<EOF
#!/bin/zsh
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "Test App" app shared "$tmp/dev/app" "$tmp/dev/app" "touch $tmp/built" yes "\${INPUTS:-.}"
EOF
chmod +x $HOME/bin/own-apps
stampfile=$XDG_STATE_HOME/tools/app-builds/Test_App

run() {  # run : the stage's output; $tmp/built exists afterwards when it rebuilt
  command rm -f -- $tmp/built
  _update-all-local-builds 2>&1
}
install_revision() {  # install_revision <rev> : an installed app whose plist carries that revision
  command rm -rf -- "$HOME/Applications/Test App.app"
  mkdir -p "$HOME/Applications/Test App.app/Contents"
  plutil -create xml1 "$HOME/Applications/Test App.app/Contents/Info.plist"
  plutil -insert ProjectLifecycleRevision -string "$1" "$HOME/Applications/Test App.app/Contents/Info.plist"
}

commit src/a.txt; commit docs/a.txt
export INPUTS=src

out=$(run)
check "a first run only stamps" test ! -e $tmp/built
check "the first stamp is the last commit touching the inputs" test "$(<$stampfile)" = "$(last src)"

commit docs/b.txt
out=$(run)
check "a commit outside the build inputs does not rebuild" test ! -e $tmp/built
check "and it reads as up to date" eval '[[ $out == *"Test App: up to date"* ]]'

commit src/b.txt
out=$(run)
check "a commit touching a build input rebuilds" test -e $tmp/built
check "the stamp then moves to that commit" test "$(<$stampfile)" = "$(last src)"

# A stamp left by the whole-folder rule points past the last input commit.
commit docs/c.txt
print -r -- "$(git -C $tmp/dev/app rev-parse HEAD)" >| $stampfile
out=$(run)
check "a stamp that already holds the last input commit is kept, not rebuilt" test ! -e $tmp/built
check "and moved back to the input commit" test "$(<$stampfile)" = "$(last src)"

# The installed app, built by another session, already holds the new input commit.
commit src/d.txt
install_revision "$(head12)"
out=$(run)
check "an installed build from the new commit is not rebuilt" test ! -e $tmp/built
check "and says why" eval '[[ $out == *"installed build is from"* ]]'

# An installed build from before the commit does not count.
commit src/e.txt
install_revision "$(git -C $tmp/dev/app rev-parse --short=12 HEAD~1)"
out=$(run)
check "an installed build from before the commit is rebuilt" test -e $tmp/built

# A dirty revision never counts as holding a commit.
commit src/f.txt
install_revision "$(head12)-dirty-0123abcd"
out=$(run)
check "a dirty installed revision is rebuilt" test -e $tmp/built

# No inputs listed: every file of the folder counts, docs included.
export INPUTS=.
print -r -- "$(last .)" >| $stampfile
commit docs/d.txt
command rm -rf -- "$HOME/Applications/Test App.app"
out=$(run)
check "with no inputs listed a docs commit rebuilds" test -e $tmp/built

# Inputs that no commit touches are an error, not a silent skip.
export INPUTS=nothing-here
out=$(run)
check "inputs no commit touches are reported" eval '[[ $out == *"no commit touches its build inputs"* ]]'

(( fails )) && { print "FAILED"; exit 1 }
print "all passed"
