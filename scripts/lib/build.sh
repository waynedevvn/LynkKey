#!/bin/zsh
# Shared build step for the scripts that build Lynk Key with xcodebuild (sourced, not run).
# Side effects: builds
# Callers: scripts/dev/install-app.sh, scripts/selftest/app-group.sh.
# This file holds what must be identical everywhere:
#
#   lynkkey_signing_identities        the usable "Apple Development" identities, one
#                                 find-identity line each ("N) <SHA-1> "<name>"")
#   lynkkey_require_signing_identity  stop early when the keychain has no usable
#                                 "Apple Development" identity (revoked, expired, missing)
#   lynkkey_marketing_version         X.Y.Z of the nearest vX.Y.Z[-beta.N] tag on HEAD; empty with no tag
#   lynkkey_build SCHEME CONFIG       xcodegen, then xcodebuild universal into $LYNKKEY_DERIVED, with
#                                 MARKETING_VERSION from lynkkey_marketing_version when there is one.
#                                 xcodebuild's output goes to build/logs/xcodebuild-SCHEME-CONFIG.log;
#                                 on failure the error lines and the log path are printed
#   lynkkey_check_input_method BUNDLE CONFIG [--quiet]
#                                 the checks of an input method bundle (the one inside a
#                                 built LynkKey.app): universal (D1), valid signature, no
#                                 network entitlement (N2), and for Release no
#                                 get-task-allow. Status 1 with the reason when one fails;
#                                 --quiet prints nothing when all pass.
#
# It never passes -allowProvisioningUpdates: that flag can create a new certificate and
# revoke the one of another Mac on the same Apple ID, so it is
# the user's action, printed below, never a script's.

# %x is the file being sourced; :A resolves it, each :h drops one path component.
LYNKKEY_ROOT="${${(%):-%x}:A:h:h:h}"
LYNKKEY_DERIVED="$LYNKKEY_ROOT/build/DerivedData.noindex"
source "$LYNKKEY_ROOT/scripts/lib/log.sh"

lynkkey_signing_identities() {
  # find-identity -v still lists a revoked identity, tagged CSSMERR_TP_CERT_REVOKED, and
  # a new certificate keeps the revoked one's name: drop CSSMERR lines, never pick by
  # name alone.
  security find-identity -v -p codesigning 2>/dev/null \
    | grep '"Apple Development' | grep -v CSSMERR
}

lynkkey_require_signing_identity() {
  lynkkey_signing_identities >/dev/null && return 0
  log_error "Không có chứng chỉ \"Apple Development\" dùng được trong keychain (thiếu, hết hạn hoặc bị thu hồi)."
  log_hint "scripts/dev/lynkkey-version.sh cho biết lý do. Chọn một trong hai cách (docs/internal/Troubleshooting.md, \"Chữ ký bị thu hồi khi dùng một Apple ID trên hai máy Mac\"):" \
    "a) Máy Mac khác dùng cùng Apple ID đang có chứng chỉ hợp lệ: xuất nó kèm khoá riêng ra" \
    "   .p12 ở máy đó (Keychain Access › login › My Certificates › Export), nhập ở máy này." \
    "b) Tạo chứng chỉ mới cho máy này. Chứng chỉ của máy Mac kia có thể bị thu hồi. Tự chạy:" \
    "   xcodegen generate && \\" \
    "     xcodebuild -project LynkKey.xcodeproj -scheme LynkKey -configuration Release \\" \
    "     -destination 'generic/platform=macOS' -derivedDataPath build/DerivedData.noindex \\" \
    "     -allowProvisioningUpdates build"
  return 1
}

