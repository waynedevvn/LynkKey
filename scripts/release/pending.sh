#!/bin/zsh
# How far main has moved from the latest release tag, and whether a beta is due.
# Side effects: none (reads git only; does not fetch)
#
# Usage:
#   scripts/release/pending.sh [--ref REF] [--days N]
#     --ref   the commit compared with the latest tag (default origin/main: only main is released;
#             run 'git fetch origin main --tags' first for an up-to-date answer)
#     --days  how many days a product change may wait for a beta (default 7)
#
# The rule it applies is docs/internal/Releasing.md, "Khi nào phát beta". A product change is a
# commit that touches what goes into the DMG: the app and input method sources and resources,
# the packages' sources, project.yml and scripts/build/ (tests and CLAUDE.md excluded). The latest
# tag is the newest v* tag by creation date, published or not.
# Exit status: 0 the answer was printed (a due beta is a warning, not a failure); 1 no tag or
# ref found; 2 bad usage.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}

ref=origin/main days=7
while (( $# )); do
  case $1 in
    --ref)     arg_value "$@"; ref=$2; shift 2 ;;
    --days)    arg_int "$@"; days=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done

source "${${(%):-%x}:A:h:h}/lib/product-paths.sh"

git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet "$ref^{commit}" >/dev/null \
  || log_die 1 "Không thấy $ref" "    chạy 'git fetch origin main --tags' rồi thử lại"
tag=$(git -C "$LYNKKEY_ROOT" tag -l 'v*' --sort=-creatordate | head -n1)
[[ -n $tag ]] || log_die 1 "Chưa có tag v* nào trong repo (đã fetch tag chưa?)."
tag_date=$(git -C "$LYNKKEY_ROOT" log -1 --format=%cs "$tag^{commit}")

all=$(git -C "$LYNKKEY_ROOT" rev-list --count "$tag..$ref")
product=("${(@f)$(git -C "$LYNKKEY_ROOT" log --reverse --format='%h %cs %s' "$tag..$ref" -- $product_paths)}")
product=(${product:#})

log_step "So $ref với $tag ($tag_date)"
log_detail "$all commit sau tag, ${#product} commit chạm sản phẩm"

if (( ${#product} == 0 )); then
  log_ok "Không có thay đổi sản phẩm nào chờ phát hành"
  log_facts "tag: $tag" "commits: $all" "product_commits: 0" "due: no"
  log_done "Chưa tới hạn beta"
  exit 0
fi

oldest_date=${${product[1]}[(w)2]}
waited=$(( ( $(date -j -f %F "$(date +%F)" +%s) - $(date -j -f %F "$oldest_date" +%s) ) / 86400 ))
for line in $product; do log_detail "$line"; done

if (( waited >= days )); then
  log_warn "Tới hạn beta: thay đổi sản phẩm cũ nhất ($oldest_date) đã chờ $waited ngày, hạn là $days ngày"
  log_hint "làm theo docs/internal/Releasing.md, mục \"Đường beta\""
  due=yes
else
  log_ok "Thay đổi sản phẩm cũ nhất ($oldest_date) đã chờ $waited ngày, hạn là $days ngày"
  due=no
fi
log_facts "tag: $tag" "commits: $all" "product_commits: ${#product}" "oldest_product_change: $oldest_date" "waited_days: $waited" "due: $due"
log_done "$( [[ $due == yes ]] && print "Tới hạn beta" || print "Chưa tới hạn beta" )"
