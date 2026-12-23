#!/bin/zsh
# Self test, without typing, of the settings path from the host app to the input method.
# Side effects: unless --dry-run or a bare call: builds, changes input source, changes user settings; with --install also: installs app, installs input method, kills processes, deletes data
# Does a setting saved by the host app reach the input method through the App Group
# suite and the Darwin notification?
#
#   1. Builds Debug (universal) into build/DerivedData.noindex (scheme LynkKey, which includes the input
#      method). By default the input method already installed in ~/Library/Input Methods is used as
#      it is and the script says so; only with --install is the Debug build installed first
#      (scripts/dev/install-app.sh with --debug and --no-build, so the build is not made twice): the
#      Debug LynkKey.app goes into /Applications (the old copy to the Trash) and replaces the installed
#      input method with the Debug one inside it, stopping the old input method process. The Debug
#      build then stays installed; the script ends by saying so and how to install the latest
#      Release of main (scripts/dev/install-app.sh --main).
#   2. Makes sure the input method runs. macOS launches it on demand, when a client activates it; if
#      it is not running, the helper reselects the Lynk Key input source, which must already be enabled
#      (the helper never enables or disables a source, N4), and if that is not enough, `open -g -j`
#      launches the bundle in the background. The input source selected before the test is selected
#      again at the end.
#   3. Waits for the input method's `event=settings-loaded` line: a process just launched may take
#      several seconds before it reads the settings and starts observing, and a change saved before
#      that is not reported as a reload.
#   4. Runs `LynkKey --set-typing-method vni` (Debug flag, the app's real signature and App Group
#      entitlement; the host app is not sandboxed, D37), waits for the reload line (10 seconds at
#      most), and checks the input method's log (subsystem <IM bundle ID>, category settings) for
#      `event=settings-reloaded … typingMethod=vni`. Then the same with telex, which also checks
#      that a new app process reads vni back (`previous=vni`): the value reached disk, not only the
#      first process's cache. The typing method found before the test (`previous=` of the first
#      call) is written back at the end, also when the test fails or is interrupted.
#
# The "Lynk Key is enabled" check is cross-checked against com.apple.inputsources ›
# AppleEnabledThirdPartyInputSources (InputSource.swift).
#
# `synchronize=failed` from the app is only reported, not a failure: on macOS 27 the App Group
# suite's synchronize() returns false even when the write goes through (the input method and a new
# app process both read it back; docs/internal/Architecture.md, LynkKeyShared).
#
# Ends with a "✓" verdict or a "✗" verdict plus hints (scripts/lib/log.sh). Exit status: 0 success;
# 1 the check failed or a step before it failed; 2 a bad call (no --yes); 130 on ⌃C.
#
# Usage: scripts/selftest/app-group.sh --yes [--install] [--no-build]
#        scripts/selftest/app-group.sh --dry-run [--install] [--no-build]
#   --yes        run it: the run builds, selects another input source and rewrites the user's
#                typing setting (both put back at the end)
#   --dry-run    print what the run would do, change nothing (exit 0)
#   --install    install the Debug LynkKey.app and its input method before the test (default: use
#                what is installed); the Debug build stays installed and the script
#                prints how to install the latest Release of main (install-app.sh --main)
#   --no-build   do not build; use build/DerivedData.noindex as it is (with --install, install
#                that build)
# A call without --yes prints the plan like --dry-run and exits 2.
#
# Note: if macOS shows a dialog asking whether "Lynk Key" may access data from other apps, the
# script cannot answer it. Click "Allow" (Cho phép), then run the script again.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/lib/build.sh"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/wait.sh"
source "$ROOT/scripts/lib/bundle-info.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
DERIVED="$LYNKKEY_DERIVED"
PRODUCTS="$DERIVED/Build/Products/Debug"
APP_BIN="$PRODUCTS/LynkKey.app/Contents/MacOS/LynkKey"
IM_APP="$HOME/Library/Input Methods/LynkKeyInputMethod.app"
HELPER_SRC="$ROOT/scripts/lib/InputSource.swift"
HELPER="$ROOT/build/tools/input-source"   # built by lynkkey_swift_tool below
# How long the input method gets to log the reload after the app saved a setting.
RELOAD_TIMEOUT=10
LOG=/usr/bin/log            # zsh has a `log` builtin; always use the binary

