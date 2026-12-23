#!/bin/zsh
# Types the Vietnamese scenarios of regression-cases.tsv into real apps with the installed Lynk Key build
# and checks the text each app holds at the end (one run.sh call per app, case and run).
# Side effects: builds, takes the screen, changes input source, changes user settings, kills processes
# (what run.sh does: a call to it per cell; webstorm and webstormterm: a WebStorm that was not
# running is launched once before its first cell and quit normally after its last, then
# webstorm-cleanup.sh removes the entries the self test left in its settings; textedit: a TextEdit
# that was not running is launched once before its first cell and quit after its last when no
# document is left)
#
# Usage:
#   scripts/selftest/typing/regression.sh (--apps A,B | --cases ID,ID | --all) [options]
#   Without --apps, --cases or --all the script prints the plan (the cases and the apps --all would
#   type into) and exits 2, opening nothing.
#   --all             every case in the default apps (textedit safari chrome tiptap vscodefile
#                     webstorm zed notes obsidian). Not together with --apps or --cases.
#   --apps A,B        apps to type into, comma-separated, any app of run.sh (with --cases alone:
#                     those of --all). A case whose apps column leaves an app out, or whose keys
#                     use ↩ where run.sh refuses it, is skipped for it and shown as such.
#   --cases ID,ID     only these cases of regression-cases.tsv (default: all of them)
#   --runs N          runs of every case in every app (default 1)
#   --delay MS --jitter MS --word-pause MS
#                     pauses of the key sender (default 80, 30, 250: close to everyday typing)
#   --busy MS:PERIOD  safari chrome edge firefox brave vivaldi zen only (run.sh --busy: the
#                     page blocks its main thread MS ms every PERIOD ms); other apps are skipped
#                     with a note
#   --source ID       control: type with this input source instead of Lynk Key (run.sh --source)
#   --out DIR         evidence folder (default build/regression/<YYYYmmdd-HHMMSS>): environment.txt,
#                     cells.tsv (start time and exit status of every cell) and, per cell,
#                     <app>/<case>-<run>/ with run.sh's evidence (--out) and run.log
#   --changed         type only the cells whose key changed: a cell is skipped (shown as =) when
#                     the newest ledger row with its key, among builds with the same product as
#                     the installed one, passed (regression-ledger.sh). A build from a tree with
#                     uncommitted changes (commit ending in +) has no product to compare: every
#                     cell is typed. Not with --source.
#   --dry-run         print the cases, the apps and the typing method and send nothing
#
# Every cell typed with Lynk Key from a committed build is added to the ledger
# build/regression/ledger.tsv (date, result, commit, configuration, key, app, case, evidence), and
# the input method's log of the whole suite is one `log stream` that every run.sh call reads
# (--log-stream), kept as input-method.log in the evidence folder.
#
# regression-cases.tsv: one case per line, columns separated by one TAB: id, apps (all or a comma
# list of run.sh app names), keys (run.sh --keys), expect (run.sh --expect, \n for a new line),
# what. Lines that start with # are comments.
#
# Every case is Telex: when Lynk Key is set to another typing method (and no --source) the suite stops
# before anything opens, exit 3.
#
# Needs what run.sh needs (Accessibility, Lynk Key installed and enabled, Automation for Notes and
# TextEdit, the apps). All cases of one app (every run) are typed before the next app, so an app
# that fails is seen at that cell (scripts/CLAUDE.md). environment.txt is written before the first
# cell: date, macOS, repo commit and state, the installed Lynk Key build, Lynk Key's typing settings (read
# again after the last cell; a change is warned) and the version of each app.
#
# Per cell run.sh's exit status is read as: 0 pass; 1 wrong; 4 or 5 no result; 3 stopped on a guard
# (no result, the next cell goes on); 6 something the cell made is still there after its cleanup,
# and 2 not run or interrupted: the whole suite stops.
#
# Exit status: 0 every cell passed; 1 a cell was wrong; 5 none wrong but some without a result;
# 6 a cell left something it made (each named, left: in the summary); 3 Lynk Key is not set to Telex,
# nothing typed; 2 not run (a bad call, no target, or run.sh could not run). The summary block (--- tóm tắt) has evidence, pass, pass_system_correction (passes where macOS changed words by itself, run.sh), wrong, no_result,
# level, the installed build and, per wrong cell, the run.sh line that runs it alone.
set -uo pipefail

