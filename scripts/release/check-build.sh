#!/bin/zsh
# Checks an official build of LynkKey.app: icon, symbols, Sparkle keys, input method, signature (D7, D25, N2).
# Side effects: none
#
# Usage:
#   scripts/release/check-build.sh --app PATH [--archive XCARCHIVE]
#   scripts/release/check-build.sh --app PATH --signed --feed URL --team TEAM [--archive XCARCHIVE]
#     --app      the LynkKey.app to check (from an archive, an export or a mounted DMG); required.
#     --archive  also check that the archive holds the dSYMs of the app and the input method.
#     --signed   the build is the official one (Developer ID, notarized; D6): check its icon and Sparkle
#                keys, the signature of the app, the input method and every nested bundle of Sparkle
#                (valid at every architecture, certificate of TEAM, hardened runtime, secure timestamp,
#                no get-task-allow), then Gatekeeper (spctl) and the stapled notarization ticket
#                (stapler validate). Without it the build is a development build (build-release.sh --unsigned).
#     --feed     with --signed only, and required with it: the SUFeedURL the official build must carry
#                (D7). An unsigned build is a development build: no feed.
#     --team     with --signed only, and required with it: the Team ID the leaf certificate must carry.
# A relative path is read from the current directory.
# Env: LYNKKEY_SPARKLE_PUBLIC_KEY, when set, must equal the SUPublicEDKey in the build (--signed).
#      SUPublicEDKey must be a valid Ed25519 public key, base64 of 32 bytes (--signed).
# Exit status: 0 every check passed; 1 at least one failed; 2 bad usage (an --app that is not a directory included).
#
# What is checked (Roadmap), both modes: both binaries are universal (D1) and stripped
# (nm: no local symbols; an archive strips, a plain build does not); SUEnableSystemProfiling
# is false (D8); no Sparkle keys in the input method, which does not link Sparkle (N2); the
# input method passes lynkkey_check_input_method.
# Official (--signed): CFBundleIconName of the app and the input method is AppIcon (D25);
# SUFeedURL and SUPublicEDKey are in the app (D7).
# Development: CFBundleIconName is AppIconDev (D25); no SUFeedURL and no SUPublicEDKey in the
# app, so Sparkle does not start (D7).

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/build.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"

app="" feed="" archive="" signed=0 team=""
while (( $# )); do
  case $1 in
    --app)     arg_value "$@"; app=$2; shift 2 ;;
    --feed)    arg_value "$@"; feed=$2; shift 2 ;;
    --archive) arg_value "$@"; archive=$2; shift 2 ;;
    --signed)  signed=1; shift ;;
    --team)    arg_value "$@"; team=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $app ]] || arg_missing "Cần --app PATH"
[[ -d $app ]] || log_die 2 "Không thấy thư mục $app (--app)."
if (( signed )); then
  [[ -n $feed ]] || arg_missing "--signed cần --feed URL"
  [[ -n $team ]] || arg_missing "--signed cần --team TEAM"
else
  [[ -z $feed ]] || arg_missing "--feed chỉ dùng với --signed: bản không ký là bản phát triển, không có feed"
  [[ -z $team ]] || arg_missing "--team chỉ dùng với --signed"
fi

fails=0
fail() { log_error "$1"; fails=$(( fails + 1 )); }
plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null; }

