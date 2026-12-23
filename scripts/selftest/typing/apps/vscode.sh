# Part of typing/run.sh, sourced by it, never run alone: the VS Code and Cursor cells (editor, file, integrated terminal).
# Side effects: as typing/run.sh, which sources it

run_vscode() {
  open -a "Visual Studio Code"
  osascript -e 'tell application "Visual Studio Code" to activate' >/dev/null
  wait_until -i 0.3 15 front_ok Code
  send_keys Code "" '{cmd+n}' \
    >/dev/null || return 0
  wait_until -i 0.3 10 front_ok Code Untitled
  select_lynkkey; type_keys Code Untitled
  shot_window Code vscode
  copy_all Code Untitled
  # Empty the untitled editor so ⌘W closes it without asking to save.
  send_keys Code Untitled '{cmd+a}{wait:100}{delete}{wait:200}{cmd+w}' >/dev/null
}

# An editor built on VS Code, opened on an empty file of this run: $1 the process name,
# $2 its command-line tool. The file's name is the window title the guard asks for. After
# the text is read back the file is emptied and saved (it is this run's own file), so
# closing the window asks nothing.
file_editor() {
  local proc="$1" cli="$2" file="$WORK/lynkkey-selftest.txt"
  open_editor_window "$proc" "$cli" "$file"
  select_lynkkey; type_keys "$proc" lynkkey-selftest
  copy_all "$proc" lynkkey-selftest
  send_keys "$proc" lynkkey-selftest '{cmd+a}{wait:100}{delete}{wait:200}{cmd+s}' && sleep 0.5
  osascript -e "tell application \"System Events\" to tell process \"$proc\" to click (first button of (first window whose name contains \"lynkkey-selftest\") whose subrole is \"AXCloseButton\")" >/dev/null 2>&1
  # After a stop the text was not emptied and saved, so closing asks whether to save; a
  # window left open is restored the next time the editor launches. The file is this run's
  # own: discard it.
  sleep 0.5
  osascript -e "tell application \"System Events\" to tell process \"$proc\" to click button \"Don't Save\" of sheet 1 of (first window whose name contains \"lynkkey-selftest\")" >/dev/null 2>&1
}

# A new window of the editor $1 (process name; $2 its command-line tool) on the empty file $3
# (created here), raised until it is the focused one.
open_editor_window() { # process cli file
  local proc="$1" cli="$2" file="$3"
  : > "$file"
  "$cli" --new-window "$file" >/dev/null 2>&1
  osascript -e "tell application \"System Events\" to set frontmost of process \"$proc\" to true" >/dev/null 2>&1
  # The new window can open behind another window of the app: raise it until it is the focused one.
  local i
  for i in {1..40}; do
    osascript -e "tell application \"System Events\" to tell process \"$proc\" to perform action \"AXRaise\" of (first window whose name contains \"lynkkey-selftest\")" >/dev/null 2>&1
    front_ok "$proc" lynkkey-selftest && break
    # The first call after a while can bring the app up without opening the file: ask again.
    (( i % 10 == 0 )) && "$cli" "$file" >/dev/null 2>&1
    sleep 0.5
  done
}

# Cursor ships as "Grok Build.app" from 3.33 on (same bundle ID, process still "Cursor"):
# the app is found by its bundle ID, not by its file name.
CURSOR_ID=com.todesktop.230313mzl4w4u92
cursor_cli() { local app; app="$(mdfind "kMDItemCFBundleIdentifier == '$CURSOR_ID'" | head -1)"; print -r -- "${app:-/Applications/Cursor.app}/Contents/Resources/app/bin/cursor"; }

