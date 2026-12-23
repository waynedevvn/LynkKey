#!/bin/zsh
# Publishes a built release: the draft on GitHub, then the update feed (D6, D7).
# Side effects: network; unless --dry-run also: changes GitHub (publishes the release, pushes main and gh-pages), writes repo files (updates/appcast.xml, updates/checksums.json, one commit)
# Running it without --dry-run is the maintainer's approval to publish: it makes the release public,
# which cannot be undone quietly (docs/internal/Releasing.md, "Khi một bản bị hỏng").
# In this order, because the feed must not point at a DMG that has no public address yet:
#   1 Công bố   the draft GitHub release becomes public (the pre-release flag stays as it is).
#   2 Appcast   appcast.xml and checksums.json of the release go into updates/, in one commit
#               pushed to main.
#   3 Feed      pushes updates/ to the gh-pages branch, which GitHub Pages serves, and waits until
#               the address gives that commit's appcast (check-feed.sh).
# Every step first checks whether it is already done and then says "bỏ qua", so a run after a failure
# resumes where it stopped, and a run on a tag that is fully published changes nothing.
#
# Usage:
#   scripts/release/publish.sh --tag vX.Y.Z[-beta.N] [--dry-run]
#     Without --tag it does nothing and exits 2.
#     --tag      the tag of a release made by release-from-this-mac.sh (a draft, or already public).
#     --dry-run  checks everything and says what each step would do; changes nothing (temp files only).
# Before any change: on main, tracked files clean, HEAD equal to origin/main after a fetch (one or
# more unpushed "chore(release): publish" commits left by a failed push are allowed and pushed),
# gh logged in, the release exists with appcast.xml, checksums.json and lynkkey-<version>.dmg. With
# --dry-run a failed git condition is a warning, so a preview works from any state.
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
feed_timeout=600   # seconds to wait for GitHub Pages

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
trap 'command rm -rf "$work"' EXIT

# A command whose output shows only when it fails (the live view must stay clean).
q() { # command...
  local out st=0
  out=$("$@" 2>&1) || st=$?
  (( st )) && [[ -n $out ]] && log_detail "${(@f)out}"
  return $st
}

log_plan "Điều kiện" "Công bố" Appcast Feed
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
  || git_problem "Cây làm việc còn thay đổi chưa commit (file chưa theo dõi thì không tính, vì commit chỉ lấy hai file theo tên)."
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

# --- 2 the update files, commit, push --------------------------------------------
log_phase Appcast "updates/appcast.xml, updates/checksums.json, commit, đẩy"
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

files_done=0
for f in appcast.xml checksums.json; do
  git -C "$LYNKKEY_ROOT" show "HEAD:updates/$f" > "$work/head-$f" 2>/dev/null || : > "$work/head-$f"
done
cmp -s "$work/head-appcast.xml" "$work/appcast.xml" && cmp -s "$work/head-checksums.json" "$work/checksums.json" && files_done=1

if (( files_done && ! pending_push )); then
  log_phase_skip "đã có trên main"
  skipped+=("chép file, commit, đẩy (đã có trên origin/main)")
elif (( dry )); then
  log_phase_info "chạy thử: sẽ chép appcast.xml và checksums.json vào updates/ (số build $build), commit và đẩy" "sẽ làm"
else
  if (( ! files_done )); then
    cp "$work/appcast.xml" "$work/checksums.json" "$LYNKKEY_ROOT/updates/"
    {
      print -r -- "chore(release): publish $words"
      print -r --
      print -r -- "Sparkle now offers $words."
      print -r -- "Evidence: the assets of $tag; the SHA-256 in checksums.json equals shasum -a 256 of $dmg_name."
    } > "$work/commit-message"
    q git -C "$LYNKKEY_ROOT" commit --only -F "$work/commit-message" -- updates/appcast.xml updates/checksums.json \
      || log_die "git commit lỗi; các file đã chép còn trong cây làm việc."
    did+=("commit 'chore(release): publish $words'")
  fi
  q git -C "$LYNKKEY_ROOT" push origin main || log_die "git push origin main lỗi: sửa rồi chạy lại, script tiếp tục từ bước đẩy."
  log_phase_ok "đã đẩy $(git -C "$LYNKKEY_ROOT" rev-parse --short HEAD)"
  did+=("đẩy lên origin/main")
fi

# --- 3 GitHub Pages serves the feed ----------------------------------------------
log_phase Feed "GitHub Pages, check-feed.sh"
# gh-pages holds updates/ and nothing else, one commit on top of the last.
push_pages() {
  local tree old commit
  tree=$(git -C "$LYNKKEY_ROOT" rev-parse HEAD:updates) || return 1
  if q git -C "$LYNKKEY_ROOT" fetch --quiet origin gh-pages; then
    old=$(git -C "$LYNKKEY_ROOT" rev-parse FETCH_HEAD)
    [[ $(git -C "$LYNKKEY_ROOT" rev-parse "$old^{tree}") != "$tree" ]] || return 0
  else return 1
  fi
  commit=$(git -C "$LYNKKEY_ROOT" commit-tree "$tree" -p "$old" -m "chore(release): publish $words") || return 1
  q git -C "$LYNKKEY_ROOT" push origin "${commit}:refs/heads/gh-pages"
}
feed_ok() { q "$LYNKKEY_ROOT/scripts/release/check-feed.sh" --ref HEAD >/dev/null 2>&1; }
if (( dry && ! files_done )); then
  log_phase_info "chạy thử: sau khi đẩy, sẽ chờ GitHub Pages phát appcast mới" "sẽ làm"
elif (( dry )); then
  if feed_ok; then log_phase_skip "feed đã đúng"; else log_phase_info "chạy thử: feed chưa đúng, sẽ chờ GitHub Pages" "sẽ làm"; fi
else
  push_pages || log_die "Không đẩy được nhánh gh-pages: sửa rồi chạy lại publish.sh."
  wait_until -i 10 $feed_timeout feed_ok \
    || log_die "GitHub Pages chưa phát appcast mới sau $(( feed_timeout / 60 )) phút: xem Settings › Pages trên GitHub, rồi chạy lại publish.sh."
  log_phase_ok "feed giống từng byte updates/appcast.xml"
  did+=("kiểm feed")
fi

# --- summary ---------------------------------------------------------------------
if (( dry )); then
  log_facts "mode: chạy thử, không đổi gì" "tag: $tag" "build: $build" "sha256: $sha" "đã bỏ qua vì đã xong: ${(j:; :)skipped:-không}"
  log_done "Chạy thử xong"
else
  log_facts "tag: $tag" "build: $build" "sha256: $sha" "đã làm: ${(j:; :)did:-không có gì}" "đã bỏ qua vì đã xong: ${(j:; :)skipped:-không}"
  if (( ${#did} )); then log_done "Công bố xong"; else log_done "Không có gì để làm: $tag đã công bố đủ"; fi
fi
