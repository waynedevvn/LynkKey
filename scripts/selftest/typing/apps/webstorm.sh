# Part of typing/run.sh, sourced by it, never run alone: the WebStorm cells (editor, integrated terminal).
# Side effects: as typing/run.sh, which sources it

# --- WebStorm (webstorm, webstormterm) ---------------------------------------------------
# What runs and which settings files are touched: the header of run.sh ("WebStorm").
# `webstorm --temp-project <file>` opens the file in a new window of a temporary project whether
# or not the IDE is running (CommandLineProcessor and PlatformProjectOpenProcessor,
# intellij-community branch 263: a temporary project is always a new frame, and its folder is
# marked trusted by the IDE itself).
WS_APP=""
for _d in "$HOME/Applications/WebStorm.app" /Applications/WebStorm.app; do
  [[ -x "$_d/Contents/MacOS/webstorm" ]] && { WS_APP="$_d"; break; }
done
unset _d
WS_PROC=webstorm   # the executable's name, as for sublime_text; ws_proc_resolve asks System Events once it runs
WS_EDITOR_FILE=lynkkey-selftest-webstorm.txt
WS_TERM_FILE=lynkkey-selftest-webstormterm.txt
WS_LAUNCHED_FILE="$WORK/ws.launched"   # exists when this run launched the IDE
WS_PROC_FILE="$WORK/ws.proc"           # the process name, for cleanup (a subshell ran the cell)
WS_TITLES_FILE="$WORK/ws.titles"       # the window titles (file names) this run opened
WS_START_MARK="$WORK/ws.start"         # temporary folders newer than this are this run's
WS_BACKUP="$WORK/ws-backup"            # options/ of the IDE's settings folder, before the run (read only)
# Paths this run hands to WebStorm, written before it opens them so that a stopped run leaves them
# listed for webstorm-cleanup.sh (its header says what is removed and when).
WS_LEDGER="$ROOT/build/webstorm-selftest/ledger.tsv"
WS_CLEANUP="$HERE/webstorm-cleanup.sh"

