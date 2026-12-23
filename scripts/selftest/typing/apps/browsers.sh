# Part of typing/run.sh, sourced by it, never run alone: the browser cells and the online documents (gdocs, gdocssafari, wordweb).
# Side effects: as typing/run.sh, which sources it

# --- one function per app; each prints the text typed ---------------------------------
# Safari and Chrome are driven with `open`, CGEvent keys and System Events queries only:
# scripting them directly needs a separate Automation permission per browser.
window_names() {
  osascript -e 'on run argv' -e 'tell application "System Events" to get name of every window of process (item 1 of argv)' \
    -e 'end run' "$1" 2>/dev/null
}
close_test_tab() {
  for _ in 1 2 3; do
    send_keys "$1" "$PAGE_TITLE" '{cmd+w}' \
      >/dev/null || break
    wait_until 3 test_page_closed "$1" && return 0
  done
  log_warn "Còn tab \"$PAGE_TITLE\" trong $1, đóng tay giúp"
}

test_page_closed() { [[ "$(window_names "$1")" != *"$PAGE_TITLE"* ]]; }

# Opens the test page in browser $1 (app name) and waits until process $2 is frontmost
# with the page in its focused window (the title comes from the loaded page). Not there in
# time: type_keys's guard reports it and stops the run.
open_test_page() { open_test_page_of "$PAGE" "$1" "$2"; }
open_test_page_of() { # page file, browser app name, process
  local file="$1"; shift
  open -a "$1" "$file"
  wait_until -i 0.3 5 front_ok "$2" "$PAGE_TITLE" && return 0
  # `open -a` on a running Safari has been seen to load the page without bringing Safari to the
  # front; `activate` then did. Only the app being tested is activated.
  osascript -e "tell application \"$1\" to activate" >/dev/null 2>&1
  wait_until -i 0.3 10 front_ok "$2" "$PAGE_TITLE"
}