SELF="${0:A}"
ROOT="${SELF:h:h:h:h}"
HERE="$ROOT/scripts/selftest/typing"
source "$ROOT/scripts/lib/log.sh"
source "$ROOT/scripts/lib/wait.sh"
source "$ROOT/scripts/lib/args.sh"
source "$HERE/typing-common.sh"
source "$HERE/regression-ledger.sh"
source "$ROOT/scripts/lib/bundle-info.sh"
RUN="$HERE/run.sh"
CASES_FILE="$HERE/regression-cases.tsv"
DEFAULT_APPS=(textedit safari chrome tiptap vscodefile webstorm zed notes obsidian)
# The apps run.sh accepts Return (↩) in, and its apps that take --busy.
RETURN_APPS=(ghostty xterm vscodeterm vscodeswitch webstormterm safari chrome edge firefox brave vivaldi zen vscode vscodefile cursor notes textedit mail sublime zed xcode obsidian tiptap webstorm)
BUSY_APPS=(safari chrome edge firefox brave vivaldi zen)
SETTINGS_PLIST=$TYPING_SETTINGS_PLIST

APPS=(); CASES=(); RUNS=1; DELAY=80; JITTER=30; WORD_PAUSE=250; BUSY=""; SOURCE_ID=""; OUT=""; DRY_RUN=0; ALL=0; CHANGED_ONLY=0
while (( $# )); do
  case $1 in
    --apps)       arg_list APPS "$@"; shift 2 ;;
    --cases)      arg_list CASES "$@"; shift 2 ;;
    --all)        ALL=1; shift ;;
    --runs)       arg_int "$@"; RUNS=$2; shift 2 ;;
    --delay)      arg_int "$@"; DELAY=$2; shift 2 ;;
    --jitter)     arg_int "$@"; JITTER=$2; shift 2 ;;
    --word-pause) arg_int "$@"; WORD_PAUSE=$2; shift 2 ;;
    --busy)       arg_value "$@"; BUSY=$2; shift 2 ;;
    --source)     arg_value "$@"; SOURCE_ID=$2; shift 2 ;;
    --out)        arg_value "$@"; OUT=$2; shift 2 ;;
    --dry-run)    DRY_RUN=1; shift ;;
    --changed)    CHANGED_ONLY=1; shift ;;
    --list)       log_die 2 "--list đã đổi thành --dry-run (xem $SELF --help)" ;;
    -h|--help)    arg_help ;;
    *)            arg_unknown "$1" ;;
  esac
