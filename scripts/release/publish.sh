#!/bin/zsh
# Publishes a built release: the draft, the site files, the Vercel deployment check and the Homebrew cask (D6, D7).
# Side effects: network; unless --dry-run also: changes GitHub (publishes the release, pushes main and the tap), writes repo files (site/appcast.xml, site/src/data/checksums.json, docs/Overview.md, one commit), changes user settings (Homebrew tap and trust list, put back before the script ends)
# Running it without --dry-run is the maintainer's approval to publish: it makes the release public,
# which cannot be undone quietly (docs/internal/Releasing.md, "Khi một bản bị hỏng").
# It is the "Công bố" part of docs/internal/Releasing.md, in this order, because the appcast must
# not point at a DMG that has no public address yet ("Thứ tự công bố và gỡ"):
#   1 Công bố   the draft GitHub release becomes public (the pre-release flag stays as it is).
#   2 Appcast   appcast.xml and checksums.json of the release go into site/appcast.xml and
#               site/src/data/checksums.json; the tag and the date of the "Đang ở đâu" bullet of
#               docs/Overview.md follow; one commit of those files, pushed to main (the pre-push hook builds the site).
#   3 Trang     waits for the Vercel Production deployment of that commit (a failing gh call stops
#               the wait at once with gh's message), runs check-site-appcast.sh, then checks that the
#               live home page shows the "Đo được" section (id="measured"), which it does only
#               when heavyLoad.tag in measurements.json is the published tag.
#   4 Cask      codefastlabs/homebrew-tap: version and sha256 of Casks/lynkkey.rb, brew style and
#               brew audit --cask, commit, push. While no stable release exists the cask follows the
#               newest published beta; once one exists only a stable tag moves it, so a beta is skipped.
# Every step first checks whether it is already done and then says "bỏ qua", so a run after a failure
# resumes where it stopped, and a run on a tag that is fully published changes nothing.
#
# Usage:
#   scripts/release/publish.sh --tag vX.Y.Z[-beta.N] [--dry-run]
#     Without --tag it does nothing and exits 2.
#     --tag      the tag of a release made by the Release workflow (a draft, or already public).
#     --dry-run  checks everything and says what each step would do; changes nothing (temp files only).
# Before any change: on main, tracked files clean, HEAD equal to origin/main after a fetch (one or
# more unpushed "chore(release): publish" commits left by a failed push are allowed and pushed),
# gh logged in, the release exists with appcast.xml, checksums.json and lynkkey-<version>.dmg. With
# --dry-run a failed git condition is a warning, so a preview works from any state.
# The Overview bullet must read "- Bản beta mới nhất là `vX.Y.Z-beta.N`, ra ngày dd/mm/yyyy trên GitHub
# Releases; …" or already name the newest appcast tag in backticks; otherwise the script stops
# before changing anything and says what to edit by hand.
# The sha256 of the cask is the entry of the newest appcast item in checksums.json, and it must
# equal shasum -a 256 of the DMG downloaded from the release.
# brew audit runs on a temporary tap of the cask clone; when codefastlabs/tap is already tapped
# the audit is skipped with a warning (brew style still runs), since tapping again would replace it.
# Exit status: 0 done (steps may be skipped); 1 a condition or a step failed; 2 bad usage (a tag of the wrong
# shape included).

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/checksums.sh"
source "${${(%):-%x}:A:h:h}/lib/wait.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}

repo=waynedevvn/LynkKey
tap_repo=codefastlabs/homebrew-tap
tap_name=codefastlabs/tap
deploy_timeout=900   # seconds to wait for the Vercel deployment

tag="" dry=0
while (( $# )); do
  case $1 in
    --tag)     arg_value "$@"; tag=$2; shift 2 ;;
    --dry-run) dry=1; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $tag ]] || arg_missing "Cần --tag vX.Y.Z[-beta.N]"
[[ $tag == v<->.<->.<-> || $tag == v<->.<->.<->-beta.<-> ]] \
  || log_die 2 "--tag cần dạng vX.Y.Z hoặc vX.Y.Z-beta.N; nhận '${tag}'."