# Puts the keyboard focus in the test page's text field of browser process $1 when the page does
# not report it (title without "[focus]"): Safari can open the page with the focus in its address
# field, and the page's autofocus does not take it back. When the focus is in Safari's address
# field (confirmed through Accessibility), sends Tab to reach the page's first field; otherwise
# clicks the middle of the browser's focused window, which the text field covers
# (scripts/lib/page-frame.sh). A click, not a script in the page: it needs no browser setting. Acts only while the browser is
# frontmost with the test page in that window; tries up to three times; whether it worked is
# judged by type_keys's guard. Called before select_lynkkey so the source is chosen with the field
# focused (scripts/CLAUDE.md): with macOS's "Automatically switch to a document's input source" on,
# a source chosen while the address field had the focus can be switched back when the focus moves
# into the field.
focus_test_field() { # process
  stopped && return 1
  wait_until -i 0.3 2 front_ok "$1" "$FOCUS_TITLE" && return 0
  log_warn "$1: ô nhập của trang thử chưa có focus, bấm vào ô"
  # Under a busy Mac one click can fail to move the focus out of Safari's address field: click
  # again, up to three times.
  local out try
  for try in 1 2 3; do
    # Focus in Safari's address field ("smart search field"): clicks can fail to take it out
    # under load; Tab moves it to the page's first field. Sent only when that field is confirmed
    # to hold the focus, never into a page's text field.
    if ! out="$(osascript -e "$(front_guard "$1" "$PAGE_TITLE")" -e "
    tell application \"System Events\" to tell process \"$1\"
      try
        if description of (value of attribute \"AXFocusedUIElement\") is \"smart search field\" then return \"tab\"
      end try
      set w to value of attribute \"AXFocusedWindow\"
      set {x, y} to position of w
      set {sw, sh} to size of w
      return ((x + sw / 2) as integer as text) & \" \" & ((y + sh / 2) as integer as text)
    end tell" 2>&1)"; then
      log_warn "$1: không bấm được vào ô nhập của trang thử: $out"
    elif [[ "$out" == tab ]]; then
      post_keys '{tab}' --delay 150 --jitter 0 --word-pause 0 || return 1
    elif [[ "$out" =~ '^-?[0-9]+ -?[0-9]+$' ]]; then
      $POINTER click ${=out}
    else
      log_warn "$1: không đọc được vị trí cửa sổ để bấm: $out"
    fi
    wait_until -i 0.3 5 front_ok "$1" "$FOCUS_TITLE" && return 0
    (( try < 3 )) && log_warn "$1: vẫn chưa có focus, bấm lại (lần $((try + 1)))"
  done
  return 0
}

run_safari() {
  open_test_page Safari Safari
  focus_test_field Safari; select_lynkkey; type_keys Safari "$FOCUS_TITLE"
  shot_window Safari safari
  copy_all Safari "$FOCUS_TITLE"
  close_test_tab Safari
}

run_chrome() {
  open_test_page "Google Chrome" "Google Chrome"
  focus_test_field "Google Chrome"; select_lynkkey; type_keys "Google Chrome" "$FOCUS_TITLE"
  shot_window "Google Chrome" chrome
  copy_all "Google Chrome" "$FOCUS_TITLE"
  close_test_tab "Google Chrome"
}

# gdocs, gdocssafari, wordweb: a document this run created (the header of run.sh). Its tab title (the
# document's name, then " - Google Docs" or, with a Vietnamese Google interface, " - Google Tài
# liệu"; Word: the name ending in ".docx") is the window title every key checks. WD_APP /
# WD_PROC: the browser of the cell (Chrome; Safari for gdocssafari).
WD_APP="Google Chrome"; WD_PROC="Google Chrome"
webdoc_front_title() {
  osascript - "$WD_PROC" <<'OSA' 2>/dev/null
on run argv
  set p to item 1 of argv
  tell application "System Events"
    set fp to name of (first process whose frontmost is true)
    if fp is not p then return ""
    return name of (value of attribute "AXFocusedWindow" of process p)
  end tell
end run
OSA
}
webdoc_front_url() {
  case "$WD_APP" in
    Safari) osascript -e 'tell application "Safari" to return URL of current tab of front window' 2>/dev/null ;;
    *) osascript -e "tell application \"$WD_APP\" to return URL of active tab of front window" 2>/dev/null ;;
  esac
}
# The front tab's title without the browser's suffix (Chrome adds " - Google Chrome - <profile>",
# Safari adds nothing), if it is such a document.
webdoc_doc_title() { # gdocs | gdocssafari | wordweb
  local w="$(webdoc_front_title)"
  w="${w%% - Google Chrome*}"
  case "$1" in
    gdocs|gdocssafari) [[ "$w" == *" - Google Docs" || "$w" == *" - Google Tài liệu" ]] || return 1 ;;
    wordweb) [[ "$w" == *".docx" ]] || return 1 ;;
  esac
  print -r -- "$w"
}
webdoc_has_doc() { webdoc_doc_title "$1" >/dev/null; }
webdoc_title_changed() { [[ "$(webdoc_front_title)" != "$1" ]]; }
# The link a new document settles on: docs.new and word.new redirect (through the sign-in
# page when the browser is not signed in) before the editor's own link.
webdoc_url_settled() { # gdocs | gdocssafari | wordweb
  local u="$(webdoc_front_url)"
  case "$1" in
    gdocs|gdocssafari) [[ "$u" == https://docs.google.com/document/d/* ]] ;;
    wordweb) [[ "$u" == https://* && "$u" != https://word.new* && "$u" != *login* ]] ;;
  esac
}
# The front tab has finished loading: the document's body comes after its tab title. Chrome
# says so in its AppleScript dictionary; Safari's has no such property, so a Safari tab counts
# as loaded once its title and link are there.
webdoc_loaded() {
  [[ "$WD_APP" == Safari ]] && return 0
  [[ "$(osascript -e "tell application \"$WD_APP\" to return loading of active tab of front window" 2>/dev/null)" == false ]]
}
# The document's tab in front: the --doc-file link (the front tab when it already shows it), or
# a new document. Status 1 (run stopped) when no such tab comes up.
webdoc_open() { # gdocs | gdocssafari | wordweb
  local url="" before
  [[ -n "$DOC_FILE" && -s "$DOC_FILE" ]] && url="$(<"$DOC_FILE")"
  if [[ -n "$url" && "$(webdoc_front_url)" == "$url" ]] && webdoc_has_doc "$1"; then
    return 0
  fi
  before="$(webdoc_front_title)"
  if [[ -n "$url" ]]; then
    open -a "$WD_APP" "$url"
  else
    case "$1" in
      gdocs|gdocssafari) open -a "$WD_APP" https://docs.new ;;
      wordweb) open -a "$WD_APP" https://word.new ;;
    esac
  fi
  wait_until -i 0.2 3 webdoc_title_changed "$before"
  # 60 s: a new Word document goes through several pages before its editor.
  if ! wait_until -i 0.2 60 webdoc_has_doc "$1" || ! wait_until -i 0.2 10 webdoc_url_settled "$1"; then
    log_error "Dừng: sau 60 giây tab trước của $WD_APP chưa là tài liệu $1 (đang là \"$(webdoc_front_title)\"); không gõ gì."
    log_hint "Đăng nhập tài khoản Google hay Microsoft trong $WD_APP rồi chạy lại."
    stop_run front "tab tài liệu $1 không lên trước trong 60 giây"
    return 1
  fi
  wait_until -i 0.1 15 webdoc_loaded
  # Fixed: Word for the web still moves the caret after its tab has loaded (the first keys
  # landed at the end of the text), and nothing readable says when its editor is ready.
  [[ "$1" == wordweb ]] && sleep 2
  if [[ -z "$url" ]]; then
    url="$(webdoc_front_url)"
    log_detail "$WD_APP: tài liệu mới $url (nằm lại trong tài khoản, xoá tay khi không cần)" >&2
    [[ -z "$DOC_FILE" ]] || print -r -- "$url" > "$DOC_FILE"
  fi
}
# One click into the middle of the front window, below the browser's toolbar and inside the
# page: the document's body takes the keyboard focus, as when the user clicks into it.
webdoc_click_body() { # title
  stopped && return 1
  local xy
  xy="$(guarded "$WD_PROC" "$1" 'tell application "System Events" to tell process "'"$WD_PROC"'"
    set w to value of attribute "AXFocusedWindow"
    set {x, y} to position of w
    set {sw, sh} to size of w
    return ((x + sw / 2) as integer as text) & " " & ((y + sh * 0.55) as integer as text)
  end tell')" || return 1
  $POINTER click ${=xy}
}
run_webdoc() { # gdocs | gdocssafari | wordweb
  local title
  osascript -e "tell application \"$WD_APP\" to activate" >/dev/null 2>&1
  wait_until -i 0.2 3 front_ok "$WD_PROC"
  webdoc_open "$1" || return 0
  title="$(webdoc_doc_title "$1")"
  webdoc_click_body "$title" || return 0
  select_lynkkey
  type_keys "$WD_PROC" "$title"
  shot_window "$WD_PROC" "$1"
  local text
  text="$(COPY_ALLOW_EMPTY=1 copy_all "$WD_PROC" "$title")"
  if [[ -z "$text" ]]; then
    log_error "Dừng: ⌘A ⌘C sau khi gõ không chép ra chữ nào: phím không tới tài liệu, không có kết quả."
    stop_run front "phím không tới tài liệu: đọc lại không có chữ"
    return 0
  fi
  # The keys never give more characters than they have keys, and the text they give starts
  # with their first letter: anything else was in the document before (it is not deleted).
  local LC_ALL=en_US.UTF-8  # lengths and letters in characters, not bytes
  if (( ${#text} > ${#KEYS} + 2 )) || [[ "${(L)text[1]}" != "${(L)KEYS[1]}" ]]; then
    log_error "Dừng: tài liệu trong tab \"$title\" có chữ khác ngoài phím vừa gõ (\"${text[1,80]}\"); không xoá gì."
    stop_run front "tài liệu trong tab trước của $WD_APP không trống"
    return 0
  fi
  print -r -- "$text"
  send_keys "$WD_PROC" "$title" '{cmd+a}{wait:200}{delete}' >/dev/null
}
run_gdocs() { run_webdoc gdocs; }
run_gdocssafari() { WD_APP=Safari; WD_PROC=Safari; run_webdoc gdocssafari; }
run_wordweb() { run_webdoc wordweb; }

run_edge() {
  open_test_page "Microsoft Edge" "Microsoft Edge"
  focus_test_field "Microsoft Edge"; select_lynkkey; type_keys "Microsoft Edge" "$FOCUS_TITLE"
  shot_window "Microsoft Edge" edge
  copy_all "Microsoft Edge" "$FOCUS_TITLE"
  close_test_tab "Microsoft Edge"
}

run_firefox() {
  open_test_page Firefox firefox
  focus_test_field firefox; select_lynkkey; type_keys firefox "$FOCUS_TITLE"
  shot_window firefox firefox
  copy_all firefox "$FOCUS_TITLE"
  close_test_tab firefox
}

run_browser() { # app name, process, cell
  open_test_page "$1" "$2"
  focus_test_field "$2"; select_lynkkey; type_keys "$2" "$FOCUS_TITLE"
  shot_window "$2" "$3"
  copy_all "$2" "$FOCUS_TITLE"
  close_test_tab "$2"
}
run_brave() { run_browser "Brave Browser" "Brave Browser" brave; }
run_vivaldi() { run_browser Vivaldi Vivaldi vivaldi; }
# Zen opens a page handed from another app (`open -a`, its own -new-tab) in a "Little Zen" window
# when its link routing says so, and ⌘⇥ back to Zen brings the main window forward, so
# {appswitch} never returns to the test page. The page is loaded in the main window instead: ⌘L,
# its file URL pasted with ⌘V (the clipboard is restored at exit), Return. ⌘T opens no tab there.
open_zen_tab() {
  osascript -e 'tell application "Zen" to activate' >/dev/null 2>&1
  wait_until -i 0.3 10 front_ok zen || return 0
  print -rn -- "file://$PAGE" | pbcopy
  send_keys zen "" '{cmd+l}{wait:800}{cmd+v}{wait:500}{return}' >/dev/null || return 0
  wait_until -i 0.3 10 front_ok zen "$PAGE_TITLE"
}
run_zen() {
  open_zen_tab
  focus_test_field zen; select_lynkkey; type_keys zen "$FOCUS_TITLE"
  shot_window zen zen
  copy_all zen "$FOCUS_TITLE"
  close_test_tab zen
}