# Cursor's editor, as run_vscode does it: `--classic` opens an editor window instead of
# the Agent Window (`cursor --help`), with no workspace and no file; ⌘N there opens an
# untitled editor (in the Agent Window ⌘N starts a new agent).
run_cursor() {
  "$(cursor_cli)" --classic --new-window >/dev/null 2>&1
  osascript -e "tell application id \"$CURSOR_ID\" to activate" >/dev/null
  wait_until -i 0.3 20 front_ok Cursor
  send_keys Cursor "" '{cmd+n}' \
    >/dev/null || return 0
  wait_until -i 0.3 10 front_ok Cursor Untitled
  # This run's window, by its frame: an untitled window has no name of its own, and closing
  # another one would discard the user's text.
  local frame
  frame="$(osascript -e 'tell application "System Events" to tell process "Cursor" to get {position, size} of front window' 2>/dev/null)"
  select_lynkkey; type_keys Cursor Untitled
  copy_all Cursor Untitled
  if stopped; then
    # A stop leaves the typed text: close this run's window without saving, or Cursor
    # restores it at its next launch.
    # Compared as text: a list of the same numbers read back does not compare equal.
    frame="${frame//[[:space:]]/}"
    [[ "$frame" =~ '^-?[0-9]+,-?[0-9]+,[0-9]+,[0-9]+$' ]] && osascript -e "tell application \"System Events\" to tell process \"Cursor\"
      repeat with w in windows
        set p to position of w
        set s to size of w
        if ((item 1 of p as integer) as text) & \",\" & ((item 2 of p as integer) as text) & \",\" & ((item 1 of s as integer) as text) & \",\" & ((item 2 of s as integer) as text) is \"$frame\" then
          click (first button of w whose subrole is \"AXCloseButton\")
          delay 0.5
          if exists sheet 1 of w then click button \"Don't Save\" of sheet 1 of w
          exit repeat
        end if
      end repeat
    end tell" >/dev/null 2>&1
    return 0
  fi
  # Empty the untitled editor so ⌘W closes it without asking to save, then close the window it
  # leaves.
  send_keys Cursor Untitled '{cmd+a}{wait:100}{delete}{wait:200}{cmd+w}{wait:300}{cmd+shift+w}' >/dev/null
}
# VS Code opened on a file, as file_editor does: the control for that way of opening an editor.
run_vscodefile() { file_editor Code "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"; }

# --- VS Code terminal (vscodeterm, vscodeswitch) ---------------------------------------
# What runs: the header of run.sh ("VS Code terminal"). The cell is Ghostty's (ghostty_cell) except
# that Return does not end the line: it is recorded as ↩ (as the xterm page does), so keys after a
# Return are typed at the start of a new line of the terminal, as in a real shell.
VSCODE_CLI="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
VSCODE_TITLE=Untitled          # the title of the empty editor, in the window title
VSCODE_RAW="$WORK/vscode.raw"
VSCODE_LINE="$WORK/vscode.line"
VSCODE_CELL="$WORK/vscode-cell.zsh"
VSCODE_STARTED="$WORK/vscode.started"   # the cell runs (its pid inside)
VSCODE_READY="$WORK/vscode.ready"       # the line editor is about to read
VSCODE_EDITOR_TEXT="$WORK/vscodeswitch.editor"
VSCODE_PHASES="$WORK/vscode.phases"
# The cell, a zsh script: $1 raw bytes file, $2 line file, $3 started, $4 ready.
vscode_cell() {
  cat <<'CELL'
# Runs in the integrated terminal of VS Code (run_vscodeterm) or WebStorm (run_webstormterm),
# opened by scripts/selftest/typing/run.sh.
export LC_ALL=en_US.UTF-8
size=(${=$(stty size </dev/tty 2>/dev/null)})
stty raw -echo </dev/tty
print -r -- $$ > $3
/usr/bin/script -q /dev/null /bin/zsh -f -c '
  (( $1 > 0 )) && stty rows $1 cols $2 2>/dev/null
  zmodload zsh/zle
  bindkey -e
  bindkey "^D" accept-line
  lynkkey-return() { LBUFFER+="↩" }
  zle -N lynkkey-return
  bindkey "^M" lynkkey-return
  line=
  : > $4
  vared -p "lynkkey> " line
  print -rn -- "$line" > $3
' zsh "${size[1]:-0}" "${size[2]:-0}" "$2" "$4" < <(exec /usr/bin/tee "$1" </dev/tty)
/usr/bin/pkill -P $$ -x tee
stty sane </dev/tty
exit 0
CELL
}
phase() { print -r -- "$(strftime '%H:%M:%S' $EPOCHSECONDS) $1" >> "$VSCODE_PHASES"; }
# --- this run's VS Code window ------------------------------------------------------------
# Every key to VS Code goes through front_guard, which for process Code also asks that the focused
# window is this run's window (VSCODE_WIN_ID: "x_y_w_h", taken from the one window that appeared
# after `code --new-window`) with no sheet and not in Restricted Mode. A VS Code dialog that is
# HTML in the page (Workspace Trust) is not seen through Accessibility: empty windows are trusted
# by default, and a dialog that appeared anyway would take the keyboard focus out of the editor or
# terminal, which the title check and the cell's started and ready files catch. No id, or not
# unique: stop_run, no key sent.
VSCODE_WIN_ID=""
# One line "x_y_w_h" for each window of VS Code.
vscode_geoms() {
  osascript 2>/dev/null <<'OSA'
tell application "System Events" to tell process "Code"
  set out to ""
  repeat with w in windows
    set p to position of w
    set s to size of w
    set out to out & ((item 1 of p) as text) & "_" & ((item 2 of p) as text) & "_" & ((item 1 of s) as text) & "_" & ((item 2 of s) as text) & linefeed
  end repeat
  return out
end tell
OSA
}
# "open", "sheet" (a save prompt or another sheet on it) or "gone" for the window whose frame is $1.
vscode_win_state() {
  local st
  st="$(osascript - "$1" 2>/dev/null <<'OSA'
on run argv
  tell application "System Events" to tell process "Code"
    repeat with w in windows
      set p to position of w
      set s to size of w
      if (((item 1 of p) as text) & "_" & ((item 2 of p) as text) & "_" & ((item 1 of s) as text) & "_" & ((item 2 of s) as text)) is (item 1 of argv) then
        if (count of sheets of w) > 0 then return "sheet"
        return "open"
      end if
    end repeat
  end tell
  return "gone"
end run
OSA
)"
  print -r -- "${st:-gone}"
}
# Opens an empty VS Code window and takes its frame as VSCODE_WIN_ID. An empty window, not a file:
# VS Code trusts empty windows by default (security.workspace.trust.emptyWindow), while a file in
# this run's temporary folder opens in Restricted Mode, where a new terminal first asks "Do you
# trust the authors…?". Status 1, the run stopped, when exactly one new window is not found.
vscode_open_window() {
  local -a before after new
  local g i
  before=("${(@f)$(vscode_geoms)}")
  "$VSCODE_CLI" --new-window >/dev/null 2>&1
  for i in {1..60}; do
    after=("${(@f)$(vscode_geoms)}"); new=()
    for g in $after; do [[ -n $g ]] && (( ! ${before[(Ie)$g]} )) && new+=($g); done
    (( $#new >= 1 )) && break
    sleep 0.25
  done
  # Fixed: a second new window (restored by a VS Code that was not running) would appear
  # within this time; nothing observable says "no more are coming".
  sleep 1
  after=("${(@f)$(vscode_geoms)}"); new=()
  for g in $after; do [[ -n $g ]] && (( ! ${before[(Ie)$g]} )) && new+=($g); done
  if (( $#new != 1 )); then
    log_error "Dừng: không tìm được đúng một cửa sổ VS Code mới (thấy $#new cửa sổ có khung chưa có trước đó); không gửi phím."
    stop_run front "không xác định được cửa sổ VS Code của lượt này (thấy $#new cửa sổ mới, cần đúng 1)"
    return 1
  fi
  VSCODE_WIN_ID="$new[1]"
  print -r -- "$VSCODE_WIN_ID" > "$VSCODE_WINID_FILE"
  osascript - "$VSCODE_WIN_ID" >/dev/null 2>&1 <<'OSA'
on run argv
  tell application "System Events" to tell process "Code"
    repeat with w in windows
      set p to position of w
      set s to size of w
      if (((item 1 of p) as text) & "_" & ((item 2 of p) as text) & "_" & ((item 1 of s) as text) & "_" & ((item 2 of s) as text)) is (item 1 of argv) then
        perform action "AXRaise" of w
        set frontmost to true
      end if
    end repeat
  end tell
end run
OSA
  wait_until -i 0.3 10 front_ok Code
  return 0
}
# Closes this run's window (found by its frame, focused or not) with its close button, no key,
# and says "Don't Save" to a save prompt on it. Does nothing when the run never opened one.
vscode_close_window() {
  local id st i
  [[ -s "$VSCODE_WINID_FILE" ]] || return 0
  id="$(<"$VSCODE_WINID_FILE")"
  [[ "$(vscode_win_state "$id")" == gone ]] || osascript - "$id" >/dev/null 2>&1 <<'OSA'
on run argv
  tell application "System Events" to tell process "Code"
    repeat with w in windows
      set p to position of w
      set s to size of w
      if (((item 1 of p) as text) & "_" & ((item 2 of p) as text) & "_" & ((item 1 of s) as text) & "_" & ((item 2 of s) as text)) is (item 1 of argv) then
        click (first button of w whose subrole is "AXCloseButton")
      end if
    end repeat
  end tell
end run
OSA
  for i in {1..40}; do
    st="$(vscode_win_state "$id")"
    if [[ $st == gone ]]; then rm -f "$VSCODE_WINID_FILE"; return 0; fi
    if [[ $st == sheet ]]; then
      # "Terminate" is the terminal's confirm button when VS Code is set to ask on exit (label not seen on screen).
      osascript - "$id" >/dev/null 2>&1 <<'OSA'
on run argv
  tell application "System Events" to tell process "Code"
    repeat with w in windows
      set p to position of w
      set s to size of w
      if (((item 1 of p) as text) & "_" & ((item 2 of p) as text) & "_" & ((item 1 of s) as text) & "_" & ((item 2 of s) as text)) is (item 1 of argv) then
        repeat with b in buttons of sheet 1 of w
          if name of b is in {"Don't Save", "Don’t Save", "Terminate"} then click b
        end repeat
      end if
    end repeat
  end tell
end run
OSA
    fi
    sleep 0.25  # Poll step of this bounded loop (40 × 0.25 s)
  done
  log_warn "Còn cửa sổ VS Code của lượt này, đóng tay giúp (không lưu)"
}
# Stops the cell still running in the terminal (the process the cell wrote to the started
# file), only when that process's command line holds this run's cell file.
vscode_stop_cell() {
  local pid
  [[ -s "$VSCODE_STARTED" ]] || return 0
  pid="$(head -1 "$VSCODE_STARTED")"
  [[ "$pid" =~ '^[0-9]+$' ]] || return 0
  [[ "$(ps -p "$pid" -o command= 2>/dev/null)" == *"$VSCODE_CELL"* ]] || return 0
  pkill -P "$pid" 2>/dev/null
  kill "$pid" 2>/dev/null
  return 0
}
vscode_cleanup() { vscode_stop_cell; vscode_close_window; }

# A new window with an empty Untitled editor and a new integrated terminal, the cell started
# in it, its line editor ready. Status 0 when the keys can go into the
# line editor; otherwise the run is stopped (stop_run) or the source did not take.
vscode_start_cell() {
  rm -f "$VSCODE_RAW" "$VSCODE_LINE" "$VSCODE_STARTED" "$VSCODE_READY" "$VSCODE_PHASES"
  vscode_cell > "$VSCODE_CELL"
  vscode_open_window || return 1
  send_keys Code "" '{cmd+n}' \
    >/dev/null || return 1
  wait_until -i 0.3 10 front_ok Code "$VSCODE_TITLE"
  # ⌃⇧` opens a new terminal and gives it the focus (⌃` alone toggles the panel).
  send_keys Code "$VSCODE_TITLE" '{ctrl+shift+kc:50}' \
    >/dev/null || return 1
  # Fixed: the terminal's shell starts after the panel shows and nothing says when it is ready
  # to take the paste (its own start-up files may take seconds). The paste is held by the
  # terminal's tty until the shell reads it, so a late shell loses nothing; only a paste
  # before the panel has the focus would go astray, and the missing started file below catches that.
  sleep 3
  shot_window Code vscode-1-before-paste
  # The command goes by the clipboard, not by keys: no input method between the script and
  # the shell, whatever the current source is. A leading space keeps it out of some histories.
  print -rn -- " /bin/zsh -f ${(qq)VSCODE_CELL} ${(qq)VSCODE_RAW} ${(qq)VSCODE_LINE} ${(qq)VSCODE_STARTED} ${(qq)VSCODE_READY}" | pbcopy
  send_keys Code "$VSCODE_TITLE" '{cmd+v}' >/dev/null || return 1
  sleep 0.3
  send_keys Code "$VSCODE_TITLE" '{return}' >/dev/null || return 1
  # Fixed: lets the terminal draw the line for the picture
  sleep 1; shot_window Code vscode-2-after-paste
  if ! wait_until -i 0.3 20 test -e "$VSCODE_STARTED"; then
    log_error "Dừng: cell không chạy trong terminal của VS Code sau 20 giây (lệnh dán không tới terminal?); không gõ gì thêm."
    stop_run front "cell không chạy trong terminal của VS Code (không có tệp báo đã chạy sau 20 giây): lệnh dán không tới terminal, hoặc shell của terminal không chạy được nó"
    return 1
  fi
  select_lynkkey || return 1
  if ! wait_until -i 0.2 5 test -e "$VSCODE_READY"; then
    log_error "Dừng: trình sửa dòng của cell chưa sẵn sàng sau 5 giây; không gõ gì thêm."
    stop_run front "trình sửa dòng của cell trong terminal VS Code chưa sẵn sàng"
    return 1
  fi
}

# ⌃D: the cell's line editor accepts the line; again once if the line file has not come
# (⌃D may only commit marked text, as in Ghostty).
vscode_end_line() { # [process [window title]]: VS Code unless given (WebStorm passes its own)
  stopped && return 1
  local proc="${1:-Code}" title="${2:-$VSCODE_TITLE}"
  send_keys "$proc" "$title" '{ctrl+d}' >/dev/null || return 1
  if ! wait_until 2 test -e "$VSCODE_LINE"; then
    log_warn "$proc: dòng chưa kết thúc 2 giây sau ⌃D (⌃D chỉ chốt chữ gạch chân?), gửi lại ⌃D"
    send_keys "$proc" "$title" '{ctrl+d}' >/dev/null || return 1
    wait_until 3 test -e "$VSCODE_LINE"
  fi
}

vscode_terminal_part() {
  vscode_start_cell || return 1
  phase "terminal-keys"
  type_keys Code "$VSCODE_TITLE" || return 1
  phase "terminal-keys-done"
  vscode_end_line || return 1
  if [[ -e "$VSCODE_LINE" ]]; then print -r -- "$(<"$VSCODE_LINE")"
  else stopped || no_result "cell của terminal không ghi tệp dòng (dòng chưa kết thúc sau ⌃D)"; fi
  return 0
}

run_vscodeterm() {
  vscode_terminal_part
  vscode_close_window
  return 0
}

# --keys2 in the editor: type_keys reads $KEYS, so it gets --keys2 under that name.
type_keys2() { local KEYS="$KEYS2" SENT_SUFFIX=2; type_keys "$@"; }
# The focus from the terminal to the empty editor, as a user moves it (vscodeswitch in the header of run.sh):
# a click at 60 % of the width and 25 % of the height, right of the side bar and above the terminal
# panel, then ⌘1 "focus first editor group" for a click that landed elsewhere.
vscode_focus_editor() {
  stopped && return 1
  local xy
  xy="$(guarded Code "$VSCODE_TITLE" 'tell application "System Events" to tell process "Code"
    set w to value of attribute "AXFocusedWindow"
    set {x, y} to position of w
    set {sw, sh} to size of w
    return ((x + sw * 0.6) as integer as text) & " " & ((y + sh * 0.25) as integer as text)
  end tell')" || return 1
  $POINTER click ${=xy}
  # Fixed: the focus change shows nowhere readable (VS Code is an Electron page).
  sleep 0.5
  send_keys Code "$VSCODE_TITLE" '{cmd+1}' >/dev/null || return 1
  sleep 0.5  # Fixed: time for VS Code to move the focus
  return 0
}

# vscodeswitch prints the terminal's line; the editor's text goes to VSCODE_EDITOR_TEXT.
run_vscodeswitch() {
  rm -f "$VSCODE_EDITOR_TEXT"
  if vscode_terminal_part && vscode_focus_editor; then
    phase "editor-focus"
    if type_keys2 Code "$VSCODE_TITLE"; then
      phase "editor-keys-done"
      copy_all Code "$VSCODE_TITLE" > "$VSCODE_EDITOR_TEXT"
      # Empty, so closing asks nothing (if it still does, the window is closed with
      # "Don't Save").
      stopped || send_keys Code "$VSCODE_TITLE" '{cmd+a}{wait:100}{delete}' >/dev/null
    fi
  fi
  vscode_close_window
  return 0
}

