#!/bin/zsh
# Fails on a nested expansion inside double quotes whose inner part has no (@) flag, in every
# zsh file the repo tracks. Inside double quotes zsh joins an array into one word before the
# inner operation runs, so "${(j: :)${(q)picks}}" passes brew "firefox\ mos" as one cask, and
# "${(j:, :)${held%%x*}}" strips from the first match to the end of the joined string. The fix is
# ${(j: :)${(@q)picks}} or ${(j:, :)${(@)held%%x*}}; (@) is harmless on a scalar. Unquoted words,
# [[ ]] and assignments keep the array, and so do a split flag or a [@] subscript on the inner part,
# so only double-quoted lines without any of those are reported.
# Run: ./test-zsh-quoted-nested-arrays.zsh   (or with file arguments, to check those instead)
emulate -L zsh

here=${0:A:h}
fails=0

# file:line: text for each offending line of the files given.
scan() {
  perl -ne '
    next if /^\s*#/;
    while (/\$\{\(([^)]*)\)\$\{(?:\(([^)]*)\))?(?:[A-Za-z_][A-Za-z0-9_]*)?(\[@\])?/g) {
      my $inner = defined $2 ? $2 : "";
      # (@), a split flag (f, s, z, 0, =) or a [@] subscript keeps the array in double quotes.
      next if $inner =~ /[\@fsz0=]/ || defined $3;
      # Quote state at the match: none, single (ANSI-C quotes too) or double.
      my ($state, $i, $end) = ("", 0, $-[0]);
      while ($i < $end) {
        my $c = substr($_, $i, 1);
        if ($state eq "s") { $state = "" if $c eq "\x27"; }
        elsif ($c eq "\\") { $i++; }
        elsif ($state eq "d") { $state = "" if $c eq "\""; }
        elsif ($c eq "\"") { $state = "d"; }
        elsif ($c eq "\x27") { $state = "s"; }
        $i++;
      }
      if ($state eq "d") { chomp; print "$ARGV:$.: $_\n"; last }
    }
    close ARGV if eof;
  ' "$@"
}

# The scanner itself: what it must catch and what it must leave alone.
tmp=$(mktemp -d)
trap 'command rm -rf -- "$tmp"' EXIT
cat > $tmp/bad.zsh <<'EOF'
print "held: ${(j:, :)${held%%$'\t'*}}"
zsh -fc "f; run --cask ${(j: :)${(q)picks}}"
EOF
cat > $tmp/good.zsh <<'EOF'
print "held: ${(j:, :)${(@)held%%$'\t'*}}"
zsh -fc "f; run --cask ${(j: :)${(@q)picks}}"
[[ $got == ${(j: :)${(o)want}} ]]
local alt=${(j:|:)${toks//./\\.}}
for callee in ${(u)${=body//[^A-Za-z0-9_-]/ }}; do :; done
# "a comment ${(j: :)${(q)picks}}"
print 'single quotes "${(j: :)${(q)picks}}"'
die "needs (${(j:, :)${(f)NEEDED}})"
lines=("args ${(j: :)${(q)ORIG_ARGS[@]}}")
EOF
out=$(scan $tmp/bad.zsh)
if [[ $(print -r -- "$out" | grep -c .) == 2 ]]; then print "ok   catches both quoted nested expansions without (@)"
else print "FAIL catches both quoted nested expansions without (@)"; print -r -- "$out"; fails=1; fi
out=$(scan $tmp/good.zsh)
if [[ -z $out ]]; then print "ok   leaves (@), split flags, [@], [[ ]], assignments, unquoted words, comments and single quotes alone"
else print "FAIL leaves (@), split flags, [@], [[ ]], assignments, unquoted words, comments and single quotes alone"; print -r -- "$out"; fails=1; fi

# The repo: tracked files named as zsh or with a zsh shebang.
if (( $# )); then
  files=($@)
else
  files=()
  for f in ${(f)"$(git -C $here ls-files)"}; do
    f=$here/$f
    [[ -f $f && $f != ${0:A} ]] || continue   # not this file: its fixtures hold the bad form
    if [[ ${f:t} == (.zshrc*|*.zsh) ]] || [[ $(head -c 40 -- $f 2>/dev/null) == '#!'*zsh* ]]; then files+=($f); fi
  done
fi
out=$(scan $files)
if [[ -z $out ]]; then print "ok   no quoted nested expansion without (@) in ${#files} zsh files"
else
  print "FAIL quoted nested expansions without (@); inside double quotes the array is joined first:"
  print -r -- "${out//$here\//}"
  print "  Add (@) to the inner expansion: \"\${(j: :)\${(@q)arr}}\", \"\${(j:, :)\${(@)arr%%x*}}\"."
  fails=1
fi

exit $fails
