# Part of typing/run.sh, sourced by it, never run alone: the Notes, TextEdit, Mail and Pages cells.
# Side effects: as typing/run.sh, which sources it

# Notes keeps an empty note while it is selected, so emptying alone leaves one behind after each
# run. When the selected note is already empty, ⌘N selects it again instead of making another, so
# the note to type in is "the selected note once it is empty", new or reused.
notes_selected_empty_id() {
  osascript -e 'tell application "Notes"' -e 'set s to selection' \
    -e 'if (count of s) is 1 and plaintext of item 1 of s is "" then return id of item 1 of s' \
    -e 'end tell' 2>/dev/null
}
notes_empty_selected() { [[ -n "$(notes_selected_empty_id)" ]]; }
run_notes() {
  open -a Notes
  wait_until -i 0.3 15 front_ok Notes
  send_keys Notes "" '{cmd+n}' \
    >/dev/null || return 0
  local note=""
  wait_until -i 0.2 5 notes_empty_selected && note="$(notes_selected_empty_id)"
  if [[ -n "$note" ]]; then
    ledger_add notes_note "$note" "ghi chú thử trong Notes"
  else
    log_warn "Không đọc được ghi chú mới (quyền Automation cho Notes?): sẽ không xoá được nó"
  fi
  select_lynkkey; type_keys Notes
  shot_window Notes notes
  copy_all Notes
  # The {wait:MS} between shortcuts are fixed: nothing is read in between.
  send_keys Notes "" '{cmd+a}{wait:100}{delete}' >/dev/null
  [[ -n "$note" ]] && release notes_note "$note"
}
# Empties this run's note, checks that it is empty, then deletes it (to Recently Deleted). A note
# that is gone counts as released.
release_notes_note() { # note id
  # Output to a file, as in release_textedit_doc.
  osascript - "$1" <<'OSA' > "$WORK/release.out" 2>&1 && return 0
on run argv
  with timeout of 10 seconds
    tell application "Notes"
      if not (exists note id (item 1 of argv)) then return "gone"
      set n to note id (item 1 of argv)
      set body of n to ""
      if plaintext of n is not "" then error "the note is not empty"
      delete n
    end tell
  end timeout
  return "deleted"
end run
OSA
  log_warn "Không dọn được ghi chú thử trong Notes: ${$(<"$WORK/release.out")##*: }"
  return 1
}

# From the process list, not an Apple event: TextEdit busy with a sheet must not read as not running.
textedit_running() { pgrep -xq TextEdit; }
textedit_gone() { ! textedit_running; }
textedit_document_count() { osascript -e 'tell application "TextEdit" to count documents' 2>/dev/null; }
# This run's document is known by its TextEdit window id, never by being in front or by its name
# alone ("Untitled" is part of "Untitled 2"). The guard adds: TextEdit's front window is that one,
# with no sheet.
TEXTEDIT_WIN_ID=""
textedit_guard_extra() { # process
  [[ "$1" == TextEdit && -n "$TEXTEDIT_WIN_ID" ]] || return 0
  cat <<OSA
    tell application "TextEdit" to set fid to id of window 1
    if fid is not $TEXTEDIT_WIN_ID then error "front window of TextEdit is not this run's document"
    if (count of sheets of (value of attribute "AXFocusedWindow" of process "TextEdit")) > 0 then error "front window of TextEdit has a sheet (a dialog): not sending keys"
OSA
}
# This run's document, emptied and discarded with TextEdit's own "Delete" (why only that removes
# it: discard-textedit-document.applescript). A window that is gone counts as released.
release_textedit_doc() { # window id
  textedit_running || return 0
  # The status of a command, not of `out="$(…)"`: inside zsh's EXIT trap (cleanup) the latter is 0
  # even when the command failed.
  osascript "$HERE/discard-textedit-document.applescript" "$1" > "$WORK/release.out" 2>&1 && return 0
  log_warn "Không dọn được tài liệu thử của TextEdit (cửa sổ $1): ${$(<"$WORK/release.out")##*: }"
  return 1
}
# A TextEdit this run launched is quit only when it has no document left: the windows macOS
# restores at launch are the user's, and quitting with one of them open asks whether to keep it.
release_textedit_app() { # TextEdit
  textedit_running || return 0
  local n; n="$(textedit_document_count)"
  if [[ "$n" != 0 ]]; then
    log_detail "TextEdit để chạy: còn ${n:-?} tài liệu không phải của lượt này"
    return 0
  fi
  osascript -e 'tell application "TextEdit" to quit' >/dev/null 2>&1
  wait_until -i 0.3 10 textedit_gone && return 0
  log_warn "TextEdit chưa thoát"
  return 1
}
run_textedit() {
  if ! textedit_running; then
    # `launch` sends no open-application event: TextEdit opens no Untitled document and no Open
    # panel of its own; the documents macOS restores still open.
    osascript -e 'tell application "TextEdit" to launch' >/dev/null 2>&1
    if ! wait_until -i 0.3 15 textedit_running; then
      no_result "TextEdit không khởi động"
      return 0
    fi
    ledger_add textedit_app TextEdit "TextEdit, do lượt này khởi động"
  fi
  local made name
  made="$(osascript <<'OSA' 2>/dev/null
tell application "TextEdit"
  set d to make new document
  set n to name of d
  return ((id of first window whose name is n) as text) & tab & n
end tell
OSA
)"
  TEXTEDIT_WIN_ID="${made%%$'\t'*}"
  name="${made#*$'\t'}"
  if [[ "$TEXTEDIT_WIN_ID" != <-> ]]; then
    TEXTEDIT_WIN_ID=""
    no_result "không tạo được tài liệu mới trong TextEdit (quyền Automation cho TextEdit?)"
    return 0
  fi
  ledger_add textedit_doc "$TEXTEDIT_WIN_ID" "tài liệu thử \"$name\" của TextEdit (cửa sổ $TEXTEDIT_WIN_ID)"
  KEY_WINDOW="$TEXTEDIT_WIN_ID"
  osascript - "$TEXTEDIT_WIN_ID" <<'OSA' >/dev/null 2>&1