source "$ROOT/scripts/lib/args.sh"
BUILD=1
INSTALL=0
YES=0
DRY_RUN=0
while (( $# )); do
  case "$1" in
    --no-build) BUILD=0; shift ;;
    --install) INSTALL=1; shift ;;
    --yes) YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( DRY_RUN && YES )) && arg_conflict --dry-run --yes
if (( DRY_RUN || ! YES )); then
  log_step "Thử đường cài đặt từ app chủ tới bộ gõ (App Group)"
  (( BUILD )) && log_detail "build LynkKey Debug" || log_detail "không build, dùng build/DerivedData.noindex như đang có"
  (( INSTALL )) && log_detail "cài LynkKey.app và bộ gõ bản Debug trước khi thử (bản đang cài bị thay)" \
    || log_detail "dùng bộ gõ đã cài sẵn"
  log_detail "chọn nguồn đầu vào Lynk Key nếu bộ gõ chưa chạy; ghi kiểu gõ vni rồi telex qua LynkKey --set-typing-method"
  log_detail "cuối lượt trả lại nguồn đầu vào và kiểu gõ đã có"
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  arg_missing "Chưa xác nhận: thêm --yes (hoặc --dry-run để chỉ xem kế hoạch)"
fi

fail() { log_error "$*"; exit 1; }   # the EXIT trap restores the source and the setting

ORIGINAL_SOURCE=""
restore_source() {
  [[ -n "$ORIGINAL_SOURCE" && -x "$HELPER" ]] || return 0
  local now
  now="$("$HELPER" current 2>/dev/null || true)"
  if [[ "$now" != "$ORIGINAL_SOURCE" ]]; then
    "$HELPER" select "$ORIGINAL_SOURCE" && log_detail "đã trả lại nguồn đầu vào $ORIGINAL_SOURCE"
  fi
  ORIGINAL_SOURCE=""
}

# The typing method the user had (`previous=` of the first --set-typing-method call).
PREVIOUS_METHOD=""
restore_typing_method() {
  [[ -n "$PREVIOUS_METHOD" && -x "$APP_BIN" ]] || return 0
  local method="$PREVIOUS_METHOD"
  PREVIOUS_METHOD=""
  if "$APP_BIN" --set-typing-method "$method" >/dev/null 2>&1; then
    log_detail "đã trả lại kiểu gõ $method"
  else
    log_warn "Không trả lại được kiểu gõ $method; kiểm tra trong Cài đặt của Lynk Key"
  fi
}
# Said last, on every way out: --install leaves the Debug build on this Mac.
INSTALLED_DEBUG=0
remind_release() {
  [[ "$INSTALLED_DEBUG" == 1 ]] || return 0
  INSTALLED_DEBUG=0
  log_step "LynkKey.app và bộ gõ đang cài là bản Debug (do --install), và bản này ở lại."
  log_detail "Cài bản Release mới nhất của main: scripts/dev/install-app.sh --main"
}
cleanup() { restore_typing_method; restore_source; remind_release; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ "$BUILD" == 1 ]]; then
  # Scheme LynkKey includes the input method.
  log_step "Build LynkKey Debug"
  lynkkey_build LynkKey Debug || fail "build LynkKey"
fi
[[ -x "$APP_BIN" ]] || fail "không thấy $APP_BIN (chạy không có --no-build)"
if [[ "$INSTALL" == 1 ]]; then
  log_step "Cài LynkKey.app và bộ gõ bản Debug (install-app.sh --debug --no-build; bản vừa build ở trên)"
  # Set before the call: a run that fails halfway may already have swapped the app.
  INSTALLED_DEBUG=1
  install_log="$("$ROOT/scripts/dev/install-app.sh" --debug --no-build 2>&1)" || { print -r -- "$install_log"; fail "install-app.sh lỗi"; }
  # The check results and the line of the app's reconcile command (printed only when it is
  # not a plain replacement).
  print -r -- "$install_log" | grep -E '^✓|^!|reconcile-input-method' | sed -E 's/^(✓|!) *//; s/^ *//; s/^/    /'
fi
[[ -d "$IM_APP" ]] || fail "chưa cài $IM_APP: lần cài đầu là nút \"Bật Lynk Key\" trong LynkKey.app ở /Applications (scripts/dev/install-app.sh đặt app vào đó, không cài bộ gõ lần đầu)"
commit_of() { bundle_commit "$1" || print -r -- "không có mã commit"; }
if [[ "$INSTALL" == 1 ]]; then
  log_step "Bộ gõ thử: bản vừa cài ($(commit_of "$IM_APP"))"
