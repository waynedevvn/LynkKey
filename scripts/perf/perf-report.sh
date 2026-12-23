#!/bin/zsh
# Prints per-app timing of the input method from the unified log.
# Side effects: builds
# Asks selectedRange on each replacing key (N3, D11): p50/p99 of `selectedRange()`, `insertText`, `attributedSubstring` (D20), and the whole
# `handle`, plus event counts.
#
# Debug builds only (Release logs nothing per key, D8). The input method logs one line
# per key only while the global defaults key LynkKeyPerfLog
# is set (`defaults write -g LynkKeyPerfLog -bool true`, then `defaults delete -g LynkKeyPerfLog`
# when done; it applies to text fields opened after it is set), category "perf": event
# kind, durations in ns and the client app's bundle ID. Never the text typed (D8).
# A worker writes the lines once keys pause for 200 ms or its ring is half full, on
# deactivation, or at once on `notifyutil -p <input method bundle ID>.diagnosticDrain`.
# Each batch ends with a `drain` line, and each key handled also gives a `handle_tail` line.
# Group "diagnostics" (whole process, whatever --app says; only when such lines are there):
# drain_count, drain_trigger_<idle|half_full|deactivate|quit|request> (counts),
# drain_batch (records per drain), drain_us (time of a drain's take, format and os_log),
# drain_contended_delta_sum (waits of the key path for the ring's lock) and
# handle_tail_count.
# D20 reads are also counted as typed_read_<mark|letter>_seeded<0|1>, and diff_<0|1> counts the
# keys of a seeded word whose result differs from an engine that never read the text.
# N3 "Ngoại lệ sau ⌫ chưa áp": a key that waited for the ⌫ before it carries bksp=applied|timeout,
# bksp_asks and bksp_wait_ns (included in handle_ns). Rows: bksp_<applied|timeout> (counts),
# bksp_asks, bksp_wait_us, and handle_nowait_us (handle_ns minus bksp_wait_ns, every key: D42
# with and without the wait).
#
# Gaps between keys (app under load). Each key line carries t_ns (CLOCK_UPTIME_RAW when
# the input method's handle started: the key reached the input method) and ev_ns (the
# event's own timestamp, same clock: when the key event was made, 0 if unknown). Per app:
#   gap_<a_lt2ms|b_2to10ms|c_10to20ms|d_ge20ms>   keys by t_ns gap to the app's previous
#                                                  key line (gaps over 1 s are skipped:
#                                                  another run, or a pause in typing)
#   evgap_<same buckets>                           the same with ev_ns: how the keys were
#                                                  sent. Even evgap with bunched gap = the
#                                                  app held keys back and let them go together
#   gap_<lt10|ge10>_<mismatch|resync>              mismatch and resync/resync_pass keys by
#                                                  their t_ns gap (under/over 10 ms)
#   lag_us                                         t_ns - ev_ns, p50/p99/max
# Mouse clicks and shortcuts (⌘A ⌘C…) are key lines too (kind reset/commit) and count in
# the gaps. Lines without these fields give no gap rows.
#
# Usage: scripts/perf/perf-report.sh [--last SPAN] [--app FILTER] [--input FILE] [--pool]
#   (no arguments)         last 1 hour, all apps
#   --last SPAN            any `log show --last` value
#   --app FILTER           bundle ID or part of it, any case
#                          (safari, com.apple.Safari, chrome, com.google.Chrome)
#   --input FILE           parse saved `log show --style compact` output
#   --pool                 one group named "all" for every app:
#                          times of several apps or cells taken as one sample;
#                          gaps stay per app. The caller removes duplicate lines
#                          of concatenated logs (scripts/release/record-measurements.sh)
#   -h, --help             print this text
# Flags come in any order.
# Exit status: 0 a report or "no data"; 1 the log or the tool failed; 2 a bad call (unknown
# argument, a flag without its value, an --input file that cannot be read).
#
# Subsystem = the input method's bundle ID, read from the installed bundle; override with
# LYNKKEY_IM_BUNDLE_ID.
set -euo pipefail

source "${0:A:h:h}/lib/log.sh"
source "${0:A:h:h}/lib/args.sh"
source "${0:A:h:h}/lib/swift-tool.sh"

LAST="1h"
APP_FILTER=""
INPUT=""
POOL=0
while (( $# )); do
  case $1 in
    --last)    arg_value "$@"; LAST=$2; shift 2 ;;
    --app)     arg_value "$@"; APP_FILTER=$2; shift 2 ;;
    --input)   arg_value "$@"; INPUT=$2; shift 2 ;;
    --pool)    POOL=1; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done

[[ -z $INPUT || -r $INPUT ]] || arg_missing "Không đọc được file --input: $INPUT"

INSTALLED_PLIST="$HOME/Library/Input Methods/LynkKeyInputMethod.app/Contents/Info.plist"
SUBSYSTEM="${LYNKKEY_IM_BUNDLE_ID:-}"
if [[ -z "$SUBSYSTEM" && -f "$INSTALLED_PLIST" ]]; then
  SUBSYSTEM="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INSTALLED_PLIST" 2>/dev/null || true)"
fi
SUBSYSTEM="${SUBSYSTEM:-com.waynedevvn.lynkkey.inputmethod.LynkKey}"

read_log() {
  if [[ -n "$INPUT" ]]; then
    cat "$INPUT"
  else
    /usr/bin/log show --last "$LAST" --style compact \
      --predicate "subsystem == \"$SUBSYSTEM\" AND category == \"perf\""
  fi
}

REPORT_TOOL="$(lynkkey_swift_tool perf-report "${0:A:h}/PerfReport.swift")" || exit 1
report_args=(${APP_FILTER:+--app} ${APP_FILTER:+"$APP_FILTER"})
(( POOL )) && report_args+=(--pool)
BODY="$(read_log | "$REPORT_TOOL" "${report_args[@]}")" || log_die 1 "perf-report không đọc được nhật ký."

if [[ -z "$BODY" ]]; then
  if [[ -n "$INPUT" ]]; then
    source_text="file $INPUT"
  else
    source_text="nhật ký của $SUBSYSTEM, --last $LAST"
  fi
  log_warn "Không có số đo nào trong $source_text${APP_FILTER:+, app $APP_FILTER}."
  if [[ -n "$INPUT" ]]; then
    log_hint "File phải là đầu ra của \`log show --style compact\` với các dòng \"key kind=…\" của bộ gõ bản Debug (D8)."
  else
    log_hint "Chỉ bộ gõ bản Debug ghi nhật ký từng phím (D8), và chỉ khi có gõ trong khoảng thời gian này."
  fi
  if [[ -n "$APP_FILTER" ]]; then
    others="$(read_log | grep -o 'app=[^ ]*' | sort -u | sed 's/^app=//')" || true
    if [[ -n "$others" ]]; then
      log_hint "--app so khớp một phần bundle ID (không phân biệt hoa thường), không nhận PID."
      log_step "Các app có số đo trong nguồn này"
      print -r -- "$others" | while IFS= read -r a; do log_detail "$a"; done
    fi
  fi
  log_done "không có dữ liệu"
  exit 0
fi

echo "Subsystem: $SUBSYSTEM   Khoảng: ${INPUT:-log show --last $LAST}"
echo "Đơn vị: µs. p50/p99 theo hạng gần nhất (nearest rank). n = số mẫu."
print -r -- "$BODY"
log_done "Đã in số đo"
