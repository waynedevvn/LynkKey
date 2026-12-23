# Part of typing/run.sh, sourced by it, never run alone: the Terminal cell.
# Side effects: as typing/run.sh, which sources it

terminal_front_window() {
  win="$(osascript -e 'tell application "Terminal" to if (count of windows) > 0 then return id of front window' 2>/dev/null)"
  [[ -n "$win" ]]
}
terminal_text() {
  local text
  text="$(osascript -e "tell application \"Terminal\" to get contents of selected tab of window id $1" 2>/dev/null)"
  [[ "$text" == *[^[:space:]]* ]] && print -r -- "$text"
}

run_terminal() {
  # Remember the window used here: it is the only one read and closed. When Terminal is
  # not running, launching it opens its startup window, and `do script ""` would open a
  # second one that is the only one closed, leaving the startup window behind. So a
  # Terminal launched here types into its startup window instead.
  local running
  win=""
  running="$(osascript -e 'application "Terminal" is running')"
  if [[ "$running" == false ]]; then
    osascript -e 'tell application "Terminal" to activate' >/dev/null \
      || { no_result "Terminal không mở được (activate lỗi, quyền Automation?)"; return 0; }
    wait_until 5 terminal_front_window
  fi
  [[ -n "$win" ]] || win="$(osascript -e 'tell application "Terminal"' -e 'activate' -e 'do script ""' \
    -e 'return id of front window' -e 'end tell')" \
    || { no_result "Terminal không mở được cửa sổ mới (do script lỗi, quyền Automation?)"; return 0; }
  if [[ -n "$TERMINAL_COMMAND" ]]; then
    # Wait for the default shell first: a command typed before it reads input is lost.
    local shown
    shown="$(wait_settled 8 3 terminal_text "$win")"
    osascript - "$TERMINAL_COMMAND" "$win" <<'OSA' >/dev/null \
      || { no_result "Terminal không chạy được --terminal-command (do script lỗi)"; return 0; }
on run argv
  tell application "Terminal" to do script (item 1 of argv) in window id ((item 2 of argv) as integer)
end run
OSA
    terminal_changed() { [[ "$(terminal_text "$win")" != "$shown" ]]; }
    wait_until 8 terminal_changed \
      || { no_result "cửa sổ Terminal không đổi sau --terminal-command trong 8 giây"; return 0; }
  fi
  # Wait for the shell prompt: keys sent before the shell is ready (a slow zsh theme
  # takes ~3 s) are lost and never reach the input method. Ready: the window shows some
  # text and it stays the same on 3 reads (a theme may redraw its prompt). Not settled in
  # time: typing goes on and the comparison reports lost keys.
  wait_settled 8 3 terminal_text "$win" >/dev/null
  select_lynkkey; type_keys Terminal
  shot_window Terminal terminal
  # The keys sit after the prompt on its last line, or on its last rows when they wrap
  # (long --keys): print the last non-blank rows joined, the caller compares by suffix.
  # Under 60 characters, one row; longer, enough rows for the text plus a prompt
  # of up to one row at the 80 columns of a new window of the default profile.
  local rows=1
  (( ${#EXPECT} < 60 )) || rows=$(( 2 + ${#EXPECT} / 80 ))
  osascript -e "tell application \"Terminal\" to get contents of selected tab of window id $win" \
    | grep -v '^[[:space:]]*$' | tail -$rows | tr -d '\n'
  send_keys Terminal "" '{ctrl+u}' >/dev/null
  sleep 0.2
  osascript -e "tell application \"Terminal\" to close window id $win" >/dev/null 2>&1
}

