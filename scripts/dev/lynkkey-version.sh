#!/bin/zsh
# Which build of Lynk Key is installed and running, against the repo.
# Side effects: none
#
# Usage: scripts/dev/lynkkey-version.sh [--summary]
#   (no arguments)  in a terminal: one row per bundle, the process and the
#                   signing certificate, the verdict in a box and what to do
#                   under it (scripts/README.md, "Bảng các bước"); piped or
#                   for an assistant: the table below
#   --summary       for install-app.sh and doctor.sh: one "KIND|TEXT" line per
#                   finding (KIND: ok, warn, info; a Debug or branch build
#                   installed on purpose is info), then "todo|WHY|COMMAND"
#                   when there is a command to run
#   -h, --help      print this text
# Exit status: 0 done (findings are in the output, not in the status); 2 a bad call.
#
# Prints the commit (Resources/BuildCommit.txt, scripts/build/stamp-build-commit.sh) of the
# installed input method, of the LynkKey.app in /Applications (with its signature) and of the Debug
# LynkKey.app, each installed bundle's build configuration (Debug when signed with get-task-allow, D8),
# the repo's HEAD, and whether the running input method process started after the installed bundle
# was written (if not, switch input source away from Lynk Key and back, so macOS starts the new one).
# Also whether each installed bundle's signature still verifies (a revoked "Apple Development"
# certificate shows as CSSMERR_TP_CERT_REVOKED), the Apple Development identities in the keychain,
# and a warning when the LynkKey.app in /Applications and the installed input method differ (D37).
# It also answers "is the day-to-day build the latest?": verdicts, the install command that fits
# this checkout and the test-only overrides are in the block "Is the day-to-day build the latest?"
# below. Reads only; changes nothing.
set -uo pipefail
root=${0:A:h:h:h}
source "${0:A:h:h}/lib/log.sh"
source "${0:A:h:h}/lib/bundle-info.sh"
source "${0:A:h:h}/lib/args.sh"
summary=0
while (( $# )); do
  case $1 in
    --summary) summary=1; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
im="$HOME/Library/Input Methods/LynkKeyInputMethod.app"
app="$root/build/DerivedData.noindex/Build/Products/Debug/LynkKey.app"
host="/Applications/LynkKey.app"

commit_of() { # bundle
  bundle_commit "$1" || print -r -- "(không có mã commit)"
}

signature_of() { # bundle -> "hợp lệ, Team X" or the codesign error
  local out team
  team=$(codesign -dv "$1" 2>&1 | sed -n 's/^TeamIdentifier=//p')
  if out=$(codesign --verify --strict "$1" 2>&1); then
    print -r -- "hợp lệ, Team ${team:-?}"
  else
    out=${out%%$'\n'*}   # first line: "<path>: <reason>"
    print -r -- "KHÔNG hợp lệ, Team ${team:-?}: ${out##*: }"
  fi
}

# --- What is there --------------------------------------------------------------------------------
head=$(git -C "$root" rev-parse --short=7 HEAD 2>/dev/null)
[[ -n $(git -C "$root" status --porcelain --untracked-files=no 2>/dev/null) ]] && head+="+"
im_commit='' im_cfg='' im_signature='' host_commit='' host_cfg='' host_signature='' app_commit=''
if [[ -d $im ]]; then
  im_commit=$(commit_of "$im") im_cfg=$(bundle_config "$im") im_signature=$(signature_of "$im")
  im_written=$(stat -f %m "$im/Contents/MacOS/LynkKeyInputMethod")
fi
if [[ -d $host ]]; then
  host_commit=$(commit_of "$host") host_cfg=$(bundle_config "$host") host_signature=$(signature_of "$host")
fi
# The app replaces the installed input method with its own at launch (D37): differing
# commits mean the app has not been opened since it was installed.
differ=0
[[ -n $im_commit && -n $host_commit && $host_commit != $im_commit ]] && differ=1
# Whether the installed build is the latest of main: the block below, not HEAD (a branch or
# uncommitted changes are not the day-to-day build).
[[ -d $app ]] && app_commit=$(commit_of "$app")

# --- Is the day-to-day build the latest? -------------------------------------------------------
# The answer to "bản dùng hằng ngày đã mới nhất chưa": the installed input method against ref
# main (what `install-app.sh --ref main` builds, not HEAD). "Latest" needs all three:
#   1. no build input changed between the installed commit and main;
#   2. the same toolchain built it (DTXcodeBuild, DTSDKBuild in its Info.plist);
#   3. it is a Release with no "+" (no uncommitted changes) on a commit of main.
# Build inputs (the only list, here) are what project.yml builds LynkKey.app from: Apps/ and Packages/
# without their tests, project.yml, Config/, and the scripts the build runs or that set its flags
# (scripts/build/, scripts/lib/build.sh). Anything else (other scripts, docs, site, Markdown) never
# goes into the app. A path project.yml uses outside that list makes the answer "không rõ", and
# anything that cannot be read is "cần cài lại" or "không rõ": never "mới nhất" (N5).
# Test-only overrides (env): LYNKKEY_VERSION_MAIN_REF replaces "main", LYNKKEY_VERSION_INSTALLED_COMMIT the
# installed commit, LYNKKEY_VERSION_INSTALLED_XCODE_BUILD the installed DTXcodeBuild.
inputs=(project.yml Config scripts/build scripts/lib/build.sh Apps Packages
        ':(exclude,glob)Apps/*/Tests/**' ':(exclude,glob)Packages/*/Tests/**' ':(exclude,glob)**/*.md')

uncovered_inputs() { # repo paths project.yml uses (comments aside) that $inputs does not cover
  local p
  for p in ${(u)${(f)"$(sed 's/#.*//' "$root/project.yml" | grep -oE '(Apps|Packages|Config|Resources|scripts|site|docs)/[A-Za-z0-9._/-]+')"}}; do
    [[ $p == *.md || $p == (Apps|Packages|Config|scripts/build)/* || $p == scripts/lib/build.sh ]] || print -r -- $p
  done
}

area_of() { # changed path -> the part of Lynk Key it belongs to
  case $1 in
    Packages/LynkKeyEngine/*) print -r -- engine ;;
    Apps/LynkKeyInputMethod/*|Packages/LynkKeyInputMethodCore/*) print -r -- "bộ gõ" ;;
    Apps/LynkKey/*) print -r -- "app chủ" ;;
    Packages/LynkKeyShared/*) print -r -- "dùng chung" ;;
    *) print -r -- "cấu hình build" ;;
  esac
}

# What latest_verdict found, for the three outputs:
#   v_kind   ok, reinstall, toolchain (code unchanged, Xcode or SDK not), debug, branch, unknown
#   v_text   one line; v_detail more lines (areas, commits, toolchain); v_note origin/main ahead
#   v_fix    "WHY|COMMAND" for log_todo, empty when there is nothing to run
v_kind='' v_text='' v_detail=() v_note='' v_fix='' v_ahead=0
release_derived=$root/.claude/worktrees/release/build/DerivedData.noindex   # install-app.sh builds Release there

install_fix() { # why: the install command that fits this checkout
  local cmd=scripts/dev/install-app.sh built_rel rel=$release_derived/Build/Products/Release/LynkKey.app
  # Release is built in the worktree from one commit: this checkout's branch and uncommitted
  # changes do not matter.
  if (( v_ahead )) || [[ -n $v_note ]]; then
    v_fix="$1|$cmd --main"
    return
  fi
  # The Release already in the worktree is main's, with this Xcode: install it without building.
  built_rel=$(bundle_commit "$rel")
  if [[ -n $built_rel && $built_rel != *+ ]] \
     && git -C "$root" cat-file -e "$built_rel^{commit}" 2>/dev/null \
     && [[ -z $(git -C "$root" diff --name-only "$built_rel" main -- $inputs 2>/dev/null) ]] \
     && [[ $(/usr/libexec/PlistBuddy -c "Print :DTXcodeBuild" "$rel/Contents/Info.plist" 2>/dev/null) == $n_xc ]]; then
    v_fix="$1: bản Release trong worktree đã là main, không cần build lại|$cmd --no-build"
    return
  fi
  [[ $(git -C "$root" rev-parse HEAD 2>/dev/null) == $(git -C "$root" rev-parse main 2>/dev/null) ]] || cmd+=" --ref main"
  v_fix="$1|$cmd"
}

latest_verdict() {
  local main_ref=${LYNKKEY_VERSION_MAIN_REF:-main} built plist cfg main_sha
  n_xc=$(xcodebuild -version 2>/dev/null | sed -n 's/^Build version //p')
  if [[ ! -d $im ]]; then v_kind=reinstall v_text="chưa cài bộ gõ"; return; fi
  built=${LYNKKEY_VERSION_INSTALLED_COMMIT:-}
  if [[ -z $built ]]; then
    built=$(bundle_commit "$im") || { v_kind=unknown v_text="bộ gõ đã cài không ghi commit (BuildCommit.txt)"; return; }
  fi
  main_sha=$(git -C "$root" rev-parse --verify --quiet --short=7 "$main_ref^{commit}") \
    || { v_kind=unknown v_text="không thấy ref $main_ref trong repo"; return; }
  # origin/main as of the last fetch (this script never fetches): new app commits there mean a pull.
  local ahead=0 ahead_app=0
  if [[ $main_ref == main ]] && git -C "$root" rev-parse --verify --quiet origin/main >/dev/null; then
    ahead=$(git -C "$root" rev-list --count main..origin/main 2>/dev/null || print 0)
    ahead_app=$(git -C "$root" rev-list --count main..origin/main -- $inputs 2>/dev/null || print 0)
    (( ahead )) && v_note="origin/main mới hơn main $ahead commit ($ahead_app commit đổi app), theo lần fetch gần nhất"
    (( ahead_app )) || v_note=''
  fi
  local uncovered
  uncovered=$(uncovered_inputs)
  if [[ -n $uncovered ]]; then
    v_kind=unknown v_text="project.yml dùng đường dẫn chưa có trong danh sách đầu vào build của lynkkey-version.sh: ${(j:, :)${(f)uncovered}}"
    return
  fi
  [[ $built == *+ ]] && { v_kind=reinstall v_text="bộ gõ đã cài dựng từ cây có thay đổi chưa commit ($built)"; install_fix "Cài bản Release của main"; return; }
  [[ $built =~ '^[0-9a-f]{7,40}$' ]] || { v_kind=unknown v_text="không đọc được commit đã cài ('$built')"; return; }
  git -C "$root" cat-file -e "$built^{commit}" 2>/dev/null \
    || { v_kind=reinstall v_text="commit đã cài $built không có trong repo này"; install_fix "Cài bản Release của main"; return; }
  cfg=$(bundle_config "$im")
  case $cfg in
    Release) ;;
    Debug) v_kind=debug v_text="bộ gõ đã cài là bản Debug (bản dùng hằng ngày là Release)"
           install_fix "Khi xong việc cần bản Debug, trả về bản dùng hằng ngày"; return ;;
    *) v_kind=unknown v_text="không đọc được cấu hình của bộ gõ đã cài"; return ;;
  esac
  if ! git -C "$root" merge-base --is-ancestor "$built" "$main_ref" 2>/dev/null; then
    # `install-app.sh --main` installs origin/main, which is ahead of a main that was not pulled:
    # compare with origin/main then. v_note is about the opposite case (origin/main ahead of the
    # install), so it goes.
    if [[ $main_ref == main ]] && git -C "$root" merge-base --is-ancestor "$built" origin/main 2>/dev/null; then
      main_ref=origin/main v_ahead=1 v_note=''
      main_sha=$(git -C "$root" rev-parse --short=7 "origin/main^{commit}")
    else
      v_kind=branch v_text="bộ gõ đã cài dựng từ ${built[1,7]}, commit không nằm trên $main_ref"
      install_fix "Khi xong việc với nhánh đó, trả về bản dùng hằng ngày"
      return
    fi
  fi
  # Toolchain: installed DTXcodeBuild / DTSDKBuild against the Xcode and SDK of this Mac.
  local i_xc i_sdk n_sdk
  plist=$im/Contents/Info.plist
  i_xc=${LYNKKEY_VERSION_INSTALLED_XCODE_BUILD:-$(/usr/libexec/PlistBuddy -c "Print :DTXcodeBuild" "$plist" 2>/dev/null)}
  i_sdk=$(/usr/libexec/PlistBuddy -c "Print :DTSDKBuild" "$plist" 2>/dev/null)
  n_sdk=$(xcrun --sdk macosx --show-sdk-build-version 2>/dev/null | head -1)
  if [[ -z $i_xc || -z $i_sdk ]]; then v_kind=unknown v_text="bộ gõ đã cài không ghi DTXcodeBuild hoặc DTSDKBuild"; return; fi
  if [[ -z $n_xc || -z $n_sdk ]]; then v_kind=unknown v_text="không đọc được Xcode hoặc SDK hiện tại (xcodebuild -version, xcrun --show-sdk-build-version)"; return; fi
  # Build inputs between the installed commit and main: the commits that change the app.
  local changed rc app_commits all_commits
  changed=$(git -C "$root" diff --name-only "$built" "$main_ref" -- $inputs 2>/dev/null); rc=$?
  (( rc == 0 )) || { v_kind=unknown v_text="git diff $built $main_ref lỗi"; return; }
  all_commits=$(git -C "$root" rev-list --count "$built..$main_ref" 2>/dev/null || print 0)
  if [[ -n $changed ]]; then
    local -a subjects areas
    local p
    app_commits=$(git -C "$root" rev-list --count "$built..$main_ref" -- $inputs 2>/dev/null || print '?')
    for p in ${(f)changed}; do areas+=("$(area_of $p)"); done
    subjects=(${(f)"$(git -C "$root" log --format='%s' -3 "$built..$main_ref" -- $inputs 2>/dev/null)"})
    v_kind=reinstall
    v_text="$app_commits commit đổi app từ ${built[1,7]} tới $main_ref ($main_sha): ${(j:, :)${(@u)areas}}"
    v_detail=($subjects)
    (( app_commits > ${#subjects} )) && v_detail+=("… và $(( app_commits - ${#subjects} )) commit khác")
    install_fix "Cài bản dùng hằng ngày của main"
    return
  fi
  local skipped_note=''
  (( all_commits )) && skipped_note="$all_commits commit sau ${built[1,7]} chỉ đổi script, tài liệu hoặc test: không vào app"
  if [[ $i_xc != $n_xc || $i_sdk != $n_sdk ]]; then
    v_kind=toolchain
    v_text="mã của app không đổi, nhưng máy này đã đổi Xcode hoặc SDK"
    v_detail=("đã cài: Xcode $i_xc, SDK $i_sdk; máy này: Xcode $n_xc, SDK $n_sdk")
    install_fix "Dựng lại bằng Xcode của máy này"
    return
  fi
  v_kind=ok
  if [[ ${built} == ${main_sha}* || ${main_sha} == ${built}* ]]; then
    v_text="bộ gõ đã cài là $main_ref ($main_sha)"
  else
    v_text="bộ gõ đã cài là ${built[1,7]}, app giống $main_ref ($main_sha)"
    v_detail=("$skipped_note")
  fi
  (( v_ahead )) && v_detail+=("origin/main mới hơn main cục bộ (chưa pull), theo lần fetch gần nhất: git pull --ff-only để main khớp")
  v_detail+=("Release, cùng Xcode $n_xc, SDK $n_sdk")
  [[ -n $v_note ]] && install_fix "Lấy các commit đổi app trên origin/main rồi cài"
}
latest_verdict
typeset -A v_label=(ok "mới nhất" reinstall "cần cài lại" toolchain "nên cài lại khi tiện"
  debug "không phải bản dùng hằng ngày" branch "bản của nhánh khác" unknown "không rõ đã mới nhất chưa")

# Apple Development identities: valid, or why not (revoked, expired).
# find-identity prints "Matching identities" then "Valid identities only": keep the first list.
ids=$(security find-identity -p codesigning 2>/dev/null | sed '/Valid identities only/q' | grep -E '^ +[0-9]+\) .*"Apple Development' | sed -E 's/^ +[0-9]+\) [0-9A-F]+ //')

# The input method process: none, ok (started after the installed bundle was written), old or
# unknown (start time not readable: never claim an old build runs then).
pid=$(pgrep -f "Input Methods/LynkKeyInputMethod.app/Contents/MacOS/LynkKeyInputMethod" | head -1)
proc=none
if [[ -n $pid && -d $im ]]; then
  started=$(date -j -f "%a %b %d %T %Y" "$(ps -o lstart= -p $pid | sed 's/  */ /g; s/^ //; s/ $//')" +%s 2>/dev/null)
  if [[ -z $started ]]; then proc=unknown
  elif (( started >= im_written )); then proc=ok
  else proc=old; fi
fi

# --- --summary: one finding per line, for install-app.sh and doctor.sh ----------------------------
if (( summary )); then
  if [[ -z $im_commit ]]; then print -r -- "warn|Bộ gõ chưa cài trên tài khoản này"
  elif [[ $im_signature == hợp* ]]; then print -r -- "ok|Bộ gõ đã cài: $im_commit · $im_cfg, chữ ký $im_signature"
  else print -r -- "warn|Bộ gõ đã cài: $im_commit, chữ ký $im_signature"; fi
  (( differ )) && print -r -- "warn|LynkKey.app ($host_commit) khác bộ gõ đã cài ($im_commit): mở LynkKey.app một lần để nó thay bộ gõ"
  # A Debug or branch build is installed on purpose (a measurement, a day of trying it out).
  case $v_kind in
    ok) print -r -- "ok|${v_label[$v_kind]}: $v_text" ;;
    debug|branch) print -r -- "info|${v_label[$v_kind]}: $v_text" ;;
    *) print -r -- "warn|${v_label[$v_kind]}: $v_text" ;;
  esac
  [[ -z $v_note ]] || print -r -- "info|$v_note"
  [[ -z $v_fix ]] || print -r -- "todo|$v_fix"
  case $proc in
    none) [[ -z $pid ]] && print -r -- "info|Tiến trình bộ gõ chưa chạy: macOS mở nó khi gõ phím với nguồn Lynk Key" ;;
    ok) print -r -- "ok|Tiến trình bộ gõ pid $pid chạy bản đã cài" ;;
    old) print -r -- "warn|Tiến trình bộ gõ pid $pid chạy bản CŨ: chuyển nguồn đầu vào ra rồi vào lại Lynk Key" ;;
    unknown) print -r -- "warn|Tiến trình bộ gõ pid $pid: không xác định bản nào (không đọc được giờ khởi động)" ;;
  esac
  exit 0
