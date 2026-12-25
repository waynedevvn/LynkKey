#!/bin/zsh
# Makes the table that tells Telex keys of Vietnamese from those of English (D4 "Phím giống tiếng Việt").
# Side effects: builds, writes repo files
#
# Usage: scripts/research/key-likeness/make.sh
#   -h, --help  print this text
# Reads the Vietnamese words of docs/internal/research/external-test-inputs/word-lists/, and, for
# English, /usr/share/dict, the manual pages and the C headers of the macOS SDK. The English words
# depend on the versions of macOS and Xcode, so a new run may change the table a little: run the
# dictionary sweep after it (Packages/LynkKeyEngine/CLAUDE.md).
# Writes:
#   Packages/LynkKeyEngine/Sources/LynkKeyEngine/KeyLikenessTable.swift
#   site/assets/key-likeness.js
# Exit status: 0 done; 1 a source is missing or the tool does not build; 2 a bad call.
set -euo pipefail
here=${0:A:h}
root=${here:h:h:h}
source "$root/scripts/lib/log.sh"
source "$root/scripts/lib/args.sh"
source "$root/scripts/lib/swift-tool.sh"
while (( $# )); do
  case $1 in
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done

tool=$(lynkkey_swift_tool key-likeness "$here/KeyLikeness.swift") || exit 1
sdk=$(xcrun --sdk macosx --show-sdk-path)
log_step "Lập bảng điểm phím"
"$tool" \
  "$root/docs/internal/research/external-test-inputs/word-lists/gonhanh-vietnamese-22k.txt" \
  "$sdk/usr/include" \
  "$root/Packages/LynkKeyEngine/Sources/LynkKeyEngine/KeyLikenessTable.swift" \
  "$root/site/assets/key-likeness.js"
log_done "Đã ghi KeyLikenessTable.swift và key-likeness.js"
