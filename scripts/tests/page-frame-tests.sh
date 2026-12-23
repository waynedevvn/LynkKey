#!/bin/zsh
# Offline test of scripts/lib/page-frame.sh: the frame of the local pages that scripts type into.
# Side effects: none
#
# Usage: scripts/tests/page-frame-tests.sh
#
# Cases: texts from the command line are escaped in the title, the header and the expected line; the
# head markup is taken as it is; no expected text gives no line; the frame holds the icon, loads no
# file, runs no script and has nothing before the field that takes the focus.
#
# Exit status: 0 every case passed; 1 at least one failed.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/test.sh
source $ROOT/scripts/lib/page-frame.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

has() { [[ "$1" == *"$2"* ]] && print yes || print no; }

expect_eq "thoát ký tự HTML" "$(html_text 'a < b && c > d')" 'a &lt; b &amp;&amp; c &gt; d'
expect_eq "giữ nguyên dấu tiếng Việt và dấu gạch chéo ngược" "$(html_text 'tiếng Việt \n')" 'tiếng Việt \n'

page="$(page_open 'T<1>' 'Ô & nhập' 'x<y' '<link rel="x">')"
expect_eq "tiêu đề trang" "$(has "$page" '<title>T&lt;1&gt;</title>')" yes
expect_eq "tên ô" "$(has "$page" '<b>Ô &amp; nhập</b>x&lt;y</p>')" yes
expect_eq "phần head giữ nguyên" "$(has "$page" '<link rel="x">')" yes

page="$(page_open T K)"
expect_eq "có biểu tượng" "$(has "$page" '<path id="key"')" yes
expect_eq "không script, không nạp file, không gì trước ô nhận focus" \
  "$(print -r -- "$page" | grep -ciE '<script|<link|<img|src=|href=|<a |<button|<input|tabindex|@import|url\((ht|f)')" 0

expect_eq "có dòng chữ cần ra" "$(page_close '<b>')" \
  '<footer><span>Chữ cần ra</span><b>&lt;b&gt;</b></footer>'
expect_eq "không đáp án thì không có dòng đó" "$(page_close "")" ""

test_done
