#!/bin/zsh
# Removes from WebStorm's settings what the typing self test (webstorm, webstormterm) left there,
# and only that, once the paths it used are gone.
# Side effects: builds, changes user settings
#
# Usage: scripts/selftest/typing/webstorm-cleanup.sh (--yes | --dry-run) [--settings DIR] [--tmp DIR]
#   --yes           remove what is listed below from the IDE's settings. Without --yes or --dry-run
#                   the script lists what would go, changes nothing and exits 2
#   --dry-run       list what would go, change nothing, exit 0. Not together with --yes
#   --settings DIR  the IDE's settings folder (default: ~/Library/Application Support/JetBrains/
#                   <dataDirectoryName of the installed WebStorm.app>); a copy, to try it out
#   --tmp DIR       the temporary folder the runs used (default $TMPDIR)
#
# What goes: the run's temporary projects in options/trusted-paths.xml (Trusted Locations) and
# options/recentProjects.xml (Recent Projects), its files in options/externally-opened-files.xml
# and the workspace/<id>.xml files whose only project roots are those files. A path is the self
# test's when build/webstorm-selftest/ledger.tsv lists it (run.sh writes it before opening
# anything, so it outlives a run that was stopped) or when it has the self test's own name in the
# temporary folder; it goes only when it no longer exists. WebStormSettings.swift says how each
# file is changed. Every file is copied to build/webstorm-selftest/backup-<time>/ (same layout as
# the settings folder) before it is changed or removed: copy it back to undo. WebStorm writes these
# files from memory when it quits, so nothing is changed while it runs (status 3).
#
# Exit status: 0 done (or nothing to remove; with --dry-run, listed); 1 a file was left unchanged
# because it could not be changed safely (named in the output); 2 a bad call (no --yes or
# --dry-run, an unknown flag), no WebStorm.app or a tool that did not build; 3 stopped on the check
# before acting, WebStorm is running: nothing changed (the same meaning as 3 in run.sh, a check
# before the work failed). The typing scripts call it with --yes.
set -uo pipefail
ROOT="${0:A:h:h:h:h}"
HERE="${0:A:h}"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/args.sh"
source "$ROOT/scripts/lib/swift-tool.sh"
source "$ROOT/scripts/selftest/typing/typing-common.sh"

YES=0 DRY_RUN=0 SETTINGS="" TMP="${TMPDIR:-/tmp}"
while (( $# )); do
  case $1 in
    --yes)      YES=1; shift ;;
    --dry-run)  DRY_RUN=1; shift ;;
    --settings) arg_value "$@"; SETTINGS=$2; shift 2 ;;
    --tmp)      arg_value "$@"; TMP=$2; shift 2 ;;
    -h|--help)  arg_help ;;
    *)          arg_unknown "$1" ;;
  esac
done
(( YES && DRY_RUN )) && arg_conflict --yes --dry-run
# Neither: the same listing as --dry-run, then exit 2.
PLAN_ONLY=0
(( YES || DRY_RUN )) || { DRY_RUN=1; PLAN_ONLY=1; }

STATE="$ROOT/build/webstorm-selftest"
LEDGER="$STATE/ledger.tsv"
TOOL="$(lynkkey_swift_tool webstorm-settings "$HERE/WebStormSettings.swift")" || exit 2

if [[ -z "$SETTINGS" ]]; then
  app=""
  for d in "$HOME/Applications/WebStorm.app" /Applications/WebStorm.app; do
    [[ -x "$d/Contents/MacOS/webstorm" ]] && { app="$d"; break; }
  done
  [[ -n "$app" ]] || log_die 2 "Không thấy WebStorm.app trong ~/Applications hay /Applications"
  name="$(plutil -extract dataDirectoryName raw -o - "$app/Contents/Resources/product-info.json" 2>/dev/null)"
  [[ -n "$name" ]] || log_die 2 "Không đọc được dataDirectoryName trong product-info.json của $app"
  SETTINGS="$HOME/Library/Application Support/JetBrains/$name"
  # Only the real settings folder is written by a running IDE; a copy given with --settings is not.
  if ws_running; then
    log_error "WebStorm đang chạy: nó ghi lại cài đặt từ bộ nhớ khi thoát, nên script không sửa gì."
    log_hint "Thoát WebStorm (không Force Quit) rồi chạy lại: scripts/selftest/typing/webstorm-cleanup.sh --yes"
    log_facts "settings: $SETTINGS" "exit: 3"
    exit 3
  fi
fi
[[ -d "$SETTINGS/options" ]] || log_die 2 "Không có thư mục options trong $SETTINGS"

BACKUP="$STATE/backup-$(date +%Y%m%d-%H%M%S)"
args=(prune --settings "$SETTINGS" --tmp "$TMP" --ledger "$LEDGER" --backup "$BACKUP")
(( DRY_RUN )) && args+=(--dry-run)
log_step "Dọn cài đặt WebStorm của self-test${${DRY_RUN:#0}:+ (chỉ liệt kê)}"
out="$("$TOOL" "${args[@]}")"; rc=$?
(( rc == 2 )) && log_die 2 "webstorm-settings không chạy được"
removed=0 skipped=0
for line in ${(f)out}; do
  parts=("${(@s:	:)line}")
  case "${parts[1]}" in
    removed) (( removed++ )); log_detail "${${DRY_RUN:#0}:+sẽ }gỡ ${parts[2]}: ${parts[3]}" ;;
    skipped) (( skipped++ )); log_warn "Không sửa ${parts[2]}: ${parts[3]}" ;;
  esac
done
if (( removed == 0 && skipped == 0 )); then
  log_ok "Không có mục nào của self-test cần gỡ"
elif (( DRY_RUN )); then
  log_ok "$removed mục sẽ được gỡ (chưa sửa gì)"
elif (( removed )); then
  log_ok "Đã gỡ $removed mục; bản sao trước khi sửa: $BACKUP"
fi
log_facts "settings: $SETTINGS" "removed: $removed" "skipped: $skipped" \
  "backup: $( (( DRY_RUN || removed == 0 )) && print không có || print -r -- "$BACKUP")" "exit: $(( PLAN_ONLY ? 2 : skipped ? 1 : 0 ))"
log_done
(( PLAN_ONLY )) && arg_missing "Chưa sửa gì: thêm --yes để gỡ các mục trên (hoặc --dry-run để chỉ liệt kê)"
exit $(( skipped ? 1 : 0 ))
