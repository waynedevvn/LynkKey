#!/bin/zsh
# UI checks of the Settings window, onboarding, uninstall alerts, the problem report
# window and the release-build Updates page (docs/internal/UIChecks.md).
# Side effects: builds, takes the screen, kills processes, changes user settings
#
# Usage: scripts/selftest/settings-window/run.sh --out DIR --yes [--app PATH] [--focus]
#        scripts/selftest/settings-window/run.sh --out DIR --dry-run [--app PATH] [--focus]
#   --out DIR    where the results go (required; not inside an .app bundle)
#   --app PATH   check this LynkKey.app as it is (default: build the Debug LynkKey.app of this checkout)
#   --focus      the two focus launches only (below)
#   --yes        run it: the run takes the screen and opens the app eight times
#   --dry-run    print what the run would do, change nothing (exit 0)
# A call without --yes prints the plan like --dry-run and exits 2.
#
# Without --app: builds the Debug LynkKey.app of this checkout first (scripts/lib/build.sh,
# a few seconds when nothing changed), before any window shows, and stops if the build fails.
# With --app: checks that bundle as it is. Either way the commit the bundle was built from
# (BuildCommit.txt) is printed at the start and in the summary.
#
# --focus: only two real-window launches (no in-app captures, no pixel check), one per
# appearance, ax-check --focus: the launch focus and accent selection of the sidebar,
# Tab and ⌘F into the sidebar search, the sidebar search rows on the primary display.
#
# Eight app launches, one after the other; each shows a window on screen for a while
# (do not click while it runs). Needs the Accessibility and Screen Recording permissions
# of the terminal. Changes no system setting: the scroll bar style and the appearance
# are arguments of that one launch (`-AppleShowScrollBars` lands in the app's argument
# domain; `--appearance` is a Debug flag of Lynk Key), never the global defaults. Every launch
# passes `-AppleLanguages (vi)`: the expected texts are the Vietnamese ones, whatever the
# Mac's language (the app follows macOS's language list, D41), and
# `-ApplePersistenceIgnoreState YES`: a capture ends with exit(), so macOS keeps its open
# windows as state to restore, and the next launch of the ad hoc copy would reopen the
# onboarding window in front of Settings. The installed Lynk Key opens Settings as usual.
#
# In-app captures, on a copy of the Debug app re-signed ad hoc without entitlements (so
# the copy has no App Group and its fake services cannot touch the user's settings):
#   1. --capture-onboarding                    onboarding/
#   2. --capture-onboarding --shortcut none    onboarding-no-shortcut/
#   3. --capture-uninstall                     uninstall/ (alerts laid out, nothing removed)
#   4. --capture-report                        report/ (every state of the window on sample
#      content, the discard alert answered "Tiếp tục viết"; nothing opened or sent)
#   5. --capture-updates                       updates-release/ (Cập nhật & hỗ trợ of a release
#      build on a fake updater, both stages of "Kênh phát hành"; Sparkle is not tested)
# The real Debug app, opened as the user opens it (`open -n`), measured from outside by
# AXCheck.swift through the Accessibility API; screenshots are `screencapture -l` of the
# Settings window only. Launch 6 also sends Tab and ⌘F key events and a mouse wheel over the
# add-rule sheet's list; selecting a rule row may click it (the pointer moves):
#   6. When scrolling scroll bars              real/                  ax-check --geometry
#   7. Always scroll bars                      always/                ax-check --pixels
#   8. the other appearance, Always bars       always-<light|dark>/   ax-check --focus --pixels --sheet-shots
# The "Lynk Key chưa được bật" banner is `swift test` "Not-enabled banner" (Apps/LynkKey/Tests).
# Then Check.swift checks the screenshots' pixels and the in-app captures.
# What each real-window launch covers (the rows each item of docs/internal/UIChecks.md reads):
#   6. the focus at launch (launch-focus), the page at launch; on every display (one
#      pass per pixel scale, labelled 2x/1x) every section against Reference.swift; on
#      the primary display only: a sidebar search with no match, the add-rule sheet
#      (AXPress "+", list, search field, selection, then "Huỷ"; no rule is added), the
#      window's size limits (resized through Accessibility), and the window shell (the
#      sidebar width at the widest and narrowest window). Before the limits, on every
#      display: Ứng dụng with its first stored rule selected (apps-selected-<scale>x: (e)).
#   7. primary display: (a) and a screenshot of every section; the section that overflows
#      (Reference.scrollingSection) scrolled through its scroll bar's value: (d); last,
#      Ứng dụng with a rule selected: (e).
# The rule selection selects the user's first stored rule and leaves it selected; no run
# adds or removes a rule. With no stored rule the step is a "skip" row.
#   8. the focus at launch, Tab and ⌘F into the search field, the sidebar search, then as
#      launch 7 plus the add-rule sheet shots (the sheet is not checked again).
# The screens of the onboarding captures and their fake services: DebugCapture.swift
# (Apps/LynkKey/Sources). No launch uses `Automatic` scroll bars: the system turns it into
# When scrolling or Always, both run. Waits, retries, FAIL and HARNESS rows and the letter
# checks (a)–(i): the headers of AXCheck.swift and Check.swift.
# Tables: <dir>.txt per launch, check.txt (rows ok / FAIL / HARNESS, and skip for the rule
# selection with no stored rule: data, docs/internal/UIChecks.md).
# Exit status: 0 only if every row is ok or that skip; 1 a row failed or the build failed;
# 2 a bad call (a missing --out, a path that is not usable, no --yes). The script's own messages are Vietnamese, through
# scripts/lib/log.sh; the rows shown under each step are the tail of those tables.
#
# ax-check moves and resizes the window, and the app saves its frame: both saved window
# frames of com.waynedevvn.lynkkey, and the sidebar's saved split (AppKit's autosave), are put
# back as they were at the end. Every pass sets the window to the default size itself.
set -euo pipefail
here=${0:A:h}
source "${here:h:h}/lib/log.sh"
source "${here:h:h}/lib/wait.sh"
source "${here:h:h}/lib/bundle-info.sh"
source "${here:h:h}/lib/args.sh"
focus_only=0 out="" app_arg="" yes=0 dry=0
plan() {
  if (( focus_only )); then log_step "Kiểm cửa sổ thật của Lynk Key (chỉ hai lần mở kiểm focus)"
  else log_step "Kiểm cửa sổ thật của Lynk Key"; fi
  log_detail "app: ${app_arg:-build bản Debug của cây làm việc này trước khi hiện cửa sổ nào}"
  if (( focus_only )); then
    log_detail "mở app 2 lần, mỗi lần một giao diện sáng hoặc tối, và hiện cửa sổ Cài đặt trên màn hình"
  else
    log_detail "mở app 8 lần (5 lần chụp trong app, 3 lần cửa sổ thật) và hiện cửa sổ trên màn hình; không bấm chuột trong lúc chạy"
  fi
  log_detail "kết quả ghi vào: ${out:-(chưa có --out)}"
}
if (( $# == 0 )); then
  plan
  arg_missing "Chưa có gì để chạy: thêm --out DIR --yes (hoặc --dry-run để chỉ xem kế hoạch)"
fi
while (( $# )); do
  case $1 in
    --out) arg_value "$@"; out=$2; shift 2 ;;
    --app) arg_value "$@"; app_arg=$2; shift 2 ;;
    --focus) focus_only=1; shift ;;
    --yes) yes=1; shift ;;
    --dry-run) dry=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
