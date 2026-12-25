#!/bin/zsh
# Builds a beta of the official Lynk Key release: archive, Developer ID export, notarize, staple, DMG, appcast (D6, D7).
# Side effects: builds; with --layout: takes the screen; in signed mode also: network (notarytool sends the app and the DMG to Apple, gh reads GitHub releases and the Test result)
# One path from source to DMG, the same on CI and on a development Mac. Without the signing
# secrets it still runs to the DMG ("unsigned" build) and says which steps it skipped.
# The release is always signed with Developer ID and notarized (D6).
#
# A stable tag (vX.Y.Z) is NOT built: the stable release is the binary of the last beta, unchanged
# (D7). The script refuses it and points to promote-release.sh, which copies the beta's assets;
# anything to fix after the last beta is a new beta, on a new commit.
#
# Signed mode refuses to start (before the long build) unless, in order: the tagged commit is HEAD,
# is on origin/main and passed every test (check-release-gate.sh); the tag has no release
# yet, draft or published (a published tag is never built again; after a failed run, delete the
# draft and the tag and tag a new commit); and the appcast on origin/main holds the newest
# published beta (check-appcast.sh), and neither that appcast nor origin/main's checksums.json
# (which keeps every published build, while generate_appcast prunes old items) already holds the
# build number (Sparkle treats two builds with one number as one: a hotfix from an older branch
# needs --build-number in the gap, docs/internal/Releasing.md "Số build"). The base appcast is
# origin/main's file, not the one at the tagged commit: an item reaches updates/appcast.xml only
# after the tag, at the publish step.
#
# Usage:
#   scripts/release/build-release.sh [--tag vX.Y.Z-beta.N] [--build-number N] [--unsigned | --notarize-with-xcode] [--layout] [--out DIR]
#     --tag           the beta tag; sets the displayed version, the same for every beta of a version
#                     and for its stable release: v0.1.0-beta.1 is "0.1.0" (MARKETING_VERSION, always
#                     three integers). The "beta N" lives only outside the binary (tag, GitHub
#                     release title) (D7). Must be vX.Y.Z-beta.N; the stable shape vX.Y.Z is refused
#                     (promote-release.sh). Without it: the version in project.yml, a development
#                     build (signed mode needs it). CI passes it explicitly; no variable sets it.
#     --build-number  CFBundleVersion, the number Sparkle compares. Default: ten times the number
#                     of commits in HEAD (git rev-list --count). It grows with history and is the
#                     same on every machine. One number per build, so a new beta needs a new commit:
#                     the script refuses a beta tag on a commit that already has another beta tag.
#     --unsigned      do not sign as an official build even when the secrets are there.
#     --notarize-with-xcode  on a Mac whose Xcode is signed in to the team (see Mode).
#     --layout        lay the DMG window out with Finder (layout-dmg.sh, takes the screen): CI only.
#     --out           output directory (default build/release; wiped first, must be inside build/;
#                     a relative path is read from the current directory).
#
# Mode, from the variables below (an empty variable counts as unset):
#   unsigned    none is set (or --unsigned).
#   signed      all six are set: exported with Developer ID, notarized and stapled.
#   signed, with --notarize-with-xcode: only the first three are set. Xcode sends the app to Apple
#               with the account it is signed in to, so no App Store Connect key is needed. Xcode
#               notarizes apps only: the DMG is signed and holds the stapled app, with no ticket of its own.
# Any other set is an error, so a mistyped secret never ships a build signed differently from the plan.
#   LYNKKEY_TEAM_ID                 Team ID of the signing certificate
#   LYNKKEY_SPARKLE_PUBLIC_KEY      public EdDSA key (from Sparkle's generate_keys), goes into Info.plist
#   LYNKKEY_SPARKLE_PRIVATE_KEY     private EdDSA key, base64 as exported by `generate_keys -x`; read from the
#                               environment and passed to generate_appcast on stdin: never written to disk or logged
#   LYNKKEY_NOTARY_KEY              App Store Connect API key (the .p8 text)
#   LYNKKEY_NOTARY_KEY_ID           its key ID
#   LYNKKEY_NOTARY_ISSUER_ID        its issuer ID
# The Developer ID Application certificate with its private key must be in a keychain on the
# search list ; it is matched on the Team ID.
# The notary key is written to a 0600 file in $TMPDIR for notarytool, which only takes a path,
# and deleted when the script ends.
#
# Unsigned mode builds the app AS A DEVELOPMENT BUILD (D7, D25, D24): LYNKKEY_OFFICIAL=NO, so the
# development icon, no SUFeedURL and no SUPublicEDKey (Sparkle does not start), and ad hoc signing.
# It is for checking the pipeline, not for giving to users: with no Team ID the App Group is
# refused, so the input method and the app cannot share settings. The DMG is named
# *-dev-unsigned.dmg and no appcast is made. Skipped there: signature, notarize, staple, DMG
# signature, appcast.
#
# Output in --out: lynkkey-<version>.dmg (signed) or lynkkey-<version>-dev-unsigned.dmg,
# lynkkey-<version>.dSYMs.zip, checksums.json (origin/main's updates/checksums.json, "{}" without
# origin/main, plus "<sparkle:version>": "<SHA-256 of the DMG>"; both modes, published like the
# appcast), appcast/appcast.xml (signed only: origin/main's updates/appcast.xml with this release
# added as a NEW item tagged <sparkle:channel>beta</sparkle:channel>, D7: an item without the tag
# is a stable release every channel sees; publishing it is a separate act,
# docs/internal/Releasing.md), release-notes.md (signed only: compose-notes.sh --markdown,
# from notes/<version>.md and release-notes-template.md; the
# same notes go into the new appcast item as its <description>), summary.txt; with $GITHUB_OUTPUT set also dmg, dsyms,
# checksums, appcast, notes, display (X.Y.Z), label ("X.Y.Z beta N") and signed.
# Terminal output: one phase per step (scripts/README.md, "Bảng các bước"); a step this mode skips
# is a dim row. On GitHub Actions each step is a ::group:: and the products go to
# $GITHUB_STEP_SUMMARY too.
# Exit status: 0 done; 1 a step or a check failed (a beta tag already on the commit included); 2 bad usage
# (a tag of the wrong shape or an --out outside build/ included).

