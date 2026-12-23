#!/bin/zsh
# Mutation check of the offline Swift tests: each mutant brings back a bug the project already fixed.
# Side effects: builds
#
# Usage: scripts/check-mutants/check.sh [--only ID,ID] [--list] [--timeout S] [--input DIR] [--out DIR] [-h|--help]
#
# A mutant is one small source change. The check applies one mutant at a time to a copy of
# Packages/ (build/mutants/Packages, kept between runs so builds are incremental), runs the
# `swift test` of the mutant's own package and reports whether the tests catch it. Nothing under
# the real Packages/ is ever written.
#   --only ID,ID   run only these mutants (every id must exist)
#   --list         validate the data, print each mutant (id, package, fix) and exit 0; no build
#   --timeout S    seconds one `swift test` may run (default 600); past it the process tree is
#                  killed and the mutant counts as killed by timeout, reported apart
#   --input DIR    directory of the *.tsv files (default: next to this script)
#   --out DIR      work directory for the copy and the logs (default: build/mutants); two runs
#                  at once need two directories
#   -h, --help     print this text
# Environment: LYNKKEY_MUTANTS_ROOT is the repository root the data paths are relative to (default:
# the root of this script); scripts/tests/check-mutants-tests.sh points it at a fixture.
#
# Data: every *.tsv next to the script, one mutant per line, six columns separated by one TAB,
# lines starting with # are comments:
#   id	file	old	new	fix	what
#   id    kebab-case, unique across all files
#   file  repo-relative path of a Swift source under Packages/<Package>/Sources/
#   old   exact text that must occur exactly once in the file; new is its replacement. In both,
#         \n is a newline, \t a tab and \\ a backslash (so a literal \n in Swift is written \\n)
#   fix   short hash of the commit that fixed the bug the mutant brings back
#   what  one English sentence
# The package of a mutant is the directory after Packages/.
#
# Order: validate every row first (any bad row: file:line and the reason, exit 2, nothing built),
# mirror Packages/ with rsync, run a baseline `swift test` once per package with mutants (red
# baseline: exit 2), then each mutant. Logs: <out>/logs/<id>.log and baseline-<Package>.log.
# Verdict of a mutant: killed (swift test fails and tests ran; prints how many tests failed),
# build_error (swift test failed before any test ran: the mutant does not compile, a data
# problem), timeout, survived (swift test passes: the tests miss the bug).
# Exit status: 0 every mutant killed by a failing test; 1 any survived, build_error or timeout;
# 2 a bad call, bad data or a red baseline.
# Output (Vietnamese, via scripts/lib/log.sh): one line per mutant, then the summary block.
set -uo pipefail
here=${0:A:h}
selfroot=${here:h:h}
source "$selfroot/scripts/lib/log.sh"
source "$selfroot/scripts/lib/args.sh"

root=${LYNKKEY_MUTANTS_ROOT:-$selfroot}
root=${root:A}
data=$here only=() list=0 timeout=600 work=$root/build/mutants
while (( $# )); do
  case $1 in
    --only)    arg_list only "$@"; shift 2 ;;
    --list)    list=1; shift ;;
    --timeout) arg_int "$@"; timeout=$2; (( timeout > 0 )) || arg_missing "--timeout cần số giây lớn hơn 0"; shift 2 ;;
    --input)   arg_value "$@"; data=${2:A}; shift 2 ;;
    --out)     arg_value "$@"; work=${2:A}; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -d $data ]] || arg_missing "--input: $data không phải thư mục"

mirror=$work/Packages
logs=$work/logs

