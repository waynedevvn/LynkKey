#!/bin/zsh
# Offline test of typing_log_window in scripts/selftest/typing/typing-common.sh, the cut of the
# input method's log stream into one cell, on hand-made `log stream --style compact` lines.
# Side effects: none
#
# Usage: scripts/tests/typing-common-tests.sh
#
# Cases: the lines before the byte offset are left out; a line before the start second is left
# out; only the asked categories; the header line of `log show`; a line cut at the offset; another
# subsystem's line and the stream's own lines are left out.
#
# Exit status: 0 every case passed; 1 at least one failed.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/test.sh
source $ROOT/scripts/selftest/typing/typing-common.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT
LOG=$WORK/im.log
line() { print -r -- "2026-01-01 10:00:$1 Df LynkKeyInputMethod[1:1a] [lynkkey.test:$2] $3"; }
{
  print -r -- 'Filtering the log data using "subsystem == "lynkkey.test""'
  print -r -- "Timestamp               Ty Process[PID:TID]"
  line 01.000 perf "key seq=1"
} > $LOG
FROM=$(stat -f %z $LOG)
{
  line 01.500 perf "key seq=2"
  line 02.000 diag "replace seq=3"
  line 02.100 settings "event=underline-on"
  print -r -- "2026-01-01 10:00:02.200 Df logger[9:9] lynkkey-typing-log-ready-1-1"
  line 02.300 perf "key seq=4"
} >> $LOG

window() { typing_log_window $LOG "$@" | tail -n +2 | awk '{print $NF}' | tr '\n' ' '; }
expect_eq "dòng đầu là tiêu đề của log show" "$(typing_log_window $LOG $FROM '2026-01-01 10:00:00' perf | head -1)" "Timestamp               Ty Process[PID:TID]"
expect_eq "chỉ dòng sau vị trí byte của ô" "$(window $FROM '2026-01-01 10:00:00' perf diag)" "seq=2 seq=3 seq=4 "
expect_eq "bỏ dòng trước giây bắt đầu" "$(window $FROM '2026-01-01 10:00:02' perf diag)" "seq=3 seq=4 "
expect_eq "chỉ loại được hỏi" "$(window $FROM '2026-01-01 10:00:00' settings)" "event=underline-on "
expect_eq "cả file khi vị trí là 0" "$(window 0 '2026-01-01 10:00:00' perf)" "seq=1 seq=2 seq=4 "
expect_eq "dòng bị cắt ở vị trí byte thì bỏ" "$(window $(( FROM + 5 )) '2026-01-01 10:00:00' perf diag)" "seq=3 seq=4 "

test_done
