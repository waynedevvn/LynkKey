#!/bin/zsh
# What is missing on this Mac to build, test and run Lynk Key, with the fix for each item.
# Side effects: builds, network
#
# Usage: scripts/dev/doctor.sh [--tests]
#   --tests     also run the LynkKeyEngine test suite (otherwise only checks the package resolves)
#   -h, --help  print this text
#
# Read-only on the system: installs nothing, writes no defaults, enables no input source,
# opens no window. It reads one public page, GitHub's list of the Xcodes on its runner image, and only
# when this Mac's Xcode is newer than .xcode-version. The only writes are build artifacts under
# build/ (the input-source helper, in build/tools/ through scripts/lib/swift-tool.sh) and .build/
# of the Swift package. Marks: ✓ fine, ! worth a look (does not block), ✗ blocks building
# or testing. Exit status: 0 nothing blocks building and testing; 1 something does; 2 a bad call.
# The "Nghiên cứu" area counts the input-method clones in /tmp/ext-ime, the folder
# scripts/research/external-tests/extract.sh fills.
#
# Output: one phase per area (scripts/README.md, "Đầu ra", "Bảng các bước"). Plain output keeps
# one line per check with its fix under it; the live view gives each area one row, a box saying
# what this Mac can do, and the fixes listed under it (log_todo).
set -uo pipefail
root=${0:A:h:h:h}
source "${0:A:h:h}/lib/log.sh"
source "${0:A:h:h}/lib/bundle-info.sh"
source "${0:A:h:h}/lib/args.sh"
source "${0:A:h:h}/lib/xcode-pin.sh"