ws_settings_dir() {
  local name
  [[ -n "$WS_APP" ]] || return 1
  name="$(plutil -extract dataDirectoryName raw -o - "$WS_APP/Contents/Resources/product-info.json" 2>/dev/null)" || return 1
  [[ -n "$name" ]] || return 1
  print -r -- "$HOME/Library/Application Support/JetBrains/$name"
}
ws_proc_resolve() {
  local n
  n="$(osascript -e "tell application \"System Events\" to get name of first process whose bundle identifier is \"$WS_BUNDLE_ID\"" 2>/dev/null)"
  [[ -n "$n" ]] && { WS_PROC="$n"; print -r -- "$n" > "$WS_PROC_FILE"; }
  return 0
}
# One line: version, and the terminal engine read (read only) from options/terminal.xml.
# The setting is written only when it is not the default, which the source says is REWORKED.
ws_engine_line() {
  local dir v ver
  ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$WS_APP/Contents/Info.plist" 2>/dev/null) (build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$WS_APP/Contents/Info.plist" 2>/dev/null))"
  dir="$(ws_settings_dir)" || { print -r -- "WebStorm $ver; terminal engine: unknown (settings folder not found)"; return 0; }
  v="$(sed -n 's/.*name="terminalEngine" value="\([A-Z_]*\)".*/\1/p' "$dir/options/terminal.xml" 2>/dev/null | head -1)"
  if [[ -n "$v" ]]; then
    print -r -- "WebStorm $ver; terminal engine: $v (options/terminal.xml)"
  else
    print -r -- "WebStorm $ver; terminal engine: not set in options/terminal.xml, so the IDE's default, REWORKED according to the source of branch 263 (not seen on screen)"
  fi
}
ws_snapshot() {
  local dir
  [[ -d "$WS_BACKUP" ]] && return 0
  dir="$(ws_settings_dir)" || return 0
  [[ -d "$dir/options" ]] || return 0
  mkdir -p "$WS_BACKUP" && cp -Rp "$dir/options" "$WS_BACKUP/options" && print -r -- "$dir" > "$WS_BACKUP/dir"
}
ws_raise() { # window title substring
  osascript -e "tell application \"System Events\" to tell process \"$WS_PROC\"
    set frontmost to true
    perform action \"AXRaise\" of (first window whose name contains \"$1\")
  end tell" >/dev/null 2>&1
}
ws_title_present() { [[ "$(window_names "$WS_PROC")" == *"$1"* ]]; }
# Opens the file $1 (a name; the file is created empty in this run's folder) in a temporary
# project window and waits (120 s at most; a cold start takes a while) until that window is the
# focused one. Nothing but the window's title is trusted: a dialog in front, or no window, stops
# the run with the reason (status 1), and no key is sent.
ws_open_file() {
  local title="$1" file="$WORK/$1" i names fw
  if [[ -z "$WS_APP" ]]; then
    log_error "Dừng: không thấy WebStorm.app trong ~/Applications hay /Applications; không gửi phím."
    stop_run front "không có WebStorm.app trong ~/Applications hay /Applications"
    return 1
  fi
  if [[ ! -e "$WS_START_MARK" ]] && ! ws_running; then
    # What a stopped run left behind, while nothing holds the settings. To stderr: the cell's
    # stdout is the text read back.
    "$WS_CLEANUP" --yes | sed -n 's/^    /    WebStorm, lượt trước: /p' >&2
  fi
  : > "$file"
  [[ -e "$WS_START_MARK" ]] || : > "$WS_START_MARK"
  ws_snapshot
  mkdir -p "${WS_LEDGER:h}"
  print -r -- "file	$file" >> "$WS_LEDGER"
  print -r -- "project	${${TMPDIR:-/tmp}:A}/$title" >> "$WS_LEDGER"
  print -r -- "$title" >> "$WS_TITLES_FILE"
  if [[ ! -e "$WS_LAUNCHED_FILE" && ! -e "$WORK/ws.seen-running" ]]; then
    if ws_running; then : > "$WORK/ws.seen-running"; else : > "$WS_LAUNCHED_FILE"; fi
  fi
  # The launcher hands the arguments to the running IDE and exits, or becomes the IDE; either
  # way the script does not wait for it.
  "$WS_APP/Contents/MacOS/webstorm" --temp-project "$file" </dev/null >/dev/null 2>&1 &!
  for i in {1..240}; do
    ws_proc_resolve
    if ws_title_present "$title"; then
      ws_raise "$title"
      front_ok "$WS_PROC" "$title" && return 0
    fi
    sleep 0.5  # Poll step of this bounded loop
  done
  names="$(window_names "$WS_PROC")"
  fw="$(osascript -e "tell application \"System Events\" to get name of (value of attribute \"AXFocusedWindow\" of process \"$WS_PROC\")" 2>&1)"
  log_error "Dừng: sau 120 giây không có cửa sổ \"$title\" của WebStorm đang nhận phím (cửa sổ nhận phím: \"${fw:-không đọc được}\"; các cửa sổ: ${names:-không có}); không gửi phím."
  stop_run front "cửa sổ WebStorm của lượt này (\"$title\") không thành cửa sổ nhận phím sau 120 giây; cửa sổ nhận phím: \"${fw:-không đọc được}\" (một hộp thoại?)"
  return 1
}
ws_close_window() { # window title
  local i
  ws_title_present "$1" || return 0
  osascript -e "tell application \"System Events\" to tell process \"$WS_PROC\" to click (first button of (first window whose name contains \"$1\") whose subrole is \"AXCloseButton\")" >/dev/null 2>&1
  for i in {1..20}; do
    ws_title_present "$1" || return 0
    sleep 0.5  # Poll step of this bounded loop (20 × 0.5 s)
  done
  log_warn "Còn cửa sổ WebStorm \"$1\" của lượt này (có thể đang hỏi gì đó), đóng tay giúp"
}
# At exit, also after Ctrl-C or a stop: the cell, the windows, the IDE if this run launched it,
# the settings files (what the header of run.sh says).
ws_cleanup() {
  local t dir f gone=1 changed
  [[ -s "$WS_TITLES_FILE" ]] || return 0
  [[ -s "$WS_PROC_FILE" ]] && WS_PROC="$(<"$WS_PROC_FILE")"
  vscode_stop_cell
  for t in ${(f)"$(<"$WS_TITLES_FILE")"}; do ws_close_window "$t"; done
  if [[ -e "$WS_LAUNCHED_FILE" ]]; then
    osascript -e "tell application \"$WS_APP\" to quit" >/dev/null 2>&1
    wait_until 40 ws_gone || { gone=0; log_warn "WebStorm chưa thoát sau 40 giây (có thể đang hỏi xác nhận): thoát tay giúp (không Force Quit); script không gỡ các mục của lượt này khỏi cài đặt khi IDE còn chạy."; }
  else
    gone=0
  fi
  # Temporary folders of this run's projects: only once their windows are gone.
  local still=0
  for t in ${(f)"$(<"$WS_TITLES_FILE")"}; do ws_title_present "$t" && still=1; done
  if (( ! still )); then
    find "${TMPDIR:-/tmp}" -maxdepth 1 -type d -name 'lynkkey-selftest-webstorm*' -newer "$WS_START_MARK" -exec rm -rf {} + 2>/dev/null
    rm -f "$WORK"/lynkkey-selftest-webstorm*.txt
  fi
  [[ -s "$WS_BACKUP/dir" ]] || return 0
  dir="$(<"$WS_BACKUP/dir")"
  changed="$(diff -rq "$WS_BACKUP/options" "$dir/options" 2>/dev/null | sed -e 's|.*/options/||' -e 's| differ$||' -e 's|^Only in .*: ||' | tr '\n' ' ')"
  if (( gone )) && ! ws_running; then
    "$WS_CLEANUP" --yes | sed -n 's/^    /    WebStorm: /p; /^[✓!✗]/p'
    [[ -z "$changed" ]] || log_detail "WebStorm: tệp trong options/ đã đổi trong lượt này: $changed (chỉ các mục của self-test được gỡ)"
  else
    log_warn "WebStorm đang chạy nên các mục của lượt này còn trong cài đặt của nó (Trusted Locations, Recent Projects): thoát WebStorm rồi chạy scripts/selftest/typing/webstorm-cleanup.sh --yes"
    [[ -z "$changed" ]] || log_detail "WebStorm: tệp trong options/ đã đổi trong lượt này: $changed"
  fi
}

