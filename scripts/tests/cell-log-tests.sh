#!/bin/zsh
# Offline test of scripts/selftest/typing/CellLog.swift, the cut of a Debug Lynk Key's diagnostics log
# into scripts/selftest/typing/run.sh's cells, on hand-made `log show --style compact` lines.
# Side effects: builds
#
# Usage: scripts/tests/cell-log-tests.sh
#
# Cases: the cell before in the same second, by time and by a late timer drain; a record line
# twice, missing, or dropped by the ring; a timer drain before the end drain; the end drain not
# there yet, or with records still pending; a log started during the cell; no start drain, or one
# done after the first key; the input method restarted; another process's lines; `log show` stamps
# earlier than the request; a drain line that does not parse.
#
# Exit status: 0 every case passed; 1 at least one failed; 2 the tool did not build.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/swift-tool.sh
source $ROOT/scripts/lib/test.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

CELL_LOG=$(lynkkey_swift_tool cell-log $ROOT/scripts/selftest/typing/CellLog.swift) || exit 2
WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT

# One record line: pid time seq [kind]. Key and replace lines of one key share a seq.
rec() {
  local kind=${4:-key}
  case $kind in
    key) print -r -- "2026-01-01 10:00:$2 Df LynkKeyInputMethod[$1:1a] [lynkkey.test:perf] key kind=insert t_ns=1 app=com.google.Chrome seq=$3 handle_end_ns=1" ;;
    replace) print -r -- "2026-01-01 10:00:$2 Df LynkKeyInputMethod[$1:1a] [lynkkey.test:diag] replace kind=insert app=com.google.Chrome seq=$3" ;;
    tail) print -r -- "2026-01-01 10:00:$2 Df LynkKeyInputMethod[$1:1a] [lynkkey.test:perf] handle_tail key_seq=$(( $3 - 1 )) seq=$3 handle_last_stmt_ns=1 stored_ns=1" ;;
  esac
}
# One drain line: pid time trigger drain_index created dropped pending [stamp]. Time "SS.mmm"
# gives at_ns (the drain takes 1 ms); stamp, the line's wall-clock time, defaults to it: `log show`
# stamps can be off the shell's clock by a few ms, and the cut must not read them.
drain() {
  local -i at=$(( ${2%.*} * 1000 + 10#${2#*.} ))
  print -r -- "2026-01-01 10:00:${8:-$2} Df LynkKeyInputMethod[$1:2b] [lynkkey.test:perf] drain trigger=$3 drain_index=$4 at_ns=$(( at * 1000000 )) thread=main pending_at_start=0 last_append_ns=1 first_seq=-1 last_seq=-1 created=$5 written=$(( $5 - $6 - $7 )) dropped=$6 pending=$7 lock_contended=0 contended_delta=0 drain_ns=1000000 batch=0"
}

# The cell's times (uptime ns): start drain asked at 00.300, first key at 01.000, end drain asked
# at 05.000.
cut() { # reads the log from stdin; sets VERDICT and SEQS (seq of each record line kept)
  cat > $WORK/log
  $CELL_LOG cut 300000000 1000000000 5000000000 $WORK/status < $WORK/log > $WORK/out
  VERDICT=$(<$WORK/status)
  SEQS=$(grep -v ' drain trigger=' $WORK/out | sed -E 's/.* seq=([0-9]+).*/\1/' | tr '\n' ' ')
}
# The cell before: records 1–4 and its end drain, all in the second this cell starts.
previous_cell() {
  rec 100 00.010 1; rec 100 00.010 2; rec 100 00.011 3; rec 100 00.011 4
  drain 100 00.012 request 1 4 0 0
}
# This cell: start drain, records 5–8 (key 5, its replace line, tail 6, key 7, tail 8), end drain.
this_cell() {
  drain 100 00.320 request 2 4 0 0
  rec 100 01.100 5; rec 100 01.100 5 replace; rec 100 01.101 6 tail; rec 100 01.200 7; rec 100 01.201 8 tail
  drain 100 05.010 request 3 8 0 0
}

{ previous_cell; this_cell } | cut
expect_eq "ô trước trong cùng giây: chỉ lấy bản ghi của ô này" "$VERDICT|$SEQS" "ok records=4 drains=1 duplicates=0|5 5 6 7 8 "

{ rec 100 00.010 1; rec 100 00.011 2; drain 100 00.350 idle 1 2 0 0; this_cell } | cut
expect_eq "bản ghi của ô trước ghi sau giờ bắt đầu ô (lần xả theo giờ trễ)" "$VERDICT|$SEQS" "ok records=4 drains=1 duplicates=0|5 5 6 7 8 "

{ previous_cell; this_cell; rec 100 01.100 5 } | cut
expect_eq "một dòng bản ghi lặp: đếm một lần" "$VERDICT|$SEQS" "ok records=4 drains=1 duplicates=1|5 5 6 7 8 "

{ previous_cell; this_cell } | grep -v ' seq=7 ' | cut
expect_eq "thiếu một bản ghi: không có kết quả" "$VERDICT|$SEQS" "none log thiếu 1 bản ghi (cần 4, bị bỏ 0, thấy 3)|"

{ previous_cell; drain 100 00.320 request 2 4 0 0; rec 100 01.100 5; rec 100 01.101 6 tail; rec 100 01.201 8 tail
  drain 100 05.010 request 3 8 1 0 } | cut
expect_eq "vòng đệm bỏ một bản ghi: phân loại riêng" "$VERDICT" "dropped records=3 dropped=1 drains=1 duplicates=0"

{ previous_cell; drain 100 00.320 request 2 4 0 0; rec 100 01.100 5; rec 100 01.101 6 tail; rec 100 01.200 7
  rec 100 01.201 8 tail; drain 100 01.500 idle 3 8 0 0; drain 100 05.010 request 4 8 0 0 } | cut
expect_eq "lần xả theo giờ trước lần xả cuối ô (batch=0)" "$VERDICT|$SEQS" "ok records=4 drains=2 duplicates=0|5 6 7 8 "

{ previous_cell; this_cell } | grep -v '05.010' > $WORK/early
$CELL_LOG drained 5000000000 < $WORK/early; rc_early=$?
{ previous_cell; this_cell } > $WORK/late
$CELL_LOG drained 5000000000 < $WORK/late; rc_late=$?
cut < $WORK/early
expect_eq "lần xả cuối ô chưa tới: chờ tiếp, chưa cắt được" "$rc_early|$rc_late|$VERDICT" "1|0|none không thấy dòng drain trigger=request sau yêu cầu xả cuối ô"

{ previous_cell; drain 100 00.320 request 2 4 0 0; rec 100 01.100 5; drain 100 05.010 request 3 8 0 3 } | cut
expect_eq "lần xả cuối ô còn bản ghi chưa ghi" "$VERDICT" "none lần xả cuối ô còn 3 bản ghi chưa ghi"

{ rec 100 01.100 1; rec 100 01.101 2 tail; drain 100 01.400 idle 1 2 0 0; drain 100 05.010 request 2 2 0 0 } | cut
expect_eq "nhật ký bắt đầu trong ô, không có lần xả đầu ô: tính từ bản ghi 1" "$VERDICT|$SEQS" "ok records=2 drains=2 duplicates=0|1 2 "

{ rec 100 01.100 9; drain 100 05.010 request 6 9 0 0 } | cut
expect_eq "không có lần xả đầu ô, nhật ký đã chạy từ trước" "$VERDICT" "none không có mốc đầu ô (không thấy lần xả theo yêu cầu đầu ô)"

{ previous_cell; rec 100 01.100 5; drain 100 01.150 request 2 5 0 0; rec 100 01.200 6; drain 100 05.010 request 3 6 0 0 } | cut
expect_eq "lần xả đầu ô chạy sau phím đầu: không dùng làm mốc" "$VERDICT" "none không có mốc đầu ô (không thấy lần xả theo yêu cầu đầu ô)"

{ previous_cell; drain 100 00.320 request 2 4 0 0; rec 200 01.100 1; drain 200 01.400 idle 1 1 0 0
  drain 200 05.010 request 2 1 0 0 } | cut
expect_eq "bộ gõ đổi tiến trình trong ô" "$VERDICT" "none bộ gõ đổi tiến trình trong ô (pid 100 rồi 200)"

{ previous_cell; drain 100 00.320 request 2 4 0 0 00.290; rec 100 01.100 5; rec 100 01.100 5 replace
  rec 100 01.101 6 tail; rec 100 01.200 7; rec 100 01.201 8 tail; drain 100 05.010 request 3 8 0 0 04.995 } | cut
expect_eq "giờ ghi trên dòng drain sớm hơn giờ gửi yêu cầu: vẫn nhận theo at_ns" "$VERDICT|$SEQS" "ok records=4 drains=1 duplicates=0|5 5 6 7 8 "

{ previous_cell; this_cell; rec 300 01.150 6; rec 300 01.150 7; drain 300 01.500 idle 9 7 0 0 } | cut
expect_eq "dòng của tiến trình khác trong cùng cửa sổ: bỏ qua" "$VERDICT|$SEQS" "ok records=4 drains=1 duplicates=0|5 5 6 7 8 "

{ previous_cell; this_cell; drain 100 01.500 idle 3 8 0 0 | sed 's/ created=8 / created=x /' } | cut
expect_eq "dòng drain sai dạng của tiến trình trong ô: không có kết quả" "${VERDICT%%,*}|$SEQS" "none nhật ký có 1 dòng sai dạng|"

test_done
