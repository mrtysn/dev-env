#!/bin/zsh
# Tests update-all's Volta handling in .zshrc.base: the pnpm stage's guard (_update-all-pnpm-is-volta)
# and the volta stage (_update-all-bump-volta-defaults), against a fake volta, curl and npm. Defaults
# move to the newest release on their own major, never down and never across a major, and a failed
# lookup or install leaves the default where it was. Run: ./test-update-all-volta.zsh
emulate -L zsh

here=${0:A:h}
for f in _update-all-pnpm-is-volta _update-all-volta-latest _update-all-bump-volta-defaults _update-all-version-newer; do
  fn=$(sed -n "/^$f() {\$/,/^}\$/p" "$here/.zshrc.base")
  [[ -n $fn ]] || { print -u2 "$f not found in $here/.zshrc.base"; exit 1 }
  eval "$fn"
done

tmp=$(mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
fails=0

# Fake volta: `list` prints $LIST; `install` logs its argument and fails when it is $INSTALL_FAIL.
volta() {
  case $1 in
    list) print -r -- "$LIST" ;;
    install) print -r -- "$2" >> "$tmp/installed"; [[ $2 != "${INSTALL_FAIL:-}" ]] ;;
  esac
}
# Fake curl: the release index in $NODE_INDEX, or a failure when it is empty.
curl() { [[ -n $NODE_INDEX ]] && print -r -- "$NODE_INDEX" }
# Fake npm: `npm view pnpm dist-tags.latest-<major>` prints $PNPM_LATEST, or fails when it is empty.
npm() { [[ -n $PNPM_LATEST ]] && print -r -- "$PNPM_LATEST" }

check() {  # check <label> <condition...>
  local label=$1; shift
  if "$@"; then print "ok    $label"; else print "FAIL  $label"; fails=1; fi
}

run() { : >| "$tmp/installed"; out=$(_update-all-bump-volta-defaults 2>&1); rc=$? }

LIST=$'runtime node@22.23.4 (default)\npackage-manager pnpm@11.25.0 (default)'
INDEX_22='[{"version":"v24.2.0"},{"version":"v23.11.1"},{"version":"v22.23.5"},{"version":"v22.23.4"}]'

# 1: both behind on their major: each moves to the newest on that major, never to node 24
NODE_INDEX=$INDEX_22 PNPM_LATEST=11.29.0
run
check "a bump leaves the stage ok" test $rc -eq 0
check "both move within their major" test "$(<$tmp/installed)" = $'node@22.23.5\npnpm@11.29.0'
check "each move is named" eval '[[ $out == *"node 22.23.4 -> 22.23.5"* && $out == *"pnpm 11.25.0 -> 11.29.0"* ]]'

# 2: already newest: nothing installed
LIST=$'runtime node@22.23.5 (default)\npackage-manager pnpm@11.29.0 (default)'
run
check "an up-to-date default installs nothing" test ! -s "$tmp/installed"
check "and the stage is ok" test $rc -eq 0

# 3: the lookup reports an older release: reported, never moved down
LIST='package-manager pnpm@11.29.0 (default)'
PNPM_LATEST=11.20.0
run
check "an older newest is not installed" test ! -s "$tmp/installed"
check "an older newest is an Action needed line" eval '[[ $out == *"Action needed:"*"11.20.0, older than the default 11.29.0"* ]]'

# 4: the lookup fails: an Error line, the stage fails, nothing installed
LIST='runtime node@22.23.4 (default)'
NODE_INDEX=''
run
check "a failed lookup fails the stage" test $rc -eq 1
check "a failed lookup installs nothing" test ! -s "$tmp/installed"
check "a failed lookup is an Error line" eval '[[ $out == "Error: could not look up the newest node 22.x"* ]]'

# 5: the install fails: an Error line, the stage fails
NODE_INDEX=$INDEX_22 INSTALL_FAIL=node@22.23.5
run
check "a failed install fails the stage" test $rc -eq 1
check "a failed install says the default stayed" eval '[[ $out == *"Error: could not move node from 22.23.4 to 22.23.5; default left at 22.23.4"* ]]'
INSTALL_FAIL=

# 6: packages and non-default rows are left alone
LIST=$'runtime node@22.23.5 (default)\npackage typescript@5.9.3 / tsc / node@22.23.5 npm@built-in (default)\nruntime node@20.1.0'
run
check "only node and pnpm defaults are looked at" test ! -s "$tmp/installed"

# 7: the pnpm stage's guard follows where `pnpm` resolves
mkdir -p "$tmp/volta/bin" "$tmp/opt/bin" "$tmp/plain"
print '#!/bin/sh' > "$tmp/opt/bin/volta-shim"; chmod +x "$tmp/opt/bin/volta-shim"
ln -s "$tmp/opt/bin/volta-shim" "$tmp/volta/bin/pnpm"
print '#!/bin/sh' > "$tmp/plain/pnpm"; chmod +x "$tmp/plain/pnpm"
guard() { PATH="$1:/usr/bin:/bin" zsh -fc "$(whence -f _update-all-pnpm-is-volta); _update-all-pnpm-is-volta" }
check "pnpm through Volta's shim is detected" guard "$tmp/volta/bin"
check "a plain pnpm is not" eval '! guard "$tmp/plain"'
check "no pnpm at all is not" eval '! guard "$tmp/opt"'

exit $fails
