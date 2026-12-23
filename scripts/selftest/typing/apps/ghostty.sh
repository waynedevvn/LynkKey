# Part of typing/run.sh, sourced by it, never run alone: the Ghostty cells (line editor, vim).
# Side effects: as typing/run.sh, which sources it

# Ghostty (System Events process "ghostty"). Its AppleScript cannot read a window's text, so the
# new window runs a small line editor of this run's own (the cell below) in place of the user's
# shell, through the `command` of a Ghostty surface configuration. The cell:
# - puts Ghostty's terminal in raw mode and copies every byte Ghostty writes to it to the raw file
#   (tee): DEL bytes, text sent again after a replacement, everything;
# - passes the same bytes, through a terminal of its own (script(1)), to zsh's line editor (`vared`
#   in `zsh -f`: emacs keys, none of the user's configuration). There ⌫ (DEL) deletes one
#   character, as at a zsh prompt, and the line it ends with is the result compared with --expect.
#   ⌃D is bound to accept the line, so no Return is needed (keys ending with ↩ show whether
#   Ghostty passes Return on: the raw bytes then hold <0d>). Ghostty drops most keys that commit
#   marked text (Return, ⌃C…, docs/internal/research/GhosttyInput.md), so with --underline and
#   keys that do not end a word the first ⌃D may only commit it: run_ghostty sends a second one;
# - sets the window title to lynkkey-selftest just before the line editor reads its first key: the
#   guard waits for that title, so no key is sent before the editor is ready.
# Not used: the terminal's own line mode (`cat` in canonical mode), whose erase is not a zsh
# prompt's line editor and takes one byte unless iutf8 is set; and a named pipe in place of the
# pipe into script(1), which macOS's script refuses as its input.
# The cell ends after ⌃D; Ghostty then closes the window (wait-after-command is off by default).
GHOSTTY_PROC=ghostty
GHOSTTY_RAW="$WORK/ghostty.raw"
GHOSTTY_LINE="$WORK/ghostty.line"
GHOSTTY_CELL="$WORK/ghostty-cell.zsh"
# The cell, a zsh script: $1 raw bytes file, $2 line file, $3 window title.
ghostty_cell() {
  cat <<'CELL'
# Runs in the Ghostty window opened by scripts/selftest/typing/run.sh (run_ghostty).
export LC_ALL=en_US.UTF-8
size=(${=$(stty size </dev/tty 2>/dev/null)})
stty raw -echo </dev/tty
/usr/bin/script -q /dev/null /bin/zsh -f -c '
  (( $1 > 0 )) && stty rows $1 cols $2 2>/dev/null
  zmodload zsh/zle
  bindkey -e
  bindkey "^D" accept-line
  print -n "\e]2;$4\a"
  line=
  vared -p "lynkkey> " line
  print -rn -- "$line" > $3
' zsh "${size[1]:-0}" "${size[2]:-0}" "$2" "$3" < <(exec /usr/bin/tee "$1" </dev/tty)
/usr/bin/pkill -P $$ -x tee
exit 0
CELL
}
ghostty_command() { print -r -- "/bin/zsh -f ${(qq)GHOSTTY_CELL} ${(qq)GHOSTTY_RAW} ${(qq)GHOSTTY_LINE} ${(qq)SELFTEST_TITLE}"; }
# A new Ghostty window running command $1; prints the window's id. The app ID is written
# out: AppleScript needs it at compile time to know Ghostty's terms.
ghostty_new_window() {
  osascript - "$1" <<'OSA'
on run argv
  tell application id "com.mitchellh.ghostty"
    activate
    set cfg to new surface configuration
    set command of cfg to (item 1 of argv)
    set w to new window with configuration cfg
    return id of w
  end tell
end run
OSA
}
ghostty_running() { [[ "$(osascript -e "application id \"$(bundle_id ghostty)\" is running" 2>/dev/null)" == true ]]; }
ghostty_window_gone() { # window id
  [[ ", $(osascript -e 'tell application id "com.mitchellh.ghostty" to get id of every window' 2>/dev/null), " != *", $1, "* ]]
}
# Status 0 when this run's Ghostty window is the focused one with the cell's title; if
# not, brings that window to the front.
ghostty_front() { # window id
  front_ok "$GHOSTTY_PROC" "$SELFTEST_TITLE" && return 0
  osascript -e "tell application id \"com.mitchellh.ghostty\" to activate window (first window whose id is \"$1\")" >/dev/null 2>&1
  return 1
}
ghostty_end_line() {
  send_keys "$GHOSTTY_PROC" "$SELFTEST_TITLE" \
    '{ctrl+d}' >/dev/null
}
# Closes Ghostty window $1 when the cell did not end. Ghostty asks before closing a window
# whose program still runs: "Close" is clicked in that sheet of this window only.
ghostty_close() { # window id
  osascript -e "tell application id \"com.mitchellh.ghostty\" to close window (first window whose id is \"$1\")" >/dev/null 2>&1
  wait_until 3 ghostty_window_gone "$1" && return 0
  osascript - "$GHOSTTY_PROC" "$SELFTEST_TITLE" <<'OSA' >/dev/null 2>&1
on run argv
  tell application "System Events" to tell process (item 1 of argv)
    repeat with w in windows
      if name of w contains (item 2 of argv) and (count of sheets of w) > 0 then
        repeat with b in buttons of sheet 1 of w
          if name of b is "Close" then
            click b
            return
          end if
        end repeat
      end if
    end repeat
  end tell
end run
OSA
  wait_until 3 ghostty_window_gone "$1" || log_warn "Còn cửa sổ Ghostty \"$SELFTEST_TITLE\", đóng tay giúp"
}
run_ghosttyvim() { run_ghostty vim; }
run_ghostty() { # [vim]
  local win mode="${1:-}"
  rm -f "$GHOSTTY_RAW" "$GHOSTTY_LINE"
  if [[ $mode == vim ]]; then ghostty_vim_cell; else ghostty_cell; fi > "$GHOSTTY_CELL"
  # Not running: launch it without the window it opens at launch, so that only this run's
  # window is opened (and closed). It stays running afterwards, as other apps do.
  if ! ghostty_running; then
    open -a Ghostty --args --initial-window=false
    wait_until 10 ghostty_running
  fi
  if ! win="$(ghostty_new_window "$(ghostty_command)" 2>&1)" || [[ -z "$win" ]]; then
    log_error "Không mở được cửa sổ Ghostty: ${win:-không rõ lý do}"
    log_hint "Cần quyền Automation cho Ghostty (System Settings › Privacy & Security › Automation) và macos-applescript chưa tắt trong cấu hình Ghostty."
    no_result "không mở được cửa sổ Ghostty: ${win:-không rõ lý do}"
    return 0
  fi
  wait_until -i 0.3 15 ghostty_front "$win"
  select_lynkkey
  if [[ $mode == vim ]]; then
    # vim writes the buffer once typing pauses; then the window is closed with vim running.
    if type_keys "$GHOSTTY_PROC" "$SELFTEST_TITLE"; then
      shot_window "$GHOSTTY_PROC" ghosttyvim
      wait_until 4 test -s "$GHOSTTY_LINE" || log_warn "Ghostty (vim): vim chưa ghi tệp sau 4 giây"
    fi
    ghostty_close "$win"
    ghostty_print_line
    return 0
  fi
  # Keys ending with ↩: if Ghostty passed Return on, the line editor has ended already and
  # the window is closing, so no ⌃D (its guard would find no window and stop the run).
  type_keys "$GHOSTTY_PROC" "$SELFTEST_TITLE" && shot_window "$GHOSTTY_PROC" ghostty
  if ! stopped \
      && { [[ "$KEYS" == *↩* ]] && wait_until 2 test -e "$GHOSTTY_LINE" || ghostty_end_line; }; then
    if ! wait_until 2 test -e "$GHOSTTY_LINE" && ! stopped; then
      log_warn "Ghostty: dòng chưa kết thúc 2 giây sau ⌃D (⌃D chỉ chốt chữ gạch chân?), gửi lại ⌃D"
      ghostty_end_line && wait_until 3 test -e "$GHOSTTY_LINE"
    fi
  fi
  wait_until 5 ghostty_window_gone "$win" || ghostty_close "$win"
  ghostty_print_line
  return 0
}
ghostty_print_line() {
  if [[ -e "$GHOSTTY_LINE" ]]; then print -r -- "$(<"$GHOSTTY_LINE")"
  else stopped || no_result "Ghostty: cell không ghi tệp dòng (dòng chưa kết thúc)"; fi
}
# The bytes of file $1 for reading: DEL as ⌫, ⌃D as ⌃D, ESC as ⎋, other control bytes as
# <hex>, text as is.
visible_bytes() {
  local LC_ALL=en_US.UTF-8 s c out=""
  s="$(cat -- "$1"; print -n x)"; s="${s%x}"
  for c in "${(@s::)s}"; do
    case "$c" in
      $'\x7f') out+="⌫" ;;
      $'\x04') out+="⌃D" ;;
      $'\e') out+="⎋" ;;
      [[:cntrl:]]) out+="<$(printf '%02x' "'$c")>" ;;
      *) out+="$c" ;;
    esac
  done
  print -r -- "$out"
}

# Ghostty with vim (ghosttyvim): the same window, but the cell runs vim in insert mode (no user
# configuration; Backspace over everything, as defaults.vim sets it) in place of the line editor.
# vim writes the buffer to the line file whenever typing pauses 300 ms (CursorHoldI), so no key is
# needed to save; the window is then closed ("Close" in Ghostty's sheet). Raw bytes are teed as
# for ghostty. Underline keys that do not end a word are never committed here: use it with
# in-place typing.
ghostty_vim_cell() {
  cat <<'CELL'
# Runs in the Ghostty window opened by scripts/selftest/typing/run.sh (run_ghostty vim).
export LC_ALL=en_US.UTF-8
stty raw -echo </dev/tty
# vim sets the window title itself once it reads keys: the guard waits for that title, so
# no key reaches the terminal while it is still in line mode (which erases bytes, not
# characters).
/usr/bin/script -q /dev/null /usr/bin/vim -u NONE -N -n -i NONE --cmd "set encoding=utf-8" \
  -c "set backspace=indent,eol,start updatetime=300 title titlestring=${3// /\\ }" \
  -c "au CursorHoldI * silent write! ${(q)2}" -c startinsert < <(exec /usr/bin/tee "$1" </dev/tty)
CELL
}

