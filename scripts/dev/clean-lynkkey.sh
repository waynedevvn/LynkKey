#!/bin/zsh
# Removes every trace of Lynk Key from this user account.
# Side effects: builds; with --yes also: kills processes, deletes data, changes user settings, changes input source
# It lets an install test start from a machine that never had Lynk Key.
#
# Usage: scripts/dev/clean-lynkkey.sh --yes | --dry-run [--list]
#   (no arguments)  the same list as --dry-run, then exit 2: a bare run never removes anything
#   --dry-run       list what would be removed; changes nothing
#   --list          like --dry-run, one line per path even in a terminal (the live view counts
#                   paths per group); alone it implies --dry-run
#   --yes           remove what it can of the list
#   -h, --help      print this text
# --yes excludes --dry-run and --list.
#
# Covers the bundle IDs of Lynk Key (com.waynedevvn.lynkkey…) and of the placeholder
# (com.example.lynkkey…), for both prefixes alike:
#   - running Lynk Key / input method processes (LynkKey.app is asked to quit if it is running, then the
#     processes are ended);
#   - /Applications/LynkKey.app and ~/Library/Input Methods/LynkKeyInputMethod.app, moved to the Trash with
#     /usr/bin/trash so they can be taken back. If that fails, the script prints the path and says
#     to drag it to the Trash yourself: it never deletes a bundle;
#   - sandbox containers, App Group containers, preference files, saved state, caches, HTTP
#     storages, Application Support, Logs, and the test preference files
#     (lynkkey.snapshot-settings.plist, lynkkey.tests.*.plist);
#   - Lynk Key's entries in the input source preferences. Only entries whose Bundle ID is Lynk Key's count;
#     every other input source stays:
#       com.apple.HIToolbox › AppleEnabledInputSources / AppleInputSourceHistory: removed with
#         `defaults import`, after the whole domain is exported to a backup file under the temp
#         directory (its path is printed); the entries are counted and filtered by
#         scripts/lib/InputSource.swift (`count`, `drop`), built into build/tools/ on the first run;
#       com.apple.inputsources › AppleEnabledThirdPartyInputSources (where macOS keeps enabled
#         third-party sources): only reported. Only macOS's input source service can write it
#         (System Policy denies `defaults import`, which still exits 0); remove Lynk Key with "–" in
#         System Settings › Keyboard › "All Input Sources" before --yes.
#   - System Settings' input source cache (com.apple.IntlDataCache.le* in
#     com.apple.Keyboard-Settings.extension of the user cache folder), deleted after the bundles are
#     gone, as the app's "Gỡ cài đặt" does (D16): otherwise "+" keeps a row without a name until a
#     logout (docs/internal/research/InputMethodInstall.md section 5.1). System Settings rebuilds
#     it; other apps' caches stay; the next "Bật Lynk Key" clears them before it registers Lynk Key (D37);
#   - LaunchServices registrations of any LynkKey.app / LynkKeyInputMethod.app copy;
#   - the global debug defaults keys LynkKeyPerfLog and LynkKeyDebugForceUnderline.
#
# Exit status: 0 done; 1 --yes could not remove something (the lines say what and how); 2 a bad call,
# a bare run included. The script
# reads back and never claims a removal it could not see. Run --yes yourself: it changes input source
# settings and deletes app data, which the assistant does not do on its own.
#
# Output: one phase per group of what is there (scripts/README.md, "Đầu ra", "Bảng các bước"),
# then, with --yes, one phase per removal step. The live view gives each group one row with its
# count; plain output lists every path.
set -uo pipefail
setopt null_glob
source "${0:A:h:h}/lib/log.sh"
source "${0:A:h:h}/lib/wait.sh"
source "${0:A:h:h}/lib/swift-tool.sh"
source "${0:A:h:h}/lib/args.sh"

DO=0 DRY=0 LISTED=0
while (( $# )); do
  case $1 in
    --yes)     (( LISTED )) && arg_conflict --yes --list; (( DRY )) && arg_conflict --yes --dry-run; DO=1; shift ;;
    --dry-run) (( DO )) && arg_conflict --yes --dry-run; DRY=1; shift ;;
    --list)    (( DO )) && arg_conflict --yes --list; LISTED=1; LYNKKEY_LOG_LIVE=0 LYNKKEY_LOG_AGENT=0; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
