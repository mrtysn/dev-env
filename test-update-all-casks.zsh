#!/bin/zsh
# Tests how update-all upgrades casks (functions in .zshrc.base): a cask whose app is running is
# held back, read from the app paths a cask installs (its `app` artifacts, or for a pkg cask the
# apps its installer receipts list) matched exactly against the apps LaunchServices reports, so a
# helper inside an app does not count; each cask is checked right before its upgrade; held casks
# are offered at the end of the run with how long each has been outdated; and the per-device
# config file sets never, hold or upgrade. brew, lsappinfo and pkgutil are made-up programs:
# nothing is upgraded. Run: ./test-update-all-casks.zsh
emulate -L zsh
setopt extended_glob

here=${0:A:h}
base=$here/.zshrc.base
fails=0

check() {  # check <label> <condition...>
  local label=$1; shift
  if "$@"; then print "ok   $label"; else print "FAIL $label"; fails=1; fi
}

fns=(_update-all-load-config _update-all-cask-mode _update-all-cask-app-paths _update-all-running-apps
  _update-all-record-outdated-since _update-all-cask-outdated-days _update-all-upgrade-casks
  _update-all-brew-update _update-all-brew-upgrade _update-all-brew-run _update-all-brew-same-version-casks
  _update-all-notify-waiting _update-all-offer-held _update-all-attention-lines _update-all-drop-restarted bu)
for fn in $fns; do
  body=$(sed -n "/^$fn() {\$/,/^}\$/p" "$base")
  [[ -n $body ]] || { print -u2 "$fn not found in $base"; exit 1 }
done

tmp=$(mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
mkdir $tmp/bin

# Outdated: loops (installed = offered), stuck (pinned), opera (never by default), docker-desktop
# (an app), zoom (a pkg cask, its app found through its receipt), newer (an app installed under
# another name), somefont (no app).
cat > $tmp/bin/brew <<'EOF'
#!/bin/zsh
case $1 in
  update) exit 0 ;;
  outdated)
    row() { print -rn -- "{\"name\":\"$1\",\"installed_versions\":[\"$2\"],\"current_version\":\"$3\",\"pinned\":$4}" }
    print -n '{"casks":['
    row loops 1.0,abc 1.0,abc false; print -n ,; row stuck 1.0 2.0 true; print -n ,
    row opera 140 141 false; print -n ,; row docker-desktop 4.0 4.1 false; print -n ,
    row zoom 6.0 6.1 false; print -n ,; row newer 1.0 2.0 false; print -n ,; row somefont 1 2 false
    print ']}' ;;
  info)
    shift 3
    out=()
    for t; do
      case $t in
        docker-desktop) out+=('{"token":"docker-desktop","auto_updates":null,"artifacts":[{"app":["Docker.app"]},{"zap":[]}]}') ;;
        zoom) out+=('{"token":"zoom","auto_updates":true,"artifacts":[{"pkg":["zoom.pkg"]},{"uninstall":[{"launchctl":"x","pkgutil":["us.zoom.pkg.videomeeting"]}]}]}') ;;
        newer) out+=('{"token":"newer","auto_updates":true,"artifacts":[{"app":["Newer.app",{"target":"Renamed.app"}]}]}') ;;
        *) out+=("{\"token\":\"$t\",\"auto_updates\":null,\"artifacts\":[{\"font\":[\"x.ttf\"]}]}") ;;
      esac
    done
    print -r -- "{\"casks\":[${(j:,:)out}]}" ;;
  fetch) print "fetched ${@[3,-1]}" ;;
  # argv: one field per argument, so two casks passed as one name ("a\ b") show as a single field.
  upgrade) print "args: $*"; print -r -- "argv: ${(j:|:)@}"; print -r -- "no-auto-update: ${HOMEBREW_NO_AUTO_UPDATE:-unset}"
    [[ -n $FAKE_DID_NOT_QUIT ]] && print "Warning: Application 'com.example.zoom' did not quit. Enable Automation access" ;;