else
  log_step "Bộ gõ thử: bản ĐÃ CÀI sẵn, không cài lại (commit $(commit_of "$IM_APP"); LynkKey.app vừa build: $(commit_of "$PRODUCTS/LynkKey.app"))"
  log_detail "muốn thử bản vừa build: thêm --install"
fi

IM_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$IM_APP/Contents/Info.plist")"
SUBSYSTEM="$IM_ID"

log_step "Helper chọn nguồn đầu vào"
HELPER="$(lynkkey_swift_tool input-source "$HELPER_SRC")" || fail "biên dịch helper"
ORIGINAL_SOURCE="$("$HELPER" current)" || fail "không đọc được nguồn đầu vào hiện tại"
log_detail "nguồn hiện tại: $ORIGINAL_SOURCE"

im_running() { pgrep -f "$IM_APP/Contents/MacOS/" >/dev/null; }

log_step "Bảo đảm bộ gõ đang chạy"
if ! wait_until 2 im_running; then
  # The helper cross-checks TIS with com.apple.inputsources and says on stderr when they disagree.
  enabled_ids="$("$HELPER" enabled "$IM_ID")"
  LYNKKEY_SOURCE="$(print -r -- "$enabled_ids" | grep '\.vi$' | head -1)"
  [[ -n "$LYNKKEY_SOURCE" ]] || LYNKKEY_SOURCE="$(print -r -- "$enabled_ids" | head -1)"
  if [[ -z "$LYNKKEY_SOURCE" ]]; then
    fail "nguồn đầu vào Lynk Key chưa được bật (hoặc TIS và com.apple.inputsources không khớp, xem dòng trên). Mở Lynk Key trong /Applications, bấm \"Bật Lynk Key\", rồi chạy lại."
  fi
  # Measured (macOS 27.0.1): reselecting the already selected Lynk Key source launched the
  # input method once and did nothing the next time (TIS treats it as no change). The
  # fallback asks LaunchServices to launch the bundle in the background, which is how
  # macOS starts it anyway; no input source is touched.
  log_detail "bộ gõ chưa chạy: chọn lại $LYNKKEY_SOURCE"
  "$HELPER" select "$LYNKKEY_SOURCE" || fail "không chọn được $LYNKKEY_SOURCE"
  if ! wait_until 3 im_running; then
    log_detail "chọn lại không đủ: mở bộ gõ bằng LaunchServices (open -g -j)"
    open -g -j "$IM_APP" || fail "open $IM_APP"
    wait_until 5 im_running
  fi
fi
im_running || fail "bộ gõ vẫn chưa chạy sau khi chọn nguồn Lynk Key"
IM_PID="$(pgrep -f "$IM_APP/Contents/MacOS/" | head -1)"
log_detail "bộ gõ đang chạy (pid $IM_PID)"
# The Debug input method starts observing right after its event=settings-loaded line.
# The log is read whole, then matched (no `grep -q` at the end of a pipeline, scripts/README.md "Viết script zsh").
im_loaded() {
  local lines
  lines="$("$LOG" show --last 10m --style compact --predicate \
      "subsystem == \"$SUBSYSTEM\" AND category == \"settings\" AND processID == $IM_PID" 2>/dev/null)"
  [[ "$lines" == *event=settings-loaded* ]]
}
wait_until -i 0.5 15 im_loaded || fail "bộ gõ (pid $IM_PID) chưa nạp cài đặt sau 15 giây. Bản Release không ghi dòng event=settings-loaded (D8): nếu bộ gõ đã cài là Release, chạy lại với --install để thử bản Debug."
log_detail "bộ gõ đã nạp cài đặt, bắt đầu thử"

# Prints the settings log lines of the input method since $1 ("YYYY-MM-DD HH:MM:SS").
im_settings_log() {
  "$LOG" show --start "$1" --style compact \
    --predicate "subsystem == \"$SUBSYSTEM\" AND category == \"settings\"" 2>/dev/null \
    | grep 'event=' || true
}

