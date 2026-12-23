#!/bin/zsh
# Checks every script of scripts/ against scripts/README.md, "Đầu mỗi script", "Tham số" and "Viết
# script zsh", so a new script cannot drift from them unseen.
# Side effects: none
#
# Usage: scripts/tests/script-conventions-tests.sh
#
# Cases, each over every tracked or new .sh file: it parses; it has a "# Side effects:" line made of
# the words of the README table, or "as <script>"; a file is either a command (executable, zsh first
# line, a "# Usage:", `set` with -u and pipefail, args.sh) or a sourced part (none of the bit, the
# usage and the options); no script sources a file or compiles a Swift tool of another folder than
# its own, a folder above it or lib/.
# Exceptions: tests take no arguments; compare.sh hands its arguments to argparse.
#
# Exit status: 0 every case passed; 1 at least one failed.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/test.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }
cd $ROOT

files=(${(f)"$(git ls-files --cached --others --exclude-standard -- 'scripts/*.sh')"})
files=($^files(N))
words=(${(f)"$(awk -F'`' '/^## Tác dụng phụ/ { on = 1; next } /^## / { on = 0 } on && /^\| `/ { print $2 }' scripts/README.md)"})
expect_eq "đọc được bảng tác dụng phụ" "$(( ${#words} >= 10 ))" 1

typeset -A bad
flag() { bad[$1]+="$2 "; }   # case file
for f in $files; do
  text="$(<$f)"
  zsh -n $f 2>/dev/null || flag parse $f

  effects="$(sed -n 's/^# Side effects: *//p' $f | head -1)"
  if [[ -z $effects ]]; then
    flag effects $f
  elif [[ $effects != as\ * ]]; then
    # Words outside parentheses, split at commas and at the conditions of a mode ("unless …:").
    plain="$(print -r -- "$effects" | sed -E 's/\([^)]*\)?//g; s/;/,/g; s/(unless|with|in signed mode)[^:]*: */,/g')"
    for word in ${(s:,:)plain}; do
      word=${${(j: :)${(z)word}}#also }
      [[ -z $word || -n ${words[(re)$word]:-} ]] || flag effects "$f («$word»)"
    done
  fi

  if [[ -x $f ]]; then
    [[ $text == '#!/bin/zsh'$'\n'* ]] || flag command "$f (dòng đầu)"
    [[ $text == *$'\n# Usage:'* ]] || flag command "$f (Usage)"
    [[ $text == *$'\nset -'(e|)uo\ pipefail* ]] || flag command "$f (set)"
    [[ $f == scripts/tests/* || $f == scripts/research/external-tests/compare.sh || $text == *lib/args.sh* ]] \
      || flag command "$f (args.sh)"
  else
    [[ $text != *$'\n# Usage:'* && $text != *$'\nset -'* ]] || flag part $f
  fi

  [[ $f == scripts/tests/* ]] && continue
  # Paths written out from the repository root; "$HERE/…" is the script's own folder.
  for target in ${(f)"$(grep -vE '^ *#' $f | grep -E '^ *source |lynkkey_swift_tool ' | grep -oE 'scripts/[A-Za-z0-9_./-]+')"}; do
    [[ $target == scripts/lib/* || ${f:h}/ == ${target:h}/* ]] || flag borrow "$f → $target"
  done
done

expect_eq "mọi script đọc được cú pháp" "${bad[parse]:-}" ""
expect_eq "mọi script ghi tác dụng phụ bằng từ trong bảng" "${bad[effects]:-}" ""
expect_eq "script chạy riêng có đủ dòng đầu, Usage, set và args.sh" "${bad[command]:-}" ""
expect_eq "phần nạp bằng source không có Usage hay set" "${bad[part]:-}" ""
expect_eq "không script nào mượn file của thư mục khác" "${bad[borrow]:-}" ""

test_done