BARE=$(( ! DO && ! DRY && ! LISTED ))

# A boundary after "lynkkey": com.waynedevvn.lynkkey and com.waynedevvn.lynkkey.* but not ….daufoo.
ID_PATTERN='^com\.(waynedevvn|example)\.lynkkey(\.|$)'
# Same boundary for the process list: the line must end with the executable path.
PROC_PATTERN='LynkKey\.app/Contents/MacOS/LynkKey$|LynkKeyInputMethod\.app/Contents/MacOS/LynkKeyInputMethod$'
LIB="$HOME/Library"
ROOT=${0:A:h:h:h}
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
found=0
unremoved=0
removed=0
note() { found=1; (( LYNKKEY_LOG_LIVE )) || log_detail "$1"; }
# Something --yes could not remove: say so, and make the exit status non-zero.
notremoved() { log_error "$1"; (( unremoved++ )) }
# How to finish by hand what --yes could not do ("WHY|COMMAND", log_todo), each command once.
manual=()
typeset -A manual_seen
by_hand() { # command why
  [[ -n ${manual_seen[$1]-} ]] && return 0
  manual_seen[$1]=1
  manual+=("$2|$1")
}
# Something --yes removed: one line in plain output, a count in the live view.
did() { (( removed++ )); (( LYNKKEY_LOG_LIVE )) || log_detail "$1"; }

