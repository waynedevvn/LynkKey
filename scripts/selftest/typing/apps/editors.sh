# Part of typing/run.sh, sourced by it, never run alone: the Sublime Text, Obsidian, Notion, Zed and Xcode cells.
# Side effects: as typing/run.sh, which sources it

# Sublime Text (System Events process "sublime_text"): an empty file of this run in a new
# window of its own (`subl -n`), so ⌘W and the save prompt only ever concern this file.
# Read with ⌘A ⌘C, not by saving and reading the file back: an unregistered copy may ask
# to buy a license after a save, a dialog the script must not answer for the user.
SUBLIME_PROC=sublime_text
SUBLIME_CLI="/Applications/Sublime Text.app/Contents/SharedSupport/bin/subl"
SELFTEST_TITLE=lynkkey-selftest
# Status 0 when this run's Sublime window is the focused one; if not, raises it (it can
# open behind another window of the app).
sublime_front() {
  front_ok "$SUBLIME_PROC" "$SELFTEST_TITLE" && return 0
  osascript -e "tell application \"System Events\" to tell process \"$SUBLIME_PROC\"
    set frontmost to true
    perform action \"AXRaise\" of (first window whose name contains \"$SELFTEST_TITLE\")
  end tell" >/dev/null 2>&1
  return 1
}
sublime_closed() { [[ "$(window_names "$SUBLIME_PROC")" != *"$SELFTEST_TITLE"* ]]; }
run_sublime() {
  local file="$WORK/$SELFTEST_TITLE.txt"
  : > "$file"
  "$SUBLIME_CLI" -n "$file" >/dev/null 2>&1
  wait_until -i 0.5 15 sublime_front
  select_lynkkey; type_keys "$SUBLIME_PROC" "$SELFTEST_TITLE"
  shot_window "$SUBLIME_PROC" sublime
  copy_all "$SUBLIME_PROC" "$SELFTEST_TITLE"
  # Revert, not answer the save prompt: ⌘W on a dirty buffer opens a save dialog whose button has
  # to be found by its English label. `subl --command` acts on the focused window, so it runs only
  # while this run's window is the focused one (front_ok checks its title).
  front_ok "$SUBLIME_PROC" "$SELFTEST_TITLE" && "$SUBLIME_CLI" --background --command revert >/dev/null 2>&1
  sleep 0.5
  send_keys "$SUBLIME_PROC" "$SELFTEST_TITLE" \
    '{cmd+w}' >/dev/null || return 0
  wait_until 5 sublime_closed
  sublime_closed || log_warn "Còn tab \"$SELFTEST_TITLE\" của Sublime Text (có thể còn hộp thoại lưu), đóng tay giúp (Don't Save)"
}