set -euo pipefail
source "${${(%):-%x}:A:h:h}/lib/build.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/checksums.sh"
source "${${(%):-%x}:A:h:h}/lib/dmg.sh"
source "${${(%):-%x}:A:h:h}/lib/swift-tool.sh"

# hdiutil prints a "deprecated, use diskutil image" warning on every call (macOS 27); other lines,
# including errors, pass through.
hdiutil() { command hdiutil "$@" 2> >(grep -v 'is deprecated' >&2); }

# A command whose output the live view and agent output show only when it fails; plain output
# (CI, pipes) streams it.
live_quiet() { # command...
  (( LYNKKEY_LOG_LIVE || LYNKKEY_LOG_AGENT )) || { "$@"; return; }
  local out st=0
  out=$("$@" 2>&1) || st=$?
  out=${(F)${${(f)out}:#*is deprecated*}}
  (( st )) && [[ -n $out ]] && log_detail "${(@f)out}"
  return $st
}

official_feed="https://waynedevvn.github.io/LynkKey/appcast.xml"
download_base="https://github.com/waynedevvn/LynkKey/releases/download"

tag="" build_number="" force_unsigned=0 layout=0 out=$LYNKKEY_ROOT/build/release
xcode_notary=0
while (( $# )); do
  case $1 in
    --tag)          arg_value "$@"; tag=$2; shift 2 ;;
    --build-number) arg_int "$@"; build_number=$2; shift 2 ;;
    --unsigned)     force_unsigned=1; shift ;;
    --notarize-with-xcode) xcode_notary=1; shift ;;
    --layout)       layout=1; shift ;;
    --out)          arg_value "$@"; out=$2; shift 2 ;;
    -h|--help)      arg_help ;;
    *)              arg_unknown "$1" ;;
  esac
done
# The output directory is wiped: only a folder under build/ of this repo is allowed.
out=${out:A}
[[ $out == $LYNKKEY_ROOT/build/?* ]] || log_die 2 "--out phải nằm trong build/ của repo (thư mục này bị xoá trước khi build)."

