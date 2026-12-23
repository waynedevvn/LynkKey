#!/bin/zsh
# Checks a commit message: a short Conventional Commits subject and a short body.
# Side effects: none
#
# Usage: scripts/check-commit-msg/check.sh --file FILE | --range A..B
#   --file FILE   the message as git hands it to the commit-msg hook (.githooks/commit-msg)
#   --range A..B  every commit of the range, for an audit: findings per commit, then counts
#   -h, --help    print this text
# Exactly one of --file and --range.
# The message is read as git does: lines starting with "#" are dropped, everything from the
# scissors line on is dropped, trailing blank lines are trimmed. Trailers (the last paragraph
# when every line is "Key: value", e.g. Co-Authored-By) are not part of the body. Subjects
# starting with "fixup! ", "squash! ", "amend! ", "Merge " or "Revert \"" are not checked.
#
# Fails (exit 1): the subject is over 72 characters; it is not "type(scope)!: description" with
# type feat|fix|docs|refactor|test|chore|build|ci|perf|style|revert; line 2 is not blank.
# Warns (exit 0): the body is over 6 non-blank lines; it names 4 or more distinct file paths;
# a paragraph starts with "Also:"; it holds a URL.
# Exit status: 0 ok or warn, 1 a failure, 2 a bad call (unknown argument, neither or both of --file
# and --range, a file that cannot be read, a range that is not A..B or has no commit).
# Output (Vietnamese, via scripts/lib/log.sh): one line per finding, then the verdict.
set -uo pipefail
here=${0:A:h}
root=${here:h:h}
source "$root/scripts/lib/log.sh"
source "$root/scripts/lib/args.sh"
export LC_CTYPE=en_US.UTF-8   # ${#subject} counts characters, not bytes

types='feat|fix|docs|refactor|test|chore|build|ci|perf|style|revert'
typeset -a msg_fails msg_warns   # "kind|text" per finding of the last message
msg_exempt=0