# An editor with its own text engine (Zed, Xcode), opened by its command-line tool on an
# empty file of this run, in a window of its own: $1 the System Events process, the rest
# the command that opens a file (the file is appended). After the text is read back the
# file is emptied and saved (it is this run's own file), so ⌘W closes it without asking.
editor_front() { # process
  front_ok "$1" "$SELFTEST_TITLE" && return 0
  osascript -e "tell application \"System Events\" to tell process \"$1\"
    set frontmost to true
    perform action \"AXRaise\" of (first window whose name contains \"$SELFTEST_TITLE\")
  end tell" >/dev/null 2>&1
  return 1
}
editor_closed() { [[ "$(window_names "$1")" != *"$SELFTEST_TITLE"* ]]; }
cli_editor() { # process command...
  local proc="$1"; shift
  local file="$WORK/$SELFTEST_TITLE.${CLI_EDITOR_EXT:-txt}"
  : > "$file"
  "$@" "$file" >/dev/null 2>&1
  # An app started by the command can drop the file while it restores its own windows
  # (Xcode at launch: the welcome window and the last project, no file): ask again.
  local i
  for i in {1..60}; do
    editor_front "$proc" && break
    (( i % 10 == 0 )) && "$@" "$file" >/dev/null 2>&1
    sleep 0.5
  done
  select_lynkkey; type_keys "$proc" "$SELFTEST_TITLE"
  shot_window "$proc" "${(L)proc}"
  copy_all "$proc" "$SELFTEST_TITLE"
  send_keys "$proc" "$SELFTEST_TITLE" '{cmd+a}{wait:100}{delete}{wait:200}{cmd+s}{wait:500}{cmd+w}' >/dev/null || return 0
  # Zed closes the tab but keeps the window, named after the file it was opened on.
  # Closed one at a time: the list of windows shrinks with each click.
  wait_until 3 editor_closed "$proc" || osascript -e "tell application \"System Events\" to tell process \"$proc\"
    repeat 5 times
      if not (exists (first window whose name contains \"$SELFTEST_TITLE\")) then exit repeat
      click (first button of (first window whose name contains \"$SELFTEST_TITLE\") whose subrole is \"AXCloseButton\")
      delay 0.5
    end repeat
  end tell" >/dev/null 2>&1
  wait_until 10 editor_closed "$proc"
  editor_closed "$proc" || log_warn "Còn cửa sổ \"$SELFTEST_TITLE\" của $proc, đóng tay giúp (không lưu)"
}
# Obsidian (CodeMirror in Electron), in a temporary vault of this run: the user's vaults may sync
# (iCloud), so nothing is written to them. Obsidian keeps its vault list in obsidian.json; it is
# copied, the temporary vault added and the user's vaults marked not open (so none of their windows
# opens), then in cleanup, also after a stop, the copy is put back and whatever the run added next
# to it (the vault's own settings file, snapshot and Quick Look folders) removed. Obsidian has to
# be closed while the file is changed: a running Obsidian is quit (normally). Seen in 1.15.1:
# obsidian://open?vault=…&file=… opens the note in a window titled
# "lynkkey-selftest - lynkkey-selftest - Obsidian <version>" with the caret in the empty body.
OBS_DIR="$HOME/Library/Application Support/obsidian"
OBS_ID=da5e1f7e5700beef
OBS_SAVED=0
obs_gone() { ! pgrep -xq Obsidian; }
obs_quit() {
  obs_gone && return 0
  osascript -e 'tell application "Obsidian" to quit' >/dev/null 2>&1
  wait_until 10 obs_gone
}
obs_cleanup() {
  (( OBS_SAVED )) || return 0
  obs_quit || log_warn "Obsidian chưa thoát; vẫn khôi phục danh sách kho"
  cp "$WORK/obsidian.json" "$OBS_DIR/obsidian.json"
  local f
  for f in "$OBS_DIR"/*(N); do
    grep -qxF "${f:t}" "$WORK/obsidian.before" || rm -rf "$f"
  done
  OBS_SAVED=0
}
run_obsidian() {
  local vault="$WORK/$SELFTEST_TITLE" key
  [[ -f "$OBS_DIR/obsidian.json" ]] || { log_error "Dừng: không thấy $OBS_DIR/obsidian.json"; stop_run front "Obsidian chưa mở lần nào trên máy"; return 0; }
  pgrep -xq Obsidian && log_detail "Obsidian đang chạy: thoát Obsidian để thêm kho tạm"
  obs_quit || { log_error "Dừng: Obsidian không thoát"; stop_run front "Obsidian không thoát"; return 0; }
  mkdir -p "$vault"; : > "$vault/$SELFTEST_TITLE.md"
  cp "$OBS_DIR/obsidian.json" "$WORK/obsidian.json"
  ls "$OBS_DIR" > "$WORK/obsidian.before"
  OBS_SAVED=1
  for key in $(plutil -extract vaults raw "$OBS_DIR/obsidian.json" 2>/dev/null); do
    plutil -replace "vaults.$key.open" -bool false "$OBS_DIR/obsidian.json"
  done
  plutil -insert "vaults.$OBS_ID" -json "{\"path\":\"$vault\",\"ts\":${EPOCHSECONDS}000,\"open\":true}" "$OBS_DIR/obsidian.json"
  open "obsidian://open?vault=$SELFTEST_TITLE&file=$SELFTEST_TITLE"
  wait_until -i 0.5 20 editor_front Obsidian
  select_lynkkey; type_keys Obsidian "$SELFTEST_TITLE"
  copy_all Obsidian "$SELFTEST_TITLE"
  obs_cleanup
}
# Notion (Electron, its own block editor): a new private page of this run, moved to Trash at
# the end. Its accessibility tree comes and goes (empty for minutes after a while), so the
# steps check the window title, the one thing it always reports. Seen in Notion
# 7.44.1, English UI:
# - ⌘N shows a menu (New page, New chat, …); "1" picks New page, which opens in a new tab of
#   the front window, titled "New page", in Private, the focus in its title. From a titled page,
#   a title that stays the old one means the menu did not come (Notion still loading): stop.
# - The title is pasted (the input source must not touch it), Return moves the caret into
#   the empty body, and the window title becomes the page's.
# - The page menu is the "•••" pop-up button "Actions" 24 pt from the window's right edge,
#   61 pt below its top (clicked there: the button is not always in the tree). It opens
#   with a search field focused; "Move to Trash" pasted there
#   and Return trash the page, and its tab shows the page that was open before; ⌘W closes
#   that tab, the one ⌘N opened.
notion_paste() { # text: pasted into Notion's focus through the clipboard (restored by cleanup)
  printf '%s' "$1" | LC_ALL=en_US.UTF-8 pbcopy  # pbcopy reads bytes in the locale's encoding
  send_keys Notion "" '{cmd+v}' >/dev/null
}
notion_title_is() { front_ok Notion "$1"; }
# The page's part of the window title: from Notion 7.48 the title goes on with " | " and the
# workspace name.
notion_front_title() {
  local t="$(osascript -e 'tell application "System Events" to tell process "Notion" to get name of window 1' 2>/dev/null)"
  print -r -- "${t%% | *}"
}
# The language Notion shows, told apart by the name of its File menu, the only text checked
# in each language (Notion 7.43, macOS 27); prints the page menu's "Move to Trash" and the
# title of a page that has none yet.
notion_ui_text() { # trash | untitled
  local vi=0
  [[ "$(osascript -e 'tell application "System Events" to tell process "Notion" to get name of menu bar item 3 of menu bar 1' 2>/dev/null)" == "Tệp" ]] && vi=1
  case "$1:$vi" in
    trash:1) print -r -- "Chuyển vào Thùng rác" ;;
    trash:0) print -r -- "Move to Trash" ;;
    untitled:1) print -r -- "Trang mới" ;;
    untitled:0) print -r -- "New page" ;;
  esac
}
notion_trash_label() { notion_ui_text trash; }
# The window on the main display, inside it, for the run: the page menu's "•••" sits at the
# window's top right, and a window wider than the display or on another display puts it
# where the click cannot reach. NOTION_FRAME keeps the frame to put back.
NOTION_FRAME=""
notion_fit_window() {
  NOTION_FRAME="$(osascript -e 'tell application "System Events" to tell process "Notion" to get {position, size} of window 1' 2>/dev/null)"
  osascript -e 'tell application "System Events" to tell process "Notion"
    set position of window 1 to {40, 60}
    set size of window 1 to {1200, 800}
  end tell' >/dev/null 2>&1
}
notion_restore_window() {
  local f="${NOTION_FRAME//[[:space:]]/}"
  [[ "$f" =~ '^(-?[0-9]+),(-?[0-9]+),([0-9]+),([0-9]+)$' ]] || return 0
  osascript -e "tell application \"System Events\" to tell process \"Notion\"
    set position of window 1 to {$match[1], $match[2]}
    set size of window 1 to {$match[3], $match[4]}
  end tell" >/dev/null 2>&1
}
notion_trash() { # title the page has now
  local title="$1" xy
  # Only while this run's page is in front, so the click can only reach its "•••". Esc first:
  # with the text still selected after the read-back, the click did not open the menu (the
  # paste and Return then went into the page). The page bar, and its "•••", is drawn only
  # while the pointer hovers over it, hence a real pointer move before the click (Pointer.swift).
  if ! xy="$(osascript -e "tell application \"System Events\" to tell process \"Notion\"
    if not frontmost then error \"not front\"
    set n to name of window 1
    if n is not \"$title\" and n does not start with \"$title | \" then error \"not the page\"
    set {x, y} to position of window 1
    set {w, h} to size of window 1
    return ((x + w - 24) as text) & \" \" & ((y + 61) as text)
  end tell" 2>/dev/null)" || ! post_keys '{esc}' --delay 150 --jitter 0 --word-pause 0; then
    log_warn "Không bấm được menu của trang Notion: trang \"$title\" còn trong mục riêng tư, xoá tay giúp"
    return 0
  fi
  sleep 0.3
  $POINTER click ${=xy}
  sleep 0.8  # Fixed: the menu fades in before its search field takes keys; nothing to read
  notion_paste "$(notion_trash_label)"
  sleep 0.8  # Fixed: the list filters as the text arrives; nothing to read
  send_keys Notion "" '{return}' >/dev/null
  # Trashed: the tab shows the page open before. Not: the paste and Return went into this
  # run's own page (the menu did not open), and the page is left for the user.
  if wait_until 5 eval '! notion_title_is "$title"'; then
    send_keys Notion "" '{cmd+w}' >/dev/null
  else
    log_warn "Trang Notion \"$title\" chưa vào Thùng rác, xoá tay giúp"
  fi
}
run_notion() {
  local before untitled
  open -a Notion
  wait_until -i 0.5 30 front_ok Notion ""
  notion_fit_window
  before="$(notion_front_title)"
  untitled="$(notion_ui_text untitled)"
  send_keys Notion "" '{cmd+n}{wait:1000}1' >/dev/null || {
    # Notion lost the front after ⌘N may have run: a page that is new is in front.
    [[ "$(notion_front_title)" == "$untitled" && "$before" != "$untitled" ]] && notion_trash "$untitled"
    notion_restore_window
    return 0
  }
  # A new page is titled "Untitled" in Notion's language ("New page", "Trang mới"), and only a
  # window with that title is taken as this run's page: another view (Notion's Library, "Thư
  # viện") also changes the title, and pasting or opening the page menu there would act on the
  # user's workspace. From an untitled page the title does not change (the window title is the
  # one thing the tree always reports), so the next step decides: the title pasted into the
  # focused field must become the window's, or the page is moved to Trash.
  local page=""
  notion_new_page() {
    page="$(notion_front_title)"
    [[ "$page" == "$untitled" ]]
  }
  if ! wait_until 5 notion_new_page; then
    log_error "Dừng: Notion chưa mở trang mới (cửa sổ vẫn là \"$before\"); có thể Notion còn đang tải — không gõ gì"
    stop_run front "Notion chưa mở trang mới"
    notion_restore_window
    return 0
  fi
  [[ "$page" == "$untitled" ]] && sleep 1  # Fixed: a title that stays untitled gives no signal that the new tab drew
  sleep 0.5  # Fixed: the title field takes keys once the page is drawn; nothing to read
  notion_paste "$SELFTEST_TITLE"
  sleep 0.5
  # No title in the guard: the window title follows the title field as the paste lands.
  send_keys Notion "" '{return}' >/dev/null
  if ! wait_until 5 notion_title_is "$SELFTEST_TITLE"; then
    log_error "Dừng: trang mới của Notion không nhận tiêu đề \"$SELFTEST_TITLE\" — không gõ gì"
    stop_run front "trang mới của Notion không nhận tiêu đề"
    notion_trash "$page"
    notion_restore_window
    return 0
  fi
  select_lynkkey; type_keys Notion "$SELFTEST_TITLE"
  shot_window Notion notion
  copy_all Notion "$SELFTEST_TITLE"
  notion_trash "$SELFTEST_TITLE"
  notion_restore_window
}
# Zed: GPUI, its own text input, not AppKit's text system.
run_zed() { cli_editor Zed /Applications/Zed.app/Contents/MacOS/cli -n; }
# Xcode's source editor; xed opens the file in Xcode.
run_xcode() { cli_editor Xcode /usr/bin/xed; }
run_xcodeswift() { CLI_EDITOR_EXT=swift cli_editor Xcode /usr/bin/xed; }

