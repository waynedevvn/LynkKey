# Part of typing/run.sh, sourced by it, never run alone: selecting the input source, the frontmost-app guard, sending keys, reading text back.
# Side effects: as typing/run.sh, which sources it

# Selects Lynk Key and checks it is the current source; stops the run (status 4) if not. Prints nothing
# on stdout: it runs inside the command substitution that collects an app's text.
select_lynkkey() {
  stopped && return 1
  # --underline: the input method reads $FORCE_KEY when it is activated. A field already in front
  # with Lynk Key (an online document's tab opened before the run) gets no activation, and the run
  # types in place: leave Lynk Key for U.S., then come back, both with the system's shortcut. Leaving
  # through the API is not enough: Chrome sent no activation on the way back in.
  if [[ $UNDERLINE == 1 && -z "$SOURCE_ID" ]] && is_current_source "$LYNKKEY_SOURCE"; then
    cycle_to_source "$US_SOURCE"
    wait_until 3 is_current_source "$US_SOURCE"
  fi
  # Already the current source: nothing to switch. The script never selects a source
  # through the API on this path, so what macOS reports is what the system switched to.
  if ! is_current_source "$LYNKKEY_SOURCE"; then
    cycle_to_source "$LYNKKEY_SOURCE"
  fi
  if wait_until 3 is_current_source "$LYNKKEY_SOURCE"; then
    # Fixed: the input method is activated for the focused app after the switch, and
    # nothing outside it shows when that is done.
    sleep 0.3
    return 0
  fi
  local now="$("$INPUT_SOURCE" current 2>/dev/null)"
  log_error "Dừng: sau khi chọn $LYNKKEY_SOURCE, nguồn đầu vào hiện tại là \"${now:-không đọc được}\". nguồn đó chưa được chọn nên không gõ gì."
  log_hint "Kiểm tra Lynk Key có trong System Settings › Keyboard › \"All Input Sources\"."
  stop_run source "nguồn đầu vào hiện tại là \"${now:-không đọc được}\", không phải $LYNKKEY_SOURCE (sau khi chọn, đợi 3 giây)"
  return 1
}

