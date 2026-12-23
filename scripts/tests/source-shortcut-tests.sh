#!/bin/zsh
# Offline test of scripts/lib/source-shortcut.sh: the shortcut read from hand-made settings, and the
# presses with stand-ins for the input source tool and the key sender (no key, no source change).
# Side effects: none
#
# Usage: scripts/tests/source-shortcut-tests.sh
#
# Cases: the modifiers of the shortcut; a shortcut that is off, missing or in no file; nothing sent
# when the source is already current; one press per source until the wanted one; a sender that
# fails; a source that never comes up; a shortcut that is off.
#
# Exit status: 0 every case passed; 1 at least one failed.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/test.sh
source $ROOT/scripts/lib/wait.sh
source $ROOT/scripts/lib/source-shortcut.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT
hot_key() { # file enabled key modifiers
  print -r -- "<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>AppleSymbolicHotKeys</key><dict><key>61</key><dict><key>enabled</key><$2/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>$3</integer><integer>$4</integer></array><key>type</key><string>standard</string></dict></dict></dict></dict></plist>" > $WORK/$1
}

log_step "Đọc phím tắt"
hot_key ctrl.plist true 49 262144
hot_key all.plist true 50 1966080
hot_key off.plist false 49 262144
print -r -- '<?xml version="1.0"?><plist version="1.0"><dict/></plist>' > $WORK/none.plist
expect_eq "một phím bổ trợ" "$(next_source_keys $WORK/ctrl.plist)" "{ctrl+kc:49}"
expect_eq "đủ bốn phím bổ trợ" "$(next_source_keys $WORK/all.plist)" "{shift+ctrl+opt+cmd+kc:50}"
expect_status "phím tắt đang tắt" 1 next_source_keys $WORK/off.plist
expect_status "không có phím tắt trong cài đặt" 1 next_source_keys $WORK/none.plist
expect_status "không có file cài đặt" 1 next_source_keys $WORK/missing.plist

log_step "Chuyển nguồn"
# Three sources in a ring: `current` prints the one in $WORK/current, each press moves to the next.
print -r -- "#!/bin/zsh
cat $WORK/current" > $WORK/input-source
chmod +x $WORK/input-source
INPUT_SOURCE=$WORK/input-source
next_source_keys() { print -r -- "{ctrl+kc:49}"; }
press() { # keys
  local -A next=(us telex telex lynkkey lynkkey us)
  print -r -- "$1" >> $WORK/sent
  print -r -- $next[$(<$WORK/current)] > $WORK/current
}
begin() { print -r -- $1 > $WORK/current; : > $WORK/sent; }
presses() { wc -l < $WORK/sent | tr -d ' '; }
begin lynkkey
expect_status "nguồn đã đúng" 0 switch_to_source lynkkey press
expect_eq "nguồn đã đúng thì không gửi phím" "$(presses)" 0
begin us
expect_status "tới nguồn cách hai lần nhấn" 0 switch_to_source lynkkey press
expect_eq "nhấn đúng hai lần" "$(presses) $(<$WORK/current)" "2 lynkkey"
expect_eq "gửi đúng phím tắt" "$(head -1 $WORK/sent)" "{ctrl+kc:49}"
begin us
expect_status "không gửi được phím" 2 switch_to_source lynkkey false
expect_status "nguồn không có trong vòng" 3 switch_to_source other press
expect_eq "dừng sau 10 lần nhấn" "$(presses)" 10
next_source_keys() { return 1; }
begin us
expect_status "phím tắt đang tắt thì không nhấn" 1 switch_to_source lynkkey press
expect_eq "không gửi phím nào khi phím tắt đang tắt" "$(presses)" 0

test_done
