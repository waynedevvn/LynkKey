#!/bin/zsh
# Builds LynkKey.app and installs it into /Applications; the app then replaces the installed input method.
# Side effects: builds (Release in the git worktree .claude/worktrees/release, created and moved between commits), network (--main: git fetch origin); unless --build-only: installs app, installs input method, kills processes, deletes data
# The only install script. Release unless --debug: Release is the build for day-to-day
# typing (no get-task-allow, no per-key log, D8); Debug only while measuring.
#
# 1. Builds scheme LynkKey (the app with the input method inside it, universal), shown as the X.Y.Z
#    of the nearest vX.Y.Z[-beta.N] tag on the built commit (no tag: the number in project.yml),
#    and checks the build before anything outside the repo is touched: each bundle holds only the
#    icon set its Info.plist names (D25), the app's signature (--deep --strict) and the input
#    method inside it (lynkkey_check_input_method, scripts/lib/build.sh). --build-only stops here.
#    Release is built in a persistent git worktree, .claude/worktrees/release, on one commit
#    (detached HEAD: `main` is checked out in the working tree), with that commit's own
#    project.yml and build scripts, into the worktree's own build/DerivedData.noindex. So an
#    installed Release is always exactly one commit, whatever the working tree holds. Debug and
#    --build-only build the working tree. lynkkey_worktree_prepare (scripts/lib/release-worktree.sh)
#    creates the worktree, adds it to the repo's info/exclude, copies Config/Local.xcconfig in
#    and moves it to the commit; it stops when tracked files in the worktree have uncommitted
#    changes, and nothing deletes the worktree.
# 2. Quits a running LynkKey.app normally. The new copy is written next to the installed one first (a
#    hidden sibling in /Applications), so a failed copy leaves the installed app as it was; then the
#    installed copy goes to the Trash with /usr/bin/trash (it can be put back; no Finder, so no
#    Automation prompt) and the new one is renamed into place. It is then registered with
#    LaunchServices: ditto alone does not, and Spotlight and "Open With" miss an unregistered copy
#    (HostApp, behind the input menu's "Cài đặt Lynk Key…", also looks in /Applications itself:
#    docs/internal/Architecture.md).
# 3. Runs `LynkKey --reconcile-input-method` from the copy now in /Applications, the owner
#    copy (D37): the app itself replaces the installed input method with the one inside
#    it, as it does at every launch, and stops the old input method process. The script
#    copies no input method and registers none from a build directory. The command's line is
#    printed; its exit status decides:
#      0, 3  the installed input method is the one inside the app: done
#      4     no input method installed: not an error. The first install is the user's
#            click on "Bật Lynk Key" in the app; the script installs and enables nothing (N4)
#      6     the installed input method's signature is wrong: not replaced; the user
#            clicks "Cài lại" in the app. The script exits 1
#      1, 5, 7, other  error: LynkKey.app is in /Applications, the input method is unchanged.
#            The script exits 1
# 4. Opens LynkKey.app again if it was running, then sums up what is installed and running
#    (scripts/dev/lynkkey-version.sh --summary); the full table of lynkkey-version.sh follows only
#    when something is off.
#
# Output: four phases (Build, Kiểm, Cài, Bộ gõ) with one result line each, then the summary
# (scripts/README.md, "Đầu ra"). xcodebuild's own output goes to build/logs/ (of the worktree
# for Release); its error lines are printed when it fails.
#
# Nothing is enabled or selected (N4).
#
# Usage:
#   scripts/dev/install-app.sh               build Release of HEAD in the worktree, install: the build
#                                            for day-to-day use. Uncommitted changes in the working
#                                            tree do not matter; warns when HEAD lacks origin/main
#   scripts/dev/install-app.sh --ref COMMIT  Release of COMMIT (any commit, branch or tag name) in the
#                                            worktree; an old commit builds as it did then
#   scripts/dev/install-app.sh --main        git fetch origin (offline or failing: warns and uses the
#                                            last fetched one), then Release of origin/main. In a fork
#                                            origin/main is the fork's main
#   scripts/dev/install-app.sh --debug       Debug of the working tree, uncommitted changes included
#   scripts/dev/install-app.sh --build-only  build and check only, touch nothing outside the repo
#                                            (working tree, Release or Debug)
#   scripts/dev/install-app.sh --no-build    skip xcodegen and xcodebuild: check and install the build
#                                            already there. Release: the worktree's build/DerivedData.noindex
#                                            (whatever commit it holds, whatever the working tree has);
#                                            with --debug: the working tree's. Debug and Release builds
#                                            sit apart, so after a Debug run `--no-build` puts the last
#                                            Release back without a build (also used by
#                                            scripts/selftest/app-group.sh after its build)
#   scripts/dev/install-app.sh --help        print this text
# --no-build and --build-only exclude one another; --ref and --main exclude one another and each
# excludes --debug, --no-build and --build-only. Exit status: 0 done (or --build-only done);
# 1 the build, a check or the install failed; 2 a bad call.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"
source "$ROOT/scripts/lib/wait.sh"
source "$ROOT/scripts/lib/build.sh"
source "$ROOT/scripts/lib/bundle-info.sh"
source "$ROOT/scripts/lib/release-worktree.sh"
RELEASE_WORKTREE="$ROOT/.claude/worktrees/release"
DEST="/Applications/LynkKey.app"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

