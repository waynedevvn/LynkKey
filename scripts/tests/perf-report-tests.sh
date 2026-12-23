#!/bin/zsh
# Offline test of scripts/perf/PerfReport.swift and scripts/perf/perf-report.sh, the per-app
# timing report of a Debug Lynk Key, on hand-made `log show --style compact` lines.
# Side effects: builds
#
# Usage: scripts/tests/perf-report-tests.sh
#
# Cases: p50/p99 by nearest rank; a negative duration left out; the ⌫ wait taken out of the key's
# time; D20 reads and diffs; --app on part of a bundle ID in any case; --pool with gaps kept per
# app; a gap over 1 s skipped while every bucket still prints; gaps of mismatch and resync keys;
# lag behind the key event; drain, handle_tail and event lines; a log with no measurement; a
# wrong argument.
#
# Exit status: 0 every case passed; 1 at least one failed; 2 the tool did not build.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/swift-tool.sh
source $ROOT/scripts/lib/test.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

TOOL=$(lynkkey_swift_tool perf-report $ROOT/scripts/perf/PerfReport.swift) || exit 2
WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT

# One key line: app kind [field=value...].
key() { print -r -- "2026-01-01 10:00:00.000 Df LynkKeyInputMethod[100:1a] [lynkkey.test:perf] key kind=$2 app=$1 ${(j: :)@[3,-1]}" }
# One line of another kind: the message after the process and category.
other() { print -r -- "2026-01-01 10:00:00.000 Df LynkKeyInputMethod[100:2b] [lynkkey.test:perf] $*" }