on run argv
  tell application "TextEdit"
    activate
    set index of window id ((item 1 of argv) as integer) to 1
  end tell
end run
OSA
  if ! wait_until -i 0.3 10 front_ok TextEdit "$name"; then
    log_error "Dừng: cửa sổ trước của TextEdit không phải tài liệu thử \"$name\"; không gõ."
    stop_run front "cửa sổ trước của TextEdit không phải tài liệu thử"
  fi
  local text=""
  if ! stopped; then
    select_lynkkey && type_keys TextEdit "$name"
    shot_window TextEdit textedit
  fi
  if ! stopped; then
    text="$(osascript - "$TEXTEDIT_WIN_ID" <<'OSA' 2>/dev/null
on run argv
  tell application "TextEdit" to return text of document of window id ((item 1 of argv) as integer)
end run
OSA
)"
    text="${text//$'\r'/$'\n'}"
  fi
  release textedit_doc "$TEXTEDIT_WIN_ID"
  release textedit_app TextEdit
  print -r -- "$text"
}

MAIL_COMPOSE="New Message"
MAIL_BODY='UI element 1 of scroll area 1 of group 1 of group 1 of front window'
mail_body_focused() {
  [[ "$(osascript -e "tell application \"System Events\" to tell process \"Mail\" to get value of attribute \"AXFocused\" of $MAIL_BODY" 2>/dev/null)" == true ]]
}
run_mail() {
  open -a Mail
  wait_until -i 0.3 15 front_ok Mail
  send_keys Mail "" '{cmd+n}' \
    >/dev/null || return 0
  wait_until -i 0.3 10 front_ok Mail "$MAIL_COMPOSE"
  guarded Mail "$MAIL_COMPOSE" "tell application \"System Events\" to tell process \"Mail\"
    set value of attribute \"AXFocused\" of $MAIL_BODY to true
  end tell" >/dev/null || return 0
  wait_until 3 mail_body_focused
  select_lynkkey; type_keys Mail "$MAIL_COMPOSE"
  shot_window Mail mail
  copy_all Mail "$MAIL_COMPOSE"
  discard_front_document Mail "$MAIL_COMPOSE"
}

# Status 0 when process $1 has no window titled with $2 left without a sheet: the window
# closed, or it asks whether to save.
document_closed_or_asking() {
  [[ "$(osascript - "$1" "$2" <<'OSA' 2>/dev/null
on run argv
  tell application "System Events" to tell process (item 1 of argv)
    repeat with w in windows
      if name of w contains (item 2 of argv) and (count of sheets of w) = 0 then return "open"
    end repeat
  end tell
  return "done"
end run
OSA
)" == done ]]
}

# Empties the focused text (⌘A ⌫), closes the front window (⌘W) of process $1 whose
# title contains $2, and answers a save prompt with the button that discards.
discard_front_document() {
  send_keys "$1" "$2" '{cmd+a}{wait:100}{delete}{wait:300}{cmd+w}' >/dev/null || return 0
  wait_until 5 document_closed_or_asking "$1" "$2"
  discard_save_sheet "$1" "$2"
}

# Answers the save prompt of the window of process $1 titled with $2 with the button that
# discards; warns when the window is still there (no sheet, or no such button).
discard_save_sheet() { # process title
  osascript - "$1" "$2" <<'OSA' >/dev/null 2>&1 || log_warn "Còn cửa sổ \"$2\" của $1, đóng tay giúp (không lưu)"
on run argv
  set p to item 1 of argv
  set t to item 2 of argv
  tell application "System Events" to tell process p
    repeat with w in windows
      if name of w contains t then
        if (count of sheets of w) = 0 then error "window still open"
        repeat with b in buttons of sheet 1 of w
          if name of b is in {"Don't Save", "Don’t Save", "Delete", "Delete Draft", "Revert Changes", "Terminate"} then
            click b
            -- The window closes: going on through `windows` would read past the shorter list.
            return
          end if
        end repeat
        error "no discard button"
      end if
    end repeat
  end tell
end run
OSA
}


# Pages (com.apple.Pages, Pages Creator Studio; the older com.apple.iWork.Pages, also named Pages,
# asks at launch to be replaced by it): a blank document made through Pages' AppleScript (`make new
# document`, which skips the template chooser), closed without saving. Keys go only to that window: its title must be new
# (not among the titles before), and every later key is guarded by it.
run_pages() {
  local before title
  open -b com.apple.Pages || { no_result "không mở được Pages"; return 0; }
  wait_until -i 0.5 20 is_frontmost Pages || { no_result "Pages không lên trước sau 20 giây"; return 0; }
  sleep 2  # Fixed: Pages takes `make` once its launch windows are up; nothing to read
  before="$(window_names Pages)"
  osascript -e 'tell application id "com.apple.Pages" to make new document' >/dev/null \
    || { no_result "Pages không tạo được tài liệu mới"; return 0; }
  wait_until -i 0.3 5 eval '[[ -n "$(front_window_name Pages)" && ", $before, " != *", $(front_window_name Pages), "* ]]'
  title="$(front_window_name Pages)"
  if [[ -z "$title" || ", $before, " == *", $title, "* ]]; then
    no_result "Pages: cửa sổ trước không phải tài liệu của lượt chạy (\"$title\")"
    return 0
  fi
  select_lynkkey; type_keys Pages "$title"
  shot_window Pages pages
  copy_all Pages "$title"
  local saved=""
  if front_ok Pages "$title"; then
    saved="$(osascript -e 'tell application id "com.apple.Pages" to get POSIX path of (file of front document as alias)' 2>/dev/null)"
    osascript -e 'tell application id "com.apple.Pages" to close front document saving no' >/dev/null 2>&1
  fi
  sleep 1.5
  [[ "$(window_names Pages)" != *"$title"* ]] || log_warn "Còn tài liệu Pages \"$title\" của lượt chạy, đóng tay giúp (không lưu)"
  [[ -n "$saved" ]] && release_pages_file "$saved"
  return 0
}
# Pages autosaves a new document into its iCloud Drive folder once it is edited, and closing it
# without saving keeps that file. The file is moved to the Trash through Finder (the folder is
# closed to the shell).
release_pages_file() { # POSIX path
  osascript -e 'on run argv' -e 'tell application "Finder"' -e 'if exists (POSIX file (item 1 of argv) as text) then delete (POSIX file (item 1 of argv) as alias)' \
    -e 'end tell' -e 'end run' "$1" >/dev/null 2>&1 && { log_detail "đã chuyển tài liệu thử của Pages vào Thùng rác: ${1:t}"; return 0; }
  log_warn "Không chuyển được tài liệu thử của Pages vào Thùng rác: $1"
  return 1
}