done
(( ALL && ( ${#APPS} || ${#CASES} ) )) && arg_conflict --all "--apps hay --cases"
(( CHANGED_ONLY )) && [[ -n "$SOURCE_ID" ]] && arg_conflict --changed --source
TARGETED=$(( ALL || ${#APPS} || ${#CASES} ))
(( ${#APPS} )) || APPS=($DEFAULT_APPS)
(( RUNS >= 1 )) || arg_missing "--runs phải là số nguyên dương"
(( DELAY >= 1 )) || arg_missing "--delay ít nhất là 1 ms: phím gửi không cách nhau bị mất trước khi tới app (docs/internal/Compatibility.md 4.2)"
[[ -z "$BUSY" || "$BUSY" =~ ^[0-9]+:[0-9]+$ ]] || arg_missing "--busy phải có dạng MS:PERIOD, ví dụ 300:1000"
[[ -f "$CASES_FILE" ]] || log_die 2 "Không thấy $CASES_FILE"
[[ -x "$RUN" ]] || log_die 2 "Không thấy $RUN"

# The apps run.sh accepts, from the list both scripts share, so a typo stops here and not mid-suite.
for app in $APPS; do
  (( ${TYPING_APPS[(Ie)$app]} )) || arg_missing "App không có trong run.sh: $app"
  same=(${(M)APPS:#$app}); (( ${#same} == 1 )) || arg_missing "App $app có hai lần trong --apps"
done

# Cases: parallel arrays, in file order.
CASE_ID=(); CASE_APPS=(); CASE_KEYS=(); CASE_EXPECT=(); CASE_WHAT=()
NL=$'\n'
while IFS=$'\t' read -r id apps keys expect what; do
  [[ -z "$id" || "$id" == '#'* ]] && continue
  [[ -n "$apps" && -n "$keys" && -n "$expect" ]] || log_die 2 "Dòng sai trong ${CASES_FILE:t}: $id (cần id, apps, keys, expect, what)"
  CASE_ID+=("$id"); CASE_APPS+=("$apps"); CASE_KEYS+=("$keys")
  CASE_EXPECT+=("${expect//\\n/$NL}"); CASE_WHAT+=("$what")
done < "$CASES_FILE"
(( ${#CASE_ID} )) || log_die 2 "${CASES_FILE:t} không có ca nào"
for c in $CASES; do
  same=(${(M)CASES:#$c}); (( ${#same} == 1 )) || arg_missing "Ca \"$c\" có hai lần trong --cases"
  (( ${CASE_ID[(Ie)$c]} )) || log_die 2 "Không có ca \"$c\" trong ${CASES_FILE:t}"
done
SELECTED=()   # indexes into CASE_*
for (( i = 1; i <= ${#CASE_ID}; i++ )); do
  (( ${#CASES} == 0 || ${CASES[(Ie)${CASE_ID[i]}]} )) && SELECTED+=($i)
done

print -r -- "Ca (${CASES_FILE:t}):"
for i in $SELECTED; do printf '  %-16s %-8s %s\n' "${CASE_ID[i]}" "${CASE_APPS[i]}" "${CASE_WHAT[i]}"; done
print -r -- "App: ${APPS[*]}"
if (( ! DRY_RUN && ! TARGETED )); then
  arg_missing "Chưa chọn đích: dùng --apps, --cases hoặc --all (trên đây là việc --all sẽ làm); không mở app, không gõ"
fi

# Every case is typed in Telex: under another typing method every cell would read as wrong text, so
# the suite stops before anything opens. Another input source (--source) is not Lynk Key's method.
TYPING_METHOD=""
if [[ -z "$SOURCE_ID" ]]; then
  TYPING_METHOD="$(typing_method)"
  if [[ "$TYPING_METHOD" != telex ]]; then
    log_error "Dừng: mọi ca gõ theo Telex, mà Lynk Key đang đặt cách gõ $TYPING_METHOD; chưa mở app nào, không gõ."
    log_hint "Đổi về Telex trong cài đặt của Lynk Key rồi chạy lại."
    log_facts "typing_method: $TYPING_METHOD" "exit: 3"
    exit 3
  fi
fi
if (( DRY_RUN )); then
  log_detail "cách gõ của Lynk Key: ${TYPING_METHOD:-không áp dụng (--source)}"
  log_done "chỉ liệt kê (--dry-run), không mở app, không gõ"
  exit 0
fi

[[ -n "$OUT" ]] || OUT="$ROOT/build/regression/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT" || log_die 2 "Không tạo được thư mục $OUT"
OUT="${OUT:A}"

# --- environment --------------------------------------------------------------------
settings_text() { # the typing settings JSON of Lynk Key, decoded
  local raw
  raw="$(plutil -extract settings raw -o - "$SETTINGS_PLIST" 2>/dev/null)" || { print -r -- "không đọc được khoá settings"; return; }
  print -r -- "$raw" | base64 -D 2>/dev/null || print -r -- "$raw"
}
settings_mtime() { typing_method_mtime; }
app_bundle_id() {
  case "$1" in
    safari) print com.apple.Safari ;; chrome|tiptap|xterm|gdocs|wordweb) print com.google.Chrome ;;
    textedit) print com.apple.TextEdit ;; notes) print com.apple.Notes ;; mail) print com.apple.mail ;;
    edge) print com.microsoft.edgemac ;; firefox) print org.mozilla.firefox ;;
    brave) print com.brave.Browser ;; vivaldi) print com.vivaldi.Vivaldi ;; zen) print app.zen-browser.zen ;;
    vscode|vscodefile|vscodeterm|vscodeswitch) print com.microsoft.VSCode ;;
    webstorm|webstormterm) print com.jetbrains.WebStorm ;; zed) print dev.zed.Zed ;;
    obsidian) print md.obsidian ;; terminal) print com.apple.Terminal ;; sublime) print com.sublimetext.4 ;;
    ghostty|ghosttyvim) print com.mitchellh.ghostty ;; xcode|xcodeswift) print com.apple.dt.Xcode ;;
    notion) print notion.id ;; telegram) print ru.keepcoder.Telegram ;;
  esac
}
app_version() { # app name of run.sh
  local id app_path v
  id="$(app_bundle_id "$1")"
  [[ -n "$id" ]] || { print -r -- "không rõ"; return; }
  app_path="$(mdfind "kMDItemCFBundleIdentifier == '$id'" 2>/dev/null | head -1)"
  [[ -n "$app_path" ]] || { print -r -- "không thấy app"; return; }
  v="$(defaults read "$app_path/Contents/Info" CFBundleShortVersionString 2>/dev/null)"
  print -r -- "${v:-không đọc được} ($app_path)"
}
# The Zed settings that decide what Return does in the cell's file: a custom keymap, vim or helix
# mode and the base keymap (restore-return, Compatibility.md 5.13). Only these keys are copied.
zed_setup() {
  local dir="$HOME/.config/zed" keys
  keys="$(grep -o -E '"(base_keymap|vim_mode|helix_mode)"[[:space:]]*:[[:space:]]*[^,}[:space:]]+' \
    "$dir/settings.json" 2>/dev/null | tr -d ' \t' | tr '\n' ' ')"
  print -r -- "file .${CLI_EDITOR_EXT:-txt}; settings: ${keys:-mặc định}; keymap.json: $([[ -s "$dir/keymap.json" ]] && print có || print không)"
}
typeset -A APP_VERSION
write_environment() {
  local dirty versions app
  dirty="$(git -C "$ROOT" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  versions="$(LYNKKEY_OUTPUT=agent "$ROOT/scripts/dev/lynkkey-version.sh" 2>/dev/null | grep -E '^(installed|process):')"
  {
    print -r -- "date: $(date '+%Y-%m-%d %H:%M:%S %z')"
    print -r -- "macos: $(sw_vers -productName) $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
    print -r -- "repo: $(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null) · $([[ "$dirty" == 0 ]] && print sạch || print "có $dirty file đổi")"
    print -r -- "$versions"
    print -r -- "settings file mtime: $(settings_mtime)"
    print -r -- "typing_method: ${TYPING_METHOD:-không áp dụng (--source)}"
    print -r -- "settings: $(settings_text)"
    print -r -- "options: apps=${APPS[*]} runs=$RUNS delay=$DELAY jitter=$JITTER word-pause=$WORD_PAUSE busy=${BUSY:-không} source=${SOURCE_ID:-Lynk Key}"
    for app in $APPS; do
      APP_VERSION[$app]="$(app_version "$app")"
      print -r -- "app $app: ${APP_VERSION[$app]}"
    done
    (( ${APPS[(Ie)tiptap]} )) && print -r -- "app tiptap: TipTap 2.26.1"
    (( ${APPS[(Ie)zed]} )) && print -r -- "app zed setup: $(zed_setup)"
  } > "$OUT/environment.txt"
  BUILD_LINE="$(print -r -- "$versions" | grep '^installed:' | head -1)"
}

# --- WebStorm -----------------------------------------------------------------------
# A WebStorm that is not running is launched once for all its cells (run.sh would launch and quit it
# per cell) and quit normally after the last one, then its settings are cleaned.
WS_USED=0; WS_LAUNCHED=0; WS_FINISHED=0; WS_LAST=0; WS_STARTED=0
for app in $APPS; do [[ $app == (webstorm|webstormterm) ]] && WS_USED=1; done
for (( i = 1; i <= ${#APPS}; i++ )); do [[ ${APPS[i]} == (webstorm|webstormterm) ]] && WS_LAST=$i; done
ws_start() {
  (( WS_USED && ! WS_STARTED )) || return 0
  WS_STARTED=1
  if ws_running; then
    log_detail "WebStorm đang chạy: giữ nguyên; thoát nó rồi chạy webstorm-cleanup.sh --yes sau lượt này"
    return 0
  fi
  log_detail "mở WebStorm một lần cho mọi ô của nó"
  open -b "$WS_BUNDLE_ID"
  WS_LAUNCHED=1
  if ! wait_until -i 1 60 ws_running; then log_warn "WebStorm chưa chạy sau 60 giây: run.sh sẽ tự mở nó"; return 0; fi
  # Fixed: the IDE shows its first window after the process is up; nothing common to poll.
  sleep 8
}
ws_finish() {
  (( WS_STARTED && ! WS_FINISHED )) || return 0
  WS_FINISHED=1
  if (( WS_LAUNCHED )); then
    osascript -e "tell application id \"$WS_BUNDLE_ID\" to quit" >/dev/null 2>&1
    if wait_until -i 0.5 40 ws_gone; then
      "$HERE/webstorm-cleanup.sh" --yes || log_warn "webstorm-cleanup.sh báo lỗi: chạy lại tay sau khi xem thông báo"
    else
      log_warn "WebStorm chưa thoát sau 40 giây (có thể đang hỏi xác nhận): thoát tay (không Force Quit), rồi chạy scripts/selftest/typing/webstorm-cleanup.sh --yes"
    fi
  elif ws_running; then
    log_warn "WebStorm vẫn chạy: thoát nó rồi chạy scripts/selftest/typing/webstorm-cleanup.sh --yes"
  fi
}

# --- TextEdit ------------------------------------------------------------------------
# A TextEdit that is not running is launched once for all its cells (run.sh would launch and quit
# it per cell) and quit after the last one, only when no document is left: the windows macOS
# restores at launch are the user's (run.sh release_textedit_app). Each cell still types into a new
# document of its own.
te_running() { pgrep -xq TextEdit; }
te_gone() { ! te_running; }
TE_USED=0; TE_LAUNCHED=0; TE_FINISHED=0; TE_LAST=0; TE_STARTED=0
for (( i = 1; i <= ${#APPS}; i++ )); do [[ ${APPS[i]} == textedit ]] && { TE_USED=1; TE_LAST=$i; }; done
te_start() {
  (( TE_USED && ! TE_STARTED )) || return 0
  TE_STARTED=1
  te_running && return 0
  log_detail "mở TextEdit một lần cho mọi ô của nó"
  # `launch`, as run.sh does: no Untitled document and no Open panel.
  osascript -e 'tell application "TextEdit" to launch' >/dev/null 2>&1
  TE_LAUNCHED=1
  wait_until -i 0.3 15 te_running || log_warn "TextEdit chưa chạy sau 15 giây: run.sh sẽ tự mở nó"
}
te_finish() {
  (( TE_STARTED && ! TE_FINISHED )) || return 0
  TE_FINISHED=1
  (( TE_LAUNCHED )) && te_running || return 0
  local n; n="$(osascript -e 'tell application "TextEdit" to count documents' 2>/dev/null)"
  if [[ "$n" != 0 ]]; then
    log_detail "TextEdit để chạy: còn ${n:-?} tài liệu không phải của lượt này"
    return 0
  fi
  osascript -e 'tell application "TextEdit" to quit' >/dev/null 2>&1
  wait_until -i 0.3 10 te_gone || log_warn "TextEdit chưa thoát sau 10 giây: thoát tay (không Force Quit)"
}

# The input method's log for every cell: one stream for the suite, read by each run.sh call.
LOG_STREAM_FILE=""; LOG_STREAM_PID=""
stop_log_stream() {
  [[ -n "$LOG_STREAM_PID" ]] && kill -TERM "$LOG_STREAM_PID" 2>/dev/null
  [[ -n "$LOG_STREAM_FILE" ]] && rm -f "$LOG_STREAM_FILE.pid"
  LOG_STREAM_PID=""
}
trap 'te_finish; ws_finish; stop_log_stream' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# --- the cells ----------------------------------------------------------------------
typeset -A CELL_N CELL_PASS CELL_WRONG CELL_NONE CELL_SKIP
PASS=0; WRONG=0; NO_RESULT=0; SKIPPED=0; SYSTEM_CORRECTED=0
WRONG_LINES=(); STOPPED_NOT_RUN=0; NOT_RUN_WHY=""; STOPPED_LEFT=0; LEFT_LINES=()
CELLS_TSV="$OUT/cells.tsv"
print -r -- "app	case	run	start	exit	result" > "$CELLS_TSV"

case_applies() { # index app → status 0 when the case is typed into the app
  local list="${CASE_APPS[$1]}"
  [[ "$list" == all ]] || (( ${${(s:,:)list}[(Ie)$2]} ))
}
shown() { local t="${1%%[[:space:]]#}"; print -r -- "${t//$'\n'/\\n}"; }
rerun_command() { # index app
  local i=$1 cmd="scripts/selftest/typing/run.sh --delay $DELAY --jitter $JITTER --word-pause $WORD_PAUSE"
  [[ -n "$BUSY" ]] && cmd+=" --busy $BUSY"
  [[ -n "$SOURCE_ID" ]] && cmd+=" --source $SOURCE_ID"
  cmd+=" --keys ${(qq)CASE_KEYS[i]} --expect ${(q+)CASE_EXPECT[i]} --apps $2"
  print -r -- "$cmd"
}

run_cell() { # index app run → sets CELL_RESULT: pass|wrong|none|stopped|notrun
  local i=$1 app=$2 n=$3 dir st got
  local -a args
  dir="$OUT/$app/${CASE_ID[i]}-$n"
  mkdir -p "$dir"
  args=(--delay "$DELAY" --jitter "$JITTER" --word-pause "$WORD_PAUSE" --out "$dir" --keys "${CASE_KEYS[i]}" --expect "${CASE_EXPECT[i]}")
  [[ -n "$BUSY" ]] && args+=(--busy "$BUSY")
  [[ -n "$LOG_STREAM_PID" ]] && args+=(--log-stream "$LOG_STREAM_FILE")
  [[ -n "$SOURCE_ID" ]] && args+=(--source "$SOURCE_ID")
  CELL_START="$(date '+%H:%M:%S')"
  "$RUN" "${args[@]}" --apps "$app" > "$dir/run.log" 2>&1
  st=$?
  CELL_EXIT=$st
  case $st in
    0) CELL_RESULT=pass ;;
    1) CELL_RESULT=wrong ;;
    4|5) CELL_RESULT=none ;;
    3) CELL_RESULT=stopped ;;
    6) CELL_RESULT=left ;;
    *) CELL_RESULT=notrun ;;
  esac
  CELL_TEXT=""
  [[ -r "$dir/$app.txt" ]] && CELL_TEXT="$(<"$dir/$app.txt")"
  CELL_SYSTEM_CORRECTION="$(sed -n 's/^system_correction: //p' "$dir/$app.status" 2>/dev/null)"
}

write_environment
SETTINGS_BEFORE="$(settings_text)|$(settings_mtime)"
log_step "Hồi quy gõ: ${#SELECTED} ca × ${#APPS} app × $RUNS lượt (${APPS[*]})"
log_detail "nhịp gõ: nghỉ $DELAY ms ±$JITTER, sau mỗi dấu cách thêm $WORD_PAUSE ms${BUSY:+; trang bận $BUSY}${SOURCE_ID:+; nguồn đối chứng $SOURCE_ID}"
log_detail "bằng chứng: $OUT"

IM_BUNDLE="$HOME/Library/Input Methods/LynkKeyInputMethod.app"
IM_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$IM_BUNDLE/Contents/Info.plist" 2>/dev/null)"
if [[ -n "$IM_ID" ]]; then
  LOG_STREAM_FILE="$OUT/input-method.log"
  if typing_log_stream_start "$LOG_STREAM_FILE" "$IM_ID"; then
    LOG_STREAM_PID=$TYPING_LOG_STREAM_PID
    print -r -- "$LOG_STREAM_PID" > "$LOG_STREAM_FILE.pid"
  else
    log_warn "Không mở được log stream của bộ gõ: mỗi ô của run.sh tự mở một stream"
  fi
fi

# --- ledger (regression-ledger.sh) -----------------------------------------------------
LEDGER_FILE="$ROOT/build/regression/ledger.tsv"
BUILD_COMMIT="$(bundle_commit "$IM_BUNDLE")"
BUILD_CONFIG="$(bundle_config "$IM_BUNDLE")"
LEDGER_ON=0
if [[ -z "$SOURCE_ID" && "$BUILD_COMMIT" =~ ^[0-9a-f]{7,40}$ ]]; then
  LEDGER_ON=1
  mkdir -p "${LEDGER_FILE:h}"
elif [[ -z "$SOURCE_ID" ]]; then
  log_warn "Bộ gõ đã cài là bản ${BUILD_COMMIT:-không rõ commit}: không so được mã sản phẩm, không ghi sổ$( (( CHANGED_ONLY )) && print -r -- ", --changed gõ mọi ô")"
fi
# The text settings of macOS that change typed text, and the input sources it offers.
system_text_settings() {
  local k
  for k in NSAutomaticSpellingCorrectionEnabled NSAutomaticCapitalizationEnabled NSAutomaticPeriodSubstitutionEnabled \
    NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled NSAutomaticTextCompletionEnabled; do
    print -r -- "$k=$(defaults read -g "$k" 2>/dev/null)"
  done
  defaults read com.apple.HIToolbox AppleEnabledInputSources 2>/dev/null
}
KEY_BASE=("$(sw_vers -buildVersion)" "$(sysctl -n machdep.cpu.brand_string)" "$(settings_text)" "$(system_text_settings)"
  "delay=$DELAY jitter=$JITTER word-pause=$WORD_PAUSE busy=$BUSY")
typeset -A CELL_KEY CELL_SAME
UNCHANGED=0
cell_is_typed() { # index app → status 0 when the case applies to the app and run.sh takes its keys there
  case_applies $1 $2 || return 1
  [[ "${CASE_KEYS[$1]}" != *(↩|'{return}')* ]] || (( ${RETURN_APPS[(Ie)$2]} ))
}
if (( LEDGER_ON )); then
  for app in $APPS; do
    app_env="${APP_VERSION[$app]%% \(*}"
    [[ $app == zed ]] && app_env+=" · $(zed_setup)"
    for i in $SELECTED; do
      cell_is_typed $i $app || continue
      cell="$app|${CASE_ID[i]}"
      CELL_KEY[$cell]="$(regression_ledger_key "${KEY_BASE[@]}" "$app" "$app_env" "${CASE_ID[i]}" "${CASE_KEYS[i]}" "${CASE_EXPECT[i]}")"
      if (( CHANGED_ONLY )) && same="$(regression_ledger_unchanged "$LEDGER_FILE" "$BUILD_COMMIT" "${CELL_KEY[$cell]}")"; then
        CELL_SAME[$cell]="$same"
      fi
    done
  done
fi
app_has_cells() { # app → status 0 when one of its cells is typed in this run
  local i
  for i in $SELECTED; do
    cell_is_typed $i $1 && [[ -z "${CELL_SAME[$1|${CASE_ID[i]}]:-}" ]] && return 0
  done
  return 1
}
ledger_record() { # index app run
  (( LEDGER_ON )) || return 0
  local result=$CELL_RESULT
  [[ $result == (pass|wrong) ]] || result=none
  regression_ledger_append "$LEDGER_FILE" "$(date '+%Y-%m-%d %H:%M:%S')" "$result" "$BUILD_COMMIT" "$BUILD_CONFIG" \
    "${CELL_KEY[$2|${CASE_ID[$1]}]:-}" "$2" "${CASE_ID[$1]}" "${${OUT}#$ROOT/}/$2/${CASE_ID[$1]}-$3"
}

APP_INDEX=0
for app in $APPS; do
  (( APP_INDEX++ ))
  (( STOPPED_NOT_RUN || STOPPED_LEFT )) && break
  if [[ -n "$BUSY" ]] && (( ! ${BUSY_APPS[(Ie)$app]} )); then
    log_detail "$app: bỏ qua, --busy chỉ dùng với ${BUSY_APPS[*]}"
    for i in $SELECTED; do CELL_SKIP["$app|${CASE_ID[i]}"]=1; (( SKIPPED++ )); done
    continue
  fi
  if app_has_cells $app; then
    [[ $app == (webstorm|webstormterm) ]] && ws_start
    [[ $app == textedit ]] && te_start
  fi
  for i in $SELECTED; do
    id="${CASE_ID[i]}"; key="$app|$id"
    if ! case_applies $i $app; then
      CELL_SKIP[$key]=1; (( SKIPPED++ ))
      print -r -- "– $app  $id  (không áp dụng cho app này)"
      continue
    fi
    if [[ "${CASE_KEYS[i]}" == *(↩|'{return}')* ]] && ! (( ${RETURN_APPS[(Ie)$app]} )); then
      CELL_SKIP[$key]=1; (( SKIPPED++ ))
      print -r -- "– $app  $id  (run.sh không nhận ↩ ở app này)"
      continue
    fi
    if [[ -n "${CELL_SAME[$key]:-}" ]]; then
      (( UNCHANGED++ ))
      print -r -- "= $app  $id  (đạt ở ${CELL_SAME[$key]%% *} lúc ${CELL_SAME[$key]#* }; mã sản phẩm và điều kiện không đổi)"
      continue
    fi
    for (( n = 1; n <= RUNS; n++ )); do
      run_cell $i $app $n
      CELL_N[$key]=$(( ${CELL_N[$key]:-0} + 1 ))
      print -r -- "$app	$id	$n	$CELL_START	$CELL_EXIT	$CELL_RESULT" >> "$CELLS_TSV"
      ledger_record $i $app $n
      case $CELL_RESULT in
        pass)
          CELL_PASS[$key]=$(( ${CELL_PASS[$key]:-0} + 1 )); (( PASS++ ))
          if [[ -n "$CELL_SYSTEM_CORRECTION" ]]; then
            (( SYSTEM_CORRECTED++ ))
            print -r -- "✓ $app  $id  #$n  $CELL_START  macOS tự sửa: $CELL_SYSTEM_CORRECTION"
          else
            print -r -- "✓ $app  $id  #$n  $CELL_START"
          fi ;;
        wrong)
          CELL_WRONG[$key]=$(( ${CELL_WRONG[$key]:-0} + 1 )); (( WRONG++ ))
          print -r -- "✗ $app  $id  #$n  $CELL_START  đọc lại: \"$(shown "$CELL_TEXT")\"  mong đợi: \"$(shown "${CASE_EXPECT[i]}")\""
          WRONG_LINES+=("$app $id #$n: $(rerun_command $i $app)") ;;
        none|stopped)
          CELL_NONE[$key]=$(( ${CELL_NONE[$key]:-0} + 1 )); (( NO_RESULT++ ))
          print -r -- "– $app  $id  #$n  $CELL_START  không có kết quả (run.sh thoát $CELL_EXIT; xem $OUT/$app/$id-$n/run.log)" ;;
        left)
          CELL_NONE[$key]=$(( ${CELL_NONE[$key]:-0} + 1 )); (( NO_RESULT++ ))
          STOPPED_LEFT=1
          LEFT_LINES=("${(@f)$(<"$OUT/$app/$id-$n/left.txt")}")
          print -r -- "– $app  $id  #$n  $CELL_START  chưa dọn xong: ${(j:; :)LEFT_LINES}"
          break ;;
        notrun)
          CELL_NONE[$key]=$(( ${CELL_NONE[$key]:-0} + 1 )); (( NO_RESULT++ ))
          STOPPED_NOT_RUN=1
          [[ -s "$OUT/$app/$id-$n/left.txt" ]] && LEFT_LINES=("${(@f)$(<"$OUT/$app/$id-$n/left.txt")}")
          if (( CELL_EXIT >= 128 )); then NOT_RUN_WHY="bị ngắt giữa $app/$id (run.sh thoát $CELL_EXIT)"; else NOT_RUN_WHY="run.sh không chạy được $app/$id (thoát $CELL_EXIT, xem $OUT/$app/$id-$n/run.log)"; fi
          print -r -- "– $app  $id  #$n  $CELL_START  chưa chạy: $NOT_RUN_WHY"
          break ;;
      esac
    done
    (( STOPPED_NOT_RUN || STOPPED_LEFT )) && break
  done
  (( APP_INDEX == WS_LAST )) && ws_finish
  (( APP_INDEX == TE_LAST )) && te_finish
