#!/bin/zsh
# Regenerates the temporary input mode icons "V" and "E" of the input method.
# Side effects: builds, writes repo files
#
# Usage: scripts/assets/make-mode-icons.sh
# No other arguments; -h or --help prints this text. Exit status: 0 done, 1 a render failed,
# 2 a bad call.
#
# Template TIFF, 22 × 16 pt @1x + @2x, written into Apps/LynkKeyInputMethod/Resources.
# Apple's headers document .tif/.icns for input method
# icons (TextServices.h, tsInputMethodIconFileKey); built-in input methods use multi-
# resolution TIFF the same way. TODO: official identity files (docs/internal/Brand.md).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/Apps/LynkKeyInputMethod/Resources"
source "${0:A:h:h}/lib/log.sh"
source "${0:A:h:h}/lib/args.sh"
source "${0:A:h:h}/lib/swift-tool.sh"
while (( $# )); do
  case $1 in
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
TOOL=$(lynkkey_swift_tool make-mode-icons "$ROOT/scripts/assets/MakeModeIcons.swift") || exit 1

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

log_step "Dựng biểu tượng chế độ gõ"
# The tools' own progress lines are English; they are shown only when a step fails.
out=$("$TOOL" "$TMP" 2>&1) \
  || { log_error "Không dựng được ảnh"; log_hint "${(@f)out}"; exit 1; }
for letter name in V ModeVietnamese E ModeEnglish; do
  out=$(tiffutil -cathidpicheck "$TMP/$letter.png" "$TMP/$letter@2x.png" -out "$OUT/$name.tiff" 2>&1) \
    || { log_error "tiffutil không ghép được $name.tiff"; log_hint "${(@f)out}"; exit 1; }
  log_detail "đã ghi $OUT/$name.tiff"
done
log_done "Đã dựng biểu tượng chế độ gõ"