version=${tag#v}
is_beta=0; [[ $tag == *-beta.* ]] && is_beta=1
if (( is_beta )); then words="${version%%-*} beta ${version##*.}"; else words=$version; fi
dmg_name=lynkkey-$version.dmg

work=$(mktemp -d "${TMPDIR:-/tmp}/lynkkey-publish.XXXXXX")
brew_touched=0 we_tapped=0 had_trust=0
trust_file=${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/homebrew/trust.json}
trust_file=${trust_file:-$HOME/.homebrew/trust.json}
trust_backup=$work/trust.json.bak

# What a brew step changed: the trust entry, the tap, and trust.json byte for byte.
restore_homebrew() {
  (( brew_touched )) || return 0
  brew_touched=0
  brew untrust --cask "$tap_name/lynkkey" >/dev/null 2>&1
  (( we_tapped )) && brew untap "$tap_name" >/dev/null 2>&1
  we_tapped=0
  if (( had_trust )); then cp -p "$trust_backup" "$trust_file"; else command rm -f "$trust_file"; fi
  if (( had_trust )); then cmp -s "$trust_backup" "$trust_file" || log_warn "$trust_file khác bản lưu trước khi chạy brew: trả lại bằng tay từ $trust_backup."
  fi
}
cleanup() { restore_homebrew; command rm -rf "$work"; return 0 }
trap cleanup EXIT

# A command whose output shows only when it fails (the live view must stay clean).
q() { # command...
  local out st=0
  out=$("$@" 2>&1) || st=$?
  (( st )) && [[ -n $out ]] && log_detail "${(@f)out}"
  return $st
}

log_plan "Điều kiện" "Công bố" Appcast Trang Cask
log_title "công bố $tag" "$( (( dry )) && print "chạy thử, không đổi gì" || print "công bố thật" )"
(( LYNKKEY_LOG_LIVE )) || log_step "Công bố Lynk Key $words ($tag)$( (( dry )) && print " · chạy thử")"
did=() skipped=()

# --- conditions ----------------------------------------------------------------
log_phase "Điều kiện" "nhánh, cây làm việc, origin/main, gh, bản phát hành"
git_warned=0
git_problem() { # text: a failure, or in --dry-run a warning that the real run would stop on
  if (( dry )); then log_warn "(chạy thử) $1"; git_warned=1; else log_die "$1"; fi
}
q git -C "$LYNKKEY_ROOT" fetch --quiet origin main || log_die "git fetch origin main lỗi."
[[ $(git -C "$LYNKKEY_ROOT" symbolic-ref --short -q HEAD) == main ]] || git_problem "Không đứng trên nhánh main."
[[ -z $(git -C "$LYNKKEY_ROOT" status --porcelain --untracked-files=no) ]] \
  || git_problem "Cây làm việc còn thay đổi chưa commit (file chưa theo dõi thì không tính, vì commit chỉ lấy ba file theo tên)."
behind=$(git -C "$LYNKKEY_ROOT" rev-list --count HEAD..origin/main)
ahead=$(git -C "$LYNKKEY_ROOT" rev-list --count origin/main..HEAD)
pending_push=0
if (( behind )); then
  git_problem "HEAD đứng sau origin/main $behind commit: git pull trước."
elif (( ahead )); then
  others=(${(f)"$(git -C "$LYNKKEY_ROOT" log --format=%s origin/main..HEAD | grep -v '^chore(release): publish ')"})
  if (( ${#others} )); then
    git_problem "HEAD khác origin/main: $ahead commit chưa đẩy, trong đó có commit không phải 'chore(release): publish …' (${others[1]})."
  else
    pending_push=1
    log_detail "Có $ahead commit công bố chưa đẩy (lần chạy trước dừng ở bước đẩy): sẽ đẩy chúng."
  fi
fi
command -v gh >/dev/null || log_die "Cần GitHub CLI: brew install gh"
gh auth status >/dev/null 2>&1 || log_die "gh chưa đăng nhập: gh auth login"
release_json=$(gh release view "$tag" --repo $repo --json isDraft,isPrerelease,publishedAt,assets 2>&1) \
  || log_die "Không đọc được bản phát hành $tag: ${release_json}"
is_draft=$(jq -r .isDraft <<< "$release_json")
for asset in appcast.xml checksums.json $dmg_name; do
  [[ $(jq -r --arg n "$asset" '[.assets[]|select(.name==$n)]|length' <<< "$release_json") == 1 ]] \
    || log_die "Bản phát hành $tag thiếu tài sản $asset."
done
if (( git_warned )); then conditions="điều kiện git chưa đạt (cảnh báo ở trên)"; else conditions="main, cây sạch, khớp origin/main"; fi
log_phase_ok "$conditions · gh · $tag có appcast.xml, checksums.json, $dmg_name"

# --- 1 publish the draft -------------------------------------------------------
log_phase "Công bố" "bản nháp GitHub thành bản công khai"
if [[ $is_draft == true ]]; then
  if (( dry )); then
    log_phase_info "chạy thử: sẽ công bố $tag (giữ cờ pre-release)" "sẽ làm"
  else
    q gh release edit "$tag" --repo $repo --draft=false || log_die "Không công bố được $tag."
    release_json=$(gh release view "$tag" --repo $repo --json isDraft,isPrerelease,publishedAt,assets) || log_die "Không đọc lại được $tag."
    [[ $(jq -r .isDraft <<< "$release_json") == false ]] || log_die "$tag vẫn là bản nháp sau khi công bố."
    log_phase_ok "$tag đã công bố"
    did+=("công bố bản phát hành $tag")
  fi
else
  log_phase_skip "$tag đã công bố"
  skipped+=("công bố bản nháp (đã công bố)")
fi

# --- 2 site files, Overview, commit, push --------------------------------------
log_phase Appcast "site/appcast.xml, checksums.json, docs/Overview.md, commit, đẩy"
q gh release download "$tag" --repo $repo --dir "$work" --pattern appcast.xml --pattern checksums.json --pattern "$dmg_name" \
  || log_die "Không tải được tài sản của $tag."
dmg=$work/$dmg_name
newest=$(appcast_summary "$work/appcast.xml" | head -1)
build=${newest%%|*} newest_url=${newest##*|}
[[ $build == <-> ]] || log_die "Không đọc được sparkle:version của mục mới nhất trong appcast.xml của $tag."
newest_tag=${${newest_url#*/download/}%%/*}
(( ! is_beta )) || [[ $newest_tag == $tag ]] \
  || log_die "Mục mới nhất của appcast.xml là $newest_tag, không phải $tag: appcast của bản phát hành này sai."
sha=$(checksums_get "$work/checksums.json" "$build")
dmg_sha=$(checksums_sha256 "$dmg")
[[ -n $sha ]] || log_die "checksums.json của $tag không có dòng cho số build $build."
[[ $sha == "$dmg_sha" ]] || log_die "checksums.json ghi SHA-256 $sha cho số build $build, nhưng $dmg_name tải về là $dmg_sha."

git -C "$LYNKKEY_ROOT" show HEAD:site/appcast.xml > "$work/head-appcast.xml" 2>/dev/null || : > "$work/head-appcast.xml"
git -C "$LYNKKEY_ROOT" show HEAD:site/src/data/checksums.json > "$work/head-checksums.json" 2>/dev/null || : > "$work/head-checksums.json"
overview_lines=("${(@f)$(git -C "$LYNKKEY_ROOT" show HEAD:docs/Overview.md)}")
bullet_at=${overview_lines[(i)## Đang ở đâu]}
(( bullet_at <= ${#overview_lines} )) || log_die "docs/Overview.md không có mục \"## Đang ở đâu\"."
while (( bullet_at <= ${#overview_lines} )) && [[ $overview_lines[bullet_at] != '- '* ]]; do (( bullet_at++ )); done
bullet=$overview_lines[bullet_at]

files_done=0
cmp -s "$work/head-appcast.xml" "$work/appcast.xml" && cmp -s "$work/head-checksums.json" "$work/checksums.json" && files_done=1
overview_done=0
[[ $bullet == *"\`$newest_tag\`"* ]] && overview_done=1

if (( files_done && overview_done )); then
  log_detail "site/appcast.xml, checksums.json và docs/Overview.md đã khớp $tag."
  committed=1
else
  committed=0
  new_bullet=$bullet
  if (( ! overview_done )); then
    # The date is the day the release went public, in the local time zone of this Mac.
    published=$(jq -r .publishedAt <<< "$release_json")
    if [[ $published == 20* ]]; then
      published_day=$(date -r "$(TZ=UTC date -j -f '%Y-%m-%dT%H:%M:%SZ' "$published" +%s)" +%d/%m/%Y)
    else
      published_day=$(date +%d/%m/%Y)   # a draft (--dry-run): the day it would go public
    fi
    bullet_pattern='^(- Bản beta mới nhất là `)(v[0-9.]+-beta\.[0-9]+)(`, ra ngày )([0-9]{2}/[0-9]{2}/[0-9]{4})( trên GitHub Releases;.*)$'
    if (( is_beta )) && [[ $bullet =~ $bullet_pattern ]]; then
      new_bullet="${match[1]}${newest_tag}${match[3]}${published_day}${match[5]}"
    else
      log_die "Dòng đầu của mục \"Đang ở đâu\" trong docs/Overview.md không theo dạng của một beta mới nhất:" \
        "  $bullet" \
        "Sửa tay dòng đó cho nêu \`$newest_tag\` (tag trong dấu huyền, ngày ra bản), commit, rồi chạy lại publish.sh. Chưa đổi gì."
    fi
  fi
  if (( dry )); then
    (( files_done )) || log_detail "sẽ chép appcast.xml vào site/appcast.xml và checksums.json vào site/src/data/checksums.json (số build $build)"
    (( overview_done )) || log_detail "sẽ đổi dòng \"Đang ở đâu\" thành: $new_bullet"
    log_detail "sẽ commit 'chore(release): publish $words' rồi git push origin main (hook pre-push build trang)"
    log_phase_info "chạy thử: sẽ chép file, commit và đẩy" "sẽ làm"
  else
    cp "$work/appcast.xml" "$LYNKKEY_ROOT/site/appcast.xml"
    cp "$work/checksums.json" "$LYNKKEY_ROOT/site/src/data/checksums.json"
    if [[ $new_bullet != $bullet ]]; then
      overview_lines[bullet_at]=$new_bullet
      print -rl -- "${overview_lines[@]}" > "$LYNKKEY_ROOT/docs/Overview.md"
      [[ $(git -C "$LYNKKEY_ROOT" diff --numstat -- docs/Overview.md | awk '{print $1 "," $2}') == 1,1 ]] \
        || log_die "docs/Overview.md đổi nhiều hơn một dòng; git restore docs/Overview.md site rồi sửa tay."
    fi
    {
      print -r -- "chore(release): publish $words"
      print -r --
      print -r -- "Sparkle and the download page now offer $words."
      print -r -- "Evidence: the assets of $tag; the SHA-256 in checksums.json equals shasum -a 256 of $dmg_name."
    } > "$work/commit-message"
    q git -C "$LYNKKEY_ROOT" commit --only -F "$work/commit-message" -- site/appcast.xml site/src/data/checksums.json docs/Overview.md \
      || log_die "git commit lỗi; các file đã chép còn trong cây làm việc."
    committed=1
    did+=("commit 'chore(release): publish $words'")
  fi
fi
if (( ! dry )) || (( files_done && overview_done )); then
  if [[ $(git -C "$LYNKKEY_ROOT" rev-parse HEAD) == $(git -C "$LYNKKEY_ROOT" rev-parse origin/main) ]]; then
    (( files_done && overview_done && ! pending_push )) && log_phase_skip "đã chép, commit và đẩy"
    (( files_done && overview_done && ! pending_push )) && skipped+=("chép file, commit, đẩy (đã có trên origin/main)")
  else
    if (( dry )); then
      log_phase_info "chạy thử: sẽ đẩy $ahead commit công bố lên origin/main" "sẽ làm"
    else
      q git -C "$LYNKKEY_ROOT" push origin main || log_die "git push origin main lỗi (hook pre-push build trang): sửa rồi chạy lại, script tiếp tục từ bước đẩy."
      log_phase_ok "đã đẩy $(git -C "$LYNKKEY_ROOT" rev-parse --short HEAD)"
      did+=("đẩy $(git -C "$LYNKKEY_ROOT" rev-parse --short HEAD) lên origin/main")
    fi
  fi
fi
pushed_sha=$(git -C "$LYNKKEY_ROOT" rev-parse HEAD)

# --- 3 the site serves the appcast and the measured section --------------------
log_phase Trang "Vercel Production, check-site-appcast.sh, mục Đo được"
site_url=https://lynkkey.codefastlabs.com/
measured_timeout=120   # seconds to wait for the page to show the measured section
check_out=""
site_ok() { check_out=$("$LYNKKEY_ROOT/scripts/release/check-site-appcast.sh" --ref "$pushed_sha" 2>&1) }
# The home page renders <section id="measured"> only when heavyLoad.tag in measurements.json is the
# tag of the build the page offers; on a mismatch the section is hidden without any error.
page_error=""
measured_ok() {
  local page
  page_error=""
  page=$(curl -fsSL --max-time 30 "$site_url" 2>&1) || { page_error=$page; return 1 }
  [[ $page == *'id="measured"'* ]]
}
measured_failed() {
  [[ -z $page_error ]] || log_die "Không tải được $site_url để kiểm mục \"Đo được\": ${page_error}" \
    "Kiểm mạng rồi chạy lại publish.sh: script tiếp tục từ bước này."
  log_die "Trang $site_url không có mục \"Đo được\" (id=\"measured\"): heavyLoad.tag trong site/src/data/measurements.json trên main không khớp $tag, nên trang không hiện số đo của bản này." \
    "Kiểm bằng scripts/release/check-measurements.sh --tag $tag --commit <commit của tag>; số đo ghi bằng scripts/selftest/load/heavy.sh --record --tag $tag."
}
# A failing gh call is an error, not a state to wait through: deployment_done then returns 0 so
# that wait_until ends, and the caller reads deploy_error.
deploy_error=""
gh_failed() { # error file
  deploy_error=$(cat "$1")
  deploy_error=${deploy_error:-"gh api thoát với mã khác 0, không có thông báo"}
}
deployment_done() {
  local id err=$work/gh-error
  deploy_error=""
  id=$(gh api "repos/$repo/deployments?sha=$pushed_sha&environment=Production&per_page=1" --jq '.[0].id // empty' 2>"$err") \
    || { gh_failed "$err"; return 0 }
  [[ -n $id ]] || { deploy_state="chưa có triển khai"; return 1 }
  deploy_state=$(gh api "repos/$repo/deployments/$id/statuses?per_page=1" --jq '.[0].state // "pending"' 2>"$err") \
    || { gh_failed "$err"; return 0 }
  [[ $deploy_state == (success|failure|error) ]]
}
deploy_state=""
if (( dry && ( ! files_done || ! overview_done || pending_push || ahead ) )); then
  log_phase_info "chạy thử: sau khi đẩy, sẽ chờ triển khai Production (tối đa $(( deploy_timeout / 60 )) phút), chạy check-site-appcast.sh rồi kiểm trang có mục \"Đo được\"" "sẽ làm"
elif site_ok; then
  if (( dry )); then
    measured_ok || log_warn "(chạy thử) trang $site_url chưa có mục \"Đo được\" (id=\"measured\"): bản chạy thật dừng ở đây."
  else
    wait_until -i 10 $measured_timeout measured_ok || measured_failed
  fi
  log_phase_skip "trang đã phát đúng appcast của ${pushed_sha[1,9]} và có mục \"Đo được\""
  skipped+=("chờ Vercel và kiểm trang (trang đã đúng)")
elif (( dry )); then
  log_detail "${(@f)check_out}"
  log_phase_info "chạy thử: trang chưa đúng, sẽ chờ triển khai Production, kiểm lại appcast rồi kiểm mục \"Đo được\"" "sẽ làm"
else
  log_phase_status "chờ triển khai Production của ${pushed_sha[1,9]}"
  wait_until -i 10 $deploy_timeout deployment_done \
    || log_die "Vercel chưa báo xong sau $(( deploy_timeout / 60 )) phút (trạng thái: ${deploy_state:-không có})." \
      "Xem triển khai trên Vercel, rồi chạy lại publish.sh: script tiếp tục từ bước này."
  [[ -z $deploy_error ]] || log_die "Không hỏi được trạng thái triển khai Production của ${pushed_sha[1,9]} bằng gh api: ${deploy_error}" \
    "Sửa lỗi gh (đăng nhập, quyền, mạng) rồi chạy lại publish.sh: script tiếp tục từ bước này."
  [[ $deploy_state == success ]] || log_die "Triển khai Production của ${pushed_sha[1,9]} kết thúc ở trạng thái $deploy_state: xem log trên Vercel; appcast chưa tới người dùng."
  # The deployment is reported before the edge serves it everywhere: a few more tries.
  wait_until -i 10 60 site_ok || { log_detail "${(@f)check_out}"; log_die "check-site-appcast.sh không đạt: Sparkle chưa thấy bản mới, đừng báo bản đã ra."; }
  wait_until -i 10 $measured_timeout measured_ok || measured_failed
  log_phase_ok "Vercel success · appcast trên trang khớp từng byte, Cache-Control đúng · mục \"Đo được\" có trên trang"
  did+=("chờ Vercel và kiểm trang")
fi

# --- 4 Homebrew cask -------------------------------------------------------------
log_phase Cask "$tap_repo, Casks/lynkkey.rb"
stable_count=$(gh release list --repo $repo --limit 100 --json isDraft,isPrerelease --jq '[.[]|select(.isDraft==false and .isPrerelease==false)]|length') \
  || log_die "Không đọc được danh sách bản phát hành."
if (( is_beta && stable_count > 0 )); then
  log_phase_skip "đã có bản chính thức: cask chỉ theo bản chính thức (D6), không theo $tag"
  skipped+=("cask (đã có bản chính thức, cask không theo beta)")
else
  tap_dir=$work/tap
  q gh repo clone $tap_repo "$tap_dir" -- --quiet || log_die "Không clone được $tap_repo."
  cask=$tap_dir/Casks/lynkkey.rb
  cask_version=$(sed -nE 's/^  version "([^"]*)"$/\1/p' "$cask")
  cask_sha=$(sed -nE 's/^  sha256 "([^"]*)"$/\1/p' "$cask")
  if [[ $cask_version == "$version" && $cask_sha == "$sha" ]]; then
    log_phase_skip "cask đã ở $version"
    skipped+=("cập nhật cask (đã ở $version)")
  elif (( dry )); then
    log_detail "cask đang ở ${cask_version:-?}; sẽ đặt version $version, sha256 ${sha[1,16]}…, kiểm brew style và brew audit --cask, commit 'feat(lynkkey): update to $version', đẩy"
    log_phase_info "chạy thử: sẽ cập nhật cask lên $version" "sẽ làm"
  else
    sed -i '' -E "s/^  version \"[^\"]*\"\$/  version \"$version\"/; s/^  sha256 \"[^\"]*\"\$/  sha256 \"$sha\"/" "$cask"
    [[ $(sed -nE 's/^  version "([^"]*)"$/\1/p' "$cask") == "$version" && $(sed -nE 's/^  sha256 "([^"]*)"$/\1/p' "$cask") == "$sha" ]] \
      || log_die "Không đặt được version và sha256 trong Casks/lynkkey.rb."
    [[ $(git -C "$tap_dir" diff --numstat | awk '{print $1 "," $2}') == 2,2 ]] || log_die "Casks/lynkkey.rb đổi nhiều hơn hai dòng."
    q git -C "$tap_dir" commit --quiet -a -m "feat(lynkkey): update to $version" || log_die "Commit trong tap lỗi."
    log_phase_status "brew style và brew audit --cask"
    export HOMEBREW_NO_AUTO_UPDATE=1
    if brew tap | grep -qx "$tap_name"; then
      log_warn "$tap_name đã được tap: bỏ qua brew audit --cask (tap lại sẽ thay nó); chỉ chạy brew style trên file."
      q brew style "$cask" || log_die "brew style không đạt."
    else
      if [[ -f $trust_file ]]; then cp -p "$trust_file" "$trust_backup"; had_trust=1; fi
      brew_touched=1
      q brew tap "$tap_name" "$tap_dir" || log_die "brew tap thử không được."
      we_tapped=1
      q brew trust --cask "$tap_name/lynkkey" || log_die "brew trust --cask không được."
      q brew style --cask "$tap_name/lynkkey" || log_die "brew style không đạt."
      q brew audit --cask "$tap_name/lynkkey" || log_die "brew audit --cask không đạt."
      restore_homebrew
    fi
    q git -C "$tap_dir" push origin "$(git -C "$tap_dir" symbolic-ref --short HEAD)" || log_die "Đẩy $tap_repo lỗi."
    log_phase_ok "cask $version, sha256 ${sha[1,16]}…, brew style và audit đạt, đã đẩy"
    did+=("cập nhật cask lên $version")
  fi
fi

# --- summary ---------------------------------------------------------------------
if (( dry )); then
  log_facts "mode: chạy thử, không đổi gì" "tag: $tag" "build: $build" "sha256: $sha" "đã bỏ qua vì đã xong: ${(j:; :)skipped:-không}"
  log_done "Chạy thử xong"
else
  log_facts "tag: $tag" "build: $build" "sha256: $sha" "đã làm: ${(j:; :)did:-không có gì}" "đã bỏ qua vì đã xong: ${(j:; :)skipped:-không}" \
    "brew: tap và trust đã trả về như trước ($trust_file)"
  if (( ${#did} )); then log_done "Công bố xong"; else log_done "Không có gì để làm: $tag đã công bố đủ"; fi
fi