# Status 0 when the log lines $1 hold a reload line with typingMethod=$2.
has_reload() {
  local line
  for line in ${(f)1}; do
    [[ "$line" == *"event=settings-reloaded "*"typingMethod=$2"* ]] && return 0
  done
  return 1
}
# The same, on the settings log since $1 ("YYYY-MM-DD HH:MM:SS").
im_reloaded() { has_reload "$(im_settings_log "$1")" "$2"; }

# Explains a failure from the system log since $1: App Group refused, cfprefsd rejected.
explain() {
  local why
  why="$("$LOG" show --start "$1" --style compact --predicate \
    'process == "containermanagerd" OR process == "cfprefsd" OR (process == "kernel" AND eventMessage CONTAINS "Group Containers")' \
    2>/dev/null | grep -E 'REJECTED|rejecting write|deny\(1\) file-write-data .*Group Containers' | sed 's/^/      /' | head -6)"
  if [[ -n "$why" ]]; then
    log_hint "Nhật ký hệ thống:"
    log_hint "${(@f)why}"
  fi
}

PASS=1
VNI_OK=0
for method in vni telex; do
  log_step "LynkKey --set-typing-method $method"
  start="$(date '+%Y-%m-%d %H:%M:%S')"
  out="$("$APP_BIN" --set-typing-method "$method" 2>&1)"
  rc=$?   # not "status": read-only in zsh
  log_detail "app: $out"
  [[ $rc == 0 ]] || { log_error "app thoát với mã $rc"; PASS=0; }
  if [[ "$method" == vni ]]; then
    prev="$(print -r -- "$out" | sed -n 's/.*previous=\([A-Za-z0-9]*\).*/\1/p' | head -1)"
    case "$prev" in
      telex|vni|simpleTelex) PREVIOUS_METHOD="$prev"; log_detail "kiểu gõ trước khi thử: $prev (sẽ được trả lại ở cuối)" ;;
      *) log_warn "Không đọc được previous= từ app; kiểu gõ trước đó sẽ không được trả lại" ;;
    esac
  fi
  # Until the input method logs the reload; on timeout the check below reports it.
  wait_until -i 0.5 "$RELOAD_TIMEOUT" im_reloaded "$start" "$method"
  lines="$(im_settings_log "$start")"
  log_detail "bộ gõ:"
  if [[ -n "$lines" ]]; then print -r -- "$lines" | sed 's/^.*\] /        /'; else log_detail "  (không có dòng nào)"; fi
  if [[ "$out" == *"synchronize=failed"* ]]; then
    log_detail "ghi chú: synchronize() trả về false (không phải lỗi, xem đầu script)"
  fi
  if [[ "$method" == telex ]]; then
    if [[ "$out" == *"previous=vni "* ]]; then
      log_ok "Tiến trình app mới đọc lại được vni"
    else
      log_error "Tiến trình app mới không đọc lại được vni (giá trị không được lưu)"
      PASS=0
    fi
  fi
  if has_reload "$lines" "$method"; then
    if [[ "$method" == telex && "$VNI_OK" == 0 ]]; then
      log_error "Bộ gõ đọc typingMethod=telex, nhưng telex cũng là mặc định khi không đọc được store: không phải bằng chứng"
      PASS=0
    else
      log_ok "Bộ gõ đọc được typingMethod=$method"
      [[ "$method" == vni ]] && VNI_OK=1
    fi
  else
    log_error "Bộ gõ không đọc được typingMethod=$method"
    PASS=0
    explain "$start"
  fi
done

restore_typing_method
restore_source
remind_release
if [[ "$PASS" == 1 ]]; then
  log_ok "App chủ và bộ gõ dùng chung cài đặt qua App Group"
  log_done
  exit 0
fi
log_error "Bộ gõ không nhận được cài đặt app chủ vừa lưu."
log_hint "- Nếu nhật ký có \"REJECTED … should be prefixed by requestor's team ID\" hoặc" \
  "  \"rejecting write\": bản ký ad-hoc (không có Team ID) không được dùng App Group trên" \
  "  macOS này; cần Team ID (DEVELOPMENT_TEAM trong Config/Signing.xcconfig hoặc Config/Local.xcconfig)." \
  "- Nếu macOS hiện hộp thoại hỏi cho \"Lynk Key\" truy cập dữ liệu của ứng dụng khác: script" \
  "  không bấm được. Bấm \"Cho phép\" (Allow) rồi chạy lại script."
exit 1