done
te_finish
ws_finish
stop_log_stream

# --- report -------------------------------------------------------------------------
SETTINGS_AFTER="$(settings_text)|$(settings_mtime)"
if [[ "$SETTINGS_AFTER" != "$SETTINGS_BEFORE" ]]; then
  log_warn "Cài đặt gõ của Lynk Key đã đổi trong lượt chạy (settings hoặc giờ ghi file): kết quả có thể lẫn hai chế độ gõ"
  print -r -- "settings after: ĐÃ ĐỔI: $(settings_text) · mtime $(settings_mtime)" >> "$OUT/environment.txt"
else
  print -r -- "settings after: không đổi" >> "$OUT/environment.txt"
fi

cell_text() { # app case
  local key="$1|$2" n=${CELL_N[$1|$2]:-0} s
  if (( ${CELL_SKIP[$key]:-0} )); then print -r -- "skip"; return; fi
  if [[ -n "${CELL_SAME[$key]:-}" ]]; then print -r -- "="; return; fi
  (( n )) || { print -r -- "·"; return; }
  s="${CELL_PASS[$key]:-0}/$n"
  (( ${CELL_WRONG[$key]:-0} )) && s+="✗"
  (( ${CELL_NONE[$key]:-0} )) && s+="–"
  print -r -- "$s"
}
print -r -- ""
print -r -- "Ma trận (đạt/số lượt; ✗ có ô sai, – có ô không có kết quả, skip không áp dụng, = đã đạt trên cùng mã sản phẩm và điều kiện, · chưa chạy):"
printf "%16s" ""
for app in $APPS; do print -rn -- "${(r:12:)app}"; done
printf '\n'
for i in $SELECTED; do
  print -rn -- "${(r:16:)${CASE_ID[i]}}"
  for app in $APPS; do print -rn -- "${(r:12:)$(cell_text $app ${CASE_ID[i]})}"; done
  printf '\n'