CONFIG=Release
BUILD_ONLY=0
SKIP_BUILD=0
REF=HEAD
REF_GIVEN=0
FETCH_MAIN=0
while (( $# )); do
  case $1 in
    --debug)      CONFIG=Debug; shift ;;
    --build-only) BUILD_ONLY=1; shift ;;
    --no-build)   SKIP_BUILD=1; shift ;;
    --ref)        arg_value "$@"; REF=$2; REF_GIVEN=1; shift 2 ;;
    --main)       FETCH_MAIN=1; shift ;;
    -h|--help)    arg_help ;;
    *)            arg_unknown "$1" ;;
  esac
done
(( SKIP_BUILD && BUILD_ONLY )) && arg_conflict --no-build --build-only
(( REF_GIVEN && FETCH_MAIN )) && arg_conflict --ref --main
if (( REF_GIVEN || FETCH_MAIN )); then
  flag=--ref; (( FETCH_MAIN )) && flag=--main
  [[ $CONFIG == Debug ]] && arg_conflict $flag --debug
  (( SKIP_BUILD )) && arg_conflict $flag --no-build
  (( BUILD_ONLY )) && arg_conflict $flag --build-only
fi

# Release that gets installed is built in the worktree, from one commit; Debug and --build-only
# build the working tree.
IN_WORKTREE=0
[[ $CONFIG == Release && $BUILD_ONLY == 0 ]] && IN_WORKTREE=1
BUILD_ROOT=$ROOT
(( IN_WORKTREE )) && BUILD_ROOT=$RELEASE_WORKTREE
DERIVED="$BUILD_ROOT/build/DerivedData.noindex"
derived_of() { # configuration -> the DerivedData holding that configuration's last build
  if [[ $1 == Release ]]; then print -r -- "$RELEASE_WORKTREE/build/DerivedData.noindex"
  else print -r -- "$ROOT/build/DerivedData.noindex"; fi
}

# The build helpers of the commit being built, so an old --ref builds as that commit did.
# A subshell: sourcing them sets LYNKKEY_ROOT and LYNKKEY_DERIVED to the worktree's.
build_app() {
  ( source "$BUILD_ROOT/scripts/lib/build.sh"; lynkkey_build LynkKey "$CONFIG" )
}
marketing_version() {
  [[ -f $BUILD_ROOT/scripts/lib/build.sh ]] || return 0
  ( source "$BUILD_ROOT/scripts/lib/build.sh"; lynkkey_marketing_version ) || true
}