run_tests=0
while (( $# )); do
  case $1 in
    --tests)   run_tests=1; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done

# --- Areas and checks --------------------------------------------------------------------------
# Each check reports twice over: a long line for plain output (with its fix under it) and a
# short part for the area's row in the live view (with its fix in the "Cần làm" box).
blocked=0
typeset -A area_result     # area -> ok | warn | fail | skip
area_name='' area_state='' area_parts=() area_warns=() todos=()

area() { # name [what it checks]
  area_end
  area_name=$1 area_state=ok area_parts=() area_warns=()
  log_phase "$@"
}

area_end() {
  [[ -n $area_name ]] || return 0
  area_result[$area_name]=$area_state
  if (( ! LYNKKEY_LOG_LIVE && ! LYNKKEY_LOG_AGENT )); then
    log_phase_ok ""   # plain output already has a line per check
  elif [[ $area_state == ok ]]; then
    log_phase_ok "${(j: · :)area_parts}"
  else
    log_phase_$area_state "${(j: · :)area_warns}"
  fi
  area_name=''
}

ok() { # short [long]
  [[ -n $1 ]] && area_parts+=("$1")
  (( LYNKKEY_LOG_LIVE )) || log_ok "${2:-$1}"
}

note() { # text: plain output only
  (( LYNKKEY_LOG_LIVE )) || log_detail "$@"
}

_problem() { # warn|fail short long fix [hint...]
  local kind=$1 short=$2 long=$3 fix=$4
  shift 4
  area_warns+=("$short")
  todos+=("$short|$fix")
  if [[ $kind == fail ]]; then
    area_state=fail blocked=1
    (( LYNKKEY_LOG_LIVE )) || { log_error "$long"; log_hint "${@:-$fix}"; }
  else
    [[ $area_state == fail ]] || area_state=warn
    (( LYNKKEY_LOG_LIVE )) || { log_warn "$long"; log_hint "${@:-$fix}"; }
  fi
}
warn() { _problem warn "$@"; }
fail() { _problem fail "$@"; }

skip() { # text: the area does not apply on this Mac
  area_state=skip area_warns=("$1")
  note "Bỏ qua: $1."
}

log_plan "Công cụ build" Engine Ký "Bản đã cài" "Nguồn đầu vào" "Secure input" "Trang web" "Nghiên cứu"
log_title doctor "máy này · HEAD $(git -C "$root" rev-parse --short=7 HEAD 2>/dev/null)"

# --- Xcode, Swift ----------------------------------------------------------------------
area "Công cụ build" "xcode-select, swift, xcodegen"
# The scripts and manual commands use the Xcode that xcode-select picks; nothing overrides it.
# `xcode-select -p` prints $DEVELOPER_DIR when that is set, the same folder the tools then use.
selected=$(xcode-select -p 2>/dev/null)
have_xcode=0
if [[ -n ${DEVELOPER_DIR-} ]]; then
  warn "DEVELOPER_DIR ghi đè xcode-select" \
    "DEVELOPER_DIR đang đặt là $DEVELOPER_DIR và ghi đè lựa chọn của xcode-select." \
    "unset DEVELOPER_DIR" \
    "Repo không dùng biến này. Bỏ nó (unset DEVELOPER_DIR) để mọi lệnh dùng Xcode mà xcode-select chọn."
fi
want=$(<$root/.xcode-version)
if [[ -n $selected && -x $selected/usr/bin/xcodebuild ]]; then
  xv=$(xcodebuild -version 2>/dev/null | tr '\n' ' ')
  xv=${xv% }
  xs="${xv% Build version *} (${xv##* })"   # "Xcode 27.2 (27B52)"
  [[ -n $xv ]] && have_xcode=1
  if [[ -n $xv ]]; then
    xcode_version=${${xv#Xcode }%% *} xcode_build=${xv##* }
    case $(xcode_against_pin $xcode_version $want) in
      same) ok "$xs" "Xcode: $xv  ($selected)" ;;
      older)
        warn "$xs, dự án cần Xcode $want trở lên" \
          "Xcode: $xv  ($selected), cũ hơn bản $want mà CI dùng (.xcode-version)." \
          "Cài Xcode $want hoặc mới hơn" \
          "Cài Xcode $want hoặc mới hơn. Nếu máy có sẵn thì chọn nó bằng: sudo xcode-select -s <Xcode.app>/Contents/Developer"
        ;;
      newer)
        if ! runner_readme=$(xcode_runner_readme "$root/.github/workflows/test.yml"); then
          ok "$xs, CI dùng $want (chưa tra được runner)" \
            "Xcode: $xv  ($selected), mới hơn bản $want mà CI dùng. Chưa tra được runner của GitHub đã có bản này chưa."
        elif print -r -- "$runner_readme" | xcode_on_runner $xcode_version $xcode_build; then
          warn "$xs, CI còn ghim $want" \
            "Xcode: $xv  ($selected), mới hơn bản $want mà CI dùng, và runner của GitHub đã có bản này." \
            "echo $xcode_version > .xcode-version" \
            "Nâng bản ghim trong một commit riêng: echo $xcode_version > .xcode-version"
        else
          ok "$xs, CI dùng $want (runner chưa có bản mới)" \
            "Xcode: $xv  ($selected), mới hơn bản $want mà CI dùng. Runner của GitHub chưa có bản này nên giữ nguyên .xcode-version."
        fi
        ;;
    esac
  else
    fail "xcodebuild không chạy" "Có Xcode ở $selected nhưng xcodebuild không chạy được." \
      "sudo xcodebuild -license accept" \
      "Mở Xcode một lần để chấp nhận giấy phép và cài thành phần bổ sung, hoặc: sudo xcodebuild -license accept"
  fi