done
print -r -- ""

LEVEL="tích hợp trên app thật"
[[ -z "$BUSY" ]] || LEVEL+=" · trang bận $BUSY"
log_facts "typing_method: ${TYPING_METHOD:-không áp dụng (--source)}" "evidence: $OUT" "pass: $PASS" "pass_system_correction: $SYSTEM_CORRECTED" "wrong: $WRONG" "no_result: $NO_RESULT" "skipped: $SKIPPED" "unchanged: $UNCHANGED" "ledger: $( (( LEDGER_ON )) && print -r -- "$LEDGER_FILE" || print -r -- "không ghi")" \
  ${LEFT_LINES[@]/#/left: } "level: $LEVEL" "${BUILD_LINE:-installed: không đọc được}" "environment: $OUT/environment.txt" "$WRONG_LINES[@]"
if (( ! ${LYNKKEY_LOG_AGENT:-0} )); then
  for l in $WRONG_LINES; do log_detail "chạy lại ô sai: $l"; done
fi

if (( STOPPED_LEFT )); then
  for l in $LEFT_LINES; do log_error "Chưa dọn được: $l"; done
  log_error "Dừng: một ô chưa dọn xong thứ nó đã tạo (mã thoát 6); các ô sau không chạy"
  log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả; chưa dọn xong"
  exit 6
elif (( STOPPED_NOT_RUN )); then
  for l in $LEFT_LINES; do log_error "Chưa dọn được: $l"; done
  log_error "Không chạy được: $NOT_RUN_WHY (mã thoát 2)"
  log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả; dừng giữa chừng"
  exit 2
elif (( WRONG )); then
  log_error "Có ô sai (mã thoát 1)"
  log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
  exit 1
elif (( NO_RESULT )); then
  log_warn "Không ô nào sai nhưng $NO_RESULT ô không có kết quả (mã thoát 5)"
  log_done "$PASS đạt, $WRONG sai, $NO_RESULT không có kết quả"
  exit 5
fi
if (( PASS == 0 && UNCHANGED )); then
  log_ok "Không ô nào cần gõ lại: $UNCHANGED ô đã đạt trên cùng mã sản phẩm và điều kiện"
else
  log_ok "Mọi ô đạt"
fi
log_done "$PASS ô đạt$( (( UNCHANGED )) && print -r -- ", $UNCHANGED ô không đổi")"
exit 0