if (( IN_WORKTREE && ! SKIP_BUILD )); then
  if (( FETCH_MAIN )); then
    git -C "$ROOT" fetch --quiet origin 2>/dev/null \
      || log_warn "Không fetch được origin: dùng origin/main của lần fetch gần nhất."
    REF=origin/main
  fi
  target_sha="$(git -C "$ROOT" rev-parse --verify --quiet "$REF^{commit}")" \
    || arg_missing "Không thấy commit '$REF' trong repo"
  lynkkey_worktree_prepare "$ROOT" "$RELEASE_WORKTREE" "$target_sha" || exit 1
  # Offline: compares with origin/main as of the last fetch.
  if (( ! REF_GIVEN && ! FETCH_MAIN )) && git -C "$ROOT" rev-parse --verify --quiet origin/main >/dev/null \
     && ! git -C "$ROOT" merge-base --is-ancestor origin/main HEAD; then
    log_warn "HEAD chưa có commit mới nhất của origin/main (theo lần fetch gần nhất): bản cài sẽ không phải bản mới nhất."
    log_hint "Cài origin/main: scripts/dev/install-app.sh --main"
  fi
fi

# The commit the build is expected to hold: the worktree's HEAD for Release, the working tree's
# for Debug and --build-only.
target_commit="$(git -C "$BUILD_ROOT" rev-parse --short=7 HEAD 2>/dev/null || true)"
# The install before this run, for the agent output's "how to put it back".
IM_INSTALLED="$HOME/Library/Input Methods/LynkKeyInputMethod.app"
installed_as() { # bundle -> "<commit> · <configuration>", or empty when not there
  local commit
  commit="$(bundle_commit "$1")" || return 0
  print -r -- "$commit · $(bundle_config "$1")"
}
before_im=$(installed_as "$IM_INSTALLED")
target_label=$target_commit
[[ -n "$(git -C "$BUILD_ROOT" status --porcelain --untracked-files=no 2>/dev/null)" ]] && target_label+="+"
version="$(marketing_version)"
[[ -n "$version" ]] || version="$(sed -n 's/^ *MARKETING_VERSION: *//p' "$BUILD_ROOT/project.yml" 2>/dev/null | head -1)"
if [[ "$BUILD_ONLY" == 1 ]]; then
  log_plan Build Kiểm
  log_title "$version" "$target_label · $CONFIG · universal · chỉ build"
else
  log_plan Build Kiểm Cài "Bộ gõ"
  log_title "$version" "$target_label · $CONFIG · universal → /Applications"
fi

if [[ "$SKIP_BUILD" == 0 ]]; then
  log_phase Build "$CONFIG universal"
  # lynkkey_build stops before building when the keychain has no usable certificate.
  build_app || log_die "Không build được LynkKey.app."
else
  log_phase Build "--no-build: bản $CONFIG có sẵn trong ${DERIVED#$ROOT/}"
fi

APP="$DERIVED/Build/Products/$CONFIG/LynkKey.app"
EMBEDDED_IM="$APP/Contents/Library/Input Methods/LynkKeyInputMethod.app"
[[ -d "$APP" ]] || log_die "Không thấy $APP (bản $CONFIG chưa build)."
built_commit="$(bundle_commit "$APP" || true)"

# --no-build installs whatever is in the build directory (stamp rule of
# scripts/build/stamp-build-commit.sh: "+" = built with uncommitted changes). A Release with
# "+" (only --build-only makes one) is not installed: an installed Release is one commit.
if [[ "$SKIP_BUILD" == 1 && "$CONFIG" == Release && ( -z "$built_commit" || "$built_commit" == *+ ) ]]; then
  log_die "Bản Release trong worktree không phải của một commit (${built_commit:-không có mã}): không cài. Chạy scripts/dev/install-app.sh để dựng lại trong worktree."
fi