# Every key goes through a check that the app under test is frontmost (for browsers: the test page
# is the front tab of its focused window) right before the key sender starts, and the key sender
# checks the frontmost app again while it posts the keys: if the user switches app while the
# script runs, nothing is typed into their window. A failed check stops the whole run (exit 3).
front_guard() { # process [window-title-substring] → AppleScript that errors if not front
  cat <<OSA
  tell application "System Events"
    set fp to name of first process whose frontmost is true
    if fp is not "$1" then error "frontmost is " & fp & ", not $1"
    if "${2:-}" is not "" then
      -- The focused window is the one that receives keys. "front window" can be a
      -- floating helper window instead (an Edge extension's popup).
      try
        set fw to name of (value of attribute "AXFocusedWindow" of process "$1")
      on error
        set fw to name of front window of process "$1"
      end try
      if fw does not contain "${2:-}" then error "front window of $1 is " & fw & ", not the test page"
    end if
$(vscode_guard_extra "$1")
$(textedit_guard_extra "$1")
  end tell
OSA
}
# For process Code once this run's window is known (VSCODE_WIN_ID): the focused window must be
# that one, with no sheet and not in Restricted Mode. Nothing for any other process.
vscode_guard_extra() { # process
  [[ "$1" == Code && -n "${VSCODE_WIN_ID:-}" ]] || return 0
  cat <<OSA
    set w2 to value of attribute "AXFocusedWindow" of process "Code"
    set p2 to position of w2
    set s2 to size of w2
    if (((item 1 of p2) as text) & "_" & ((item 2 of p2) as text) & "_" & ((item 1 of s2) as text) & "_" & ((item 2 of s2) as text)) is not "$VSCODE_WIN_ID" then error "front window of Code is not this run's window"
    if (count of sheets of w2) > 0 then error "front window of Code has a sheet (a dialog): not sending keys"
    if (name of w2) contains "Restricted" then error "front window of Code is in Restricted Mode: not sending keys"
OSA
}
# Status 0 when process $1 is frontmost (with $2 in its focused window's title). Sends nothing.
front_ok() { osascript -e "$(front_guard "$1" "${2:-}")" -e 'return' >/dev/null 2>&1; }
# The title of process $1's focused window, and whether process $1 is the frontmost one.
front_window_name() { # process
  osascript -e 'on run argv' -e 'tell application "System Events" to get name of (value of attribute "AXFocusedWindow" of process (item 1 of argv))' \
    -e 'end run' "$1" 2>/dev/null
}
is_frontmost() { [[ "$(osascript -e 'tell application "System Events" to get name of first process whose frontmost is true' 2>/dev/null)" == "$1" ]]; }
# The failed check of front_guard in words: which app was in front, whether the focus was outside
# the test field, or which window had the keys.
guard_reason() { # error-text process title where
  local fw
  if [[ "$1" =~ 'frontmost is (.*), not ' ]]; then
    print -r -- "app ở trước là \"${match[1]}\", không phải $2"
  elif [[ "$1" =~ 'front window of .* is (.*), not the test page' ]]; then
    fw="${match[1]%%[[:space:]]#\(-[0-9]#\)}"
    if [[ "$3" == "$FOCUS_TITLE" && "$fw" == *"$PAGE_TITLE"* ]]; then
      print -r -- "focus không nằm trong ô gõ của trang thử (cửa sổ \"$fw\" của $2 không có [focus]; focus đang ở: ${4:-không đọc được})"
    else
      print -r -- "cửa sổ nhận phím của $2 là \"$fw\", không phải cửa sổ thử \"$3\""
    fi
  else
    print -r -- "kiểm tra trước khi gõ không đạt: ${1%%$'\n'*}"
  fi
}
# Runs AppleScript $3 only if the guard for process $1 (title $2) passes, in one osascript. A failed
# check is retried (15 s at most) before the run stops: right after `open` Safari 27 may briefly
# report an untitled front window, and a loaded Mac may report the focus late. A longer wait that
# passes is reported; a failure says where the keyboard focus is, to tell a slow page from a focus
# elsewhere. Keys are only sent once the check passes.
guarded() {
  local out start=$SECONDS waited=0 where
  out="$(osascript -e "$(front_guard "$1" "$2")" -e "$3" 2>&1)" && { printf '%s' "$out"; return 0; }
  # Only a failed check is retried: an error of $3 itself may come after it sent keys.
  if [[ "$out" == *"frontmost is "* || "$out" == *"front window of "* || "$out" == *"Can’t get"* || "$out" == *"Can't get"* ]]; then
    wait_until -i 0.4 15 front_ok "$1" "$2"
    waited=$(( SECONDS - start ))
    (( waited >= 3 )) && log_warn "$1: chờ $waited giây mới tới kiểm tra cửa sổ và focus"
    out="$(osascript -e "$(front_guard "$1" "$2")" -e "$3" 2>&1)" && { printf '%s' "$out"; return 0; }
  fi
  where="$(osascript -e "tell application \"System Events\" to tell process \"$1\" to get {role, description} of (value of attribute \"AXFocusedUIElement\")" 2>&1)"
  log_error "Dừng: $out — không gửi phím nào nữa (sau $waited giây; focus của $1 đang ở: ${where:-không đọc được})"
  stop_run front "$(guard_reason "$out" "$1" "${2:-}" "$where")"
  return 1
}
stopped() { [[ -e "$STOP_FILE" ]]; }

# Switches to source $1 with the system's shortcut (scripts/lib/source-shortcut.sh). When that does
# not work it falls back to the API, and says so.
send_shortcut() { "$KEY_SENDER" --keys "$1" --delay 150 --jitter 0 --word-pause 0 >/dev/null 2>&1; }
cycle_to_source() { # source-id
  switch_to_source "$1" send_shortcut
  case $? in
    0) return 0 ;;
    1) log_warn "Không đọc được phím tắt \"Select next source in Input menu\" (hoặc đang tắt): chọn nguồn bằng API" ;;
    2) log_warn "Không gửi được phím tắt chuyển nguồn của macOS (key-sender lỗi): chọn bằng API" ;;
    *) log_warn "Phím tắt chuyển nguồn của macOS không đưa tới $1 sau 10 lần nhấn: chọn bằng API" ;;
  esac
  "$INPUT_SOURCE" select "$1" >&2 || true
}