run_webstorm() {
  local title="$WS_EDITOR_FILE"
  # Fixed: the editor takes the keyboard focus a moment after the window shows; nothing common to poll.
  # The window can open with a tool window focused (WebStorm keeps the layout of the last window),
  # where the keys would go to its speed search; Esc gives the focus back to the editor.
  if ws_open_file "$title" && sleep 2 \
    && send_keys "$WS_PROC" "$title" '{esc}' >/dev/null \
    && sleep 0.3 && select_lynkkey; then
    if type_keys "$WS_PROC" "$title"; then
      shot_window "$WS_PROC" webstorm
      copy_all "$WS_PROC" "$title"
      stopped || { send_keys "$WS_PROC" "$title" '{cmd+a}{wait:100}{delete}' && sleep 0.2; }
    fi
  fi
  ws_close_window "$title"
  return 0
}

ws_terminal_part() {
  local title="$WS_TERM_FILE" engine
  rm -f "$VSCODE_RAW" "$VSCODE_LINE" "$VSCODE_STARTED" "$VSCODE_READY" "$VSCODE_PHASES"
  vscode_cell > "$VSCODE_CELL"
  ws_open_file "$title" || return 1
  engine="$(ws_engine_line)"
  log_detail "$engine" >&2
  [[ -n "$SAVE_DIR" ]] && print -r -- "$engine" > "$SAVE_DIR/webstormterm.engine"
  # ⌥F12 is "Terminal" in the macOS keymaps (the user's keymap inherits it and does not change it).
  send_keys "$WS_PROC" "$title" '{opt+kc:111}' >/dev/null || return 1
  # Fixed: the terminal's shell starts after the tool window shows (as in vscode_start_cell).
  sleep 3
  shot_window "$WS_PROC" webstormterm-1-before-paste
  print -rn -- " /bin/zsh -f ${(qq)VSCODE_CELL} ${(qq)VSCODE_RAW} ${(qq)VSCODE_LINE} ${(qq)VSCODE_STARTED} ${(qq)VSCODE_READY}" | pbcopy
  send_keys "$WS_PROC" "$title" '{cmd+v}' >/dev/null || return 1
  sleep 0.3
  send_keys "$WS_PROC" "$title" '{return}' >/dev/null || return 1
  sleep 1; shot_window "$WS_PROC" webstormterm-2-after-paste
  if ! wait_until -i 0.3 20 test -e "$VSCODE_STARTED"; then
    log_error "Dừng: cell không chạy trong terminal của WebStorm sau 20 giây (⌥F12 không mở terminal? lệnh dán không tới terminal?); không gõ gì thêm."
    stop_run front "cell không chạy trong terminal của WebStorm (không có tệp báo đã chạy sau 20 giây): ⌥F12 không mở terminal, hoặc lệnh dán không tới terminal"
    return 1
  fi
  select_lynkkey || return 1
  if ! wait_until -i 0.2 5 test -e "$VSCODE_READY"; then
    log_error "Dừng: trình sửa dòng của cell chưa sẵn sàng sau 5 giây; không gõ gì thêm."
    stop_run front "trình sửa dòng của cell trong terminal WebStorm chưa sẵn sàng"
    return 1
  fi
  phase "terminal-keys"
  type_keys "$WS_PROC" "$title" || return 1
  phase "terminal-keys-done"
  shot_window "$WS_PROC" webstormterm
  vscode_end_line "$WS_PROC" "$title" || return 1
  [[ -e "$VSCODE_LINE" ]] && print -r -- "$(<"$VSCODE_LINE")"
  return 0
}
run_webstormterm() {
  ws_terminal_part
  vscode_stop_cell
  ws_close_window "$WS_TERM_FILE"
  return 0
}

