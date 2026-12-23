#!/bin/zsh
# Checks the comments of Swift, TypeScript and zsh code against docs/internal/CodeComments.md.
# Side effects: none
#
# Usage: scripts/check-comments/check.sh [--all | --range A..B]
#
# Default: the staged diff (git diff --cached). The mode flags exclude one another.
#   --all            every tracked file, for an audit or to measure a cleanup; also prints the
#                    share of comment lines per area (Packages/<name>, Apps/<name>, scripts, site)
#   --range A..B     the diff of a commit range
#   -h, --help       print this text
# Files: *.swift, *.sh, *.ts, *.tsx; not under docs/, node_modules, generated files. Comments:
# // /// /* */ in Swift and TypeScript, # in zsh. The header comment block of a zsh script
# (scripts/README.md, "Đầu mỗi script") is exempt from the length and ratio warnings only.
#
# Fails (exit 1) on an added comment line with a date that has a year, a commit hash, a run
# path in build/ (a timestamp segment), a milestone number (M and digits) or a phrase from
# history-phrases.txt. Warns (exit 0) on a comment block of more than 6 lines the diff adds or
# changes, a sentence of 8+ words that is also in another comment, and a diff of 10+ added
# lines whose comment lines are over 30% of them.
# Exit status: 0 ok or warn, 1 a failure (or git failed on a mode other than --range), 2 a bad call
# (unknown argument, two modes, a range that is not A..B or that git does not know).
# Output (Vietnamese, via scripts/lib/log.sh): one line per finding as file:line, then the verdict.
set -uo pipefail
here=${0:A:h}
root=${here:h:h}
source "$root/scripts/lib/log.sh"
source "$root/scripts/lib/args.sh"

mode='' range=''
while (( $# )); do
  case $1 in
    --all)      arg_mode mode all; shift ;;
    --range)    arg_mode mode range; arg_value "$@"; range=$2
                [[ $range == *..* ]] || arg_missing "--range cần A..B, nhận $range"; shift 2 ;;
    -h|--help)  arg_help ;;
    *)          arg_unknown "$1" ;;
  esac
done
mode=${mode:-staged}
cd "$root"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/lynkkey-check-comments.XXXXXX")
trap 'rm -rf $tmp' EXIT

wanted() { # path -> 0 when it is code this check reads
  [[ $1 == *.(swift|sh|ts|tsx) ]] || return 1
  [[ $1 == docs/* || $1 == *node_modules/* || $1 == .claude/worktrees/* || $1 == *.generated.* \
     || $1 == *Generated* || $1 == *.pb.swift || $1 == */DerivedData/* || $1 == *.build/* ]] && return 1
  return 0
}

changed=()
awk_args=()
case $mode in
  all)
    for f in ${(f)"$(git ls-files)"}; do wanted $f && [[ -f $f ]] && awk_args+=($f); done
    scope="mọi file git theo dõi"
    ;;
  *)
    case $mode in
      staged) diff=(git -c core.quotepath=off diff --cached -U0 --no-ext-diff --no-renames --diff-filter=ACM); scope="diff đã stage" ;;
      range) diff=(git -c core.quotepath=off diff -U0 --no-ext-diff --no-renames --diff-filter=ACM $range); scope="diff $range" ;;
    esac
    $diff > $tmp/diff 2>/dev/null || log_die $([[ $mode == range ]] && print 2 || print 1) "git diff lỗi ($scope)"
    awk '/^\+\+\+ b\//{p=substr($0,7); sub(/\t.*/,"",p)} /^@@/{split($3,a,","); s=substr(a[1],2); n=(a[2]==""?1:a[2]); if(n>0) printf "%s\t%d\t%d\n", p, s, n}' $tmp/diff > $tmp/map
    for f in ${(u)${(f)"$(cut -f1 $tmp/map)"}}; do
      wanted $f || continue
      mkdir -p $tmp/c/${f:h}
      case $mode in
        staged) git show ":$f" > $tmp/c/$f ;;
        range) git show "${range##*..}:$f" > $tmp/c/$f ;;
      esac 2>/dev/null || continue
      changed+=($f)
    done
    ;;
esac