fi

# --- Agent output: facts, one "key: value" per line --------------------------------------------------
# What an assistant records before it changes the install and checks after (RealRuns.md, "Dọn sau
# mỗi lần chạy"): the installed build, what --no-build would put back, the debug keys.
if (( LYNKKEY_LOG_AGENT )); then
  built_in() { # configuration -> "<commit> · Xcode <build>" of the LynkKey.app built for it, or "không có"
    local b=$root/build/DerivedData.noindex/Build/Products/$1/LynkKey.app
    [[ $1 == Release ]] && b=$release_derived/Build/Products/Release/LynkKey.app
    [[ -d $b ]] || { print -r -- "không có"; return; }
    print -r -- "$(commit_of "$b") · Xcode $(/usr/libexec/PlistBuddy -c 'Print :DTXcodeBuild' "$b/Contents/Info.plist" 2>/dev/null)"
  }
  keys=(${(f)"$(defaults read -g 2>/dev/null | sed -nE 's/^ *(LynkKey[A-Za-z]*) = (.*);$/\1=\2/p')"})
  clean=sạch
  [[ -n $(git -C "$root" status --porcelain --untracked-files=no 2>/dev/null) ]] && clean="có thay đổi chưa commit"
  facts=("repo: $head · ${$(git -C "$root" branch --show-current 2>/dev/null):-không ở nhánh nào} · cây $clean")
  if [[ -n $im_commit ]]; then
    facts+=("installed: $im_commit · $im_cfg · ghi $(strftime '%Y-%m-%d %H:%M' $im_written) · chữ ký $im_signature")
  else
    facts+=("installed: chưa cài")
  fi
  if [[ -n $host_commit ]]; then
    facts+=("app: $host_commit · $host_cfg · /Applications · chữ ký $host_signature$( (( differ )) && print -r -- ' · KHÁC bộ gõ đã cài: mở LynkKey.app một lần')")
  else
    facts+=("app: không có trong /Applications")
  fi
  facts+=("build_release: $(built_in Release) (worktree .claude/worktrees/release; scripts/dev/install-app.sh --no-build cài bản này)"
          "build_debug: $(built_in Debug) (--debug --no-build cài bản này)")
  case $proc in
    ok) facts+=("process: pid $pid, chạy bản đã cài") ;;
    old) facts+=("process: pid $pid, chạy bản CŨ: chuyển nguồn đầu vào ra rồi vào lại Lynk Key") ;;
    unknown) facts+=("process: pid $pid, không đọc được giờ khởi động") ;;
    none) facts+=("process: ${pid:+pid $pid, bộ gõ chưa cài}${pid:-chưa chạy}") ;;
  esac
  usable=(${(f)"$(print -r -- "$ids" | grep -v CSSMERR | sed -nE 's/.*\((.*)\)"$/Apple Development (\1)/p')"})
  revoked=(${(f)"$(print -r -- "$ids" | grep CSSMERR | sed -nE 's/.*\(([^)]*)\)".*/Apple Development (\1)/p')"})
  facts+=("certificate: ${${(j:, :)usable}:-không có} dùng được${revoked:+; bị thu hồi: ${(j:, :)revoked}}"
          "defaults: ${${(j:, :)keys}:-không có khoá LynkKey* trong -g}"
          "verdict: ${v_label[$v_kind]} · $v_text")
  for d in $v_detail; do facts+=("verdict_detail: $d"); done
  [[ -z $v_note ]] || facts+=("note: $v_note")
  [[ -z $v_fix ]] || facts+=("fix: ${v_fix#*|}   (${v_fix%%|*})")
  log_facts $facts
  [[ $v_kind == (ok|debug|branch) ]] || _lynkkey_set_worst warn
  log_done "${v_label[$v_kind]}"
  exit 0
fi

# --- Plain output: the table, read by CI logs and pipes ---------------------------------------------
if (( ! LYNKKEY_LOG_LIVE )); then
  print -r -- "Repo:              $head"
  if [[ -n $im_commit ]]; then
    print -r -- "Bộ gõ đã cài:      $im_commit · $im_cfg  (ghi lúc $(stat -f '%Sm' "$im/Contents/MacOS/LynkKeyInputMethod"))"
    print -r -- "  chữ ký:          $im_signature"
  else
    print -r -- "Bộ gõ đã cài:      chưa cài"
  fi
  if [[ -n $host_commit ]]; then
    print -r -- "LynkKey.app (/Applications): $host_commit · $host_cfg"
    print -r -- "  chữ ký:          $host_signature"
    if (( differ )); then
      log_warn "LynkKey.app ($host_commit) khác bộ gõ đã cài ($im_commit)"
      log_hint "mở LynkKey.app một lần để nó thay bộ gõ đã cài"
    fi
  fi
  [[ -n $app_commit ]] && print -r -- "LynkKey.app (Debug):   $app_commit"
  if [[ $v_kind == ok ]]; then log_ok "${v_label[$v_kind]}: $v_text"
  else log_warn "${v_label[$v_kind]}: $v_text"; fi
  (( ${#v_detail} )) && log_detail $v_detail
  [[ -z $v_note ]] || log_detail "$v_note"
  [[ -z $v_fix ]] || log_hint "${v_fix#*|}   (${v_fix%%|*})"
  if [[ -z $ids ]]; then
    print -r -- "Chứng chỉ ký:      không có \"Apple Development\" trong keychain"
  else
    print -r -- "Chứng chỉ ký:"
    print -r -- "$ids" | while IFS= read -r l; do
      if [[ $l == *CSSMERR* ]]; then print -r -- "  KHÔNG dùng được: $l"; else print -r -- "  dùng được:       $l"; fi
    done
  fi
  if [[ -z $pid ]]; then
    print -r -- "Tiến trình bộ gõ:  chưa chạy (macOS mở khi gõ phím với nguồn Lynk Key)"
  else
    case $proc in
      unknown) print -r -- "Tiến trình bộ gõ:  pid $pid, không xác định bản nào (không đọc được giờ khởi động)" ;;
      ok) print -r -- "Tiến trình bộ gõ:  pid $pid, chạy bản đã cài" ;;
      old)
        print -r -- "Tiến trình bộ gõ:  pid $pid, đang chạy bản CŨ"
        log_warn "Tiến trình bộ gõ đang chạy bản CŨ (khởi động trước lúc bản đã cài được ghi)"
        log_hint "chuyển nguồn đầu vào ra rồi vào lại Lynk Key"
        ;;
    esac
  fi
  exit 0
fi

# --- Live view ------------------------------------------------------------------------------------
when() { # epoch -> "09:49 hôm nay" or "01/12 09:49"
  if [[ $(strftime %F $1) == $(strftime %F $EPOCHSECONDS) ]]; then strftime '%H:%M hôm nay' $1
  else strftime '%d/%m %H:%M' $1; fi
}
signature_short() { # "hợp lệ, Team X" -> "hợp lệ · X"; an invalid one -> "KHÔNG hợp lệ"
  if [[ $1 == hợp* ]]; then print -r -- "hợp lệ · ${1#*Team }"; else print -r -- "KHÔNG hợp lệ"; fi
}
todo=()
open_app="Mở LynkKey.app một lần để nó thay bộ gõ đã cài bằng bản của nó|open /Applications/LynkKey.app"

log_plan "Bộ gõ đã cài" LynkKey.app "Bản Debug" "Tiến trình" "Chứng chỉ"
log_title "phiên bản" "repo $head · $(git -C "$root" branch --show-current 2>/dev/null)"

log_phase "Bộ gõ đã cài"
if [[ -z $im_commit ]]; then
  log_phase_warn "chưa cài trên tài khoản này" " "
  todo+=("Lần cài đầu do bạn bấm (N4): mở Lynk Key rồi bấm \"Bật Lynk Key\"|open /Applications/LynkKey.app")
else
  im_text="$im_commit · $im_cfg · ghi $(when $im_written)"
  if [[ $im_signature != hợp* ]]; then
    log_phase_fail "$im_text" "$(signature_short "$im_signature")"
    log_detail "${im_signature#*: }"
  elif [[ $v_kind == ok ]]; then log_phase_ok "$im_text" "$(signature_short "$im_signature")"
  elif [[ $v_kind == (debug|branch) ]]; then log_phase_info "$im_text" "$(signature_short "$im_signature")"
  else log_phase_warn "$im_text" "$(signature_short "$im_signature")"; fi
fi

log_phase LynkKey.app
if [[ -z $host_commit ]]; then
  log_phase_skip "chưa có trong /Applications"
else
  host_text="$host_commit · $host_cfg · /Applications"
  if [[ $host_signature != hợp* ]]; then
    log_phase_fail "$host_text" "$(signature_short "$host_signature")"
    log_detail "${host_signature#*: }"
  elif (( differ )); then
    log_phase_warn "$host_text" "$(signature_short "$host_signature")"
    log_warn "LynkKey.app khác bộ gõ đã cài: app chưa được mở từ lúc cài"
    todo+=("$open_app")
  else
    log_phase_ok "$host_text" "$(signature_short "$host_signature")"
  fi
fi

log_phase "Bản Debug"
if [[ -n $app_commit ]]; then log_phase_skip "$app_commit · build/DerivedData.noindex · không cài"
else log_phase_skip "chưa build"; fi

log_phase "Tiến trình"
case $proc in
  ok) log_phase_ok "pid $pid chạy bản đã cài" " " ;;
  old)
    log_phase_warn "pid $pid chạy bản CŨ (khởi động trước lúc ghi bản đã cài)" " "
    todo+=("Bộ gõ đang chạy bản cũ: chuyển nguồn đầu vào ra rồi vào lại Lynk Key|menu nguồn đầu vào trên thanh menu")
    ;;
  unknown) log_phase_warn "pid $pid, không đọc được giờ khởi động" " " ;;
  none)
    if [[ -n $pid ]]; then log_phase_warn "pid $pid nhưng bộ gõ chưa cài" " "
    else log_phase_ok "chưa chạy · macOS mở khi gõ phím với nguồn Lynk Key" " "; fi
    ;;
