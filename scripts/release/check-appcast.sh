#!/bin/zsh
# Checks the appcast: it holds the newest published beta; a beta's item is tagged beta; a promoted appcast is the same with that tag removed.
# Side effects: network (check 1 asks GitHub through gh, read-only; --beta and --promoted read only the given files)
# Three checks, by option:
#
# 1. Base (no --beta, no --promoted). The item of a release reaches updates/appcast.xml only at the
# "publish" step, after the tag, so the appcast at the tagged commit can lack the previous
# release. The base appcast is therefore the one on origin/main (what GitHub Pages serves), and
# build-release.sh (signed mode) refuses to build when it lacks the newest published beta. A
# stable release adds no item (it is its beta's binary, D7), so the newest published beta is the
# item that must be there. A beta that holds an installer for Windows and no DMG is passed over: its
# item is in windows-appcast.xml. The item is found by its enclosure URL, which holds the tag
# (…/releases/download/<tag>/…).
#
# 2. --beta --tag TAG: the appcast build-release.sh made. The item of TAG is the newest (first) and
# carries <sparkle:channel>beta</sparkle:channel>: an item without it is a stable release every
# channel sees (D7). Its <enclosure> also carries sparkle:edSignature: generate_appcast leaves the
# new item unsigned, without an error, when the build's public key is not a valid one. It also carries a <description>, the notes the update dialog shows. With --base FILE (the appcast it was made from) also: exactly one item was
# added and its build number is not one of the earlier ones; every earlier item that stays keeps
# its version, channel tag, URL and order; an earlier item is gone only when a newer item of its
# branch stays, which is how generate_appcast's --maximum-versions prunes (appcast_branches).
#
# 3. --promoted --tag TAG --before FILE: the appcast promote-release.sh made from FILE. The item of TAG
# has no channel tag (stable) and the file equals FILE with only that tag removed, byte for byte:
# no item added or changed, EdDSA signatures included (they sign the archive, not the item).
#
# Usage:
#   scripts/release/check-appcast.sh [--appcast FILE] [--latest TAG]
#   scripts/release/check-appcast.sh --beta --tag TAG --appcast FILE [--base FILE]
#   scripts/release/check-appcast.sh --promoted --tag TAG --appcast FILE --before FILE
#     --beta      check 2: the item of --tag must be tagged beta.
#     --promoted  check 3: --tag is the beta tag that was promoted to stable.
#     --tag       the beta tag (vX.Y.Z-beta.N); required by 2 and 3, not allowed by 1.
#     --appcast   check this file instead of updates/appcast.xml on origin/main (required by 2 and 3).
#     --latest    check 1 only: the newest published beta tag, instead of asking GitHub (gh api).
#     --base      check 2 only: the appcast the new one was made from.
#     --before    check 3 only: the appcast before promotion.
# --beta and --promoted do not go together; a flag of another check is a bad call. A relative
# path is read from the current directory. With no published beta there is nothing to lose: check 1 passes.
# Exit status: 0 passes; 1 fails; 2 bad usage (a missing file or a tag of the wrong shape included).

set -euo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}

mode="" file="" latest="" tag="" base="" before="" given=()
while (( $# )); do
  case $1 in
    --beta)     arg_mode mode beta; shift ;;
    --promoted) arg_mode mode promoted; shift ;;
    --tag)      arg_value "$@"; tag=$2; given+=($1); shift 2 ;;
    --appcast)  arg_value "$@"; file=$2; given+=($1); shift 2 ;;
    --latest)   arg_value "$@"; latest=$2; given+=($1); shift 2 ;;
    --base)     arg_value "$@"; base=$2; given+=($1); shift 2 ;;
    --before)   arg_value "$@"; before=$2; given+=($1); shift 2 ;;
    -h|--help)  arg_help ;;
    *)          arg_unknown "$1" ;;
  esac
done
mode=${mode:-base}
typeset -A allowed=(base "--appcast --latest" beta "--tag --appcast --base" promoted "--tag --appcast --before")
for f in $given; do
  [[ " ${allowed[$mode]} " == *" $f "* ]] && continue
  [[ $mode == base ]] && arg_missing "$f chỉ dùng với --beta hoặc --promoted"
  arg_conflict "$f" "--$mode"