# A window number for key-sender --window: the keys stop when that window is not in front.
KEY_WINDOW=""
# Posts KEYS (the syntax of KeySender.swift) as CGEvents with the key-sender options that follow.
# The key sender checks the frontmost app itself before the first key and while it types (with
# KEY_WINDOW set, a window number, also that this window is the app's front window); any
# failure stops the run with its reason. ⇄ runs SWITCH_CMD, which writes "source" into the stop
# file when the source does not take.
post_keys() { # keys key-sender-option...
  local keys="$1" st
  shift
  local -a switch=()
  [[ "$keys" == *⇄* ]] && switch=(--switch-cmd "$SWITCH_CMD")
  [[ -n "$KEY_WINDOW" ]] && switch+=(--window "$KEY_WINDOW")
  # In the background, so that it is in the ledger: cleanup stops it before closing the window it
  # types into, also after Ctrl-C, when it may not have got the signal itself.
  "$KEY_SENDER" --keys "$keys" "${switch[@]}" "$@" >/dev/null 2>"$WORK/keys.err" &
  local sender=$!
  ledger_add process "$sender" "key-sender (pid $sender)"
  wait $sender
  st=$?
  ledger_drop process "$sender"
  (( st == 0 )) && return 0
  local err="$(<"$WORK/keys.err")"
  if [[ "$keys" == *⇄* && "$(cat "$STOP_FILE" 2>/dev/null)" == source ]]; then
    log_error "Dừng: sau ⇄, nguồn đầu vào không thành nguồn vừa chọn trong 3 giây; không gõ tiếp."
    stop_run source "sau ⇄, nguồn đầu vào không thành nguồn vừa chọn trong 3 giây"
  elif (( st == 2 )); then
    log_error "Dừng: tiến trình chạy script chưa có quyền Trợ năng để gửi phím bằng CGEvent (key-sender); không gửi phím nào."
    stop_run front "key-sender không có quyền Trợ năng"
  elif (( st == 3 )) && [[ "$err" == *"front window"* ]]; then
    log_error "Dừng: cửa sổ thử (cửa sổ $KEY_WINDOW) không còn ở trước giữa lúc gõ; không gửi thêm phím nào."
    stop_run front "cửa sổ thử không còn ở trước giữa lúc gõ"
  elif (( st == 3 )); then
    log_error "Dừng: app đang thử không còn ở trước giữa lúc gõ."
    stop_run front "app đang thử không còn ở trước giữa lúc gõ"
  elif (( st == 5 )); then
    log_error "Dừng: lệnh chuyển nguồn của ⇄ lỗi: ${err:-không có thông báo}"
    stop_run source "lệnh chuyển nguồn của ⇄ lỗi: ${err%%$'\n'*}"
  else
    log_error "Dừng: key-sender lỗi (mã $st) với phím \"$keys\": ${err:-không có thông báo}"
    stop_run front "key-sender lỗi (mã $st): ${err%%$'\n'*}"
  fi
  return 1
}
# Sends KEYS to process $1 only if the guard for it (window title $2) passes, at a human pace
# for shortcuts: --delay $4 ms (default 150), no jitter.
send_keys() { # process title keys [delay-ms]
  guarded "$1" "$2" 'return' >/dev/null || return 1
  post_keys "$3" --delay "${4:-150}" --jitter 0 --word-pause 0
}


# Switches to the {source:…} token's source ("us" or "lynkkey") with the system shortcut while the
# field has focus; waits (3 s at most) for macOS to report it as current, and stops the run (4)
# when it never does. "lynkkey" is the source under test.
switch_source_like_user() { # us|lynkkey
  local target="$LYNKKEY_SOURCE"
  [[ "$1" == us ]] && target="$US_SOURCE"
  is_current_source "$target" || cycle_to_source "$target"
  if wait_until 3 is_current_source "$target"; then
    # Fixed: the input method learns of the switch through a notification nothing here can observe.
    sleep 0.3
    return 0
  fi
  log_error "Dừng: sau {source:$1}, nguồn đầu vào hiện tại không phải $target; không gõ tiếp."
  stop_run source "sau {source:$1}, nguồn đầu vào hiện tại không phải $target (đợi 3 giây)"
  return 1
}

