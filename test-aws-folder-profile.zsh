#!/bin/zsh
# Checks lib/aws-folder-profile.zsh against a throwaway map and folder tree.
emulate -L zsh
set -u
repo=${0:A:h}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p $tmp/a/sub $tmp/a/sub/deeper $tmp/b $tmp/other
print -r -- "# comment
$tmp/a  prof-a   # trailing comment
$tmp/a/sub/deeper  prof-deep
$tmp/b prof-b
malformed-line-with-one-field" > $tmp/map

fails=0
check() { # label expected
  if [[ ${AWS_PROFILE:-<unset>} == $2 ]]; then print "ok   $1"; else print "FAIL $1: AWS_PROFILE=${AWS_PROFILE:-<unset>}, expected $2"; (( fails++ )); fi
}

unset AWS_PROFILE
AWS_FOLDER_PROFILES_FILE=$tmp/map
cd $tmp/other
source $repo/lib/aws-folder-profile.zsh
check "unlisted folder at load" "<unset>"
cd $tmp/a;            check "listed folder" prof-a
cd $tmp/a/sub;        check "subfolder inherits" prof-a
cd $tmp/a/sub/deeper; check "longer match wins" prof-deep
cd $tmp/b;            check "switch between listed folders" prof-b
cd $tmp/other;        check "unset on leaving" "<unset>"
export AWS_PROFILE=manual
cd $tmp/a;            check "hand-exported profile kept inside" manual
cd $tmp/other;        check "hand-exported profile kept outside" manual
unset AWS_PROFILE
cd $tmp/a;            check "listed again after manual unset" prof-a
AWS_FOLDER_PROFILES_FILE=$tmp/missing
cd $tmp/other;        check "missing map unsets" "<unset>"

(( fails == 0 )) && print "all passed" || { print "$fails failed"; exit 1 }