# decode TEXT: sets REPLY; \n newline, \t tab, \\ backslash, any other \x stays as written.
decode() {
  local in=$1 out='' c n
  local -i i=1
  while (( i <= ${#in} )); do
    c=${in[i]}
    if [[ $c == '\' ]] && (( i < ${#in} )); then
      n=${in[i+1]}
      case $n in
        n)    out+=$'\n' ;;
        t)    out+=$'\t' ;;
        '\')  out+='\' ;;
        *)    out+="\\$n" ;;
      esac
      i+=2
    else
      out+=$c
      i+=1
    fi
  done
  REPLY=$out
}

# read_file PATH: sets REPLY to the exact content, trailing newlines kept.
read_file() {
  REPLY=$(<$1; print -rn x) || return 1
  REPLY=${REPLY%x}
}

typeset -A seen_at
ids=() files=() olds=() news=() fixes=() whats=() pkgs=()
bad=()

for tsv in $data/*.tsv(N); do
  typeset -i lineno=0
  while IFS= read -r line || [[ -n $line ]]; do
    lineno+=1
    [[ -z ${line//[[:space:]]/} || $line == '#'* ]] && continue
    cols=("${(@ps:\t:)line}")
    here_ref="${tsv:t}:$lineno"
    if (( $#cols != 6 )); then
      bad+=("$here_ref: cần 6 cột ngăn bằng tab, có $#cols"); continue
    fi
    id=$cols[1] file=$cols[2] fix=$cols[5]
    if [[ ! $id =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
      bad+=("$here_ref: id «$id» không phải kebab-case"); continue
    fi
    if (( ${+seen_at[$id]} )); then
      bad+=("$here_ref: id «$id» trùng với dòng ${seen_at[$id]}"); continue
    fi
    seen_at[$id]=$here_ref
    if [[ $file != Packages/*/Sources/*.swift ]]; then
      bad+=("$here_ref: file «$file» phải là Packages/<Package>/Sources/….swift"); continue
    fi
    if [[ ! -f $root/$file ]]; then
      bad+=("$here_ref: không có file $file"); continue
    fi
    decode $cols[3]; old=$REPLY
    decode $cols[4]; new=$REPLY
    if [[ -z $old ]]; then
      bad+=("$here_ref: cột old trống"); continue
    fi
    if [[ $old == $new ]]; then
      bad+=("$here_ref: old và new giống nhau"); continue
    fi
    read_file $root/$file || { bad+=("$here_ref: không đọc được $file"); continue; }
    stripped=${REPLY//"$old"/}
    count=$(( (${#REPLY} - ${#stripped}) / ${#old} ))
    if (( count != 1 )); then
      bad+=("$here_ref: old xuất hiện $count lần trong $file, cần đúng 1"); continue
    fi
    [[ -n $fix && -n $cols[6] ]] || { bad+=("$here_ref: cột fix và what không được trống"); continue; }
    ids+=($id) files+=($file) olds+=($old) news+=($new) fixes+=($fix) whats+=($cols[6])
    pkgs+=(${${file#Packages/}%%/*})
  done < $tsv
done

if (( $#bad )); then
  for b in $bad; do log_error $b; done
  log_facts "mutants: 0" "invalid: $#bad"
  log_die 2 "Dữ liệu mutant sai: $#bad dòng (xem trên)"
fi

if (( $#only )); then
  for o in $only; do
    (( ${ids[(I)$o]} )) || arg_missing "--only: không có mutant «$o»"
  done
fi

selected=()
for i in {1..$#ids}; do
  (( $#only == 0 || ${only[(I)$ids[i]]} )) && selected+=($i)
done

if (( list )); then
  for i in $selected; do print -r -- "$ids[i]	$pkgs[i]	$fixes[i]"; done
  log_facts "mutants: $#selected"
  log_done "$#selected mutant hợp lệ"
  exit 0
fi

if (( $#selected == 0 )); then
  log_facts "killed: 0" "survived: 0" "build_error: 0" "timeout: 0"
  log_done "Không có mutant nào để chạy"
  exit 0
fi

# --- Running -------------------------------------------------------------------------------------
cur_mirror='' cur_real='' swift_pid=''

kill_tree() { # pid
  local c
  for c in ${(f)"$(pgrep -P $1 2>/dev/null)"}; do kill_tree $c; done
  kill -TERM $1 2>/dev/null
}

cleanup() {
  [[ -z $swift_pid ]] || { kill_tree $swift_pid; swift_pid=''; }
  [[ -z $cur_real ]] || { cp -p $cur_real $cur_mirror 2>/dev/null; cur_real=''; }
}
trap 'cleanup' EXIT
trap 'cleanup; exit 130' INT TERM

# run_tests PACKAGE LOG: runs `swift test` on the mirror with the deadline. Sets run_status and
# timed_out (1 when the deadline killed it).
run_tests() {
  local pkg=$1 logfile=$2
  local -F deadline=$(( EPOCHREALTIME + timeout ))
  timed_out=0
  swift test --package-path $mirror/$pkg > $logfile 2>&1 &
  swift_pid=$!
  while kill -0 $swift_pid 2>/dev/null; do
    if (( EPOCHREALTIME > deadline )); then
      timed_out=1
      kill_tree $swift_pid
      break
    fi
    zselect -t 50 2>/dev/null
  done
  wait $swift_pid 2>/dev/null
  run_status=$?
  swift_pid=''
}

failing_tests() { # LOG -> count of failing tests
  local n
  n=$(grep -E '✘ Test .* failed after|Test Case .* failed' $1 | grep -vc '✘ Test run with')
  print -r -- ${n:-0}
}

tests_ran() { # LOG -> 0 when swift test got as far as running tests
  grep -qE 'Test run with|Test Suite .* started|Executed [0-9]+ test' $1
}

log_plan "Mirror" "Baseline" "Mutant"
mkdir -p $mirror $logs
log_phase "Mirror" "chép Packages/ vào $work"
rsync -a --delete --exclude .build $root/Packages/ $mirror/ \
  || log_die 2 "rsync lỗi khi chép Packages/ vào $mirror"
# Some tests read repo files relative to their own path (docs/, site/); link them beside the copy.
for d in docs site; do
  [[ -e $root/$d ]] && ln -sfn $root/$d $work/$d
done
log_phase_ok "đã chép Packages/ (giữ .build giữa các lần chạy)"

sel_pkgs=()
for i in $selected; do sel_pkgs+=($pkgs[i]); done
packages=(${(u)sel_pkgs})
for p in $packages; do
  log_phase "Baseline" "swift test $p chưa đột biến"
  run_tests $p $logs/baseline-$p.log
  if (( timed_out || run_status != 0 )); then
    log_phase_fail "baseline $p đỏ${${timed_out:#0}:+ (quá hạn)}"
    log_facts "logs: $logs" "baseline: $p đỏ, xem $logs/baseline-$p.log"
    log_die 2 "Baseline của $p không xanh: sửa test trước khi đo mutant ($logs/baseline-$p.log)"
  fi
  log_phase_ok "baseline $p xanh"
done

killed=() survived=() build_error=() timeouts=()
for i in $selected; do
  id=$ids[i] pkg=$pkgs[i]
  log_phase "Mutant" "$id"
  cur_real=$root/$files[i] cur_mirror=$mirror/${files[i]#Packages/}
  read_file $cur_real
  prefix=${REPLY%%"${olds[i]}"*}
  suffix=${REPLY#*"${olds[i]}"}
  print -rn -- "$prefix${news[i]}$suffix" > $cur_mirror
  run_tests $pkg $logs/$id.log
  cp -p $cur_real $cur_mirror
  cur_real=''
  if (( timed_out )); then
    timeouts+=($id)
    log_phase_fail "$id: quá hạn $timeout giây, tính là bị bắt"
  elif (( run_status == 0 )); then
    survived+=($id)
    log_phase_fail "$id: SỐNG SÓT, test không bắt được ($whats[i])"
  elif tests_ran $logs/$id.log; then
    killed+=($id)
    log_phase_ok "$id: bị bắt, $(failing_tests $logs/$id.log) test hỏng"
  else
    build_error+=($id)
    log_phase_fail "$id: không biên dịch được, sửa dữ liệu mutant ($logs/$id.log)"
  fi
done

log_facts "killed: $#killed ${killed}" "survived: $#survived ${survived}" \
  "build_error: $#build_error ${build_error}" "timeout: $#timeouts ${timeouts}" "logs: $logs"
(( $#survived || $#build_error || $#timeouts )) && rc=1 || rc=0
if (( rc )); then
  log_done "${#survived} sống sót, ${#build_error} lỗi biên dịch, ${#timeouts} quá hạn, ${#killed} bị bắt"
else
  log_done "$#killed mutant đều bị bắt"
fi
exit $rc