type_keys() { # process [window-title-substring]
  stopped && return 1
  if (( PROBE )); then
    cell_app_report "$app"
    no_result "dò (--probe): ô đã mở tới chỗ gõ, không gõ"
    return 1
  fi
  # Safari can take the focus back to its address field after the page reported it: put it back
  # once more right before typing.
  [[ "${2:-}" == "$FOCUS_TITLE" ]] && focus_test_field "$1"
  split_source_tokens "$KEYS" || return 1
  local trace_file="${SAVE_DIR:+$SAVE_DIR/$app.sent${SENT_SUFFIX:-}}" part i posted=0
  local -a trace=()
  for (( i = 1; i <= ${#SEG_KEYS}; i++ )); do
    if [[ -n "${SEG_SOURCE[i]}" ]]; then
      guarded "$1" "${2:-}" 'return' >/dev/null || return 1
      switch_source_like_user "${SEG_SOURCE[i]}" || return 1
    fi
    [[ -n "${SEG_KEYS[i]}" ]] || continue
    guarded "$1" "${2:-}" 'return' >/dev/null || return 1
    # The key sender overwrites its trace file: later parts go to a scratch file appended to the first's.
    part="$trace_file"
    (( posted )) && part="$WORK/sent.part"
    [[ -n "$trace_file" ]] && trace=(--trace "$part")
    post_keys "${SEG_KEYS[i]}" --delay "$DELAY_MS" --jitter "$JITTER_MS" --word-pause "$WORD_PAUSE_MS" \
      "${trace[@]}" || return 1
    (( posted )) && [[ -n "$trace_file" && -e "$part" ]] && cat "$part" >> "$trace_file"
    posted=1
  done
  # The source in effect right after the last key; select_lynkkey checked it before the keys, and with
  # macOS's "Automatically switch to a document's input source" on the focused document may have
  # its own. Another source means the keys may have been typed by it and the text read back is
  # that source's, printed as the wanted one's: no verdict for this app (status 4).
  local after="$("$INPUT_SOURCE" current 2>/dev/null)"
  if [[ "$after" != "$LYNKKEY_SOURCE" ]]; then
    log_error "Dừng: nguồn đầu vào ngay sau khi gõ là \"$after\", không phải $LYNKKEY_SOURCE; chữ đọc lại không phải của nguồn cần đo."
    stop_run source "nguồn đầu vào sau khi gõ là \"$after\", không phải nguồn cần đo"
    return 1
  fi
  # Apps that apply text asynchronously (browsers, Electron) may still be catching up, and their
  # text can only be read through ⌘A ⌘C, which changes the selection: nothing common to poll.
  sleep $(( SETTLE_MS / 1000 )).$(printf "%03d" $(( SETTLE_MS % 1000 )))
}

# ⌘A ⌘C in the focused text field of process $1 (front tab title $2), then the plain
# text of the clipboard. Nothing on the clipboard is no result (no_result), except with
# COPY_ALLOW_EMPTY=1, for the check that a box holds no draft: an empty box is the answer there.
copy_all() {
  stopped && return 1
  printf '' | pbcopy
  # Fixed: the selection is not readable anywhere to wait on.
  send_keys "$1" "${2:-}" '{cmd+a}{wait:200}{cmd+c}' || return 1
  # No text after 3 s: the copy failed or the field is empty, and the comparison reports it.
  wait_until 3 clipboard_has_text
  if ! clipboard_has_text && [[ -z "${COPY_ALLOW_EMPTY:-}" ]]; then
    no_result "⌘A ⌘C không chép ra chữ nào (trường rỗng, hoặc phím không tới $1)"
    return 1
  fi
  "$CLIPBOARD" text
}
clipboard_has_text() { [[ -n "$("$CLIPBOARD" text 2>/dev/null)" ]]; }