# Reads the log from stdin and runs the tool with "$@"; sets REPORT.
report() { REPORT=$("$TOOL" "$@") }
# The row of METRIC in GROUP of REPORT, without the metric's name and padding; "" when absent.
row() {
  setopt localoptions extendedglob
  local group=$1 metric=$2 line current=""
  for line in "${(@f)REPORT}"; do
    if [[ $line != "  "* ]]; then current=$line; continue; fi
    [[ $current == $group && ${${line#  }%% *} == $metric ]] && { print -r -- ${${line#  $metric}##[[:space:]]#}; return; }
  done
}

for i in {1..100}; do key com.apple.Safari replace handle_ns=$(( i * 1000 )); done | report
expect_eq "p50 và p99 theo hạng gần nhất" "$(row com.apple.Safari handle_us)" "n=100     p50=50.0       p99=99.0       max=100.0"
expect_eq "phím thay chữ có handle_replace_us" "$(row com.apple.Safari handle_replace_us)" "n=100     p50=50.0       p99=99.0       max=100.0"
expect_eq "số phím theo kind" "$(row com.apple.Safari count_replace)" "100"

{ key A insert sel_ns=-1 ins_ns=3000; key A insert sel_ns=2000 } | report
expect_eq "thời gian âm (chưa đo) không vào mẫu" "$(row A selectedRange_us)" "n=1       p50=2.0        p99=2.0        max=2.0"
expect_eq "insertText_us chỉ có ở phím đã đo" "$(row A insertText_us)" "n=1       p50=3.0        p99=3.0        max=3.0"

key A replace handle_ns=10000 bksp=applied bksp_asks=3 bksp_wait_ns=4000 | report
expect_eq "thời gian phím không tính lúc chờ ⌫" "$(row A handle_nowait_us)" "n=1       p50=6.0        p99=6.0        max=6.0"
expect_eq "phím đã chờ ⌫ được đếm" "$(row A bksp_applied)" "1"
expect_eq "số lần hỏi khi chờ ⌫" "$(row A bksp_asks)" "n=1       p50=3.0        p99=3.0        max=3.0"

{ key A seed handle_ns=5000 typed_read=mark seeded=1 diff=1 read_ns=700; key A insert typed_read=none diff=2 } | report
expect_eq "lần đọc của D20 theo loại và seed" "$(row A typed_read_mark_seeded1)|$(row A typed_read_none_seeded)" "1|"
expect_eq "diff chỉ đếm 0 và 1" "$(row A diff_1)|$(row A diff_2)" "1|"
expect_eq "phím seed có handle_seed_us và attributedSubstring_us" "$(row A handle_seed_us)|$(row A attributedSubstring_us)" "n=1       p50=5.0        p99=5.0        max=5.0|n=1       p50=0.7        p99=0.7        max=0.7"

{ key com.apple.Safari insert; key com.google.Chrome insert; other "event name=activate app=com.google.Chrome" } | report --app SAFARI
expect_eq "--app khớp một phần bundle ID, không phân biệt hoa thường" "$(row com.apple.Safari count_insert)|$(row com.google.Chrome count_insert)|$(row com.google.Chrome event_activate)" "1||"

{ key A insert t_ns=0; key B insert t_ns=1000000; key A insert t_ns=5000000; key B insert t_ns=6000000 } | report --pool
expect_eq "--pool gộp app vào nhóm all" "$(row all count_insert)|$(row A count_insert)" "4|"
expect_eq "--pool vẫn tính khoảng cách giữa các phím của cùng một app" "$(row all gap_a_lt2ms)|$(row all gap_b_2to10ms)" "0|2"

{ key A insert t_ns=0; key A insert t_ns=2000000000 } | report
expect_eq "khoảng cách quá 1 giây bị bỏ, mọi ngăn vẫn in số 0" "$(row A gap_a_lt2ms)|$(row A gap_d_ge20ms)|$(row A evgap_d_ge20ms)|$(row A gap_ge10_resync)" "0|0|0|0"

{ key A insert t_ns=0; key A mismatch t_ns=3000000; key A resync_pass t_ns=18000000 } | report
expect_eq "phím lệch và phím đồng bộ lại theo khoảng cách" "$(row A gap_lt10_mismatch)|$(row A gap_ge10_resync)|$(row A gap_c_10to20ms)" "1|1|1"

{ key A insert t_ns=10000000 ev_ns=9000000; key A insert t_ns=30000000 ev_ns=12000000; key A insert t_ns=40000000 ev_ns=0 } | report
expect_eq "độ trễ sau sự kiện phím; ev_ns bằng 0 không tính" "$(row A lag_us)" "n=2       p50=1000.0     p99=18000.0    max=18000.0"
expect_eq "khoảng cách theo giờ của sự kiện phím" "$(row A evgap_b_2to10ms)" "1"

{ key com.apple.Safari insert; other "drain trigger=idle drain_index=1 at_ns=1 created=3 dropped=0 pending=0 contended_delta=2 drain_ns=1500000 batch=3"; other "handle_tail key_seq=1 seq=2"; other "event name=activate app=com.apple.Safari" } | report --app chrome
expect_eq "nhóm diagnostics không lọc theo --app" "$(row diagnostics drain_count)|$(row diagnostics drain_trigger_idle)|$(row diagnostics drain_contended_delta_sum)|$(row diagnostics handle_tail_count)" "1|1|2|1"
expect_eq "thời gian một lần xả" "$(row diagnostics drain_us)" "n=1       p50=1500.0     p99=1500.0     max=1500.0"
expect_eq "sự kiện của app khác --app bị bỏ" "$(row com.apple.Safari event_activate)" ""

other "event name=activate app=com.apple.Safari" | report
expect_eq "sự kiện theo app" "$(row com.apple.Safari event_activate)" "1"

print -r -- "2026-01-01 10:00:00.000 Df LynkKeyInputMethod[100:1a] [lynkkey.test:perf] something else" > $WORK/none.log
report < $WORK/none.log
expect_eq "nhật ký không có số đo: công cụ không in gì" "$REPORT" ""
expect_status "perf-report.sh trên nhật ký không có số đo: cảnh báo, mã thoát 0" 0 $ROOT/scripts/perf/perf-report.sh --input $WORK/none.log
key com.apple.Safari insert > $WORK/one.log
expect_eq "perf-report.sh in tiêu đề rồi số đo" "$($ROOT/scripts/perf/perf-report.sh --input $WORK/one.log 2>/dev/null | grep -c -e '^Subsystem:' -e '^com.apple.Safari$' -e 'count_insert')" "3"
expect_status "tham số lạ: mã thoát 2" 2 $TOOL --bogus

test_done