esac
EOF
# LaunchServices: a helper inside Renamed.app and an app at newer's source name are running,
# neither of which is newer's app; FAKE_RUNNING adds apps; FAKE_NO_LS fails as outside a GUI session.
cat > $tmp/bin/lsappinfo <<'EOF'
#!/bin/zsh
[[ -n $FAKE_NO_LS ]] && exit 1
print '"Finder" ASN:0x0-0x1001:'
print '    bundle path="/System/Library/CoreServices/Finder.app"'
print '    bundle path="/Applications/Renamed.app/Contents/Helpers/Helper.app"'
print '    bundle path="/Applications/Newer.app"'
for a in ${(s:,:)FAKE_RUNNING}; do print "    bundle path=\"/Applications/$a\""; done
EOF
cat > $tmp/bin/pkgutil <<'EOF'
#!/bin/zsh
case $1 in
  --pkgs=us.zoom.pkg.videomeeting) print us.zoom.pkg.videomeeting ;;
  --pkgs=*) exit 1 ;;
  --pkg-info) print "package-id: $2"; print "volume: /"; print "location: Applications" ;;
  --files) print -l ._zoom.us.app zoom.us.app zoom.us.app/Contents zoom.us.app/Contents/Frameworks/Helper.app ;;
esac
EOF
# Notifications are appended to $FAKE_NOTIFY_LOG instead of shown.
cat > $tmp/bin/terminal-notifier <<'EOF'
#!/bin/zsh
print -r -- "$*" >> $FAKE_NOTIFY_LOG
EOF
chmod +x $tmp/bin/*

export XDG_STATE_HOME=$tmp/state UPDATE_ALL_CONFIG=$tmp/config.zsh FAKE_NOTIFY_LOG=$tmp/notified
setup='typeset -A UPDATE_ALL_CASK_MODES; typeset UPDATE_ALL_RUNNING_APPS; _update-all-load-config'
defs=$(for fn in $fns; do sed -n "/^$fn() {\$/,/^}\$/p" "$base"; done)
# One brew upgrade with $1 as the config file's text; the held file is $tmp/held.
run() {
  print -r -- "${1-}" >| $tmp/config.zsh
  command rm -f -- $tmp/held
  PATH=$tmp/bin:$PATH UPDATE_ALL_HELD_FILE=$tmp/held zsh -fc "$defs; $setup; _update-all-brew-upgrade" </dev/null 2>&1 | tr -d '\r'
}
upgraded() { [[ $out == *"args: upgrade --no-ask --cask $1"$'\n'* || $out == *"args: upgrade --no-ask --cask $1" ]] }
held() { grep -q "^$1"$'\t'"$2"$'\t' $tmp/held 2>/dev/null }

out=$(run)
check "formulae are upgraded as a group" eval '[[ $out == *"args: upgrade --no-ask --formula"* ]]'
check "closed apps are upgraded, one cask at a time" eval 'upgraded docker-desktop && upgraded zoom && upgraded newer'
check "a cask with no app is upgraded" upgraded somefont
check "all are downloaded before the first upgrade" eval '[[ $out == *"fetched docker-desktop zoom newer somefont"*"--cask docker-desktop"* ]]'
check "a cask at the offered version is held and named" eval '[[ $out == *"installed version is the one offered: loops"* ]] && ! upgraded loops'
check "a pinned cask is left out" eval '! upgraded stuck'
check "opera is never upgraded by default" eval '[[ $out == *"left to its own updater: opera"* ]] && ! upgraded opera'
check "a helper inside the app, or an app at its source name, does not count as running" upgraded newer
check "nothing is held when no app runs" test ! -s $tmp/held

out=$(FAKE_RUNNING=Docker.app run)
check "a running app is held back" eval '! upgraded docker-desktop && held docker-desktop running'
check "and named in the stage" eval '[[ $out == *"held back while their app runs"*docker-desktop* ]]'
check "the other casks are still upgraded" eval 'upgraded zoom && upgraded newer && upgraded somefont'
out=$(FAKE_RUNNING=Docker.app,zoom.us.app run)
check "every held cask is named in the stage" eval '[[ $out == *"(offered at the end of the run): docker-desktop, zoom"* ]]'

out=$(FAKE_RUNNING=zoom.us.app run)
check "a pkg cask's running app, found through its receipt, is held" eval '! upgraded zoom && held zoom running'
check "with its own updater noted" grep -q $'^zoom\trunning\t1$' $tmp/held

out=$(FAKE_NO_LS=1 run)
check "when what runs cannot be read, casks with an app are held" eval 'held docker-desktop unknown && held zoom unknown && held newer unknown'
check "and a cask with no app is still upgraded" upgraded somefont

out=$(FAKE_RUNNING=Docker.app run 'UPDATE_ALL_CASK_MODES[docker-desktop]=upgrade')
check "a cask whose mode is upgrade is upgraded while running" eval 'upgraded docker-desktop && ! held docker-desktop running'
check "the default list is kept when entries are added" eval '[[ $out == *"left to its own updater: opera"* ]]'
out=$(FAKE_RUNNING=Docker.app run 'UPDATE_ALL_RUNNING_APPS=upgrade')
check "UPDATE_ALL_RUNNING_APPS=upgrade upgrades running apps" upgraded docker-desktop
out=$(run 'UPDATE_ALL_CASK_MODES[newer]=never')
check "a cask set to never is not upgraded" eval '! upgraded newer && [[ $out == *"left to its own updater: "*newer* ]]'
out=$(FAKE_RUNNING=Docker.app run 'UPDATE_ALL_RUNNING_APPS=sometimes')
check "a bad setting is named and running apps are held" eval '[[ $out == *"use hold or upgrade"* ]] && held docker-desktop running'
out=$(FAKE_RUNNING=Docker.app run 'UPDATE_ALL_CASK_MODES[docker-desktop]=ask')
check "an unknown cask mode is named and held" eval '[[ $out == *"not never, hold or upgrade"* ]] && held docker-desktop running'
out=$(run 'this is not zsh (')
check "a config that fails to load falls back to the defaults" eval '[[ $out == *"failed to load"* ]] && [[ $out == *"left to its own updater: opera"* ]]'
out=$(PATH=$tmp/bin:$PATH UPDATE_ALL_CONFIG=$here/update-all.config.example.zsh zsh -fc "$defs; $setup; print -r -- \$UPDATE_ALL_RUNNING_APPS \${(kv)UPDATE_ALL_CASK_MODES}" 2>&1)
check "the example config loads and keeps the defaults" test "$out" = "hold opera never"

# Outdated-since state: a known day is kept, a cask no longer outdated drops out, a new one starts today.
zmodload zsh/datetime
today=$(( EPOCHSECONDS / 86400 ))
mkdir -p $tmp/state/update-all
print -l "docker-desktop"$'\t'$(( today - 5 )) "gone"$'\t'$(( today - 9 )) >| $tmp/state/update-all/cask-outdated-since
out=$(run)
state=$(<$tmp/state/update-all/cask-outdated-since)
check "an outdated cask keeps its first day" eval '[[ $state == *"docker-desktop"$'"'"'\t'"'"'$(( today - 5 ))* ]]'
check "a cask no longer outdated drops out" eval '[[ $state != *gone* ]]'
check "a newly outdated cask starts today" eval '[[ $state == *"zoom"$'"'"'\t'"'"'$today* ]]'
out=$(zsh -fc "$defs; _update-all-cask-outdated-days docker-desktop")
check "days outdated are counted" test "$out" = 5

# The offer at the end of the run.
print -l "docker-desktop"$'\t'running$'\t'0 "zoom"$'\t'running$'\t'1 >| $tmp/held
offer() { PATH=$tmp/bin:$PATH zsh -fc "$defs; _update-all-offer-held $tmp/held $tmp/offer.log" </dev/null 2>&1 }
offer_tty() { command rm -f -- $tmp/offer.log $tmp/notified; { sleep 2; print -r -- "$1"; sleep 2 } | PATH=$tmp/bin:$PATH \
  script -q /dev/null zsh -fc "$defs; _update-all-offer-held $tmp/held $tmp/offer.log" 2>&1 | tr -d '\r' }
command rm -f -- $tmp/notified
out=$(offer)
check "held casks are listed, numbered, with days outdated" eval '[[ $out == *"1  docker-desktop"*"5 days"* ]]'
check "a cask with its own updater says so" eval '[[ $out == *"2  zoom"*"since today, self-updates"* ]]'
check "with no terminal nothing is asked or upgraded" eval '[[ $out == *"Quit them and run uall again"* && $out != *"args: upgrade"* ]]'
check "with no terminal no notification is sent" test ! -e $tmp/notified
out=$(offer_tty 2)
check "on a terminal it asks which to upgrade" eval '[[ $out == *"Numbers (1 2), a = all, Enter = none"* ]]'
check "and sends a notification naming them" grep -q 'update-all is waiting.*Upgrade held casks now? docker-desktop, zoom' $tmp/notified
check "and upgrades only the one picked" eval '[[ $out == *"args: upgrade --no-ask --cask zoom"* && $out != *"--cask docker-desktop"* ]]'
check "into the run's log" grep -q 'args: upgrade --no-ask --cask zoom' $tmp/offer.log
out=$(offer_tty '')
check "Enter upgrades nothing" eval '[[ $out != *"args: upgrade"* ]]'
out=$(offer_tty a)
check "a upgrades them all, each cask its own argument" eval '[[ $out == *"argv: upgrade|--no-ask|--cask|docker-desktop|zoom"* ]]'
out=$(offer_tty '9 x')
check "an answer that is not a listed number is skipped" eval '[[ $out == *"'"'"'9'"'"' is not one of the numbers"* && $out != *"args: upgrade"* ]]'
print -l "zoom"$'\t'running$'\t'1 >| $tmp/held
out=$(offer_tty 1)
check "one held cask is asked as yes or no, with no number it lacks" eval '[[ $out == *"Upgrade it now? 1 = yes, Enter = no"* && $out != *"Numbers ("* ]]'
check "and 1 upgrades it" eval '[[ $out == *"args: upgrade --no-ask --cask zoom"* ]]'
check "without updating Homebrew again" eval '[[ $out == *"no-auto-update: 1"* ]]'

# What the picked upgrade prints that needs the owner is listed once it ends, since the run's summary came before it.
out=$(offer_tty 1)
check "a quiet held upgrade adds no Needs attention" eval '[[ $out != *"Needs attention"* ]]'
export FAKE_DID_NOT_QUIT=1
out=$(offer_tty 1)
unset FAKE_DID_NOT_QUIT
check "a warning from the held upgrade is listed under Needs attention" eval '[[ $out == *"Needs attention"*"Warning: Application '"'"'com.example.zoom'"'"' did not quit"* ]]'

# After the picked casks, the steps that follow an upgrade in the stages run, when defined:
# unquarantine always, spicetify only when Spotify was picked.
cat > $tmp/bin/spicetify <<'EOF'
#!/bin/zsh
EOF
chmod +x $tmp/bin/spicetify
post='_unquarantine-notarized-casks() { print "ran: unquarantine" }; _update-all-spicetify-reapply() { print "ran: spicetify" }'
offer_post() { command rm -f -- $tmp/offer.log; { sleep 2; print -r -- "$1"; sleep 2 } | PATH=$tmp/bin:$PATH \
  script -q /dev/null zsh -fc "$defs; $post; _update-all-offer-held $tmp/held $tmp/offer.log" 2>&1 | tr -d '\r' }
out=$(offer_post 1)
check "unquarantine runs after the upgrade" eval '[[ $out == *"--cask zoom"*"ran: unquarantine"* ]]'
check "spicetify is not reapplied when Spotify was not picked" eval '[[ $out != *"ran: spicetify"* ]]'
print -l "spotify"$'\t'running$'\t'1 >| $tmp/held
out=$(offer_post 1)
check "spicetify is reapplied after Spotify is upgraded" eval '[[ $out == *"--cask spotify"*"ran: spicetify"* ]]'

# bu: the same rules outside update-all.
print -r -- '' >| $tmp/config.zsh
out=$(FAKE_RUNNING=Docker.app PATH=$tmp/bin:$PATH zsh -fc "$defs; bu" </dev/null 2>&1 | tr -d '\r')
check "bu holds a running app and lists it" eval '! upgraded docker-desktop && [[ $out == *"Held back while running"*docker-desktop* ]]'
check "bu upgrades the closed ones" eval 'upgraded zoom && upgraded somefont'

exit $fails