done
beta_tag='v<->.<->.<->-beta.<->'
if [[ $mode != base ]]; then
  [[ -n $tag ]] || arg_missing "--$mode cần --tag vX.Y.Z-beta.N"
  [[ -n $file ]] || arg_missing "--$mode cần --appcast FILE"
  [[ $tag == ${~beta_tag} ]] || log_die 2 "--tag cần dạng vX.Y.Z-beta.N; nhận '$tag'."
fi
[[ -z $latest || $latest == ${~beta_tag} ]] || log_die 2 "--latest cần dạng vX.Y.Z-beta.N; nhận '$latest'."
[[ $mode == promoted && -z $before ]] && arg_missing "--promoted cần --before FILE"

# --- check 2: a beta's item is tagged beta -----------------------------------------------------
if [[ $mode == beta ]]; then
  [[ -f $file ]] || log_die 2 "Không thấy $file (--appcast)."
  summary=(${(f)"$(appcast_summary "$file")"})
  (( ${#summary} )) || log_die 1 "Appcast không có mục nào."
  [[ ${summary[1]#*|*|} == *"/releases/download/$tag/"* ]] \
    || log_die 1 "Mục đầu của appcast không phải của $tag: mục mới phải đứng đầu."
  channel=$(appcast_item_channel "$file" "$tag")
  [[ $channel == beta ]] \
    || log_die 1 "Mục của $tag ghi kênh '$channel', cần <sparkle:channel>beta</sparkle:channel>: thiếu thẻ thì mọi người dùng, kể cả kênh Chính thức, nhận bản beta (D7)."
  log_ok "Mục của $tag mang thẻ kênh beta"
  [[ -n $(appcast_item_signature "$file" "$tag") ]] \
    || log_die 1 "Mục của $tag không có sparkle:edSignature trên <enclosure>: Sparkle của người dùng không cài bản không ký. Thường do LYNKKEY_SPARKLE_PUBLIC_KEY không phải khoá công khai Ed25519 (docs/internal/Releasing.md, \"Việc của người phát hành\")."
  log_ok "Mục của $tag có chữ ký EdDSA"
  appcast_item_has_description "$file" "$tag" \
    || log_die 1 "Mục của $tag không có <description>: hộp thoại cập nhật của Sparkle sẽ không nói gì về bản mới. build-release.sh đặt file <tên DMG>.html (compose-notes.sh --html) cạnh DMG trước generate_appcast."
  log_ok "Mục của $tag có ghi chú cập nhật"
  if [[ -n $base ]]; then
    [[ -f $base ]] || log_die 2 "Không thấy $base (--base)."
    old=(${(f)"$(appcast_summary "$base")"})
    new_version=${summary[1]%%|*}
    for line in $old; do
      [[ ${line%%|*} != $new_version ]] || log_die 1 "Số build $new_version đã có trong appcast nền: Sparkle coi hai bản cùng số là một (docs/internal/Releasing.md, \"Số build\")."
    done
    # Every earlier item that stays is unchanged and in the same order.
    kept=(${summary[2,-1]}) removed=() i=1
    for line in $old; do
      if (( i <= ${#kept} )) && [[ $kept[i] == $line ]]; then (( i++ )); else removed+=($line); fi
    done
    (( i > ${#kept} )) \
      || log_die 1 "Mục ${kept[i]%%|*} không khớp mục nào của appcast nền (phiên bản, thẻ kênh hay địa chỉ đã đổi, hoặc thứ tự khác): bản mới chỉ được thêm một mục và gỡ mục cũ."
    # generate_appcast keeps the newest --maximum-versions items of each branch, so an item may go
    # only when a newer item of its branch stays.
    typeset -A branch_of
    for line in ${(f)"$(appcast_branches "$base")"} ${(f)"$(appcast_branches "$file")"}; do
      branch_of[${line%%|*}]=${line#*|}
    done
    for line in $removed; do
      gone=${line%%|*} newer=0
      for stay in $summary; do
        [[ ${branch_of[${stay%%|*}]} == ${branch_of[$gone]} ]] || continue
        (( ${stay%%|*} > gone )) || log_die 1 "Appcast mới gỡ mục $gone mà giữ mục cũ hơn ${stay%%|*} cùng nhánh: generate_appcast chỉ gỡ các mục cũ nhất của mỗi nhánh."
        newer=1
      done
      (( newer )) || log_die 1 "Appcast mới gỡ mục $gone, mục cuối cùng của nhánh của nó (kênh, macOS tối thiểu…): người dùng ở nhánh đó sẽ không còn bản nào."
    done
    if (( ${#removed} )); then
      log_ok "Thêm một mục; ${#kept} mục cũ giữ nguyên; generate_appcast gỡ ${#removed} mục cũ nhất của nhánh: ${(j:, :)${removed%%|*}}"
    else
      log_ok "Chỉ thêm một mục; ${#old} mục cũ giữ nguyên phiên bản, thẻ kênh và địa chỉ"
    fi
  fi
  exit 0
fi

# --- check 3: a promoted appcast ---------------------------------------------------------------
if [[ $mode == promoted ]]; then
  [[ -f $file ]] || log_die 2 "Không thấy $file (--appcast)."
  [[ -f $before ]] || log_die 2 "Không thấy $before (--before)."
  channel=$(appcast_item_channel "$file" "$tag")
  [[ $channel == "-" ]] \
    || log_die 1 "Mục của $tag ghi kênh '$channel': bản chính thức không được mang thẻ kênh (D7)."
  expected=$(appcast_untag "$before" "$tag") \
    || log_die 1 "Appcast trước quảng bá không có mục beta của $tag mang thẻ kênh beta."
  if [[ -z $(tail -c1 "$before") ]]; then expected+=$'\n'; fi
  cmp -s "$file" <(print -rn -- "$expected") \
    || log_die 1 "Appcast sau quảng bá khác appcast trước ở chỗ ngoài thẻ kênh của $tag: không được thêm hay đổi gì khác (D7)."
  log_ok "Appcast quảng bá chỉ khác bản trước ở thẻ kênh của $tag"
  exit 0
fi

# --- check 1: the base appcast holds the newest published beta ---------------------------------
content=""
if [[ -n $file ]]; then
  [[ -f $file ]] || log_die 2 "Không thấy $file (--appcast)."
  content=$(<"$file")
else
  git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet origin/main >/dev/null \
    || log_die 1 "Không thấy origin/main: chạy 'git fetch origin main' rồi thử lại (appcast nền lấy từ đó)."
  content=$(git -C "$LYNKKEY_ROOT" show origin/main:updates/appcast.xml) \
    || log_die 1 "origin/main không có updates/appcast.xml."
fi

if [[ -z $latest ]]; then
  command -v gh >/dev/null || log_die 1 "Cần GitHub CLI để xem các bản đã công bố: brew install gh"
  # Newest first by publication date; drafts are not published.
  list=$(gh api 'repos/waynedevvn/LynkKey/releases?per_page=100' --jq '
    map(select(.draft | not))
    | map(select(([.assets[].name] | any(test("-windows-")) and (any(endswith(".dmg")) | not)) | not))
    | sort_by(.published_at) | reverse | .[].tag_name') \
    || log_die 1 "Không đọc được danh sách bản phát hành bằng gh."
  for t in ${(f)list}; do
    [[ $t == v<->.<->.<->-beta.<-> ]] && { latest=$t; break; }
  done
fi
if [[ -z $latest ]]; then
  log_ok "Chưa có bản beta nào được công bố: appcast nền không thiếu gì"
  exit 0
fi
[[ $content == *"/releases/download/$latest/"* ]] \
  || log_die 1 "Appcast nền không có mục của $latest, bản beta mới nhất đã công bố: dựng bản mới sẽ làm mất nó. Chép appcast.xml của bản đó vào updates/appcast.xml, đẩy lên main (bước Công bố, docs/internal/Releasing.md) rồi tag lại."
log_ok "Appcast nền có mục của $latest"
