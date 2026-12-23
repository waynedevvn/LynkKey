#!/bin/zsh
# Types one text into real apps while the whole Mac is under CPU and memory load, and when it is not.
# Side effects: unless --dry-run or a bare call: builds, takes the screen, changes input source, changes user settings; with --record: also writes repo files
#
# Usage: scripts/selftest/load/heavy.sh (--yes | --record --tag TAG) [--delay MS]
#        scripts/selftest/load/heavy.sh --dry-run [--record --tag TAG] [--delay MS]
#   --yes         run it: the run takes the screen, changes the input source and loads the whole Mac
#   --delay MS    pause between keys (default 50, 20 keys a second; at least 1)
#   --record      after a run that ended with status 0, write the numbers into
#                 site/src/data/measurements.json for the release tag of --tag
#                 (scripts/release/record-measurements.sh, which refuses a run that breaks D42)
#   --tag TAG     the release tag vX.Y.Z[-beta.N] of --record; it needs --record, which needs it
#   --dry-run     print the plan and the estimated duration, run nothing (exit 0)
# A call with neither --yes nor --record --tag prints the plan like --dry-run and exits 2.
#
# The question: when the Mac itself is busy (every core taken, memory under pressure),
# does Lynk Key still type the right text, and do its per-key times grow. load/run.sh asks
# the other question (one app's page is busy, the Mac is not).
#
# Load: one `yes > /dev/null` per core and `memory_pressure -l warn`, started by this script and
# stopped by it (their PIDs only), also on ⌃C. Typing starts RAMP_S after. When the 1-minute load
# average is already at or above the number of cores, the script warns and runs anyway: the "idle"
# groups then measure the machine as it is, and the load at the start is printed.
#
# Plan, one call of scripts/selftest/typing/run.sh per group (its safety rules apply),
# every call with --keep-source so the input source is switched once per source, not
# twice per group:
#   1  Lynk Key          idle   safari chrome vscodefile
#   2  Apple Telex  idle   safari chrome            (one switch to Apple Telex)
#      load on
#   3  Apple Telex  load   safari chrome
#   4  Lynk Key          load   safari chrome vscodefile (one switch back to Lynk Key)
#   5  Lynk Key          load   safari chrome vscodefile
#      load off
#   6  Lynk Key          idle   safari chrome vscodefile
# Lynk Key runs idle, load, load, idle so that drift during the run (heat, a process that has
# just started) does not land on one condition. Apple Telex is the control for the text
# only (another Vietnamese input method, same keys, same load); it has no per-key log.
#
# Needs: as load/run.sh (the Debug input method with t_ns in its log, Lynk Key enabled, the
# apps installed, Accessibility), and Apple's Telex enabled
# (com.apple.inputmethod.VietnameseIM.VietnameseTelex; nothing is enabled here, N4).
#
# Output in build/load/heavy-<time>/: input-method-commit.txt (the build commit of the installed
# input method that was measured), per group <n>-<source>-<load>/ with typing/run.sh's
# files (<app>.txt, <app>.perf.log), its output (typing.log) and, for Lynk Key,
# perf-report output (<app>.perf.txt); stats.tsv (load average, free memory, memory of
# the input method process before and after each group; the highest is printed next to
# the D42 memory threshold); summary.tsv, one row per app
# of a group:
#   group source load app text_ok late mismatch resync gap_lt10 lag_p50_us lag_p99_us
#   replace_p50_us replace_p99_us
# (late, mismatch and resync are 0 when the log has no such key; "-" = a time not in the log).
# text_ok for Lynk Key: 1 when the text is the expected one, 0 when the text was read back and differs.
# For Apple Telex: "ref" in the idle group (its text is the reference), then 1 when the loaded
# text is the same as its idle text, 0 when it differs; when there is no reference (the idle cell
# gave no text) there is nothing to compare with and the cell is none. none = no result (the text
# could not be read back, or the cell stopped):
# never counted as right or wrong. The summary block counts pass, wrong, no_result apart.
#
# Cleanup: the load is stopped; each typing/run.sh call closes what it opened and puts
# back the clipboard and LynkKeyPerfLog. The last group leaves Lynk Key selected; if the source
# at the start was another one, it is selected again and the script says so.
#
# Exit status, one meaning per code as in typing/run.sh: 0 every cell has the expected text (and
# --record, if given, wrote the numbers); 1 some cell has another text (the summary names it), or
# the run is complete but --record refused to write the numbers (they break D42, or the evidence
# lacks the commit of the measured build; the reasons are printed); 2 a bad call, a preparation
# that failed (a tool that did not build, Apple's Telex not enabled, no key times in the log of a
# Debug input method) or the typing run's own 2 (input method not installed, screen locked, …),
# which stops the run; 3/4 as the typing run (a failed front/focus/window check; the input
# source), which stops the run; 5 the run went through, no cell has another text, but some cell
# has no result (the typing run's code 5: the text could not be read back; a group that gave no
# text at all counts here too); 6 something the run made is still there after the cleanup (the
# load processes, the input source; each named; wins over every other code); 130 on ⌃C.
# Several at once: 6, then a code that stopped the run, then 1, then 5.
set -uo pipefail