elif [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
  fail "xcode-select không trỏ tới Xcode" \
    "xcode-select đang trỏ tới ${selected:-không đâu}, không phải Xcode, nên không build và test được." \
    "sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" \
    "Chọn Xcode (cần mật khẩu quản trị): sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
else
  fail "chưa có Xcode" "Không tìm thấy Xcode (xcode-select -p: ${selected:-không có})." \
    "Cài Xcode $want (.xcode-version) hoặc mới hơn, mở một lần" \
    "Cài Xcode $want (bản ghi trong .xcode-version) hoặc mới hơn rồi mở một lần để chấp nhận giấy phép."
fi
sv=$(swift --version 2>/dev/null | head -1)
if [[ -n $sv ]]; then
  ok "Swift ${${sv#*version }%% *}" "Swift: $sv"
else
  fail "không chạy được swift" "Không chạy được swift." "Cài Xcode (Command Line Tools không đủ)" \
    "Cài Xcode. Chỉ có Command Line Tools thì không đủ (CONTRIBUTING.md, mục \"Chuẩn bị máy\")."
fi
if command -v xcodegen >/dev/null; then
  xg=$(xcodegen --version 2>/dev/null | head -1)
  ok "xcodegen ${xg#Version: }" "xcodegen: $xg"
else
  fail "chưa có xcodegen" "Chưa có xcodegen." "brew install xcodegen"
fi
if [[ ! -d $root/LynkKey.xcodeproj ]]; then
  warn "chưa có LynkKey.xcodeproj" "Chưa có LynkKey.xcodeproj (chỉ cần để build app và bộ gõ)." \
    "cd $root && xcodegen generate"
elif [[ $root/project.yml -nt $root/LynkKey.xcodeproj/project.pbxproj ]]; then
  warn "LynkKey.xcodeproj cũ hơn project.yml" "LynkKey.xcodeproj cũ hơn project.yml." "cd $root && xcodegen generate"
else
  ok "" "LynkKey.xcodeproj có và không cũ hơn project.yml"
fi

# --- Engine ----------------------------------------------------------------------------
if (( run_tests )); then
  area Engine "swift test LynkKeyEngine"
  if out=$(swift test --package-path "$root/Packages/LynkKeyEngine" 2>&1); then
    ran=$(print -r -- "$out" | grep -E 'Test run with|Executed' | tail -1)
    n_tests=${(M)ran%%<-> tests*}
    ok "swift test đạt${n_tests:+ · ${n_tests%% *} test}" "swift test LynkKeyEngine: đạt  ($ran)"
  else
    fail "swift test không đạt" "swift test LynkKeyEngine không đạt." \
      "swift test --package-path Packages/LynkKeyEngine" \
      "swift test --package-path Packages/LynkKeyEngine   (xem lỗi đầy đủ)"
  fi
else
  area Engine "swift package describe"
  if swift package --package-path "$root/Packages/LynkKeyEngine" describe >/dev/null 2>&1; then
    ok "Packages/LynkKeyEngine đọc được · test: thêm --tests" \
      "Packages/LynkKeyEngine đọc được (chưa chạy test; thêm --tests để chạy)"
  else
    fail "Packages/LynkKeyEngine không đọc được" "Packages/LynkKeyEngine không đọc được." \
      "swift package --package-path Packages/LynkKeyEngine describe" \
      "swift package --package-path Packages/LynkKeyEngine describe   (xem lỗi)"
  fi
fi

# --- Signing ---------------------------------------------------------------------------
area Ký "cần để cài và gõ thử bộ gõ thật"
want_team=""
if [[ -f $root/Config/Local.xcconfig ]]; then
  want_team=$(sed -n 's/^ *DEVELOPMENT_TEAM *= *\([A-Z0-9]*\).*/\1/p' "$root/Config/Local.xcconfig" | tail -1)
  [[ -n $want_team ]] && note "Team ID từ Config/Local.xcconfig: $want_team"
fi
if [[ -z $want_team ]]; then
  want_team=$(sed -n 's/^ *DEVELOPMENT_TEAM *= *\([A-Z0-9]*\).*/\1/p' "$root/Config/Signing.xcconfig" | tail -1)
  note "Team ID dự án dùng (Config/Signing.xcconfig): ${want_team:-?}"
fi
teams=()
while IFS= read -r name; do
  [[ -n $name ]] || continue
  t=$(security find-certificate -c "$name" -p 2>/dev/null | openssl x509 -noout -subject -nameopt multiline 2>/dev/null \
      | sed -n 's/^ *organizationalUnitName *= *//p' | head -1)
  teams+=("${t:-?}")
done < <(security find-identity -v -p codesigning 2>/dev/null | grep -E '^ +[0-9]+\) ' | sed -n 's/.*"\(Apple Development[^"]*\)".*/\1/p')
if (( ${#teams} == 0 )); then
  warn "không có chứng chỉ Apple Development hợp lệ" \
    "Không có chứng chỉ \"Apple Development\" hợp lệ trong keychain." \
    "Xcode › Settings › Accounts: đăng nhập Apple ID" \
    "Mở Xcode › Settings › Accounts, đăng nhập Apple ID (Personal Team miễn phí là đủ); Xcode tạo chứng chỉ khi build." \
    "Chứng chỉ bị thu hồi (CSSMERR_TP_CERT_REVOKED) thì không nằm trong danh sách hợp lệ: xem docs/internal/Troubleshooting.md, mục dùng một Apple ID trên hai máy Mac."
elif (( ${teams[(Ie)$want_team]} )); then
  ok "Apple Development · Team $want_team" "Có chứng chỉ \"Apple Development\" thuộc Team $want_team"
else
  warn "chứng chỉ không thuộc Team $want_team" \
    "Chứng chỉ \"Apple Development\" có (Team ${(j:, :)teams}) nhưng không khớp Team $want_team của dự án." \
    "Đặt DEVELOPMENT_TEAM trong Config/Local.xcconfig (CONTRIBUTING.md)" \
    "Làm theo CONTRIBUTING.md: cp Config/Local.xcconfig.example Config/Local.xcconfig rồi đặt DEVELOPMENT_TEAM = <Team ID của bạn>;" \
    "sau đó xcodegen generate. Không sửa Team trong project.yml hay Config/Signing.xcconfig."
fi

# --- Installed build ---------------------------------------------------------------------
area "Bản đã cài" "scripts/dev/lynkkey-version.sh"
im="$HOME/Library/Input Methods/LynkKeyInputMethod.app"
if [[ ! -d /Applications/LynkKey.app ]]; then
  warn "chưa có LynkKey.app trong /Applications" "Chưa có LynkKey.app trong /Applications." \
    "scripts/dev/install-app.sh" \
    "scripts/dev/install-app.sh   (bản Release; rồi mở Lynk Key và bấm \"Bật Lynk Key\" để cài bộ gõ lần đầu)"
elif [[ ! -d $im ]]; then
  warn "bộ gõ chưa cài" "Bộ gõ chưa cài trong ~/Library/Input Methods." \
    "Mở Lynk Key trong /Applications, bấm \"Bật Lynk Key\"" \
    "Mở Lynk Key trong /Applications rồi bấm \"Bật Lynk Key\" (lần cài đầu do bạn bấm, N4)."
else
  ok "$(bundle_commit "$im") · $(bundle_config "$im")" ""
  # The findings of lynkkey-version.sh --summary: "ok|…", "warn|…", "info|…", and "todo|WHY|COMMAND"
  # for the install command that fits this checkout.
  findings=("${(@f)$("$root/scripts/dev/lynkkey-version.sh" --summary 2>/dev/null)}")
  install_cmd=${${(M)findings:#todo\|*}##*|}
  for line in $findings; do
    case ${line%%|*} in
      ok)
        text=${line#ok|}
        [[ $text == "mới nhất:"* ]] && area_parts+=("mới nhất của main")
        [[ $text == "Tiến trình bộ gõ pid "* ]] && area_parts+=("tiến trình chạy bản đã cài")
        (( LYNKKEY_LOG_LIVE )) || log_ok "$text"
        ;;
      warn)
        text=${line#warn|}
        fix="scripts/dev/lynkkey-version.sh (chi tiết)"
        [[ $text == ("cần cài lại"|"nên cài lại khi tiện"):* && -n $install_cmd ]] && fix=$install_cmd
        warn "$text" "$text" "$fix"
        ;;
      info) note "${line#info|}" ;;
    esac
  done
fi

# --- Input source ----------------------------------------------------------------------
area "Nguồn đầu vào" "chỉ đọc"
if [[ ! -f $im/Contents/Info.plist ]]; then
  skip "bộ gõ chưa cài"
elif (( ! have_xcode )); then
  skip "cần Xcode để biên dịch công cụ đọc nguồn đầu vào"
else
  source "$root/scripts/lib/swift-tool.sh"
  if ! helper=$(lynkkey_swift_tool input-source "$root/scripts/lib/InputSource.swift" 2>/dev/null); then
    warn "không biên dịch được InputSource.swift" \
      "Không biên dịch được scripts/lib/InputSource.swift, bỏ qua kiểm tra này." \
      "xcrun swiftc scripts/lib/InputSource.swift (xem lỗi)"
  else
    im_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$im/Contents/Info.plist" 2>/dev/null)
    src_out=$("$helper" enabled "$im_id" 2>&1); rc=$?
    if (( rc == 0 )) && [[ -n $src_out ]]; then
      ok "Lynk Key đã bật" "Đã bật: ${src_out//$'\n'/, }"
    elif (( rc == 4 )); then
      warn "TIS và com.apple.inputsources không khớp" \
        "TIS và com.apple.inputsources không khớp: ${src_out%%$'\n'*}" \
        "Mở Lynk Key trong /Applications, bấm \"Bật Lynk Key\"" \
        "Mở Lynk Key trong /Applications rồi bấm \"Bật Lynk Key\" (D14, D37); hoặc kiểm tra Lynk Key có trong System Settings › Keyboard › \"All Input Sources\"."
    else
      warn "Lynk Key chưa được bật" "Nguồn đầu vào Lynk Key chưa được bật." \
        "Mở Lynk Key trong /Applications, bấm \"Bật Lynk Key\"" \
        "Mở Lynk Key trong /Applications rồi bấm \"Bật Lynk Key\" (D14, D37); nếu không được: System Settings › Keyboard › \"All Input Sources\" › \"+\" › Vietnamese › Lynk Key." \
        "(Script không tự bật: việc này do bạn làm.)"
    fi
  fi
fi

# --- Secure input ----------------------------------------------------------------------
area "Secure input" "ioreg"
spid=$(ioreg -l -w0 2>/dev/null | LC_ALL=C sed -n 's/.*"kCGSSessionSecureInputPID" *= *\([0-9]*\).*/\1/p' | head -1)
if [[ -z $spid ]]; then
  ok "không tiến trình nào giữ" "Không có tiến trình nào đang giữ secure input"
else
  pname=$(ps -o comm= -p "$spid" 2>/dev/null)
  warn "pid $spid (${pname:t}) đang giữ secure input" \
    "Secure input đang bật, do pid $spid (${pname:-không rõ}) giữ: Lynk Key có thể hiện mờ và gõ không được." \
    "Rời ô mật khẩu đang chọn, hoặc đóng ${pname:t}" \
    "Thường là một ô mật khẩu đang được chọn (trình duyệt, Terminal có Secure Keyboard Entry). Rời ô đó hoặc đóng tiến trình đó."
fi

# --- Site and git hook -------------------------------------------------------------------
area "Trang web" "site/ và hook git"
hooks_path=$(git -C "$root" config core.hooksPath 2>/dev/null)
if [[ $hooks_path == .githooks || $hooks_path == $root/.githooks ]]; then
  ok "hook git bật" "core.hooksPath = $hooks_path (pre-commit kiểm comment, commit-msg kiểm commit message, pre-push build trang trước khi đẩy commit chạm site/)"
else
  warn "hook git chưa bật" \
    "core.hooksPath là '${hooks_path:-(chưa đặt)}', không phải .githooks: hook pre-commit, commit-msg và pre-push không chạy, comment và commit message không được kiểm và một commit làm hỏng build trang có thể lên main." \
    "git -C ${root/#$HOME/~} config core.hooksPath .githooks"
fi
# The wanted versions are the ones site/package.json pins (engines.node, packageManager).
site_pkg=$root/site/package.json
if [[ ! -f $site_pkg ]]; then
  note "Bỏ qua kiểm Node và pnpm: chưa có site/package.json."
elif ! command -v jq >/dev/null; then
  warn "không có jq để kiểm Node, pnpm" "Không có jq, bỏ qua kiểm Node và pnpm của site/." "brew install jq"
else
  want_node=$(jq -r '.engines.node // empty' "$site_pkg" | grep -oE '[0-9]+' | head -1)
  want_pnpm=$(jq -r '.packageManager // empty' "$site_pkg" | sed -n 's/^pnpm@\([^+]*\).*/\1/p')
  node_v=$(node --version 2>/dev/null)
  if [[ -z $want_node ]]; then
    warn "site/package.json không ghi engines.node" \
      "site/package.json không ghi engines.node: không biết cần Node nào." "Thêm engines.node vào site/package.json"
  elif [[ $node_v == v$want_node.* ]]; then
    ok "Node $node_v" "Node: $node_v (site/package.json: engines.node)"
  elif [[ -n $node_v ]]; then
    warn "Node $node_v, cần $want_node.x" \
      "Node: $node_v, khác dòng $want_node.x mà site/package.json yêu cầu. Build trang có thể từ chối hoặc ra kết quả khác CI." \
      "Cài Node $want_node.x (nvm hoặc fnm), mở lại terminal" \
      "Cài Node $want_node.x (ví dụ bằng nvm hoặc fnm) rồi mở lại terminal."
  else
    warn "chưa có node" "Chưa có node: không build được site/ (chỉ cần khi sửa trang web)." \
      "Cài Node $want_node.x (nvm hoặc fnm)" "Cài Node $want_node.x (ví dụ bằng nvm hoặc fnm)."
  fi
  # Inside site/: pnpm switches to the version "packageManager" pins, so that is the one builds use.
  # Outside it runs the installed pnpm, which Homebrew keeps current; Dependabot never bumps the pin.
  pnpm_v=$(cd $root/site && pnpm --version 2>/dev/null)
  pnpm_installed=$(cd / && pnpm --version 2>/dev/null)
  autoload -Uz is-at-least
  if [[ -z $want_pnpm ]]; then
    warn "site/package.json không ghim pnpm" \
      "site/package.json không ghi packageManager dạng pnpm@X.Y.Z: không biết cần pnpm nào." \
      "Thêm packageManager vào site/package.json"
  elif [[ -n $pnpm_installed && $pnpm_installed != $want_pnpm ]] && is-at-least $want_pnpm $pnpm_installed; then
    warn "pnpm ghim $want_pnpm, máy có $pnpm_installed" \
      "pnpm: site/package.json ghim $want_pnpm, cũ hơn pnpm $pnpm_installed đã cài. Dependabot không nâng packageManager." \
      "cd ${root/#$HOME/~}/site && pnpm self-update" \
      "Lệnh này nâng packageManager và pnpm-lock.yaml của site/ lên pnpm mới nhất; commit hai file đó."
  elif [[ $pnpm_v == $want_pnpm ]]; then
    ok "pnpm $pnpm_v" "pnpm: $pnpm_v (site/package.json: packageManager)"
  elif [[ -n $pnpm_v ]]; then
    warn "pnpm $pnpm_v, cần $want_pnpm" \
      "pnpm: $pnpm_v chạy trong site/, khác bản $want_pnpm mà site/package.json ghim: pnpm đã cài quá cũ để tự chuyển bản." \
      "brew upgrade pnpm"
  elif [[ -n $pnpm_installed ]]; then
    warn "pnpm $pnpm_installed không chạy được bản $want_pnpm" \
      "pnpm $pnpm_installed đã cài nhưng không chuyển được sang bản $want_pnpm mà site/package.json ghim: không build được site/ (chỉ cần khi sửa trang web)." \
      "brew upgrade pnpm"
  else
    warn "chưa có pnpm" "Chưa có pnpm: không build được site/ (chỉ cần khi sửa trang web)." \
      "brew install pnpm"
  fi
fi

# --- Research data ---------------------------------------------------------------------
area "Nghiên cứu" "tuỳ chọn"
ext=/tmp/ext-ime
ext_clones=("$ext"/*(N/))
answers=("$root"/build/external-answers/*.tsv(N))
research_fix="scripts/research/external-tests/extract.sh"
if (( ${#ext_clones} > 0 && ${#answers} > 0 )); then
  ok "${#ext_clones} bản clone, ${#answers} file đáp án" \
    "$ext: ${#ext_clones} bản clone; build/external-answers: ${#answers} file"
else
  # Only comparison research needs it: shown, never counted as a problem.
  skip "tuỳ chọn, chưa có dữ liệu so sánh"
  note "$ext: ${#ext_clones} bản clone; build/external-answers: ${#answers} file." \
    "$research_fix   (cần mạng; ghi vào repo và build/)"
fi
area_end

# --- What this Mac can do ------------------------------------------------------------------
mark() { # area...: ✓ when every area is ok, ✗ when one fails, ! otherwise
  local a m=✓
  for a in "$@"; do
    case ${area_result[$a]} in
      fail) print -r -- ✗; return ;;
      ok) ;;
      *) m=! ;;
    esac
  done
  print -r -- $m
}
can="build $(mark "Công cụ build") · test $(mark "Công cụ build" Engine) · cài và gõ thử $(mark Ký "Nguồn đầu vào" "Secure input") · sửa trang web $(mark "Trang web")"
can_kind=ok
[[ $can == *'!'* || $can == *✗* ]] && can_kind=warn
items=("$can_kind|Máy này: $can")
(( LYNKKEY_LOG_LIVE )) && [[ ${area_result[Nghiên cứu]} == skip ]] && items+=("info|Tuỳ chọn: $research_fix (cần mạng)")
title="Không có gì cần làm"
(( ${#todos} )) && title="Cần làm · ${#todos} việc, liệt kê bên dưới"
log_receipt "$title" "${items[@]}"
# Plain output already has each fix under its check.
(( LYNKKEY_LOG_LIVE )) && log_todo "Cần làm · ${#todos} việc" $todos

log_facts "can: $can" "todo: ${#todos} việc"
if (( blocked )); then
  log_error "Còn mục chặn build hoặc test (dấu ✗ ở trên)."
  exit 1
fi
log_done "Không có gì chặn build và test"
