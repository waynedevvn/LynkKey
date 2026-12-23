# Part of typing/run.sh, sourced by it, never run alone: the focused cell (the text box the caller focused).
# Side effects: as typing/run.sh, which sources it

# focused: the text box the caller focused. The cell runs in a subshell, so the bundle ID of the
# process it recorded reaches bundle_id through a file.
FOCUSED_BUNDLE_FILE="$WORK/focused.bundle"
focused_bundle() {
  if [[ -s "$FOCUSED_BUNDLE_FILE" ]]; then cat "$FOCUSED_BUNDLE_FILE"
  else osascript -e 'tell application "System Events" to get bundle identifier of first process whose frontmost is true' 2>/dev/null
  fi
}
# Fields (separated by U+001F, ended by ".") of the front process and its focused element:
# name, bundle ID, focused window's title, role, subrole, AXEditable, "role|position|size".
# Chromium and Electron build the accessibility tree of web content only when asked
# (AXManualAccessibility for Electron, AXEnhancedUserInterface for Chrome). The first time an app
# is asked, its tree takes a few seconds to come, so the focused element is read again until it
# has a role, for up to 6 seconds; without the tree the focused element of a page is missing.
focused_probe() {
  osascript <<'OSA' 2>/dev/null
tell application "System Events"
  set d to character id 31
  set fp to first process whose frontmost is true
  set pn to name of fp as text
  try
    set value of attribute "AXManualAccessibility" of fp to true
  end try
  try
    set value of attribute "AXEnhancedUserInterface" of fp to true
  end try
  repeat 12 times
    delay 0.5
    try
      set probeRole to role of (value of attribute "AXFocusedUIElement" of fp) as text
      if probeRole is not "missing value" and probeRole is not "" then exit repeat
    end try
  end repeat
  set bid to ""
  set ft to ""
  set fr to ""
  set fs to ""
  set fe to ""
  set fid to ""
  try
    set bid to bundle identifier of fp as text
  end try
  try
    set ft to name of (value of attribute "AXFocusedWindow" of fp) as text
    if ft is "missing value" then set ft to ""
  end try
  try
    set f to value of attribute "AXFocusedUIElement" of fp
    set fr to role of f as text
    set fid to fr & "|" & (position of f as text) & "|" & (size of f as text)
    try
      set fs to subrole of f as text
      if fs is "missing value" then set fs to ""
    end try
    try
      set fe to value of attribute "AXEditable" of f as text
    end try
  end try
  return pn & d & bid & d & ft & d & fr & d & fs & d & fe & d & fid & d & "."
end tell
OSA
}
# Bundle IDs of the apps this script runs under (its ancestor processes inside an .app).
runner_bundle_ids() {
  local pid=$$ cmd app id
  while (( pid > 1 )); do
    cmd="$(ps -o comm= -p $pid 2>/dev/null)"
    if [[ "$cmd" == *.app/Contents/* ]]; then
      app="${cmd%%.app/Contents/*}.app"
      id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null)"
      [[ -z "$id" ]] || print -r -- "$id"
    fi
    pid="$(ps -o ppid= -p $pid 2>/dev/null | tr -d '[:space:]')"
  done
}
# The reason the focused element is not a text box to type into, or nothing when it is: a text
# role unless AXEditable says false, or another role (a web area, a group) with AXEditable true.
# A settable AXValue alone proves nothing (sliders have one). Secure text fields never.
focused_box_refusal() { # role subrole editable
  [[ "$2" != AXSecureTextField ]] || { print -r -- "ô đang focus là ô mật khẩu"; return; }
  case "$1" in
    AXTextArea|AXTextField|AXComboBox)
      [[ "$3" != false ]] || print -r -- "ô đang focus ($1) chỉ đọc (AXEditable false)" ;;
    "") print -r -- "không đọc được phần tử đang focus" ;;
    *) [[ "$3" == true ]] || print -r -- "phần tử đang focus ($1) không phải ô gõ (không phải AXTextArea, AXTextField, AXComboBox, và AXEditable không là true)" ;;
  esac
}
# The window title the keys are guarded on, without a leading unread counter such as "(3) " that
# a web page puts in its tab title and changes whenever a notification arrives. The guard matches
# a substring, so the rest of the title still pins the window.
focused_title() {
  if [[ "$1" =~ '^\([0-9]+\) (.*)$' ]]; then print -r -- "$match[1]"; else print -r -- "$1"; fi
}

run_focused() {
  local d=$'\x1f' out proc bid title role sub ed fid reason q_title text rest now
  local -a p
  out="$(focused_probe)"
  p=("${(@ps:\x1f:)out}")
  proc=$p[1]; bid=$p[2]; title="$(focused_title "$p[3]")"; role=$p[4]; sub=$p[5]; ed=$p[6]; fid=$p[7]
  [[ -z "$proc" ]] && { no_result "không đọc được app đang ở trước; không gõ gì"; return 0; }
  [[ -z "$bid" ]] || print -r -- "$bid" > "$FOCUSED_BUNDLE_FILE"
  log_detail "focused: app \"$proc\" ($bid), cửa sổ \"$title\", phần tử focus $role${sub:+/$sub} (AXEditable: ${ed:-không có})" >&2
  if [[ "$proc" == Terminal || "$bid" == com.apple.Terminal ]]; then
    no_result "app đang ở trước là Terminal: mở và focus ô cần đo trước khi chạy; không gõ gì"; return 0
  fi
  if [[ -n "$bid" ]] && (( ${${(f)"$(runner_bundle_ids)"}[(Ie)$bid]} )); then
    no_result "app đang ở trước ($proc) là app chạy script này: focus ô cần đo trước khi chạy; không gõ gì"; return 0
  fi
  if [[ "$proc" == *[\"\\]* || "$title" == *[$'\n\r']* ]]; then
    no_result "tên app hoặc tiêu đề cửa sổ có ký tự không đưa vào kiểm tra phím được; không gõ gì"; return 0
  fi
  reason="$(focused_box_refusal "$role" "$sub" "$ed")"
  [[ -z "$reason" ]] || { no_result "$reason; không gõ gì"; return 0; }
  [[ -n "$title" ]] || log_warn "Cửa sổ đang focus không có tiêu đề: mỗi phím chỉ được kiểm theo app $proc"
  q_title="${title//\\/\\\\}"; q_title="${q_title//\"/\\\"}"
  text="$(COPY_ALLOW_EMPTY=1 copy_all "$proc" "$q_title")"
  stopped && return 0
  [[ -z "$text" ]] || { no_result "ô đã có chữ (bản nháp, không đụng tới); không gõ gì"; return 0; }
  select_lynkkey || return 0
  now="$(focused_probe)"
  p=("${(@ps:\x1f:)now}")
  if [[ "$p[1]" != "$proc" || "$(focused_title "$p[3]")" != "$title" || "$p[7]" != "$fid" ]]; then
    log_error "Dừng: sau khi chọn Lynk Key, app, cửa sổ hoặc phần tử focus đã đổi — không gõ gì"
    stop_run front "sau khi chọn Lynk Key, app, cửa sổ hoặc phần tử focus đã đổi"
    return 0
  fi
  type_keys "$proc" "$q_title"
  text="$(copy_all "$proc" "$q_title")"
  send_keys "$proc" "$q_title" '{cmd+a}{wait:100}{delete}' >/dev/null
  rest=""
  stopped || rest="$(COPY_ALLOW_EMPTY=1 copy_all "$proc" "$q_title")"
  # An empty copy proves the box is empty only when the copy of the typed text worked.
  if stopped || [[ -z "$text" || -n "$rest" ]]; then
    log_warn "Không xác nhận được ô của $proc đã trống: kiểm tra và xoá tay (không gửi)"
  fi
  print -r -- "$text"
}