SELF="${0:A}"
ROOT="${SELF:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/lib/wait.sh"
source "$ROOT/scripts/lib/bundle-info.sh"
source "$ROOT/scripts/selftest/load/perf-values.sh"
TYPING="$ROOT/scripts/selftest/typing/run.sh"
TEXTS="$ROOT/scripts/selftest/load/run.sh"
REPORT="$ROOT/scripts/perf/perf-report.sh"
RECORDER="$ROOT/scripts/release/record-measurements.sh"
INSTALLED_IM="$HOME/Library/Input Methods/LynkKeyInputMethod.app"

source "$ROOT/scripts/lib/args.sh"

DELAY_MS=50
DRY_RUN=0
YES=0
RECORD=0
RECORD_TAG=""
while (( $# )); do
  case "$1" in
    --delay) arg_int "$@"; DELAY_MS=$2; shift 2 ;;
    --record) RECORD=1; shift ;;
    --tag) arg_value "$@"; RECORD_TAG=$2; shift 2 ;;
    --yes) YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( DRY_RUN && YES )) && arg_conflict --dry-run --yes
(( DELAY_MS >= 1 )) || arg_missing "--delay phải từ 1 ms trở lên (typing/run.sh không nhận 0)"
(( RECORD && ! ${#RECORD_TAG} )) && arg_missing "--record cần --tag vX.Y.Z[-beta.N]"
[[ -z "$RECORD_TAG" ]] || (( RECORD )) || arg_missing "--tag chỉ đi với --record"
[[ -z "$RECORD_TAG" || "$RECORD_TAG" == v<->.<->.<-> || "$RECORD_TAG" == v<->.<->.<->-beta.<-> ]] \
  || arg_missing "--tag cần dạng vX.Y.Z[-beta.N]; nhận '$RECORD_TAG'"

TELEX=com.apple.inputmethod.VietnameseIM.VietnameseTelex
RAMP_S=15
MEMORY_LIMIT_MB=96 # D42
CORES=$(sysctl -n hw.ncpu)
KEYS="$("$TEXTS" --text std --print keys)"
EXPECT="$("$TEXTS" --text std --print expect)"
# group: source load apps…
PLAN=(
  "lynkkey idle safari chrome vscodefile"
  "telex idle safari chrome"
  "telex load safari chrome"
  "lynkkey load safari chrome vscodefile"
  "lynkkey load safari chrome vscodefile"
  "lynkkey idle safari chrome vscodefile"
)
CELL_COUNT=0
for g in $PLAN; do (( CELL_COUNT += ${#${=g}} - 2 )); done
# As load/run.sh: the pause plus ~15 ms per key, ~12 s more per app.
TOTAL_S=$(( CELL_COUNT * (${#KEYS} * (DELAY_MS + 15) / 1000 + 12) + 2 * RAMP_S ))
log_step "Đo dưới tải: ${#PLAN} nhóm, $CELL_COUNT ô, ${#KEYS} phím mỗi ô, nghỉ $DELAY_MS ms giữa hai phím"
log_detail "tải: $CORES tiến trình yes và memory_pressure -l warn, bật ở giữa lượt"
log_detail "ước tính: khoảng $(log_duration $TOTAL_S)"
if (( DRY_RUN || ! (YES || RECORD) )); then
  for g in $PLAN; do log_detail "$g"; done
  [[ -n "$RECORD_TAG" ]] && log_detail "sau lần chạy trọn (mã thoát 0): sẽ ghi số đo vào site/src/data/measurements.json cho $RECORD_TAG (record-measurements.sh)"
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  log_hint "Chạy này chiếm màn hình, đổi nguồn đầu vào và làm cả máy bận, nên chưa chạy gì."
  arg_missing "Chưa xác nhận: thêm --yes (hoặc --record --tag TAG, hoặc --dry-run để chỉ xem kế hoạch)"
fi

load_1m() { sysctl -n vm.loadavg | awk '{print $2}'; }
LOAD_NOW="$(load_1m)"
if (( LOAD_NOW >= CORES )); then
  log_warn "Máy đang bận: tải trung bình 1 phút là $LOAD_NOW trên $CORES nhân; nhóm \"idle\" đo máy như đang dùng, không phải mốc lúc rảnh."
else
  log_detail "tải trung bình 1 phút lúc bắt đầu: $LOAD_NOW trên $CORES nhân"
fi

INPUT_SOURCE="$(lynkkey_swift_tool input-source "$ROOT/scripts/lib/InputSource.swift")" || exit 2
(( ${${(f)"$("$INPUT_SOURCE" enabled "$TELEX")"}[(Ie)$TELEX]} )) \
  || log_die 2 "Nguồn $TELEX chưa được bật (script không tự bật, N4)."
ORIGINAL_SOURCE="$("$INPUT_SOURCE" current)"

OUT="$ROOT/build/load/heavy-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
# The measured build: the typing runs read the installed input method, so its commit is the one recorded.
{ bundle_commit "$INSTALLED_IM" || print -r -- "không có mã commit"; } > "$OUT/input-method-commit.txt"
SUMMARY="$OUT/summary.tsv"
STATS="$OUT/stats.tsv"
print -r -- $'group\tsource\tload\tapp\ttext_ok\tlate\tmismatch\tresync\tgap_lt10\tlag_p50_us\tlag_p99_us\treplace_p50_us\treplace_p99_us' > "$SUMMARY"
print -r -- $'stage\ttime\tload_1m\tmem_free\tdau_rss_kb' > "$STATS"

LOAD_PIDS=()
LEFT=()   # what the cleanup could not put back, named in the exit 6 message
start_load() {
  local i
  for i in {1..$CORES}; do yes > /dev/null & LOAD_PIDS+=($!); done
  memory_pressure -l warn > "$OUT/memory_pressure.log" 2>&1 & LOAD_PIDS+=($!)
  log_step "Đã bật tải, chờ $RAMP_S giây"
  # Fixed: the load average and the memory pressure need time to build up.
  sleep $RAMP_S
}
stop_load() {
  (( ${#LOAD_PIDS} )) || return 0
  local pid
  kill $LOAD_PIDS 2>/dev/null
  for pid in $LOAD_PIDS; do
    wait_until 3 process_gone $pid || LEFT+=("tiến trình tải $pid")
  done
  LOAD_PIDS=()
  log_step "Đã tắt tải"
}
stats() { # stage
  local pid rss="-"
  pid="$(pgrep -x LynkKeyInputMethod | head -1)"
  [[ -n "$pid" ]] && rss="$(ps -o rss= -p $pid | tr -d ' ')"
  print -r -- "$1"$'\t'"$(date +%T)"$'\t'"$(load_1m)"$'\t'"$(memory_pressure -Q 2>/dev/null | tail -1 | sed 's/.*: //')"$'\t'"$rss" >> "$STATS"
}
restore_source() {
  if [[ "$("$INPUT_SOURCE" current 2>/dev/null)" != "$ORIGINAL_SOURCE" ]]; then
    "$INPUT_SOURCE" select "$ORIGINAL_SOURCE" >/dev/null 2>&1 \
      && log_warn "Đã chọn lại nguồn lúc đầu ($ORIGINAL_SOURCE) bằng API" \
      || LEFT+=("nguồn đầu vào (đang chọn khác $ORIGINAL_SOURCE)")
  fi
}
# After the summary, on every way out: 6 wins over every other code.
exit_if_left() {
  (( ${#LEFT} )) || return 0
  (( ${LEFT_REPORTED:-0} )) || log_error "Chưa dọn xong, còn sót: ${(j:; :)LEFT}"
  LEFT_REPORTED=1
  exit 6
}
SUMMARY_PRINTED=0
# Once: at the end of the run, or in cleanup after ⌃C or a stop.
print_summary() {
  (( SUMMARY_PRINTED )) && return 0
  SUMMARY_PRINTED=1
  log_step "Tóm tắt ($SUMMARY)"
  column -t -s $'\t' "$SUMMARY"
  column -t -s $'\t' "$STATS"
  # D42 memory threshold, printed next to the highest reading, not judged (the time thresholds are
  # not judged here either). MB = KB / 1000, as the docs give these readings.
  local max_kb
  max_kb="$(awk -F'\t' 'NR > 1 && $5 ~ /^[0-9]+$/ && $5 > m { m = $5 } END { if (m) print m }' "$STATS")"
  [[ -n "$max_kb" ]] && log_detail "bộ nhớ tiến trình bộ gõ cao nhất: $(( max_kb / 1000 )) MB (ngưỡng D42: $MEMORY_LIMIT_MB MB)"
  log_detail "kết quả: $OUT"
}
cleanup() {
  stop_load
  restore_source
  print_summary
  exit_if_left
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Value of count $2 in perf-report output $1: perf-report prints a count only when it is above 0.
count() {
  local v
  v="$(metric "$1" "$2")"
  [[ $v == - ]] && print -r -- 0 || print -r -- "$v"
}
# Numbers of the groups 1..$1 that have no row with a text (text_ok other than none) in summary file $2.
groups_without_results() {
  awk -F'\t' -v n="$1" 'NR > 1 && $5 != "none" { seen[$1] = 1 } END { for (i = 1; i <= n; i++) if (!seen[i]) print i }' "$2"
}
has_text() { [[ -f "$1" ]] && grep -q '[^[:space:]]' "$1"; }

STATUS=0
index=0
loaded=0
PASS=0; WRONG=0; NO_RESULT=0; REF=0
for g in $PLAN; do
  (( index += 1 ))
  parts=(${=g}); src=$parts[1]; load=$parts[2]; apps=(${parts[3,-1]})
  if [[ $load == load && $loaded == 0 ]]; then start_load; loaded=1; fi
  if [[ $load == idle && $loaded == 1 ]]; then
    stop_load; loaded=0
    # Fixed: the same time the load was given to build up, for it to go away.
    sleep $RAMP_S
  fi
  dir="$OUT/$index-$src-$load"
  mkdir -p "$dir"
  args=(--delay $DELAY_MS --keys "$KEYS" --expect "$EXPECT" --out "$dir" --keep-source)
  [[ $src == telex ]] && args+=(--source $TELEX)
  log_step "Nhóm $index/${#PLAN}: $src, $load, ${(j: :)apps}"
  stats "$index-before"
  rc=0
  "$TYPING" $args --apps ${(j:,:)apps} > "$dir/typing.log" 2>&1 || rc=$?
  stats "$index-after"
  for app in $apps; do
    cell_state="$(head -1 "$dir/$app.status" 2>/dev/null)"
    # 0 and 1 of the typing run are results (ok, wrong); anything else is a cell with no result
    # (5: the text could not be read back; 2, 3, 4: the run stopped or was not prepared).
    if [[ $cell_state != (ok|wrong) ]]; then
      NO_RESULT=$(( NO_RESULT + 1 ))
      log_error "Nhóm $index, $app: không có kết quả (${cell_state:-chưa chạy tới}, mã thoát $rc của typing/run.sh); nhật ký: $dir/typing.log"
      row=($index $src $load $app none - - - - - - - -)
      print -r -- "${(pj:\t:)row}" >> "$SUMMARY"
      continue
    fi
    ok=0; [[ $cell_state == ok ]] && ok=1
    row=($index $src $load $app $ok - - - - - - - -)
    if [[ $src != lynkkey ]]; then
      # The control is compared with itself: its idle text is the reference for its
      # loaded text. Lynk Key's expected text is not the control's (Apple's Telex keeps
      # "mêting" where Lynk Key restores "meeting", D4). The reference is only a text that was read
      # back and is not blank.
      ref="$OUT/$src-$app.idle.txt"
      if [[ $load == idle ]]; then
        if has_text "$dir/$app.txt"; then
          cp "$dir/$app.txt" "$ref"; ok=ref; REF=$(( REF + 1 ))
          log_ok "$app: chữ lúc rảnh của $src, làm mốc"
        else
          ok=none; NO_RESULT=$(( NO_RESULT + 1 ))
          log_error "$app: chữ lúc rảnh của $src rỗng, không làm mốc được"
        fi
      elif ! has_text "$ref"; then
        ok=none; NO_RESULT=$(( NO_RESULT + 1 ))
        log_error "$app: không có mốc (chữ lúc rảnh của $src không đọc được): không so được chữ lúc tải"
      elif cmp -s "$dir/$app.txt" "$ref"; then
        ok=1; PASS=$(( PASS + 1 )); log_ok "$app: chữ giống lúc rảnh"
      else
        ok=0; WRONG=$(( WRONG + 1 )); log_error "$app: chữ khác lúc rảnh (so $dir/$app.txt với $ref)"
      fi
      row=($index $src $load $app $ok - - - - - - - -)
      print -r -- "${(pj:\t:)row}" >> "$SUMMARY"
      continue
    fi
    p="$dir/$app.perf.txt"
    # --app matches part of the bundle ID: vscodefile is VS Code.
    "$REPORT" --input "$dir/$app.perf.log" --app ${app%file} > "$p" 2>&1
    if [[ "$(metric "$p" gap_d_ge20ms)" == - ]]; then
      log_error "Nhóm $index, $app: nhật ký không có thời điểm phím (t_ns): $(grep '^timing: ' "$dir/$app.status" | sed 's/^timing: //')."
      log_hint "Nhật ký: $dir/$app.perf.log; số đo: $p. Bản Debug mới: scripts/dev/install-app.sh --debug, rồi chạy lại."
      STATUS=2
      break 2
    fi
    row=(
      $index $src $load $app $ok
      "$(sum "$(count "$p" count_late)" "$(count "$p" count_late_guess)" "$(count "$p" count_late_burst)" "$(count "$p" count_late_same)")"
      "$(count "$p" count_mismatch)"
      "$(sum "$(count "$p" count_resync)" "$(count "$p" count_resync_pass)")"
      "$(sum "$(metric "$p" gap_a_lt2ms)" "$(metric "$p" gap_b_2to10ms)")"
      "$(metric "$p" lag_us p50)" "$(metric "$p" lag_us p99)"
      "$(metric "$p" handle_replace_us p50)" "$(metric "$p" handle_replace_us p99)"
    )
    print -r -- "${(pj:\t:)row}" >> "$SUMMARY"
    if (( ok )); then PASS=$(( PASS + 1 )); log_ok "$app: đúng chữ"; else WRONG=$(( WRONG + 1 )); log_error "$app: sai chữ (xem $dir/$app.txt)"; fi
  done
  if (( rc > 1 && rc != 5 )); then
    tail -5 "$dir/typing.log" >&2
    log_error "Nhóm $index dừng (mã thoát $rc); nhật ký: $dir/typing.log"
    STATUS=$rc
    break
  fi
  # Fixed, as load/run.sh: typing/run.sh reads the log from a start time in whole seconds.
  sleep 1
done

if (( STATUS == 0 )); then
  empty=(${(f)"$(groups_without_results ${#PLAN} "$SUMMARY")"})
  if (( ${#empty} == ${#PLAN} )); then
    log_error "Không nhóm nào đo được: bảng tóm tắt không có dòng nào có chữ."
    log_hint "Nguyên nhân thường gặp: màn hình đang khoá hoặc không app nào nhận được phím gõ." "Xem $OUT/*/typing.log rồi chạy lại khi màn hình đang mở."
  elif (( ${#empty} )); then
    for n in $empty; do log_error "Nhóm $n không có dòng nào có chữ trong bảng tóm tắt (xem $OUT/$n-*/typing.log)"; done
  fi
  (( NO_RESULT || ${#empty} )) && STATUS=5
fi
# Wrong texts are the verdict: 1 unless the run stopped (a stop code stays) or only lacks results.
(( WRONG && (STATUS == 0 || STATUS == 5) )) && STATUS=1

stop_load
restore_source
print_summary

RECORDED=""
if (( RECORD )); then
  if (( STATUS == 0 )); then
    log_step "Ghi số đo cho $RECORD_TAG"
    if "$RECORDER" --evidence "$OUT" --tag "$RECORD_TAG" > "$OUT/record.log" 2>&1; then
      RECORDED="site/src/data/measurements.json cho $RECORD_TAG"
      log_ok "Đã ghi số đo vào site/src/data/measurements.json cho $RECORD_TAG"
    else
      grep -E '^(✗|    )' "$OUT/record.log" >&2
      log_error "Lần chạy trọn nhưng số đo chưa được ghi (xem lý do ở trên; nhật ký $OUT/record.log)."
      STATUS=1
    fi
  else
    log_warn "Lần chạy chưa trọn (mã thoát $STATUS): không ghi số đo cho $RECORD_TAG."
  fi
fi
log_facts "recorded: ${RECORDED:-no}" "input_method_commit: $(cat "$OUT/input-method-commit.txt")" \
  "evidence: $OUT (mỗi nhóm một thư mục: chữ đọc lại, log perf, <app>.status, typing.log; summary.tsv, stats.tsv, input-method-commit.txt)" \
  "pass: $PASS" "wrong: $WRONG" "no_result: $NO_RESULT" "control_reference: $REF"
if (( STATUS == 0 )); then log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
elif (( STATUS == 1 )); then log_error "Có ô sai chữ hoặc số đo chưa được ghi: $PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"; log_done "mã thoát 1"
else log_error "Chưa đủ kết quả (mã thoát $STATUS): $PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"; log_done "mã thoát $STATUS"; fi
exit_if_left
exit $STATUS