# Signature of one code item of an official build: valid at every architecture, leaf certificate
# of $team, hardened runtime, secure timestamp (a plain `Signed Time` line is not one), no get-task-allow.
check_signature() {
  local code=$1 name=${1:t} info executable archs arch ok=1 certs leaf_team entitlements
  info=$(codesign -dvv "$code" 2>&1)
  executable=${${(M)${(f)info}:#Executable=*}[1]#Executable=}
  archs=$(lipo -archs "$executable" 2>/dev/null)
  [[ -n $archs ]] || { fail "$name: không đọc được kiến trúc"; ok=0; }
  for arch in ${=archs}; do
    codesign --verify --deep --strict --architecture "$arch" "$code" 2>/dev/null || { fail "$name: chữ ký không hợp lệ ở kiến trúc $arch"; ok=0; }
  done
  [[ $info == *"flags="*runtime* ]] || { fail "$name: hardened runtime tắt"; ok=0; }
  [[ $info == *$'\n'Timestamp=* ]] || { fail "$name: không có dấu thời gian bảo mật (--timestamp)"; ok=0; }
  certs=$(mktemp -d "${TMPDIR:-/tmp}/lynkkey-certs.XXXXXX")
  codesign -d --extract-certificates="$certs/c" "$code" >/dev/null 2>&1
  leaf_team=$(/usr/bin/openssl x509 -inform der -in "$certs/c0" -noout -subject -nameopt multiline 2>/dev/null | awk -F" = " '/organizationalUnitName/ {print $2}')
  command rm -rf "$certs"
  [[ $leaf_team == "$team" ]] || { fail "$name: chứng chỉ lá thuộc Team '${leaf_team}', cần $team"; ok=0; }
  entitlements=$(codesign -d --entitlements - --xml "$code" 2>/dev/null)
  [[ $entitlements != *get-task-allow* ]] || { fail "$name: có get-task-allow (D8)"; ok=0; }
  (( ok )) && log_ok "$name: chữ ký hợp lệ ($archs), Team $team, hardened runtime, dấu thời gian, không get-task-allow"
  return 0
}

im="$app/Contents/Library/Input Methods/LynkKeyInputMethod.app"
app_bin="$app/Contents/MacOS/LynkKey"
im_bin="$im/Contents/MacOS/LynkKeyInputMethod"

log_step "Kiểm bản build: $app"

want_icon=AppIconDev; (( signed )) && want_icon=AppIcon
for b in "$app" "$im"; do
  icon=$(plist "$b" CFBundleIconName)
  if [[ $icon == $want_icon ]]; then log_ok "${b:t}: CFBundleIconName = $want_icon (D25)"
  else fail "${b:t}: CFBundleIconName = '${icon}', cần $want_icon (D25)"; fi
done

for bin in "$app_bin" "$im_bin"; do
  archs=$(lipo -archs "$bin" 2>/dev/null)
  if [[ $archs == *arm64* && $archs == *x86_64* ]]; then log_ok "${bin:t}: universal ($archs)"
  else fail "${bin:t}: không universal ('${archs}', D1)"; fi
  # Local symbols: nm lists each as lowercase t/s/d/b/... A stripped binary keeps only the
  # exported (uppercase) ones, plus indirect/undefined entries. Counted in the shell.
  locals=$(nm -a "$bin" 2>/dev/null | awk 'NF >= 3 && $2 ~ /^[a-z]$/ && $2 != "u"' | wc -l | tr -d ' ')
  if (( locals == 0 )); then log_ok "${bin:t}: đã lược ký hiệu cục bộ (nm)"
  else fail "${bin:t}: còn $locals ký hiệu cục bộ (nm); bản archive phải lược"; fi
done

got_feed=$(plist "$app" SUFeedURL) key=$(plist "$app" SUPublicEDKey)
if (( signed )); then
  [[ $got_feed == $feed ]] && log_ok "SUFeedURL = $feed" || fail "SUFeedURL = '${got_feed}', cần $feed"
  if appcast_is_ed25519_public_key "$key"; then log_ok "SUPublicEDKey là khoá công khai Ed25519 (32 byte)"
  else fail "SUPublicEDKey trống hoặc không phải base64 của 32 byte: generate_appcast sẽ không ký bản cập nhật (docs/internal/Releasing.md, \"Việc của người phát hành\")"; fi
  if [[ -n ${LYNKKEY_SPARKLE_PUBLIC_KEY-} && $key != "$LYNKKEY_SPARKLE_PUBLIC_KEY" ]]; then
    fail "SUPublicEDKey khác LYNKKEY_SPARKLE_PUBLIC_KEY"
  fi
else
  if [[ -z $got_feed && -z $key ]]; then log_ok "App không có SUFeedURL và SUPublicEDKey: Sparkle không khởi động (D7)"
  else fail "Bản phát triển mang khoá Sparkle (SUFeedURL='${got_feed}', SUPublicEDKey='${key:+có}'; D7)"; fi
fi
[[ $(plist "$app" SUEnableSystemProfiling) == false ]] && log_ok "SUEnableSystemProfiling = false (D8)" \
  || fail "SUEnableSystemProfiling không phải false (D8)"
if [[ -n $(plist "$im" SUFeedURL)$(plist "$im" SUPublicEDKey) ]]; then fail "Bộ gõ mang khoá Sparkle (N2)"
else log_ok "Bộ gõ không mang khoá Sparkle"; fi

if [[ -d $app/Contents/Frameworks/Sparkle.framework ]]; then log_ok "Sparkle.framework nằm trong app chủ"
else fail "Không thấy Sparkle.framework trong app chủ"; fi
if [[ -d $im/Contents/Frameworks/Sparkle.framework ]] || otool -L "$im_bin" | grep -qi sparkle; then
  fail "Bộ gõ link Sparkle (N2)"
else log_ok "Bộ gõ không link Sparkle (N2)"; fi

codesign --verify --deep --strict "$app" 2>/dev/null && log_ok "Chữ ký của app hợp lệ (--deep --strict)" \
  || fail "Chữ ký của app không hợp lệ"
lynkkey_check_input_method "$im" Release || fails=$(( fails + 1 ))

if [[ -n $archive ]]; then
  for d in LynkKey LynkKeyInputMethod; do
    if [[ -d $archive/dSYMs/$d.app.dSYM ]]; then log_ok "dSYM của $d có trong archive"
    else fail "Archive thiếu dSYM của $d"; fi
  done
fi
if (( signed )); then
  signed_code=("$app" "$im" "$app/Contents/Library/Helpers/LynkKeyRefine.app" "$app/Contents/Frameworks/Sparkle.framework")
  signed_code+=("$app"/Contents/Frameworks/Sparkle.framework/Versions/B/**/*.(app|xpc)(N^@) "$app"/Contents/Frameworks/Sparkle.framework/Versions/B/Autoupdate(N))
  for code in $signed_code; do check_signature "$code"; done
  auth=$(codesign -dvv "$app" 2>&1)
  if [[ $auth == *"Authority=Developer ID Application:"* ]]; then log_ok "Ký bằng Developer ID Application"
  else fail "Không ký bằng Developer ID Application"; fi
  if spctl --assess --type execute --verbose=2 "$app" >/dev/null 2>&1; then log_ok "spctl chấp nhận app"
  else fail "spctl từ chối app"; fi
  if xcrun stapler validate "$app" >/dev/null 2>&1; then log_ok "Vé notarize đã đính kèm app (stapler validate)"
  else fail "App chưa có vé notarize (stapler validate)"; fi
fi

if (( fails )); then log_error "$fails điều không đạt."; exit 1; fi
log_ok "Bản build đạt"