if (( dry && yes )); then arg_conflict --dry-run --yes; fi
[[ -n $out ]] || arg_missing "Thiếu --out DIR (thư mục ghi kết quả)"
[[ ${out:A} != *.app && ${out:A} != *.app/* ]] || arg_missing "--out không được nằm trong một .app: $out"
if [[ -n $app_arg ]]; then
  [[ ${app_arg:A} == *.app && -d ${app_arg:A} ]] || arg_missing "--app cần một thư mục .app có thật: $app_arg"
fi
if (( dry )); then plan; log_done "kế hoạch, không chạy gì"; exit 0; fi
if (( ! yes )); then
  plan
  arg_missing "Chưa xác nhận: thêm --yes (hoặc --dry-run để chỉ xem kế hoạch)"
fi
# The directory the results go to, absolute for the same reason as the app's path below.
out=${out:A}
# Absolute: the copy is made from it and pgrep matches its full path.
# Without --app, the Debug app of this checkout is built first: a build left from
# an older commit would pass these checks for code it does not contain. A given LynkKey.app is
# checked as it is.
if [[ -n $app_arg ]]; then
  app=${app_arg:A}
else
  source "${here:h:h}/lib/build.sh"
  app=$LYNKKEY_DERIVED/Build/Products/Debug/LynkKey.app
  if pgrep -f "$app/Contents/MacOS/LynkKey" >/dev/null; then
    log_warn "Một Lynk Key bản Debug từ $app đang chạy; bản build mới thay app đó trên đĩa."
  fi
  log_step "Build LynkKey Debug"
  lynkkey_build LynkKey Debug || log_die "Không build được LynkKey.app Debug, nên không kiểm (không kiểm trên bản cũ)."
fi
app_commit=$(bundle_commit "$app") || app_commit="không có mã commit"
log_detail "Kiểm LynkKey.app của commit $app_commit: $app"
work=$(mktemp -d)
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
# Running the copy registers it with LaunchServices; unregister it before deleting it, or
# Spotlight and "Open With" keep listing a second LynkKey.app with a blank icon. The copy and the
# real app share Lynk Key's bundle ID, so AppKit saves the frames of the windows they show and the
# checker moves into Lynk Key's own preferences: keep the saved frames as they were before the run
# and put them back at the end.
frames_domain=com.waynedevvn.lynkkey
frame_keys=("NSWindow Frame onboarding" "NSWindow Frame settings"
  "NSSplitView Subview Frames settings, SidebarNavigationSplitView")
# The whole domain is exported once; each key goes back with its exact value and type:
# `plutil -extract` prints the value as an XML plist, and `defaults write` takes a value in
# plist form. A plutil key path splits at ".", so a key with a dot cannot be extracted.
saved_prefs="$work/saved-prefs.plist"
for k in $frame_keys; do
  [[ $k != *.* ]] || log_die "Khoá có dấu chấm, plutil -extract không đọc được: $k"
done
defaults export $frames_domain "$saved_prefs"
# Runs in the EXIT trap, where errexit still applies: no command may stop the loop (a key
# absent before and after makes `defaults delete` fail).
restore_frames() {
  local k value
  # Never saved (the run stopped before the export): leave the domain alone.
  [[ -f $saved_prefs ]] || return 0
  for k in $frame_keys; do
    if value=$(plutil -extract "$k" xml1 -o - "$saved_prefs" 2>/dev/null); then
      defaults write $frames_domain "$k" "$value" \
        || log_warn "Không trả lại được khoá \"$k\" của $frames_domain"
    else
      defaults delete $frames_domain "$k" >/dev/null 2>&1 || true
    fi
  done
}
cleanup() {
  [[ -d "$work/LynkKey.app" ]] && { "$lsregister" -u "$work/LynkKey.app" >/dev/null 2>&1 || true; }
  # Before $work goes: the saved copy of the domain is in it.
  restore_frames
  rm -rf "$work"
}
trap cleanup EXIT
mkdir -p "$out"

result=0
# The last line: a verdict, then the exit status.
finish() {
  log_facts "app: $app_commit" "app_path: $app" "results: $out"
  if (( result == 0 )); then
    log_ok "Mọi hàng đều ok (kết quả trong $out)"
    log_done
  else
    log_error "Có hàng không đạt; xem các file .txt trong $out"
  fi
  exit $result
}

# A multi-file build takes top-level code only from a file named main.swift, so the
# script is copied to that name next to Reference.swift's compile.
build() {   # <script> <output>
  mkdir -p "$work/src-$2"
  cp "$here/$1" "$work/src-$2/main.swift"
  swiftc -swift-version 6 -O -o "$work/$2" "$here/Reference.swift" "$work/src-$2/main.swift"
}
build AXCheck.swift ax-check
build Check.swift check

# --- Launches 1–5: in-app captures ----------------------------------------------------

if (( ! focus_only )); then
cp -R "$app" "$work/LynkKey.app"
cat > "$work/ent.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>com.apple.security.get-task-allow</key><true/></dict></plist>
PLIST
codesign --force --sign - --entitlements "$work/ent.plist" "$work/LynkKey.app" >/dev/null 2>&1

# Runs the copy with the given arguments; a failure names the step and shows the end of
# the app's output instead of ending the script silently.
capture() {   # <step name> <LynkKey arguments…>
  local step=$1 rc=0
  shift
  "$work/LynkKey.app/Contents/MacOS/LynkKey" -AppleLanguages '(vi)' -ApplePersistenceIgnoreState YES "$@" >"$work/capture.log" 2>&1 || rc=$?
  if (( rc != 0 )); then
    log_error "Chụp trong app ($step) lỗi: LynkKey $* — mã thoát $rc"
    log_hint "${(@f)$(tail -5 "$work/capture.log")}"
    result=1
  fi
}

# The onboarding window (every step, light and dark), on fixed services; once with the real
# input-source shortcut, once as if none were set.
capture "onboarding" --capture-onboarding "$out/onboarding"
capture "onboarding without shortcut" --capture-onboarding "$out/onboarding-no-shortcut" \
  --shortcut none
# The uninstall alerts and the "Bỏ Lynk Key khỏi nguồn đầu vào" sheet (D16, mockup
# "ConfirmDialogs", "UninstallRemoveSource"): laid out, captured, dismissed;
# nothing is uninstalled.
capture "uninstall alerts" --capture-uninstall "$out/uninstall"
# The "Báo ứng dụng gõ lỗi" window (D8, mockups "ReportWindow…"), opened from Cập nhật & hỗ
# trợ, in each state on the artboard's sample content instead of the running apps, the log
# and crash reports; "Mở trên GitHub" is never pressed.
capture "problem report window" --capture-report "$out/report"
# Cập nhật & hỗ trợ as an official build shows it (D7, D25; mockup "SettingsAbout", both
# stages of "Kênh phát hành"), on a fake updater and sample version 0.1.0 (6520): Sparkle
# itself is tested only with real official builds.
capture "updates page (release)" --capture-updates "$out/updates-release"
fi

# --- Launches 6–8: the real window ----------------------------------------------------

if [[ $(defaults read -g AppleInterfaceStyle 2>/dev/null) == Dark ]]; then
  current=dark other=light
else
  current=light other=dark
fi

# Sets $pid to a Lynk Key process from $app that is not in $1 (the pids before the launch).
new_app_pid() {
  pid=$(comm -13 <(echo "$1") <(pgrep -f "$app/Contents/MacOS/LynkKey" | sort) | tail -1)
  [[ -n $pid ]]
}

real_window() {   # <dir name> <appearance> <ax-check modes…> -- <app arguments…>
  local name=$1 look=$2
  shift 2
  local modes=()
  while [[ $1 != -- ]]; do modes+=($1); shift; done
  shift
  local dir="$out/$name"
  mkdir -p "$dir"
  local before=$(pgrep -f "$app/Contents/MacOS/LynkKey" | sort)
  # --settings-window goes last: launched as `--settings-window --appearance light` (or any
  # flag-value pair after it) the app opened no window at all. AppKit pairs each dash argument
  # with the next one, so `--settings-window` takes `--appearance` and `light` is left alone; a
  # windowless test app was handed that leftover as a file to open
  # (`application(_:openFiles:)`). Put every app flag that takes a value (`-AppleShowScrollBars`,
  # `--appearance`) before --settings-window.
  open -n "$app" --args -AppleLanguages '(vi)' -ApplePersistenceIgnoreState YES "$@" --settings-window
  pid=""
  wait_until 10 new_app_pid "$before" || true
  if [[ -z $pid ]]; then
    print -r -- "HARNESS real window ($name): the app did not start; not a UI result" > "$dir.txt"
    log_error "Không mở được app cho cửa sổ thật ($name); đây không phải kết quả giao diện."
    return 1
  fi
  local rc=0
  "$work/ax-check" "$pid" "$dir" "$look" $modes > "$dir.txt" || rc=1
  log_step "$name"
  log_detail "${(@f)$(tail -3 "$dir.txt")}"
  # Quit that one process normally (NSRunningApplication.terminate, by pid: an installed
  # LynkKey.app may run with the same bundle ID). Not `kill`: an app that did not quit normally
  # has its window restored at the next launch of the bundle ID, the user's LynkKey.app included.
  osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationWithProcessIdentifier($pid).terminate" >/dev/null 2>&1 || true
  # Let it quit before the next launch: the next pid lookup must not find it, and the
  # frames put back at the end must not be written over by it.
  if ! wait_until 10 process_gone "$pid"; then
    print -r -- "HARNESS real window ($name): the app (pid $pid) did not quit within 10 s" >> "$dir.txt"
    log_error "App (pid $pid) chưa thoát sau 10 giây."
    rc=1
  fi
  return $rc
}

if (( focus_only )); then
  real_window focus-$current $current --focus -- -AppleShowScrollBars WhenScrolling || result=1
  real_window focus-$other $other --focus -- -AppleShowScrollBars WhenScrolling --appearance $other || result=1
  finish
fi

real_window real $current --geometry -- -AppleShowScrollBars WhenScrolling || result=1
real_window always $current --pixels -- -AppleShowScrollBars Always || result=1
real_window always-$other $other --focus --pixels --sheet-shots -- \
  -AppleShowScrollBars Always --appearance $other || result=1

# --- Pixels of the screenshots, in-app captures ----------------------------------------

"$work/check" "$out" whenScrolling:real always:always always:always-$other > "$out/check.txt" || result=1
log_step "check"
log_detail "${(@f)$(tail -3 "$out/check.txt")}"
finish