# --- version -----------------------------------------------------------------
display="" label="" file_version="dev"
if [[ $tag == v<->.<->.<->-beta.<-> ]]; then
  display=${${tag#v}%%-*}                 # X.Y.Z for every beta and the stable (D7)
  label="$display beta ${tag##*.}"        # for the GitHub release title, never in the binary
  file_version=${tag#v}
  # One number per build: a second beta on the same commit would get the same CFBundleVersion.
  tag_commit=$(git -C "$LYNKKEY_ROOT" rev-list -n1 "$tag" 2>/dev/null || git -C "$LYNKKEY_ROOT" rev-parse HEAD)
  others=(${(f)"$(git -C "$LYNKKEY_ROOT" tag --points-at "$tag_commit" -l 'v*-beta.*' | grep -vx -- "$tag" || true)"})
  (( ${#others} == 0 )) || log_die "Commit ${tag_commit[1,9]} đã có tag beta khác (${(j:, :)others}): mỗi beta cần một commit mới để có số build riêng (D7)."
elif [[ $tag == v<->.<->.<-> ]]; then
  log_die 2 "Tag $tag là bản chính thức: bản chính thức là tệp nhị phân của beta cuối, giữ nguyên, không dựng lại (D7). Dùng scripts/release/promote-release.sh --tag $tag. Cần sửa gì thì phát thêm một beta."
elif [[ -n $tag ]]; then
  log_die 2 "--tag '$tag' không đúng dạng vX.Y.Z-beta.N (D7)."
fi
[[ -n $build_number ]] || build_number=$(( $(git -C "$LYNKKEY_ROOT" rev-list --count HEAD) * 10 ))
version_args=(CURRENT_PROJECT_VERSION=$build_number)
[[ -n $display ]] && version_args+=("MARKETING_VERSION=$display")

# --- mode --------------------------------------------------------------------
core_vars=(LYNKKEY_TEAM_ID LYNKKEY_SPARKLE_PUBLIC_KEY LYNKKEY_SPARKLE_PRIVATE_KEY)
notary_vars=(LYNKKEY_NOTARY_KEY LYNKKEY_NOTARY_KEY_ID LYNKKEY_NOTARY_ISSUER_ID)
if (( xcode_notary )); then
  (( ! force_unsigned )) || arg_conflict --unsigned --notarize-with-xcode
  notary_vars=()
fi
# Kept in this shell only: XcodeGen, xcodebuild and Sparkle's tools do not inherit the private keys.
typeset +x LYNKKEY_SPARKLE_PRIVATE_KEY LYNKKEY_NOTARY_KEY LYNKKEY_NOTARY_KEY_ID LYNKKEY_NOTARY_ISSUER_ID
set_core=() missing_core=() set_notary=() missing_notary=()
for v in $core_vars; do if [[ -n ${(P)v-} ]]; then set_core+=$v; else missing_core+=$v; fi; done
for v in $notary_vars; do if [[ -n ${(P)v-} ]]; then set_notary+=$v; else missing_notary+=$v; fi; done
signed=0
if (( ! force_unsigned && ${#set_core} + ${#set_notary} > 0 )); then
  have=($set_core $set_notary) missing=($missing_core $missing_notary)
  (( ${#missing} == 0 )) \
    || log_die "Có ${(j:, :)have} nhưng thiếu ${(j:, :)missing}: bản phát hành ký Developer ID cần đủ cả sáu biến, hoặc ba biến đầu với --notarize-with-xcode. Đặt đủ, bỏ hết hoặc dùng --unsigned."
  signed=1
fi
(( ! xcode_notary || signed )) || log_die 2 "--notarize-with-xcode cần ${(j:, :)core_vars}."
if (( signed )) && [[ -z $display ]]; then
  log_die 2 "Bản ký cần --tag vX.Y.Z-beta.N: tag đặt số phiên bản và địa chỉ tải trong appcast."
fi
# generate_appcast skips signing without an error when the key is not a valid Ed25519 one, and the
# app would then carry a SUPublicEDKey no signature can match: refuse before the long build.
if (( signed )) && ! appcast_is_ed25519_public_key "$LYNKKEY_SPARKLE_PUBLIC_KEY"; then
  log_die "LYNKKEY_SPARKLE_PUBLIC_KEY không phải khoá công khai Ed25519 (base64 của 32 byte). Nạp lại bằng \$B/generate_keys -p (docs/internal/Releasing.md, \"Việc của người phát hành\")."
fi
if (( signed )); then mode="ký Developer ID (Team $LYNKKEY_TEAM_ID), notarize, appcast"
else mode="KHÔNG KÝ: bản phát triển (D7), chỉ để kiểm quy trình"; fi
log_plan Cổng Archive Xuất Notarize "Kiểm app" DMG "Ký DMG" "Kiểm DMG" dSYM Appcast "Ghi chú" Checksum
log_title "phát hành ${label:-${display:-dev}}" "build $build_number · $(git -C "$LYNKKEY_ROOT" rev-parse --short=7 HEAD) · $mode"
skipped=()
# The live view has the mode in its title.
if (( ! LYNKKEY_LOG_LIVE )); then
  log_step "Phát hành Lynk Key ${display:-(phiên bản trong project.yml)}, số build $build_number"
  if (( signed )); then log_detail "chế độ: $mode"
  else log_warn "Chế độ KHÔNG KÝ: dựng như bản phát triển (D7), để kiểm quy trình; không phát cho người dùng, không lên appcast."; fi
fi

# --- gates (signed mode only: an unsigned build only checks the pipeline) ----------------------
# B0 the notes file of the release exists and has both languages (compose-notes.sh); B1 the tagged
# commit is on origin/main and every test passed on it; B2 a published tag is never
# built again; A1 the appcast on origin/main holds the newest published beta, so the new item does
# not replace it. All before the long build, so a refusal costs nothing.
base_appcast=""
trap '[[ -z $base_appcast ]] || command rm -f "$base_appcast"' EXIT
log_phase Cổng "điều kiện phát hành"
if (( ! signed )); then
  log_phase_skip "bản không ký không qua cổng phát hành"
else
  [[ $tag_commit == $(git -C "$LYNKKEY_ROOT" rev-parse HEAD) ]] \
    || log_die "Tag $tag không trỏ vào HEAD (${tag_commit[1,9]}): bản ký chỉ dựng đúng commit được tag."
  live_quiet "$LYNKKEY_ROOT/scripts/release/compose-notes.sh" --tag "$tag" --check || exit 1
  live_quiet "$LYNKKEY_ROOT/scripts/release/check-release-gate.sh" --tag "$tag" --commit "$tag_commit" || exit 1
  command -v gh >/dev/null || log_die "Cần GitHub CLI để kiểm bản phát hành đã có: brew install gh"
  existing=$(gh release view "$tag" --json isDraft --jq .isDraft 2>&1) || existing=${existing:-error}
  case $existing in
    false) log_die "Tag $tag đã có bản phát hành đã công bố: không bao giờ dựng lại một tag đã công bố. Cần sửa gì thì phát beta mới trên commit mới (docs/internal/Releasing.md, \"Khi một bản bị hỏng\")." ;;
    true)  log_die "Tag $tag đã có bản nháp: xoá bản nháp và tag, rồi tag lại lên một commit mới (docs/internal/Releasing.md, \"Phát hành một tag\")." ;;
    *"release not found"*) ;;
    *)     log_die "Không đọc được bản phát hành $tag bằng gh: $existing" ;;
  esac
  live_quiet "$LYNKKEY_ROOT/scripts/release/check-appcast.sh" || exit 1
  base_appcast=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-appcast.XXXXXX")
  git -C "$LYNKKEY_ROOT" show origin/main:updates/appcast.xml > "$base_appcast"
  # A build number already published would make Sparkle treat two builds as one (a hotfix from an
  # older branch has a default number equal to a beta already out; docs/internal/Releasing.md,
  # "Số build"). The appcast keeps only the newest items, checksums.json every published build.
  published_checksums=$(checksums_from_ref origin/main) \
    || log_die "origin/main không có updates/checksums.json hợp lệ: không biết số build nào đã công bố."
  if appcast_has_version "$base_appcast" "$build_number" \
     || [[ -n $(checksums_get =(print -r -- "$published_checksums") "$build_number") ]]; then
    log_die "Số build $build_number đã công bố (appcast hay checksums.json của origin/main): Sparkle coi hai bản cùng số là một." \
      "Dùng --build-number với số nằm trong khoảng trống chưa dùng giữa hai mốc (docs/internal/Releasing.md, \"Số build\")."
  fi
  log_phase_ok "tag là HEAD · trên origin/main · Test đạt · chưa phát hành · appcast mới nhất"
fi
signing_id=""
if (( signed )); then
  # find-identity lists a revoked certificate too (CSSMERR_*): drop those, match the Team ID.
  signing_id=$(security find-identity -v -p codesigning | grep "Developer ID Application" | grep "($LYNKKEY_TEAM_ID)" | grep -v CSSMERR | head -1 | awk '{print $2}') || true
  [[ -n $signing_id ]] || log_die "Không thấy chứng chỉ \"Developer ID Application\" của Team $LYNKKEY_TEAM_ID (còn hạn) trong keychain."
  # With a locked keychain codesign waits for a password window, which nobody may see, for hours.
  probe=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-sign.XXXXXX")
  cp /bin/echo "$probe"
  signs=1; perl -e 'alarm 30; exec @ARGV' codesign --force --sign "$signing_id" "$probe" 2>/dev/null || signs=0
  command rm -f "$probe"
  (( signs )) || log_die "Không ký được bằng chứng chỉ Developer ID: keychain chứa nó đang khoá?" \
    "Mở khoá bằng 'security unlock-keychain <keychain>' (danh sách: security list-keychains) rồi chạy lại."
fi

# --- archive -----------------------------------------------------------------
rm -rf "$out"; mkdir -p "$out"
derived=$out/DerivedData archive=$out/LynkKey.xcarchive
command -v xcodegen >/dev/null || log_die "Cần XcodeGen: brew install xcodegen"
log_phase Archive "xcodegen generate"
(cd "$LYNKKEY_ROOT" && live_quiet xcodegen generate --quiet)

if (( signed )); then
  official=YES
  # The archive is signed with the exact identity (SHA-1): two certificates can share a name.
  sign_args=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=$signing_id" DEVELOPMENT_TEAM=$LYNKKEY_TEAM_ID OTHER_CODE_SIGN_FLAGS=--timestamp)
  sparkle_args=(LYNKKEY_SPARKLE_PUBLIC_KEY=$LYNKKEY_SPARKLE_PUBLIC_KEY LYNKKEY_SPARKLE_FEED_URL=$official_feed)
else
  # A development build (D7): no feed and no key, so project.yml leaves them out of Info.plist.
  official=NO
  sign_args=(CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=)
  sparkle_args=()
fi
archive_cmd=(xcodebuild archive
  -project "$LYNKKEY_ROOT/LynkKey.xcodeproj" -scheme LynkKey -configuration Release
  -destination 'generic/platform=macOS' -archivePath "$archive" -derivedDataPath "$derived"
  LYNKKEY_OFFICIAL=$official $sparkle_args $version_args $sign_args)
if (( LYNKKEY_LOG_LIVE )); then
  # The row names the target xcodebuild is building; its log stays in build/logs/.
  archive_log=$LYNKKEY_ROOT/build/logs/xcodebuild-archive.log
  mkdir -p "${archive_log:h}"
  log_phase_status "xcodebuild archive Release universal"
  _lynkkey_xcodebuild_live "$archive_log" "${archive_cmd[@]}" || { _lynkkey_build_errors "$archive_log" $?; log_die "Archive lỗi."; }
elif (( LYNKKEY_LOG_AGENT )); then
  archive_log=$LYNKKEY_ROOT/build/logs/xcodebuild-archive.log
  mkdir -p "${archive_log:h}"
  "${archive_cmd[@]}" >| "$archive_log" 2>&1 || { _lynkkey_build_errors "$archive_log" $?; log_die "Archive lỗi."; }
else
  log_detail "xcodebuild archive Release universal (LYNKKEY_OFFICIAL=$official)"
  "${archive_cmd[@]}" -quiet
fi

app=$archive/Products/Applications/LynkKey.app
[[ -d $app ]] || log_die "Archive không có LynkKey.app."
log_phase_ok "Release universal · LYNKKEY_OFFICIAL=$official"

# --- export (Developer ID) ---------------------------------------------------
log_phase Xuất "Developer ID"
if (( signed )); then
  cat > "$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>developer-id</string>
<key>teamID</key><string>$LYNKKEY_TEAM_ID</string>
<key>signingStyle</key><string>manual</string>
<key>signingCertificate</key><string>Developer ID Application</string>
</dict></plist>
PLIST
  live_quiet xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/export" \
    -exportOptionsPlist "$out/ExportOptions.plist" -quiet
  app=$out/export/LynkKey.app
  [[ -d $app ]] || log_die "Xuất archive không ra LynkKey.app."
  log_phase_ok "LynkKey.app ký Developer ID"
else
  skipped+=("xuất và ký Developer ID (app ký tạm ad hoc)")
  log_phase_skip "bản không ký: app ký tạm ad hoc"
fi

# --- notarize ----------------------------------------------------------------
notary_key_file=""
cleanup() {
  [[ -z $notary_key_file ]] || command rm -f "$notary_key_file"
  [[ -z $base_appcast ]] || command rm -f "$base_appcast"
  return 0
}
trap cleanup EXIT
notarize() { # file: submit, wait, fail unless Accepted (the log of a rejection is printed)
  local file=$1 result id nstatus
  result=$(xcrun notarytool submit "$file" --key "$notary_key_file" --key-id "$LYNKKEY_NOTARY_KEY_ID" \
    --issuer "$LYNKKEY_NOTARY_ISSUER_ID" --wait --output-format plist) || true
  id=$(print -r -- "$result" | /usr/libexec/PlistBuddy -c "Print :id" /dev/stdin 2>/dev/null) || id=""
  nstatus=$(print -r -- "$result" | /usr/libexec/PlistBuddy -c "Print :status" /dev/stdin 2>/dev/null) || nstatus=""
  if [[ $nstatus != Accepted ]]; then
    [[ -z $id ]] || log_detail "${(@f)$(xcrun notarytool log "$id" --key "$notary_key_file" --key-id "$LYNKKEY_NOTARY_KEY_ID" --issuer "$LYNKKEY_NOTARY_ISSUER_ID" 2>&1)}"
    log_die "Apple không chấp nhận ${file:t} (notarize, trạng thái '${nstatus}')."
  fi
}
notarize_with_xcode() { # sends the archive to Apple, waits, and leaves the stapled app in $app
  local options=$out/UploadOptions.plist log=$LYNKKEY_ROOT/build/logs/xcode-notarize.log end=$(( SECONDS + 1800 ))
  mkdir -p "${log:h}"
  cp "$out/ExportOptions.plist" "$options"
  /usr/libexec/PlistBuddy -c "Add :destination string upload" "$options"
  xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/upload" \
    -exportOptionsPlist "$options" >| "$log" 2>&1 \
    || log_die "Xcode không gửi được app cho Apple (Xcode phải đăng nhập Team $LYNKKEY_TEAM_ID): xem ${log#$LYNKKEY_ROOT/}."
  # Fails until Apple has answered, and for good when it refuses.
  until command rm -rf "$out/notarized"; \
    xcodebuild -exportNotarizedApp -archivePath "$archive" -exportPath "$out/notarized" >>| "$log" 2>&1; do
    (( SECONDS < end )) || log_die "Apple chưa chấp nhận app sau 30 phút: xem ${log#$LYNKKEY_ROOT/} và Xcode › Window › Organizer."
    sleep 15
  done
  app=$out/notarized/LynkKey.app
  xcrun stapler validate "$app" >/dev/null || log_die "App chưa có vé notarize."
}
if (( signed && xcode_notary )); then
  log_phase Notarize "LynkKey.app, qua Xcode"
  notarize_with_xcode
  log_phase_ok "LynkKey.app đã notarize và staple (qua Xcode)"
elif (( signed )); then
  notary_key_file=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-notary.XXXXXX")
  chmod 600 "$notary_key_file"
  print -r -- "$LYNKKEY_NOTARY_KEY" > "$notary_key_file"
  log_phase Notarize "LynkKey.app, notarytool --wait"
  ditto -c -k --keepParent "$app" "$out/lynkkey-notarize.zip"
  notarize "$out/lynkkey-notarize.zip"
  command rm -f "$out/lynkkey-notarize.zip"
  live_quiet xcrun stapler staple "$app" >/dev/null
  log_phase_ok "LynkKey.app đã notarize và staple"
else
  skipped+=("notarize và staple LynkKey.app")
  log_phase Notarize
  log_phase_skip "bản không ký"
fi

# --- check the app -----------------------------------------------------------
check=("$LYNKKEY_ROOT/scripts/release/check-build.sh" --app "$app" --archive "$archive")
(( signed )) && check+=(--feed "$official_feed" --signed --team "$LYNKKEY_TEAM_ID")
log_phase "Kiểm app" "check-build.sh"
# check-build.sh reads the public key from the environment (empty for an unsigned build).
export LYNKKEY_SPARKLE_PUBLIC_KEY=${LYNKKEY_SPARKLE_PUBLIC_KEY-}
live_quiet "${check[@]}" || log_die "Bản build không đạt kiểm tra."
log_phase_ok "icon, ký hiệu, khoá Sparkle, bộ gõ, chữ ký (check-build.sh)"

# --- DMG ---------------------------------------------------------------------
dmg_suffix=""
if (( ! signed )); then
  # Without a tag file_version is already "dev": lynkkey-dev-unsigned, not lynkkey-dev-dev-unsigned.
  [[ $file_version == dev ]] && dmg_suffix=-unsigned || dmg_suffix=-dev-unsigned
fi
dmg_name=lynkkey-$file_version$dmg_suffix.dmg
dmg=$out/$dmg_name
log_phase DMG "$dmg_name"
staging=$out/dmg-root
mkdir -p "$staging"
ditto "$app" "$staging/LynkKey.app"
ln -s /Applications "$staging/Applications"
bg_dir=$LYNKKEY_ROOT/Resources/Brand
if (( layout )); then
  if [[ -f $bg_dir/dmg-background.png ]]; then
    mkdir -p "$staging/.background"
    if [[ -f $bg_dir/dmg-background@2x.png ]]; then
      # One TIFF with both scales: Finder picks the one that fits the screen.
      tiffutil -cathidpicheck "$bg_dir/dmg-background.png" "$bg_dir/dmg-background@2x.png" -out "$staging/.background/dmg-background.tiff" >/dev/null
    else
      cp "$bg_dir/dmg-background.png" "$staging/.background/dmg-background.png"
    fi
  else
    log_warn "Resources/Brand/dmg-background.png chưa có: DMG không có ảnh nền."
  fi
fi
rw=$out/rw.dmg
live_quiet hdiutil create -srcfolder "$staging" -volname "Lynk Key" -fs APFS -format UDRW -ov "$rw" >/dev/null
laid_out=no
if (( layout )); then
  log_phase_status "bố cục cửa sổ (layout-dmg.sh)"
  if live_quiet "$LYNKKEY_ROOT/scripts/release/layout-dmg.sh" --input "$rw"; then laid_out=yes
  else log_warn "Bố cục cửa sổ DMG không đạt: DMG vẫn dùng được nhưng mở ra không có bố cục thiết kế."; fi
else
  skipped+=("bố cục cửa sổ DMG (không có --layout: Finder mặc định, không nền)")
fi
# ULFO: lzfse, the compression Sparkle's documentation recommends for APFS images.
live_quiet hdiutil convert "$rw" -format ULFO -o "$dmg" >/dev/null
command rm -rf "$rw" "$staging"
dmg_parts=("LynkKey.app + Applications" "$(du -h "$dmg" | cut -f1 | tr -d ' ')")
[[ $laid_out == yes ]] && dmg_parts+=("có bố cục")
log_phase_ok "$dmg_name · ${(j: · :)dmg_parts}"

log_phase "Ký DMG" "ký, notarize, staple"
if (( signed )); then
  live_quiet codesign --force --sign "$signing_id" --timestamp "$dmg"
  if (( xcode_notary )); then
    log_phase_ok "DMG đã ký; app bên trong có vé notarize"
  else
    notarize "$dmg"
    live_quiet xcrun stapler staple "$dmg" >/dev/null
    log_phase_ok "DMG đã ký, notarize và staple"
  fi
else
  skipped+=("ký, notarize và staple DMG")
  log_phase_skip "bản không ký"
fi

# --- check the DMG -----------------------------------------------------------
log_phase "Kiểm DMG" "mở DMG, không hiện Finder"
dmg_checks=()
mnt=$(mktemp -d "${${TMPDIR:-/tmp}%/}/lynkkey-mnt.XXXXXX")
live_quiet hdiutil attach "$dmg" -nobrowse -readonly -mountpoint "$mnt" >/dev/null
trap 'dmg_detach "$mnt"; cleanup' EXIT
[[ -d $mnt/LynkKey.app ]] || log_die "DMG không có LynkKey.app."
[[ $(readlink "$mnt/Applications") == /Applications ]] || log_die "DMG không có liên kết Applications."
# diskutil prints the name decomposed (NFD): convert to NFC before comparing.
vol=$(diskutil info "$mnt" | awk -F': +' '/Volume Name/ {print $2}' | iconv -f UTF-8-MAC -t UTF-8)
[[ $vol == "Lynk Key" ]] || log_die "Tên ổ là '$vol', cần 'Lynk Key'."
dmg_checks+=("LynkKey.app, Applications, ổ tên Lynk Key")
if [[ $laid_out == yes ]]; then
  [[ -f $mnt/.DS_Store ]] && dmg_checks+=("bố cục (.DS_Store)") || log_die "DMG thiếu .DS_Store dù đã sắp xếp."
fi
dmg_check=("$LYNKKEY_ROOT/scripts/release/check-build.sh" --app "$mnt/LynkKey.app")
(( signed )) && dmg_check+=(--feed "$official_feed" --signed --team "$LYNKKEY_TEAM_ID")
live_quiet "${dmg_check[@]}" || log_die "App trong DMG không đạt kiểm tra."
dmg_checks+=("app đạt check-build.sh")
if (( signed )); then
  codesign --verify --strict "$dmg" || log_die "Chữ ký DMG không hợp lệ."
  [[ $(codesign -dvv "$dmg" 2>&1) == *"TeamIdentifier=$LYNKKEY_TEAM_ID"$'\n'* ]] || log_die "DMG không ký bằng Team $LYNKKEY_TEAM_ID."
  dmg_checks+=("chữ ký hợp lệ, Team $LYNKKEY_TEAM_ID")
  if (( ! xcode_notary )); then
    live_quiet spctl --assess --type open --context context:primary-signature --verbose=2 "$dmg" \
      || log_die "spctl từ chối DMG."
    xcrun stapler validate "$dmg" >/dev/null || log_die "DMG chưa có vé notarize."
    dmg_checks+=("spctl chấp nhận, có vé notarize")
  fi
fi
trap cleanup EXIT
dmg_detach "$mnt"
log_phase_ok "${(j: · :)dmg_checks}"

# --- dSYM --------------------------------------------------------------------
log_phase dSYM
dsyms=$out/lynkkey-$file_version.dSYMs.zip
ditto -c -k --keepParent "$archive/dSYMs" "$dsyms"
log_phase_ok "${dsyms:t}"

# --- appcast -----------------------------------------------------------------
# The signature of the new item must verify over the DMG under the public key built into the app:
# otherwise the secrets are not a pair and no installed app would accept the update.
verify_appcast_signature() { # appcast tag dmg
  local signature tool
  signature=$(appcast_item_signature "$1" "$2")
  [[ -n $signature ]] || log_die "Mục của $2 trong appcast không có chữ ký EdDSA: LYNKKEY_SPARKLE_PUBLIC_KEY hoặc LYNKKEY_SPARKLE_PRIVATE_KEY sai (docs/internal/Releasing.md, \"Việc của người phát hành\")."
  tool=$(lynkkey_swift_tool ed-signature "$LYNKKEY_ROOT/scripts/lib/EdSignature.swift") || exit 1
  "$tool" verify "$LYNKKEY_SPARKLE_PUBLIC_KEY" "$signature" "$3" \
    || log_die "Chữ ký EdDSA của $2 không khớp DMG theo LYNKKEY_SPARKLE_PUBLIC_KEY: hai secret LYNKKEY_SPARKLE_PUBLIC_KEY và LYNKKEY_SPARKLE_PRIVATE_KEY không phải một cặp, hoặc khoá sai (docs/internal/Releasing.md, \"Việc của người phát hành\")."
}

appcast=""
log_phase Appcast "generate_appcast, ký EdDSA"
if (( signed )); then
  gen=$(print -rl -- "$derived"/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast(N) | head -1)
  [[ -x $gen ]] || log_die "Không thấy generate_appcast trong $derived/SourcePackages/artifacts."
  work=$out/appcast
  mkdir -p "$work"
  cp "$base_appcast" "$work/appcast.xml"   # updates/appcast.xml of origin/main, checked above
  cp "$dmg" "$work/"
  # generate_appcast embeds a .html file named like the archive as the <description> of the new item
  # (the text of the update dialog); it is deleted with the DMG copy below.
  notes_html=$work/${dmg_name%.dmg}.html
  "$LYNKKEY_ROOT/scripts/release/compose-notes.sh" --tag "$tag" --html > "$notes_html"
  # -o: generate_appcast otherwise names the file after SUFeedURL. It keeps the items already in
  # the file and puts the new one first; --maximum-versions keeps the newest 3 of each branch
  # (channel, minimum macOS…) and drops older ones, so the feed every update check downloads stays
  # small while each branch keeps its latest build. The private key goes in on stdin: no file, no
  # argument (which `ps` would show), no log. --channel beta tags only the new item (every release
  # this script builds is a beta, D7); promote-release.sh makes the stable release by removing the
  # tag from the item of the last beta.
  gen_appcast() {
    print -rn -- "$LYNKKEY_SPARKLE_PRIVATE_KEY" | "$gen" --ed-key-file - -o "$work/appcast.xml" --channel beta --maximum-versions 3 \
      --download-url-prefix "$download_base/$tag/" "$work"
  }
  live_quiet gen_appcast
  command rm -f "$work/$dmg_name" "$notes_html"
  appcast=$work/appcast.xml
  verify_appcast_signature "$appcast" "$tag" "$dmg"
  if appcast_is_feed_signed "$appcast"; then
    log_die "Appcast mang chữ ký của chính nó (SURequireSignedFeed): promote-release.sh sửa appcast sẽ làm chữ ký đó hỏng. Cần cập nhật cách quảng bá trước (docs/internal/Releasing.md)."
  fi
  live_quiet "$LYNKKEY_ROOT/scripts/release/check-appcast.sh" --beta --tag "$tag" --appcast "$appcast" --base "$base_appcast" || exit 1
  log_phase_ok "chữ ký EdDSA khớp DMG: ${appcast#$LYNKKEY_ROOT/}"
else
  skipped+=("ký bản cập nhật và sinh appcast")
  log_phase_skip "bản không ký không lên appcast"
fi

# --- release notes ------------------------------------------------------------
notes=""
log_phase "Ghi chú" "release-notes.md"
if (( signed )); then
  notes=$out/release-notes.md
  "$LYNKKEY_ROOT/scripts/release/compose-notes.sh" --tag "$tag" --markdown > "$notes"
  log_phase_ok "${notes#$LYNKKEY_ROOT/}"
else
  log_phase_skip "bản không ký không có ghi chú phát hành"
fi

# --- checksums ----------------------------------------------------------------
# Same flow as the appcast: start from origin/main's file (not the one at the tagged commit, which
# can lack the previous release), add this build. The key is sparkle:version, the build number.
log_phase Checksum "SHA-256 của DMG vào checksums.json"
checksums=$out/checksums.json
base_checksums=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-checksums.XXXXXX")
checksums_from_ref origin/main > "$base_checksums" \
  || log_die "origin/main không có updates/checksums.json hợp lệ: không ghi được SHA-256 mà không mất các bản đã công bố."
dmg_sha256=$(checksums_sha256 "$dmg")
checksums_merge "$base_checksums" "$build_number" "$dmg_sha256" > "$checksums" \
  || log_die "checksums.json của origin/main đã ghi SHA-256 khác cho số build $build_number."
command rm -f "$base_checksums"
[[ $(checksums_get "$checksums" "$build_number") == "$dmg_sha256" ]] || log_die "checksums.json không khớp DMG."
log_phase_ok "checksums.json: build $build_number = ${dmg_sha256[1,16]}…"

# --- summary -----------------------------------------------------------------
{
  print -r -- "Lynk Key ${label:-${display:-dev}} (hiển thị ${display:-dev}, build $build_number), chế độ: $( (( signed )) && print "ký Developer ID, notarize" || print "không ký" )"
  print -r -- "DMG: $dmg_name"
  print -r -- "SHA-256 của DMG: $dmg_sha256"
  print -r -- "Bố cục cửa sổ DMG: $laid_out"
  for s in $skipped; do print -r -- "Đã bỏ qua: $s"; done
} > "$out/summary.txt"
if [[ -n ${GITHUB_OUTPUT-} ]]; then
  {
    print -r -- "dmg=$dmg"; print -r -- "dsyms=$dsyms"; print -r -- "checksums=$checksums"; print -r -- "appcast=$appcast"; print -r -- "notes=$notes"
    print -r -- "display=${display:-dev}"; print -r -- "label=${label:-${display:-dev}}"; print -r -- "signed=$signed"
  } >> "$GITHUB_OUTPUT"
fi
if [[ -n ${GITHUB_STEP_SUMMARY-} ]]; then
  # The page of the run on GitHub shows this under the jobs.
  {
    print -r -- "### Lynk Key ${label:-${display:-dev}}, build $build_number"
    print -r -- ""
    print -r -- "Chế độ: $mode"
    print -r -- ""
    print -r -- "| Sản phẩm | Kích thước | SHA-256 |"
    print -r -- "|---|---|---|"
    print -r -- "| \`$dmg_name\` | $(du -h "$dmg" | cut -f1 | tr -d ' ') | \`$dmg_sha256\` |"
    [[ -z $appcast ]] || print -r -- "| \`appcast.xml\` | | chữ ký EdDSA khớp DMG |"
    if (( ${#skipped} )); then
      print -r -- ""
      print -r -- "Bỏ qua theo chế độ:"
      for s in $skipped; do print -r -- "- $s"; done
    fi
  } >> "$GITHUB_STEP_SUMMARY"
fi
command rm -rf "$derived"
log_facts "mode: $mode" "out: ${out#$LYNKKEY_ROOT/}" "dmg: ${dmg#$LYNKKEY_ROOT/} · $(du -h "$dmg" | cut -f1 | tr -d ' ') · sha256 $dmg_sha256" \
  ${appcast:+"appcast: ${appcast#$LYNKKEY_ROOT/}"} ${notes:+"notes: ${notes#$LYNKKEY_ROOT/}"} \
  "skipped: ${(j:; :)skipped}"
if (( LYNKKEY_LOG_LIVE )); then
  products=("ok|$dmg_name · $(du -h "$dmg" | cut -f1 | tr -d ' ') · sha256 ${dmg_sha256[1,16]}…")
  extras=(${dsyms:t} checksums.json)
  [[ -n $appcast ]] && extras+=(appcast.xml)
  [[ -n $notes ]] && extras+=(release-notes.md)
  products+=("info|${(j: · :)extras}")
  (( ${#skipped} )) && products+=("warn|Các hàng · bỏ qua theo chế độ ký")
  if (( signed )); then
    products+=("next|Tiếp: bước công bố trong docs/internal/Releasing.md")
  else
    products+=("info|Bản không ký chỉ để kiểm quy trình: không phát cho người dùng")
  fi
  log_receipt "Sản phẩm · ${out#$LYNKKEY_ROOT/}" $products
elif (( ! LYNKKEY_LOG_AGENT )); then
  log_step "Kết quả trong ${out#$LYNKKEY_ROOT/}"
  cat "$out/summary.txt"
  (( ${#skipped} )) && log_warn "Đã bỏ qua ${#skipped} bước (liệt kê ở trên)."
fi
log_done "Phát hành xong"