check_msg() { # file
  msg_fails=() msg_warns=() msg_exempt=0
  local l line tok subject
  local -a lines body paras
  while IFS= read -r l || [[ -n $l ]]; do
    [[ $l == '# ------------------------ >8 ------------------------' ]] && break
    [[ $l == \#* ]] && continue
    lines+=("$l")
  done < "$1"
  while (( $#lines )) && [[ -z ${lines[1]//[[:space:]]/} ]]; do lines[1]=(); done
  while (( $#lines )) && [[ -z ${lines[-1]//[[:space:]]/} ]]; do lines[-1]=(); done
  (( $#lines )) || { msg_exempt=1; return; }
  subject=${lines[1]}
  if [[ $subject == (fixup\!|squash\!|amend\!)\ * || $subject == Merge\ * || $subject == Revert\ \"* ]]; then
    msg_exempt=1; return
  fi
  (( ${#subject} > 72 )) && msg_fails+=("subject-length|tiêu đề dài ${#subject} ký tự (tối đa 72): «$subject»")
  [[ $subject =~ "^($types)(\([^)]+\))?!?: ." ]] \
    || msg_fails+=("subject-format|tiêu đề không phải type(scope): mô tả, type thuộc $types: «$subject»")
  if (( $#lines >= 2 )) && [[ -n ${lines[2]//[[:space:]]/} ]]; then
    msg_fails+=("line2|dòng 2 phải để trống: «${lines[2]}»")
  fi

  body=("${(@)lines[2,-1]}")
  # Paragraphs, then drop the trailer paragraph (never one that starts with "Also:").
  local para='' nl=$'\n'
  for line in "${body[@]}" ''; do
    if [[ -z ${line//[[:space:]]/} ]]; then
      [[ -n $para ]] && paras+=("$para"); para=''
    else para+="${para:+$nl}$line"; fi
  done
  if (( $#paras )); then
    local trailer=1
    for line in "${(@f)paras[-1]}"; do
      [[ $line =~ '^[A-Za-z][A-Za-z0-9-]*: ' && $line != Also:* ]] || trailer=0
    done
    (( trailer )) && paras[-1]=()
  fi

  local -i n=0
  local -A paths
  for para in "${paras[@]}"; do
    [[ $para == Also:* ]] && msg_warns+=("also|đoạn mở bằng «Also:»: nói việc phụ ở commit riêng")
    for line in "${(@f)para}"; do
      [[ -n ${line//[[:space:]]/} ]] && (( n++ ))
      [[ $line == *https://* || $line == *http://* ]] && msg_warns+=("url|thân commit có URL: «${line}»")
      for tok in ${=line}; do
        tok=${tok//[\`\"\'\(\)\[\],;]/}; tok=${tok%%[.:]#}
        [[ $tok == *://* ]] && continue
        if [[ $tok =~ '/.*\.[A-Za-z0-9]+$' || $tok == (Packages|Apps|docs|scripts|site|.claude)/* ]]; then paths[$tok]=1; fi
      done
    done
  done
  (( n > 6 )) && msg_warns+=("body-lines|thân commit dài $n dòng (quá 6): giữ lý do, bỏ danh sách file và cách kiểm")
  (( ${#paths} >= 4 )) && msg_warns+=("files|thân commit nêu ${#paths} đường dẫn file (từ 4 trở lên): ${(kj:, :)paths}")
}

file='' range=''
while (( $# )); do
  case $1 in
    --file)     [[ -z $range ]] || arg_conflict --file --range; arg_value "$@"; file=$2; shift 2 ;;
    --range)    [[ -z $file ]] || arg_conflict --file --range; arg_value "$@"; range=$2; shift 2 ;;
    -h|--help)  arg_help ;;
    *)          arg_unknown "$1" ;;
  esac
done
[[ -n $file || -n $range ]] || arg_missing "cần --file FILE hoặc --range A..B"
[[ -z $range || $range == *..* ]] || arg_missing "--range cần A..B, nhận $range"
[[ -z $file || -r $file ]] || arg_missing "Không đọc được file commit message: $file"
typeset -A nfail nwarn
checked=0 exempt=0 bad=0 noisy=0

report() { # label
  local f k t
  for f in "${msg_fails[@]}"; do k=${f%%|*}; t=${f#*|}; (( nfail[$k]++ )); log_error "${1:+$1: }$t"; done
  for f in "${msg_warns[@]}"; do k=${f%%|*}; t=${f#*|}; (( nwarn[$k]++ )); log_warn "${1:+$1: }$t"; done
  (( $#msg_fails )) && (( bad++ ))
  (( $#msg_warns )) && (( noisy++ ))
}

if [[ -n $range ]]; then
  hashes=(${(f)"$(git -C "$root" log --format=%H "$range" 2>/dev/null)"}) || log_die 2 "Không đọc được khoảng $range"
  (( $#hashes )) || log_die 2 "Khoảng $range không có commit nào"
  tmp=$(mktemp "${TMPDIR:-/tmp}/lynkkey-commit-msg.XXXXXX"); trap 'rm -f $tmp' EXIT
  for h in $hashes; do
    git -C "$root" log -1 --format=%B $h > $tmp
    check_msg $tmp
    (( msg_exempt )) && { (( exempt++ )); continue; }
    (( checked++ ))
    report "${h[1,7]} ${$(git -C "$root" log -1 --format=%s $h)[1,50]}"
  done
  scope="khoảng $range"
else
  check_msg $file
  (( msg_exempt )) && { log_ok "Commit message không cần kiểm (fixup, squash, amend, Merge, Revert hoặc rỗng)."; log_done "Không có gì để kiểm"; exit 0; }
  checked=1
  report ""
  scope="commit message"
fi

counts() { local -A m; m=("${(@kv)${(P)1}}"); local k out=(); for k in ${(ko)m}; do out+=("$k $m[$k]"); done; print -r -- "${(j:, :)out:-không}"; }
totfail=0 totwarn=0
for k in ${(k)nfail}; do (( totfail += nfail[$k] )); done
for k in ${(k)nwarn}; do (( totwarn += nwarn[$k] )); done
(( totfail )) || log_ok "Tiêu đề và dòng 2 đúng quy ước ($scope, $checked commit)."
log_facts "checked: $checked (bỏ qua $exempt)" "fail: $totfail ($bad commit; $(counts nfail))" \
  "warn: $totwarn ($noisy commit; $(counts nwarn))"
if (( totfail )); then
  log_facts "fix: tiêu đề type(scope): mô tả tới 72 ký tự, dòng 2 trống, thân ngắn nói vì sao (CLAUDE.md, mục "Commit")"
  log_done "$totfail lỗi · $totwarn cảnh báo"
  exit 1
fi
log_done "Commit message đạt · $totwarn cảnh báo"
exit 0