esac

log_phase "Chứng chỉ"
# The name without the account e-mail: a screenshot of this view does not carry it.
certs=() revoked=0
for l in ${(f)ids}; do
  name=${${l#\"}%%\"*}
  [[ $name == *"("*")" ]] && name="Apple Development (${${name##*\(}%\)})"
  if [[ $l == *CSSMERR* ]]; then certs+=("$name bị thu hồi"); revoked=1; else certs+=("$name"); fi
done
cert_fix="Chứng chỉ không dùng được: xem cách xử lý|docs/internal/Troubleshooting.md, \"Chữ ký bị thu hồi khi dùng một Apple ID trên hai máy Mac\""
if (( ! ${#certs} )); then
  log_phase_warn "không có \"Apple Development\" trong keychain" " "
  todo+=("$cert_fix")
elif (( revoked )); then
  log_phase_fail "${(j: · :)certs}" " "
  todo+=("$cert_fix")
else
  log_phase_ok "${(j: · :)certs} · dùng được" " "
fi

# The verdict in a box: its label as the title, the reason, then the details.
title=${v_label[$v_kind]}
title="${(U)title[1]}${title[2,-1]}"
case $v_kind in
  ok) mark=ok ;;
  debug|branch) mark=info ;;
  *) mark=warn ;;
esac
log_receipt "$title" "$mark|${(U)v_text[1]}${v_text[2,-1]}" ${v_detail/#/info|} ${v_note:+"warn|$v_note"}
[[ -z $v_fix ]] || todo+=("$v_fix")
log_todo "Cần làm · ${#todo} việc" $todo
