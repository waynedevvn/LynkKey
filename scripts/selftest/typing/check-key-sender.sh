#!/bin/zsh
# Checks that the key sender of the typing self test posts what a keyboard sends: one fixed burst
# with capitals, shortcuts and keys that need Fn, recorded where apps receive it and kept from
# every app (KeyEventRecorder.swift), then checked event by event.
# Side effects: builds, takes the screen
#
# Usage: scripts/selftest/typing/check-key-sender.sh --yes
#   --yes   run the check. Without it the script prints what it would do and exits 2: its keys go to
#           the whole session, so the Mac must not be in use meanwhile.
#
# Checked: each key goes down and comes up before the next one goes down; every modifier is its own
# flagsChanged press before its key and release after it, in reverse order; the key carries the
# flags of the modifiers held, plus Fn (and the numeric pad for an arrow) where a keyboard sets
# them; time stamps only go forward; the keys go down in the order of the burst, 80 ms apart
# (±3 ms); every line has the recorder's 11 fields, one non-zero source PID (key-sender's), source
# state ID 1 and flag halves that add up to the flags. The recorder takes the events before any
# app: if it cannot (no Accessibility permission) nothing is posted. It still counts as taking the
# screen: the keys are posted to the whole session. Events: build/key-sender-check/events.tsv
# (git-ignored).
#
# Exit status: 0 every check passed; 1 a check failed; 2 a bad call (no --yes, an unknown flag),
# a tool that did not build or a recorder that could not start.
set -euo pipefail
ROOT=${0:A:h:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/args.sh
source $ROOT/scripts/lib/swift-tool.sh
YES=0
while (( $# )); do
  case $1 in
    --yes)     YES=1; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown $1 ;;
  esac
done
if (( ! YES )); then
  log_step "Sẽ gửi một chuỗi phím cố định tới cả phiên và ghi lại (người dùng máy không dùng được máy trong lúc chạy)"
  log_detail "chưa gửi gì"
  arg_missing "Cần --yes để chạy"
fi

HERE=$ROOT/scripts/selftest/typing
SENDER=$(lynkkey_swift_tool key-sender $ROOT/scripts/lib/KeySender.swift) || exit 2
RECORDER=$(lynkkey_swift_tool key-event-recorder $HERE/KeyEventRecorder.swift) || exit 2
OUT=$ROOT/build/key-sender-check
mkdir -p $OUT

# Keys and the key codes expected to go down, in order: A b ⌘Z c ⌥⌫ ⌘⇧Z Esc Home ← e.
KEYS='Ab{cmd+z}c{opt+delete}{cmd+shift+z}{esc}{home}←e'
EXPECTED_CODES='0 11 6 8 51 6 53 115 123 14'
DELAY_MS=80

log_step "Ghi sự kiện của key-sender (phím không tới app nào)"
if ! $RECORDER --out $OUT/events.tsv -- $SENDER --keys $KEYS --delay $DELAY_MS 2>$OUT/recorder.err; then
  log_error "Không ghi được sự kiện: $(<$OUT/recorder.err)"
  log_facts "evidence: $OUT" "exit: 2"
  log_done "Không chạy được"
  exit 2
fi

# Modifier key codes (left and right) and their device-independent flags (CGEventFlags).
problems=$(awk -F'\t' -v expected="$EXPECTED_CODES" -v delay=$DELAY_MS '
  BEGIN {
    split("54 55 56 60 58 61 59 62", codes, " ")
    split("1048576 1048576 131072 131072 524288 524288 262144 262144", masks, " ")
    for (i in codes) mask[codes[i]] = masks[i]
    held = 0; key = ""; n = 0; lastTs = 0; lastDown = 0
  }
  function hex(s,   v, i, d) {
    v = 0; s = tolower(substr(s, 3))
    for (i = 1; i <= length(s); i++) { d = index("0123456789abcdef", substr(s, i, 1)) - 1; v = v * 16 + d }
    return v
  }
  function has(f, m) { return int(f / m) % 2 }
  {
    type = $1; code = $2; flags = hex($3); ts = $4
    if (NF != 11) print "line " NR " has " NF " fields, the recorder writes 11"
    if ($7 == 0 || (sender != "" && $7 != sender)) print "line " NR " source PID " $7 ", the other events " sender
    if (sender == "") sender = $7
    if ($8 != 1) print "line " NR " source state ID " $8 ", key-sender posts from the HID system state (1)"
    if (flags != hex($10) + hex($11)) print "line " NR " flag halves do not add up to the flags"
    if (lastTs && ts < lastTs) print "time stamp goes back at line " NR
    lastTs = ts
    if (type == "flags") {
      if (!(code in mask)) { print "flagsChanged for key code " code ", not a modifier"; next }
      m = mask[code]
      if (has(flags, m)) {
        if (has(held, m)) print "modifier " code " pressed twice"
        if (key != "") print "modifier " code " pressed while key " key " is down"
        held += m
      } else {
        if (!has(held, m)) print "modifier " code " released but not down"
        if (key != "") print "modifier " code " released while key " key " is down"
        held -= m
      }
      next
    }
    modifierFlags = 0
    for (c in mask) if (has(flags, mask[c]) && !seen[mask[c]]++) modifierFlags += mask[c]
    delete seen
    if (modifierFlags != held) print "key " code " (" type ") carries modifier flags " modifierFlags ", held " held
    if (type == "down") {
      if (key != "") print "key " code " down while key " key " is down"
      key = code; downs[++n] = code
      fn = has(flags, 8388608); pad = has(flags, 2097152)
      needsFn = (code == 115 || code == 119 || code == 116 || code == 121 || code == 117 || (code >= 123 && code <= 126))
      if (fn != needsFn) print "key " code " Fn flag " fn ", a keyboard sets " needsFn
      if (pad != (code >= 123 && code <= 126)) print "key " code " numeric pad flag " pad
      if (lastDown) { gap = (ts - lastDown) / 1000000; if (gap < delay - 3 || gap > delay + 3) printf "gap before key %s %.1f ms, asked %d\n", code, gap, delay }
      lastDown = ts
    } else {
      if (key != code) print "key " code " up, but the key down is " key
      key = ""
    }
  }
  END {
    if (key != "") print "key " key " still down at the end"
    if (held) print "modifiers still down at the end"
    got = ""; for (i = 1; i <= n; i++) got = got (i > 1 ? " " : "") downs[i]
    if (got != expected) print "keys went down as " got ", expected " expected
  }' $OUT/events.tsv)

events=$(wc -l < $OUT/events.tsv | tr -d ' ')
if [[ -z $problems ]]; then
  log_ok "$events sự kiện đúng thứ tự, cờ và nhịp của bàn phím"
  log_facts "events: $events" "evidence: $OUT/events.tsv" "exit: 0"
  log_done "Đạt"
  exit 0
fi
log_error "Chuỗi sự kiện khác bàn phím thật:"
print -r -- $problems | while IFS= read -r line; do log_hint $line; done
log_facts "events: $events" "evidence: $OUT/events.tsv" "exit: 1"
log_done "Không đạt"
exit 1