lynkkey_marketing_version() { # X.Y.Z of the nearest vX.Y.Z[-beta.N] tag reachable from HEAD; empty with no tag
  local t
  t=$(git -C "$LYNKKEY_ROOT" describe --tags --match 'v[0-9]*' --abbrev=0 2>/dev/null) || return 0
  t=${${t#v}%%-*}
  [[ $t == <->.<->.<-> ]] && print -r -- $t
  return 0
}

lynkkey_build() {
  local scheme="$1" config="$2" version version_args=()
  # The development build shows the version of the nearest release tag on HEAD (D7: every
  # beta and its stable show the same X.Y.Z); with no tag, the number in project.yml.
  # A build from Xcode itself does not go through here and keeps project.yml.
  version=$(lynkkey_marketing_version)
  [[ -z $version ]] || version_args=(MARKETING_VERSION=$version)
  if ! command -v xcodegen >/dev/null 2>&1; then
    log_error "Cần XcodeGen: brew install xcodegen"
    return 1
  fi
  lynkkey_require_signing_identity || return 1
  local log="$LYNKKEY_ROOT/build/logs/xcodebuild-$scheme-$config.log" xcodegen_out
  mkdir -p "${log:h}"
  _lynkkey_build_note "xcodegen generate"
  xcodegen_out=$(cd "$LYNKKEY_ROOT" && xcodegen generate --quiet 2>&1) || {
    log_error "xcodegen generate lỗi."
    [[ -z $xcodegen_out ]] || log_hint "${(@f)xcodegen_out}"
    return 1
  }
  _lynkkey_build_note "xcodebuild $config universal (scheme $scheme)" \
    ${version:+"số hiển thị $version"} "log: ${log#$LYNKKEY_ROOT/}"
  local -a cmd=(xcodebuild
    -project "$LYNKKEY_ROOT/LynkKey.xcodeproj"
    -scheme "$scheme"
    -configuration "$config"
    -destination 'generic/platform=macOS'
    -derivedDataPath "$LYNKKEY_DERIVED"
    $version_args
    build)
  local -i st=0
  if (( LYNKKEY_LOG_LIVE )); then
    _lynkkey_xcodebuild_live "$log" "${cmd[@]}" || st=$?
  else
    "${cmd[@]}" >| "$log" 2>&1 || st=$?
  fi
  (( st == 0 )) && return 0
  _lynkkey_build_errors "$log" $st
  return 1
}

# What lynkkey_build is doing: the status of the running phase in the live view, a detail line
# in plain output.
_lynkkey_build_note() { # line [more plain-only lines]
  if (( LYNKKEY_LOG_LIVE )) && [[ -n $_lynkkey_phase ]]; then log_phase_status "$1"; else log_detail "$@"; fi
}

# xcodebuild writes its log; the phase row shows the target it is building. It runs in the
# background so the shell can follow the log, and a background command does not get ^C:
# the trap passes it on.
_lynkkey_xcodebuild_live() { # log command...
  setopt local_options local_traps
  local log=$1 target last=''
  shift
  "$@" >| "$log" 2>&1 &
  local -i xb=$!
  trap "kill -INT $xb 2>/dev/null; wait $xb 2>/dev/null; exit 130" INT TERM HUP
  while kill -0 $xb 2>/dev/null; do
    target=$(tail -c 16384 "$log" 2>/dev/null | grep -o "(in target '[^']*'" | tail -1) || target=''
    target=${${target#\(in target \'}%\'}
    if [[ -n $target && $target != $last ]]; then
      log_phase_status "xcodebuild · $target"
      last=$target
    fi
    zselect -t 50 2>/dev/null || true
  done
  wait $xb
}

_lynkkey_build_errors() { # log status: the compiler's error lines and where the whole log is
  local log=$1 st=$2
  local -a errors=("${(@f)$(grep -E '(^|: )(fatal )?error: ' "$log" | sed "s|$LYNKKEY_ROOT/||g" | awk '!seen[$0]++' | head -8)}")
  errors=(${errors:#})
  (( ${#errors} )) || errors=("${(@f)$(tail -5 "$log")}")
  log_error "xcodebuild lỗi (mã $st)."
  log_hint "${errors[@]}" "Log đầy đủ: ${log#$LYNKKEY_ROOT/}"
}

lynkkey_check_input_method() {
  local bundle="$1" config="$2" quiet="${3-}" binary archs entitlements
  binary="$bundle/Contents/MacOS/${bundle:t:r}"
  if [[ ! -f "$binary" ]]; then
    log_error "Không thấy bộ gõ ở $bundle."
    return 1
  fi
  archs="$(lipo -archs "$binary" 2>/dev/null)"
  if [[ "$archs" != *arm64* || "$archs" != *x86_64* ]]; then
    log_error "Bộ gõ không phải universal (D1): kiến trúc ${archs:-không đọc được}."
    return 1
  fi
  if ! codesign --verify --strict "$bundle" 2>/dev/null; then
    log_error "Chữ ký của bộ gõ ($bundle) không hợp lệ."
    return 1
  fi
  # Matched in the shell, not with `| grep -q`: under pipefail a grep that quits at the first
  # match can fail the pipeline through SIGPIPE on codesign, and the check would pass.
  # The input method is sandboxed (D37), so an empty answer means the entitlements were
  # not read, never "no network entitlement".
  entitlements="$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null)" || entitlements=""
  if [[ "$entitlements" != *com.apple.security.app-sandbox* ]]; then
    log_error "Không đọc được entitlements của bộ gõ (không thấy App Sandbox): chưa kiểm được N2."
    return 1
  fi
  if [[ "$entitlements" == *com.apple.security.network* ]]; then
    log_error "Bộ gõ có quyền mạng, trái N2."
    return 1
  fi
  if [[ "$config" == Release && "$entitlements" == *get-task-allow* ]]; then
    log_error "Bộ gõ bản Release còn get-task-allow (cho phép gắn debugger)."
    return 1
  fi
  [[ $quiet == --quiet ]] && return 0
  if [[ "$config" == Release ]]; then
    log_ok "Bộ gõ: universal (D1), chữ ký hợp lệ, không có quyền mạng (N2), không có get-task-allow"
  else
    log_ok "Bộ gõ: universal (D1), chữ ký hợp lệ, không có quyền mạng (N2)"
  fi
}