if [[ $mode != all ]]; then
  if (( $#changed == 0 )); then
    log_ok "Không có comment cần kiểm ($scope không đổi file Swift, TypeScript hay zsh)."
    log_facts "mode: $mode" "files: 0" "fail: 0" "warn: 0"
    log_done "Không có gì để kiểm"
    exit 0
  fi
  # The other tracked files only feed the search for sentences repeated elsewhere.
  others=()
  for f in ${(f)"$(git ls-files '*.swift' '*.sh' '*.ts' '*.tsx')"}; do
    wanted $f && [[ -f $f && ${changed[(I)$f]} -eq 0 ]] && others+=($f)
  done
  awk_args=($tmp/map $tmp/c/${^changed} $others)
fi

if [[ $mode == all ]]; then
  awk_vars=(-v allmode=1 -v pre= -v mapfile=)
else
  awk_vars=(-v allmode=0 -v "pre=$tmp/c/" -v "mapfile=$tmp/map")
fi
out=$(awk $awk_vars -v "phrasefile=$here/history-phrases.txt" -f $here/comments.awk $here/history-phrases.txt $awk_args) \
  || log_die 1 "Không phân tích được comment"

fails=(${(f)"$(print -r -- "$out" | awk -F'\t' '$1=="F"{printf "%s: %s: %s\n", $2, $3, $4}' | sort -t: -k1,1 -k2,2n)"})
blocks=(${(f)"$(print -r -- "$out" | awk -F'\t' '$1=="B"{printf "%s: khối comment %s dòng (quá 6): đọc lại, có thể đặt tên hay tách hàm\n", $2, $3}' | sort -t: -k1,1 -k2,2n)"})
dups=(${(f)"$(print -r -- "$out" | awk -F'\t' '$1=="D"{printf "%s: câu comment trùng ở chỗ khác: «%s»\n", $2, $3}' | sort)"})
nfiles=$(print -r -- "$out" | awk -F'\t' '$1=="N"{print $2}')
read -r addnb addcm <<< "$(print -r -- "$out" | awk -F'\t' '$1=="R"{print $2, $3}')"

for l in $fails; do log_error "$l"; done
for l in $blocks; do log_warn "$l"; done
for l in $dups; do log_warn "$l"; done
ratio_warn=0
if [[ $mode != all ]] && (( addnb >= 10 && addcm * 100 > addnb * 30 )); then
  log_warn "tỉ lệ comment cao: $addcm/$addnb dòng thêm vào là comment ($(( addcm * 100 / addnb ))%, quá 30%)"
  ratio_warn=1
fi
nwarn=$(( $#blocks + $#dups + ratio_warn ))

pct() { local p10=$(( $2 * 1000 / $1 )); print -r -- "$(( p10 / 10 )).$(( p10 % 10 ))%"; }
if [[ $mode == all ]]; then
  log_step "Tỉ lệ dòng comment theo khu vực (không tính khối đầu script zsh)"
  total_nb=0 total_cm=0
  while IFS=$'\t' read -r _ area nb cm; do
    (( total_nb += nb, total_cm += cm ))
    if (( LYNKKEY_LOG_AGENT )); then log_facts "share.${area}: $(pct $nb $cm) (${cm}/${nb})"
    else log_detail "${area}: ${cm}/${nb} dòng = $(pct $nb $cm)"; fi
  done < <(print -r -- "$out" | grep '^S' | sort -t$'\t' -k2,2)
  if (( LYNKKEY_LOG_AGENT )); then log_facts "share.total: $(pct $total_nb $total_cm) (${total_cm}/${total_nb})"
  else log_detail "tổng: ${total_cm}/${total_nb} dòng = $(pct $total_nb $total_cm)"; fi
fi

(( $#fails )) || log_ok "Không có ngày đủ năm, mã commit, đường dẫn lượt chạy trong build/, mốc hay cụm từ kể lịch sử trong comment ($nfiles file, $scope)."
log_facts "mode: $mode" "files: $nfiles" "fail: $#fails" \
  "warn: $nwarn (khối dài $#blocks, câu trùng $#dups, tỉ lệ $ratio_warn)"
if (( $#fails )); then
  log_facts "fix: viết lại comment theo hiện trạng của mã (docs/internal/CodeComments.md); diễn biến để ở commit message"
  log_done "$#fails lỗi · $nwarn cảnh báo"
  exit 1
fi
log_done "Comment đạt · $nwarn cảnh báo"
exit 0