# D25: a bundle must hold only the icon set its Info.plist names. Xcode's incremental build keeps
# the other set's .icns after LYNKKEY_OFFICIAL changes (the asset catalog output and the product bundle
# are never pruned), and AppKit then shows the standard icon on a development build. Prints the
# stray files.
stray_icons() { # bundle
  local named
  named=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$1/Contents/Info.plist" 2>/dev/null) || named=""
  local f
  for f in "$1"/Contents/Resources/*.icns(N); do
    [[ ${f:t:r} == ${named%.icns} ]] || print -r -- "${f#$LYNKKEY_ROOT/}"
  done
}
stray=("${(@f)$(stray_icons "$APP"; stray_icons "$EMBEDDED_IM")}")
stray=(${stray:#})
if (( ${#stray} )) && [[ "$SKIP_BUILD" == 0 ]]; then
  log_warn "Bản build còn biểu tượng của lần build trước: ${stray[*]}. Xoá đầu ra asset catalog cũ rồi build lại."
  rm -rf "$DERIVED"/Build/Intermediates.noindex/LynkKey.build/"$CONFIG"/*.build/assetcatalog_output \
         "$DERIVED/Build/Products/$CONFIG/LynkKey.app" "$DERIVED/Build/Products/$CONFIG/LynkKeyInputMethod.app"
  build_app || log_die "Không build được LynkKey.app."
  stray=("${(@f)$(stray_icons "$APP"; stray_icons "$EMBEDDED_IM")}")
  stray=(${stray:#})
fi
(( ${#stray} )) && log_die "Bản build có biểu tượng không đúng tên trong Info.plist: ${stray[*]} (D25): không cài."

if [[ "$SKIP_BUILD" == 0 ]]; then
  log_phase_ok "LynkKey.app $CONFIG, commit ${built_commit:-không rõ}"
elif [[ "${built_commit%+}" != "$target_commit" ]]; then
  log_phase_warn "dùng bản $CONFIG đã build của ${built_commit:-?}, không phải commit đang đặt ($target_commit)"
else
  log_phase_ok "dùng bản $CONFIG đã build: ${built_commit}"
fi

log_phase Kiểm "codesign --deep --strict"
if ! codesign --verify --deep --strict "$APP" 2>/dev/null; then
  log_phase_fail "Chữ ký của LynkKey.app không hợp lệ: không cài."
  log_hint "Xem chứng chỉ \"Apple Development\" trong Keychain Access (docs/internal/Troubleshooting.md)."
  exit 1
fi
log_phase_status "bộ gõ nằm trong LynkKey.app"
lynkkey_check_input_method "$EMBEDDED_IM" "$CONFIG" --quiet || log_die "Bộ gõ nằm trong LynkKey.app không đạt: không cài."
checks="chữ ký hợp lệ · universal (D1) · không mạng (N2)"
[[ "$CONFIG" == Release ]] && checks+=" · không get-task-allow"
log_phase_ok "$checks"

if [[ "$BUILD_ONLY" == 1 ]]; then
  log_receipt "Đã build, chưa cài" "ok|LynkKey.app $CONFIG, commit ${built_commit:-không rõ}" "info|${APP#$ROOT/}"
  if [[ $CONFIG == Debug ]]; then install_with="scripts/dev/install-app.sh --debug --no-build"
  else install_with="scripts/dev/install-app.sh (Release luôn dựng lại trong worktree từ một commit)"; fi
  log_facts "built: ${APP#$ROOT/} · ${built_commit:-không rõ} · $CONFIG" "install_with: $install_with"
  log_done "Đã build LynkKey.app"
  exit 0
fi

BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
log_phase Cài "$DEST"

# Quit a running copy normally (never force quit) and remember to open it again, in the
# background (open -g): its window must not take the focus from the app the user, or a
# typing script, is in.
was_running=0
if pgrep -f "$DEST/Contents/MacOS/" >/dev/null 2>&1; then
  was_running=1
  log_phase_status "chờ LynkKey.app đang chạy thoát"
  osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
  app_gone() { ! pgrep -f "$DEST/Contents/MacOS/" >/dev/null 2>&1; }
  wait_until 10 app_gone || true
  if pgrep -f "$DEST/Contents/MacOS/" >/dev/null 2>&1; then
    log_phase_fail "LynkKey.app chưa thoát sau 10 giây: không cài."
    log_hint "Thoát app rồi chạy lại."
    exit 1
  fi
fi

# Copy first, swap after. The copy's name does not end in .app, so LaunchServices does not
# take it for an app while it is being written.
STAGED="${DEST:h}/.${DEST:t}.new-$$"
old_trashed=0
install_cleanup() {
  rm -rf "$STAGED"
  # Stopped between the Trash and the rename: /Applications has no LynkKey.app now.
  if [[ "$old_trashed" == 1 && ! -e "$DEST" ]]; then
    log_error "Dừng giữa chừng: bản cũ đã vào Thùng rác, bản mới chưa vào $DEST."
    log_hint "Chạy lại script để cài, hoặc Put Back bản cũ từ Thùng rác."
  fi
}
trap install_cleanup EXIT
trap 'exit 130' INT TERM HUP
log_phase_status "chép bản mới cạnh $DEST"
if ! copy_out=$(ditto "$APP" "$STAGED" 2>&1); then
  log_phase_fail "Không chép được LynkKey.app vào ${DEST:h}: bản đã cài giữ nguyên."
  log_hint "${(@f)copy_out}"
  exit 1
fi
installed="bản mới đã đăng ký LaunchServices"
if [[ -e "$DEST" || -L "$DEST" ]]; then
  log_phase_status "chuyển bản cũ vào Thùng rác"
  # Set before the move: stopped while trash runs, install_cleanup still sees that
  # /Applications lost its copy (it only speaks when $DEST is gone).
  old_trashed=1
  if ! /usr/bin/trash -s "$DEST" >/dev/null 2>&1; then
    log_phase_fail "Không chuyển được $DEST vào Thùng rác: bản đã cài giữ nguyên."
    log_hint "Kéo $DEST vào Thùng rác bằng tay rồi chạy lại."
    exit 1
  fi
  installed="bản cũ → Thùng rác, $installed"
fi
log_phase_status "đặt bản mới vào $DEST, đăng ký với LaunchServices"
if ! mv "$STAGED" "$DEST"; then
  log_phase_fail "Không đổi tên $STAGED thành $DEST."
  exit 1   # install_cleanup says where the old copy is
fi
# Not fatal: the app is in place; only Spotlight and "Open With" may miss it for a while.
if ! "$LSREGISTER" -f "$DEST" >/dev/null 2>&1; then
  log_phase_warn "LynkKey.app đã vào $DEST, nhưng lsregister lỗi: LaunchServices có thể chưa biết bản này."
else
  log_phase_ok "$installed"
fi

# The app replaces the input method, not the script (D37). The binary is run directly,
# not through `open`, so its line and exit status come back (ReconcileCommand).
RECONCILE=("$DEST/Contents/MacOS/LynkKey" --reconcile-input-method)
log_phase "Bộ gõ" "LynkKey.app thay bộ gõ đã cài bằng bản nằm trong nó"
reconcile_status=0
reconcile_line="$("${RECONCILE[@]}" 2>&1)" || reconcile_status=$?
result=0
next=()
case "$reconcile_status" in
  0) log_phase_ok "bộ gõ đã cài đã là bản nằm trong LynkKey.app vừa cài" ;;
  3) log_phase_ok "đã thay bộ gõ đã cài bằng bản nằm trong LynkKey.app vừa cài" ;;
  4)
    log_phase_warn "Bộ gõ chưa cài trên tài khoản này: script không cài lần đầu và không bật gì (N4)."
    next+=("next|Mở Lynk Key trong /Applications rồi bấm \"Bật Lynk Key\"")
    ;;
  6)
    log_phase_fail "Bộ gõ đã cài có chữ ký sai hoặc khác Team ID: không thay (D37). LynkKey.app đã vào /Applications."
    [[ -n "$reconcile_line" ]] && log_detail "$reconcile_line"
    log_hint "Mở Lynk Key trong /Applications rồi bấm \"Cài lại\"."
    result=1
    ;;
  *)
    retry="scripts/dev/install-app.sh --no-build"
    [[ "$CONFIG" == Debug ]] && retry+=" --debug"
    log_phase_fail "LynkKey.app đã vào /Applications, còn bộ gõ đã cài thì CHƯA đổi (lệnh thoát với mã $reconcile_status)."
    [[ -n "$reconcile_line" ]] && log_detail "$reconcile_line"
    log_hint "Chạy lại riêng bước này: ${RECONCILE[*]}" \
      "Hoặc cài lại từ bản đã build: $retry"
    result=1
    ;;
esac

if [[ "$was_running" == 1 ]]; then
  open -g "$DEST"
  next+=("info|LynkKey.app đã mở lại ở nền, như trước lần cài")
fi

installed_version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$DEST/Contents/Info.plist" 2>/dev/null || true)
summary=("${(@f)$("$ROOT/scripts/dev/lynkkey-version.sh" --summary 2>/dev/null)}")
summary=(${summary:#})
# "todo|WHY|COMMAND" lines are steps, not findings: they go to the to-do list.
summary_todo=(${${(M)summary:#todo\|*}#todo|})
summary=(${summary:#todo\|*})
title="Đã cài"
(( result )) && title="Đã cài LynkKey.app, bộ gõ chưa đổi"
log_receipt "$title" "ok|Lynk Key ${installed_version:-?} · ${built_commit:-?} · $CONFIG trong /Applications" \
  "${summary[@]}" "${next[@]}"
# Something is off: the full table says which bundle, commit and signature (the live view
# points to it; plain output, read by scripts and assistants, gets it at once).
if (( result )) || [[ -n ${(M)summary:#warn\|*} ]]; then
  if (( LYNKKEY_LOG_LIVE )); then
    log_todo "Cần làm" $summary_todo "Bản nào đã cài, của commit nào, chữ ký nào|scripts/dev/lynkkey-version.sh"
  elif (( ! LYNKKEY_LOG_AGENT )); then   # agent output: the facts below carry the fix
    log_step "Chi tiết: scripts/dev/lynkkey-version.sh"
    "$ROOT/scripts/dev/lynkkey-version.sh" || true
  fi
fi
# Agent output: before, after, what changed and how to put the earlier install back.
after_im=$(installed_as "$IM_INSTALLED")
restore="không cần: bản trước và bản sau là một"
if [[ -z $before_im ]]; then
  restore="trước lần chạy chưa cài bộ gõ: gỡ bằng nút \"Gỡ cài đặt\" trong Lynk Key nếu cần"
elif [[ $before_im != $after_im ]]; then
  before_cfg=${before_im##* · }
  in_build=$(installed_as "$(derived_of "$before_cfg")/Build/Products/$before_cfg/LynkKey.app")
  if [[ $in_build == $before_im ]]; then
    restore="scripts/dev/install-app.sh${${before_cfg:#Release}:+ --debug} --no-build   (bản $before_cfg trong build/ là bản trước)"
  else
    restore="bản trước ($before_im) không còn trong build/ (ở đó: ${in_build:-không có}): Put Back LynkKey.app cũ từ Thùng rác rồi mở nó một lần, hoặc dựng lại commit ${before_im%% *}"
  fi
fi
changed=("$DEST")
(( reconcile_status == 3 )) && changed+=("${IM_INSTALLED/#$HOME/~}")
log_facts "before: ${before_im:-chưa cài bộ gõ}" "after: ${after_im:-chưa cài bộ gõ}" \
  "changed: ${(j:, :)changed}" \
  ${${old_trashed:#0}:+"trash: LynkKey.app cũ (Put Back để lấy lại)"} \
  "restore: $restore" ${summary_todo/#/fix: } \
  ${${SKIP_BUILD:#1}:+"build_log: build/logs/xcodebuild-LynkKey-$CONFIG.log"}
if [[ "$result" != 0 ]]; then
  log_die "$result" "Đã cài LynkKey.app; bộ gõ chưa đổi (xem lỗi ở trên)."
fi
log_done "Đã cài LynkKey.app"
