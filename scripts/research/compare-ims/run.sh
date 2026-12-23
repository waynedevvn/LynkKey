#!/bin/zsh
# Types the comparison cases with Lynk Key and with the macOS Vietnamese Telex input source in
# Safari and Chrome, then scores both (docs/internal/research/CompetitorComparison.md, section 1).
# Side effects: builds, takes the screen, changes input source, changes user settings
#
# Usage: scripts/research/compare-ims/run.sh (--all | --source lynkkey|apple) [--delay MS] [--dry-run]
#   --all          both input sources, Lynk Key first
#   --source S     one input source: lynkkey or apple (Telex of Apple); given once
#   --delay MS     pause between keys (default 30, at least 1)
#   --dry-run      print what the run would do, type nothing (exit 0)
# A call with neither --all nor --source prints the plan like --dry-run and exits 2: the run takes
# the screen and switches the input source.
#
# Each run goes through scripts/selftest/typing/run.sh (its safety rules apply: keys only
# while the test page is in front, the input source and clipboard put back at the end).
# Both sources must already be enabled; nothing is enabled or disabled (N4). Text read
# back and the score go to build/compare-ims/<time>/ (git-ignored).
#
# Only the cells whose text was read back (the typing run wrote <app>.status as ok or wrong) are
# scored; any other cell (no result, stopped) is listed as having no result, never counted as
# right or wrong. A text that differs from the expected one is a result, not a failure of this
# script: the score is its output, and Apple's Telex differs by design (scripts/CLAUDE.md).
# Exit status: 0 every cell scored; 5 some cell has no result (the score covers the others);
# 3, 4 as the typing run, which stops it; 6 a typing run left something it made (wins over every
# other code, the score covers the cells before it); 2 a bad call or a failed preparation (also the
# typing run's own 2).
set -euo pipefail
ROOT="${0:A:h:h:h:h}"
HERE="${0:A:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/lib/args.sh"

APPLE_TELEX=com.apple.inputmethod.VietnameseIM.VietnameseTelex
DELAY=30
SOURCES=() ALL=0 DRY_RUN=0 source_given=0
while (( $# )); do
  case "$1" in
    --delay) arg_int "$@"; DELAY=$2; shift 2 ;;
    --all) ALL=1; shift ;;
    --source)
      arg_value "$@"
      (( source_given )) && arg_missing "--source chỉ dùng một lần; muốn cả hai nguồn thì dùng --all"
      [[ $2 == (lynkkey|apple) ]] || arg_missing "--source cần lynkkey hoặc apple, nhận '$2'"
      SOURCES=($2); source_given=1; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) arg_help ;;
    *) arg_unknown "$1" ;;
  esac
done
(( ALL && source_given )) && arg_conflict --all --source
(( DELAY >= 1 )) || arg_missing "--delay phải từ 1 ms trở lên"
(( ALL )) && SOURCES=(lynkkey apple)
if (( DRY_RUN || ! ${#SOURCES} )); then
  (( ${#SOURCES} )) || SOURCES=(lynkkey apple)
  log_step "So Lynk Key với Telex của Apple: nguồn ${(j:, :)SOURCES}, Safari và Chrome, ${DELAY} ms giữa hai phím"
  log_detail "mỗi nguồn một lần gọi scripts/selftest/typing/run.sh; chiếm màn hình và đổi nguồn đầu vào"
  (( DRY_RUN )) && { log_done "kế hoạch, không chạy gì"; exit 0; }
  arg_missing "Chưa chọn nguồn: thêm --all hoặc --source lynkkey|apple (hoặc --dry-run để chỉ xem kế hoạch)"
fi

OUT="$ROOT/build/compare-ims/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
CASES=$(lynkkey_swift_tool compare-ims-cases "$HERE/Cases.swift") || exit 2
KEYS="$("$CASES" keys)"
EXPECT="$("$CASES" expect)"

SCORED=(); MISSING=(); STOP=0
for src in $SOURCES; do
  mkdir -p "$OUT/$src"
  args=(--delay "$DELAY" --keys "$KEYS" --expect "$EXPECT" --out "$OUT/$src")
  [[ $src == apple ]] && args+=(--source "$APPLE_TELEX")
  log_step "Gõ bằng nguồn \"$src\" trong Safari và Chrome (${#KEYS} phím mỗi app, ${DELAY} ms giữa hai phím)"
  rc=0
  "$ROOT/scripts/selftest/typing/run.sh" $args --apps safari,chrome >"$OUT/$src/typing.log" 2>&1 || rc=$?
  if (( rc == 6 )); then
    # Left something it made: the cells it did type still count, the run stops and 6 wins.
    tail -5 "$OUT/$src/typing.log" >&2
    log_error "Lượt \"$src\" để sót thứ nó tạo ra (mã thoát 6); nhật ký: $OUT/$src/typing.log"
  fi
  if (( rc == 2 )); then
    tail -5 "$OUT/$src/typing.log" >&2
    log_die 2 "Lượt \"$src\" không chạy được (mã thoát 2, lỗi chuẩn bị); nhật ký: $OUT/$src/typing.log"
  fi
  for app in safari chrome; do
    st="$(head -1 "$OUT/$src/$app.status" 2>/dev/null || true)"
    if [[ $st == (ok|wrong) ]]; then
      SCORED+=("$OUT/$src/$app.txt")
    else
      MISSING+=("$src/$app: ${st:-chưa chạy tới} (mã thoát $rc)")
    fi
  done
  if (( rc == 3 || rc == 4 || rc == 6 )); then
    (( rc == 6 )) || { tail -5 "$OUT/$src/typing.log" >&2; log_error "Lượt \"$src\" dừng (mã thoát $rc); nhật ký: $OUT/$src/typing.log"; }
    STOP=$rc
    break
  fi
done

if (( ${#SCORED} )); then
  "$CASES" score $SCORED | tee "$OUT/score.md"
fi
for m in $MISSING; do log_warn "Không có kết quả, không chấm: $m"; done
(( ${#SCORED} )) || log_error "Không ô nào đọc lại được chữ: không có gì để chấm."
log_detail "kết quả: $OUT"
log_facts "evidence: $OUT (mỗi nguồn một thư mục: chữ đọc lại, log perf, <app>.status, typing.log)" \
  "scored: ${#SCORED}" "no_result: ${#MISSING}"
if (( STOP )); then log_done "dừng, mã $STOP; ${#SCORED} ô đã chấm"; exit $STOP; fi
if (( ${#MISSING} )); then log_done "${#SCORED} ô đã chấm, ${#MISSING} không có kết quả"; exit 5; fi
log_done
