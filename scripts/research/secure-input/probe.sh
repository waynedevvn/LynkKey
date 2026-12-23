#!/bin/zsh
# Reads which input sources macOS keeps selectable while secure input is on, holds secure input for a while, or registers an input method bundle at another path (docs/internal/research/InputMethodInstall.md section 10.9).
# Side effects: builds, changes input source (--hold: while it lasts macOS keeps only the sources of --list selectable, in every app; --register: macOS runs the input method from that path)
#
# Usage: scripts/research/secure-input/probe.sh (--list | --current | --hold SECONDS | --register PATH)
#   --list           the enabled input source IDs HIToolbox keeps selectable while any process
#                    holds secure input, one per line (HIToolbox's
#                    TISCreateSecureKeyboardInputSourceList, which has no header: it can change
#                    in a later macOS; exit 1 when it is gone)
#   --current        the current keyboard input source ID, one line
#   --hold SECONDS   hold secure input from this process for SECONDS (1 to 600). "✓ Đang giữ
#                    Secure Input" is printed as soon as it holds: a caller running this in the
#                    background waits for that line before typing. It lets go at the end of the
#                    time, or at once when the script gets SIGTERM, SIGINT or SIGHUP (kill the
#                    script's pid, not its tool). Exit 1 when macOS did not turn secure input on.
#   --register PATH  register the input method bundle at PATH (a .app with InputMethodConnectionName
#                    in its Info.plist) the way D37 does: delete com.apple.IntlDataCache.le* in
#                    every subfolder of DARWIN_USER_CACHE_DIR (the input source caches of running
#                    sandboxed apps, which name the old path), then TISRegisterInputSource, so
#                    macOS runs that copy and running apps rebuild their caches. Nothing is
#                    selected or enabled. Exit 1 when a cache could not be deleted or the call failed.
# A call without a mode prints this and exits 2. Exactly one mode per call.
# Output: --list and --current print data lines only; --hold and --register end with the
# summary block (scripts/README.md, "Đầu ra cho agent").
# Exit status: 0 done; 1 the HIToolbox function is missing, the tool did not build, secure input
# did not turn on, or TISRegisterInputSource failed; 2 a bad call.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"
source "$ROOT/scripts/lib/swift-tool.sh"

mode="" seconds="" bundle=""
while (( $# )); do
  case $1 in
    --list)     arg_mode mode list; shift ;;
    --current)  arg_mode mode current; shift ;;
    --hold)     arg_mode mode hold; arg_int "$@"; seconds=$2; shift 2 ;;
    --register) arg_mode mode register; arg_value "$@"; bundle=$2; shift 2 ;;
    -h|--help)  arg_help ;;
    *)          arg_unknown "$1" ;;
  esac
done
if [[ -z $mode ]]; then
  log_usage "$0"
  arg_missing "cần đúng một trong --list, --current, --hold, --register"
fi
if [[ $mode == hold ]] && (( seconds < 1 || seconds > 600 )); then
  arg_missing "--hold cần số giây từ 1 tới 600, nhận $seconds"
fi
if [[ $mode == register ]]; then
  bundle=${bundle:A}
  [[ $bundle == *.app && -d $bundle ]] || arg_missing "--register cần đường dẫn tới một bundle .app, nhận $bundle"
  /usr/libexec/PlistBuddy -c 'Print :InputMethodConnectionName' "$bundle/Contents/Info.plist" >/dev/null 2>&1 \
    || arg_missing "--register: $bundle không phải bộ gõ InputMethodKit (Info.plist không có InputMethodConnectionName)"
fi

tool=$(lynkkey_swift_tool secure-input-probe "${0:A:h}/SecureInputProbe.swift") || exit 1

case $mode in
  list|current)
    exec $tool $mode
    ;;
  register)
    bundle_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$bundle/Contents/Info.plist" 2>/dev/null)
    cache_root=$(getconf DARWIN_USER_CACHE_DIR)
    integer removed=0 failed=0
    for folder in ${cache_root%/}/*(N/); do
      for cache in $folder/com.apple.IntlDataCache.le*(N.); do
        if rm -f -- "$cache" 2>/dev/null; then (( removed++ )); else (( failed++ )); fi
      done
    done
    (( failed == 0 )) && log_ok "Xoá bộ đệm nguồn đầu vào của từng app (D37): $removed file" \
      || log_error "Không xoá được $failed bộ đệm nguồn đầu vào (đã xoá $removed): app có bộ đệm đó cần đăng xuất rồi đăng nhập"
    st=$($tool register "$bundle"); code=$?
    (( code == 0 )) && log_ok "Đăng ký $bundle (TISRegisterInputSource $st)" \
      || log_error "TISRegisterInputSource trả ${st:-không đọc được} cho $bundle"
    log_facts "bundle: $bundle" "bundle_id: ${bundle_id:-không đọc được}" \
      "caches_removed: $removed" "caches_failed: $failed" "status: ${st:-không đọc được}" \
      "restore: $0 --register <đường dẫn cũ>"
    (( code == 0 && failed == 0 )) || { log_done "Đăng ký chưa trọn"; exit 1; }
    log_done "Đã đăng ký"
    ;;
  hold)
    started=$EPOCHREALTIME
    coproc $tool hold $seconds
    pid=$!
    trap 'kill -TERM $pid 2>/dev/null' TERM INT HUP
    first="" last=""
    read -r -p first
    if [[ $first == held ]]; then
      log_ok "Đang giữ Secure Input (tối đa $seconds giây, pid ${$})"
      while read -r -p line; do last=$line; done
    fi
    wait $pid 2>/dev/null; code=$?
    trap - TERM INT HUP
    after=$($tool secure-state)
    held_for=$(( EPOCHREALTIME - started )); held_for=${held_for%.*}
    if [[ $first != held ]]; then
      log_error "macOS không bật Secure Input (mã thoát của công cụ: $code)"
      log_facts "held: no" "secure_after: ${after:-không đọc được}"
      log_done "Không giữ được Secure Input"
      exit 1
    fi
    log_facts "held: yes" "held_seconds: $held_for" "released: ${last#released }" \
      "secure_after: ${after:-không đọc được}   (on: một tiến trình khác đang giữ)" \
      "restore: không cần (macOS nhả khi tiến trình thoát)"
    log_done "Đã nhả Secure Input"
    ;;
esac