# A path for a command line the user pastes: under the home folder as ~/"…", so it stays short
# and still expands.
finder_path() { # path
  if [[ $1 == $HOME/* ]]; then print -r -- "~/\"${1#$HOME/}\""; else print -r -- "\"$1\""; fi
}

# A group of what is there ends with its count, what it holds and what --yes does with it.
group_end() { # count summary action
  if (( $1 && LYNKKEY_LOG_AGENT )); then
    log_phase_info "$1 · $2 → $3"   # the paths: --list
  elif (( $1 && ! LYNKKEY_LOG_LIVE )); then
    log_phase_info ""   # plain output already lists every path
  elif (( $1 )); then
    log_phase_info "$(printf '%3d' $1)  $2" "→ $3"
  else
    log_phase_skip "không có"
  fi
}
# Where LaunchServices copies are: grouped, so 100 build folders read as one line.
where_registered() {
  local r in_repo=0 temp=0 xcode=0 other=0 parts=()
  for r in "$@"; do
    case $r in
      $ROOT/*) (( in_repo++ )) ;;
      /private/tmp/*|/tmp/*|/private/var/folders/*) (( temp++ )) ;;
      $LIB/Developer/Xcode/DerivedData/*) (( xcode++ )) ;;
      *) (( other++ )) ;;
    esac
  done
  (( in_repo )) && parts+=("$in_repo trong repo")
  (( temp )) && parts+=("$temp thư mục tạm")
  (( xcode )) && parts+=("$xcode DerivedData của Xcode")
  (( other )) && parts+=("$other nơi khác")
  print -r -- "${(j: · :)parts}"
}

GROUPS=("Tiến trình" "Ứng dụng" "Dữ liệu app" "Nguồn đầu vào" "LaunchServices" "Khoá defaults")
if (( DO )); then
  log_plan $GROUPS "Dừng" "Bỏ đăng ký" "Vào Thùng rác" "Xoá bộ đệm" "Xoá dữ liệu" "Bỏ mục nguồn" "Xoá khoá"
  log_title "gỡ sạch" "--yes · xoá những gì xoá được"
else
  log_plan $GROUPS
  log_title "gỡ sạch" "xem trước · chưa xoá gì"
fi

# --- what is there -----------------------------------------------------------------

log_phase "Tiến trình"
procs=(${(f)"$(pgrep -fl "$PROC_PATTERN" 2>/dev/null)"})
for p in $procs; do note "$p"; done
proc_names=()
for p in $procs; do proc_names+=("${${p#* }:t} (pid ${p%% *})"); done
group_end ${#procs} "${(j: · :)proc_names}" "dừng"

log_phase "Ứng dụng"
bundles=()
trashed_names=()
for b in /Applications/LynkKey.app "$LIB/Input Methods/LynkKeyInputMethod.app"; do
  [[ -e "$b" ]] && { bundles+=("$b"); note "$b"; }
done
group_end ${#bundles} "${(j: · :)${bundles[@]/#$HOME/~}}" "Thùng rác"

log_phase "Dữ liệu app"
data=()
for d in "$LIB"/Containers/com.{waynedevvn,example}.lynkkey{,.*} \
         "$LIB/Group Containers/"*{waynedevvn,example}.lynkkey{,.*} \
         "$LIB"/Preferences/com.{waynedevvn,example}.lynkkey{,.*}.plist \
         "$LIB/Saved Application State/"com.{waynedevvn,example}.lynkkey{,.*} \
         "$LIB"/Caches/com.{waynedevvn,example}.lynkkey{,.*} \
         "$LIB"/HTTPStorages/com.{waynedevvn,example}.lynkkey{,.*} \
         "$LIB/Application Support/"com.{waynedevvn,example}.lynkkey{,.*} \
         "$LIB"/Logs/com.{waynedevvn,example}.lynkkey{,.*} \
         "$LIB"/Preferences/lynkkey.snapshot-settings.plist "$LIB"/Preferences/lynkkey.tests.*.plist; do
  # A word without wildcard characters (e.g. the brace expansion's exact name) stays in
  # the list even when nothing is there: keep what exists.
  [[ -e $d || -L $d ]] || continue
  data+=("$d"); note "${d#$HOME/}"
done
data_kinds=(${(u)${${data#$LIB/}%%/*}})   # Containers, Preferences, …
group_end ${#data} "${(j: · :)data_kinds}" "xoá"

# Input source preferences: count Lynk Key's entries per array, without changing anything.
INPUT_SOURCE=$(lynkkey_swift_tool input-source "${0:A:h:h}/lib/InputSource.swift") || exit 1
inputsource_entries() { # domain key
  defaults export "$1" - 2>/dev/null | "$INPUT_SOURCE" count "$2" "$ID_PATTERN"
}
listed_input_methods() {
  defaults export com.apple.inputsources - 2>/dev/null | plutil -convert json -o - - 2>/dev/null \
    | jq --arg id "$ID_PATTERN" '[.AppleEnabledThirdPartyInputSources[]?
        | select((."Bundle ID" // "" | test($id)) and ."Input Mode" == null)] | length'
}
log_phase "Nguồn đầu vào"
prefs=()
pref_parts=()
pref_count=0
for spec in "com.apple.inputsources AppleEnabledThirdPartyInputSources" \
            "com.apple.HIToolbox AppleEnabledInputSources" \
            "com.apple.HIToolbox AppleInputSourceHistory"; do
  n=$(inputsource_entries ${=spec})
  # Modes without their input method are entries that "–" left behind: System Settings does not
  # show them and nobody can remove them, so there is nothing to wait for (D16).
  if [[ $spec == com.apple.inputsources* && $n != 0 && $(listed_input_methods) == 0 ]]; then
    note "com.apple.inputsources: $n mục ẩn, macOS đã tắt và không cho xoá"
    continue
  fi
  if [[ -n $n && $n != 0 ]]; then
    prefs+=("$spec"); note "${spec/ / › }: $n mục của Lynk Key"
    pref_parts+=("${${spec%% *}#com.apple.} $n")
    (( pref_count += n ))
  fi
done
inputsources_left=(${(M)prefs:#com.apple.inputsources *})
# System Settings' input source cache: not a trace of Lynk Key by itself (it is always there),
# deleted by --yes after the bundles so that "+" forgets Lynk Key.
SETTINGS_CACHE="$(getconf DARWIN_USER_CACHE_DIR)com.apple.Keyboard-Settings.extension"
settings_cache=("$SETTINGS_CACHE"/com.apple.IntlDataCache.le*)
(( LYNKKEY_LOG_LIVE )) || log_detail "bộ đệm của System Settings: ${#settings_cache} file (--yes xoá, System Settings dựng lại)"
(( ${#settings_cache} )) && pref_parts+=("bộ đệm System Settings ${#settings_cache} file")
selected=0
n=$(inputsource_entries com.apple.HIToolbox AppleSelectedInputSources)
[[ -n $n && $n != 0 ]] && selected=1
(( selected )) && note "Lynk Key đang là nguồn được chọn: chuyển sang bàn phím khác trước (menu nguồn đầu vào)."
group_end $pref_count "${(j: · :)pref_parts}" "bỏ mục"

log_phase "LaunchServices"
registered=(${(f)"$("$LSREGISTER" -dump 2>/dev/null | grep -E '^path: .*/(LynkKey|LynkKeyInputMethod)\.app \(0x' | sed -E 's/^path: +//; s/ \(0x[0-9a-f]+\)$//')"})
for r in $registered; do note "$r"; done
group_end ${#registered} "$(where_registered $registered)" "bỏ đăng ký"

log_phase "Khoá defaults"
keys=()
for k in LynkKeyPerfLog LynkKeyDebugForceUnderline; do
  defaults read -g "$k" >/dev/null 2>&1 && { keys+=("$k"); note "-g $k"; }
done
group_end ${#keys} "${(j: · :)keys}" "xoá"

if (( ! found )); then
  log_receipt "Không còn gì của Lynk Key" "ok|Không còn gì của Lynk Key trên tài khoản này"
  exit 0
fi

# What the maintainer does before --yes can remove everything ("WHY|WHERE OR COMMAND", log_todo).
before_yes=()
(( selected )) && before_yes+=("Lynk Key đang là nguồn được chọn: chuyển sang bàn phím khác|menu nguồn đầu vào trên thanh menu")
(( ${#inputsources_left} )) && before_yes+=("Mục của Lynk Key trong com.apple.inputsources (macOS không cho script xoá): mở chỗ dưới đây, chọn dòng của Lynk Key, bấm \"–\", bấm Done|System Settings › Keyboard › (danh sách nguồn đầu vào, \"All Input Sources\")")

if (( ! DO )); then
  log_receipt "Chưa xoá gì" "info|Xem từng đường dẫn: scripts/dev/clean-lynkkey.sh --list"
  if (( ${#before_yes} )); then
    log_todo "Trước khi chạy --yes · ${#before_yes} việc của bạn" $before_yes \
      "Rồi xoá những gì xoá được|scripts/dev/clean-lynkkey.sh --yes"
  else
    log_todo "Tiếp" "Xoá những gì xoá được|scripts/dev/clean-lynkkey.sh --yes"
  fi
  log_facts "found: ${#procs} tiến trình, ${#bundles} bundle, ${#data} mục dữ liệu, $pref_count mục nguồn đầu vào, ${#registered} đăng ký LaunchServices, ${#keys} khoá" \
    "before_yes: ${#before_yes} việc của người bảo trì" "remove: scripts/dev/clean-lynkkey.sh --yes (chỉ người bảo trì chạy)"
  (( BARE )) && { log_hint "Chạy không tham số chỉ xem trước: thêm --dry-run để xem mà không báo lỗi, --yes để xoá."; log_done "Chưa xoá gì"; exit 2; }
  log_done "Chưa xoá gì"
  exit 0
fi
if (( selected )); then
  log_error "Lynk Key đang được chọn"
  log_hint "Chuyển sang bàn phím khác rồi chạy lại."
  exit 1
fi
# Order matters: once the bundle is gone System Settings no longer lists Lynk Key, so its
# entries in com.apple.inputsources can no longer be removed with "–" and stay behind
# (D16). Stop before touching anything while those entries exist and the
# bundle is still installed.
if (( ${#inputsources_left} )) && (( ${#bundles} )); then
  log_error "Lynk Key còn trong danh sách nguồn đầu vào đang bật. Chưa xoá gì."
  log_hint "Bỏ nó trước, rồi chạy lại:" \
    "System Settings › Keyboard › (danh sách nguồn đầu vào, \"All Input Sources\"): chọn dòng của Lynk Key, bấm \"–\", bấm Done." \
    "Xoá bộ gõ trước thì System Settings không còn hiện Lynk Key để bỏ."
  exit 1
fi

# --- remove --------------------------------------------------------------------------
# Each step ends with how many it removed; what it could not remove is printed as it happens.
step_end() { # removed-before-step what
  local n=$(( removed - $1 ))
  local -i left=$(( unremoved - step_unremoved ))
  if (( n == 0 && left == 0 )); then
    log_phase_skip "không có"
  elif (( left )); then
    log_phase_warn "$n $2, $left KHÔNG được"
  else
    log_phase_ok "$n $2"
  fi
}

log_phase "Dừng"
before=$removed step_unremoved=$unremoved
no_lynkkey_process() { ! pgrep -f "$PROC_PATTERN" >/dev/null 2>&1; }
if (( ${#procs} )); then
  # Ask LynkKey.app to quit only if it is running: `tell application` would launch it.
  for id in com.waynedevvn.lynkkey com.example.lynkkey; do
    if [[ -n $(lsappinfo find "bundleid=$id" 2>/dev/null) ]]; then
      osascript -e "tell application id \"$id\" to quit" >/dev/null 2>&1
    fi
  done
  # Give the normal quit up to 3 s, then stop what is left and wait for it to go.
  wait_until 3 no_lynkkey_process
  pkill -f 'LynkKey\.app/Contents/MacOS/LynkKey$' 2>/dev/null
  pkill -f 'LynkKeyInputMethod\.app/Contents/MacOS/LynkKeyInputMethod$' 2>/dev/null
  wait_until 2 no_lynkkey_process
  still=(${(f)"$(pgrep -fl "$PROC_PATTERN" 2>/dev/null)"})
  for p in $still; do
    notremoved "KHÔNG dừng được tiến trình: $p"
    by_hand "kill ${p%% *}" "Tiến trình ${${p#* }:t} chưa dừng"
  done
  (( removed += ${#procs} - ${#still} ))
fi
step_end $before "tiến trình đã dừng"

# Unregister before the bundles move: LaunchServices follows a bundle into the Trash and
# keeps it registered there, so unregistering the old path afterwards misses it.
log_phase "Bỏ đăng ký"
before=$removed step_unremoved=$unremoved
i=0
for r in $registered; do
  log_phase_status "$(( ++i ))/${#registered} · ${r:t}"
  "$LSREGISTER" -u "$r" >/dev/null 2>&1 && did "bỏ đăng ký: $r"
done
step_end $before "bản đã bỏ đăng ký"

log_phase "Vào Thùng rác"
before=$removed step_unremoved=$unremoved
for b in $bundles; do
  if /usr/bin/trash -s "$b" >/dev/null 2>&1; then
    did "vào Thùng rác: $b"
    trashed_names+=("${b:t}")
  else
    # Never `rm -rf` a bundle: the user can take it back from the Trash, not from here.
    notremoved "KHÔNG chuyển được vào Thùng rác: $b"
    by_hand "open -R $(finder_path "$b")" "${b:t} chưa vào Thùng rác được: lệnh dưới mở Finder ở đúng mục, rồi bấm ⌘⌫"
  fi
done
# A bundle that was never registered gets registered once it lands in the Trash:
# unregister every copy there too. These do not count as bundles moved.
trashed_registered() { "$LSREGISTER" -dump 2>/dev/null | grep -qE "^path: +$HOME/\.Trash/.*(LynkKey|LynkKeyInputMethod)\.app \(0x"; }
if (( ${#bundles} )); then
  # LaunchServices registers a bundle in the Trash shortly after the move; wait for that
  # (at most 3 s; nothing to unregister if it never happens).
  log_phase_status "bỏ đăng ký các bản trong Thùng rác"
  wait_until -i 0.5 3 trashed_registered
  trashed=(${(f)"$("$LSREGISTER" -dump 2>/dev/null | grep -E "^path: +$HOME/\.Trash/.*(LynkKey|LynkKeyInputMethod)\.app \(0x" | sed -E 's/^path: +//; s/ \(0x[0-9a-f]+\)$//')"})
  for r in $trashed; do
    "$LSREGISTER" -u "$r" >/dev/null 2>&1 && { (( LYNKKEY_LOG_LIVE )) || log_detail "bỏ đăng ký: $r"; }
  done
fi
# `lsregister -u` exits 0 even when the record stays: read back.
left_registered=(${(f)"$("$LSREGISTER" -dump 2>/dev/null | grep -E '^path: .*/(LynkKey|LynkKeyInputMethod)\.app \(0x' | sed -E 's/^path: +//; s/ \(0x[0-9a-f]+\)$//')"})
for r in $left_registered; do notremoved "KHÔNG bỏ được đăng ký LaunchServices: $r"; done
(( ${#left_registered} )) && by_hand "scripts/dev/clean-lynkkey.sh --yes" \
  "Còn ${#left_registered} đăng ký LaunchServices: chạy lại --yes để bỏ"
step_end $before "bundle vào Thùng rác"

# After the bundles: a cache rebuilt while a bundle is still there lists it again.
log_phase "Xoá bộ đệm" "System Settings"
before=$removed step_unremoved=$unremoved
for c in "$SETTINGS_CACHE"/com.apple.IntlDataCache.le*; do
  rm -f -- "$c" 2>/dev/null
  if [[ -e $c ]]; then
    notremoved "KHÔNG xoá được bộ đệm của System Settings: ${c:t}"
    by_hand "rm -f \"$c\"" "Bộ đệm danh sách nguồn của System Settings chưa xoá được"
  else
    did "đã xoá bộ đệm: $c"
  fi
done
step_end $before "file bộ đệm của System Settings đã xoá"

log_phase "Xoá dữ liệu"
before=$removed step_unremoved=$unremoved
# Lynk Key hid the system's input menu (SystemInputMenu): without either there is no menu at all.
if [[ $(defaults read com.waynedevvn.lynkkey HidSystemInputMenu 2>/dev/null) == 1 || $(defaults read "$LIB/Group Containers/5R3BP67QL8.com.waynedevvn.lynkkey.shared/Library/Preferences/5R3BP67QL8.com.waynedevvn.lynkkey.shared" HidSystemInputMenu 2>/dev/null) == 1 ]]; then
  defaults write com.apple.TextInputMenu visible -bool true
fi
for d in $data; do
  rm -rf -- "$d" 2>/dev/null   # its error lines would break the live row; the check below reports
  if [[ ! -e $d ]]; then
    did "đã xoá: ${d#$HOME/}"
    continue
  fi
  notremoved "KHÔNG xoá được: ${d#$HOME/}"
  # rm gets "Operation not permitted" on a container when the process running the script has no
  # Full Disk Access.
  if [[ $d == */Containers/* || $d == */"Group Containers"/* ]]; then
    by_hand "open -R $(finder_path "$d")" "Container cần Full Disk Access để xoá: lệnh dưới mở Finder ở đúng mục, rồi bấm ⌘⌫"
  else
    by_hand "rm -rf $(finder_path "$d")" "Dữ liệu của Lynk Key chưa xoá được"
  fi
done
step_end $before "mục dữ liệu đã xoá"

# `defaults import` replaces the whole domain: export it first, once per domain.
log_phase "Bỏ mục nguồn"
before=$removed step_unremoved=$unremoved
backup_dir=""
typeset -A backed_up
backup_domain() { # domain → 0 if a backup of the domain exists
  [[ -n ${backed_up[$1]:-} ]] && return 0
  [[ -n $backup_dir ]] || backup_dir=$(mktemp -d "${${TMPDIR:-/tmp}%/}/lynkkey-clean-backup.XXXXXX") || return 1
  defaults export "$1" "$backup_dir/$1.plist" 2>/dev/null || return 1
  backed_up[$1]=1
  (( LYNKKEY_LOG_LIVE )) || log_detail "sao lưu $1: $backup_dir/$1.plist"
}
remove_in_settings() { # why
  by_hand "System Settings › Keyboard › (danh sách nguồn đầu vào, \"All Input Sources\")" \
    "$1: mở chỗ dưới đây, chọn dòng của Lynk Key, bấm \"–\", bấm Done"
}
for spec in $prefs; do
  domain=${spec%% *} key=${spec#* }
  if [[ $domain == com.apple.inputsources ]]; then
    # macOS refuses third-party writes to this domain (`defaults import` exits 0 and
    # changes nothing): do not try, report what remains.
    left=$(inputsource_entries "$domain" "$key")
    notremoved "KHÔNG xoá được ($left mục của Lynk Key còn trong $domain › $key): macOS chỉ cho dịch vụ nguồn đầu vào ghi domain này."
    remove_in_settings "Mục của Lynk Key trong com.apple.inputsources (macOS không cho script xoá)"
    continue
  fi
  if ! backup_domain "$domain"; then
    notremoved "KHÔNG sao lưu được $domain nên không sửa: $domain › $key vẫn còn mục của Lynk Key."
    remove_in_settings "Chưa sao lưu được $domain nên script không sửa"
    continue
  fi
  tmp=$(mktemp)
  defaults export "$domain" - | "$INPUT_SOURCE" drop "$key" "$ID_PATTERN" > "$tmp" && defaults import "$domain" "$tmp" 2>/dev/null
  rm -f "$tmp"
  # `defaults import` exits 0 even when the write is refused: read back.
  left=$(inputsource_entries "$domain" "$key")
  if [[ $left == 0 ]]; then
    did "đã bỏ các mục của Lynk Key: $domain › $key"
  else
    notremoved "KHÔNG bỏ được ($left mục còn lại): $domain › $key. Bản sao lưu: $backup_dir/$domain.plist"
    remove_in_settings "$domain › $key còn $left mục của Lynk Key"
  fi
done
step_end $before "mảng đã bỏ mục của Lynk Key"

log_phase "Xoá khoá"
before=$removed step_unremoved=$unremoved
for k in $keys; do
  if defaults delete -g "$k" 2>/dev/null; then
    did "đã xoá khoá: -g $k"
  else
    notremoved "KHÔNG xoá được khoá: -g $k"
    by_hand "defaults delete -g $k" "Khoá gỡ lỗi chưa xoá được"
  fi
done
step_end $before "khoá đã xoá"

reinstall=("next|Cài lại để thử: scripts/dev/install-app.sh, rồi mở Lynk Key và bấm \"Bật Lynk Key\"" \
  "info|Không cần đăng xuất: lần bật xoá bộ đệm của mọi app trước khi đăng ký (D37).")
undo=()
[[ -n $backup_dir ]] && undo+=("info|Sao lưu nguồn đầu vào:" "info|$backup_dir")
(( ${#trashed_names} )) && undo+=("info|Vừa vào Thùng rác: ${(j:, :)trashed_names}" "info|Put Back để lấy lại; dọn Thùng rác nếu muốn.")
clean_facts=("removed: $removed" "left: $unremoved")
[[ -n $backup_dir ]] && clean_facts+=("backup: $backup_dir (defaults import <domain> <file> để trả lại)")
(( ${#trashed_names} )) && clean_facts+=("trash: ${(j:, :)trashed_names} (Put Back để lấy lại)")
if (( unremoved )); then
  log_facts $clean_facts
  log_receipt "Chưa xoá hết" "warn|Còn $unremoved mục --yes không xoá được" \
    "next|Làm tay ${#manual} việc liệt kê bên dưới, rồi chạy lại để kiểm" $undo $reinstall
  log_todo "Cần làm tay · ${#manual} việc" $manual \
    "Xong thì chạy lại để kiểm không còn gì|scripts/dev/clean-lynkkey.sh"
  exit 1
fi
if (( LYNKKEY_LOG_LIVE )); then
  log_receipt "Đã gỡ" "ok|Đã gỡ mọi thứ của Lynk Key trong danh sách trên" $undo $reinstall
else
  (( ${#trashed_names} )) && log_detail "Dọn Thùng rác nếu muốn (vừa chuyển vào: ${(j:, :)trashed_names})."
  log_detail "${reinstall[@]#*|}"
fi
log_facts $clean_facts
log_done "Đã xoá dấu vết của Lynk Key"
