#!/bin/zsh
# Checks that the appcast the site serves is the one in git, byte for byte, and is never cached for long.
# Side effects: network (one GET of https://lynkkey.codefastlabs.com/appcast.xml; writes only a temp file)
# Sparkle in every installed Lynk Key reads that URL, and the appcast goes through the site's build
# (site/vercel.json), so after each production deployment this compares what the site serves with
# site/appcast.xml of the commit that was deployed. It also checks the response header
# Cache-Control holds max-age=0 and must-revalidate: Sparkle must always see the newest appcast.
# It also checks that docs/Overview.md at the same ref names, in backticks, the tag of the newest item
# of that appcast: the publish commit updates both (the "Đang ở đâu" section).
# docs/internal/Releasing.md ("Vercel", "Công bố") and site.yml (job on deployment_status) call it.
#
# Usage: scripts/release/check-site-appcast.sh [--ref REF]
#   --ref REF   the commit whose site/appcast.xml is the expected file (default origin/main: reading
#               it changes nothing). site.yml passes the SHA of the deployment.
#   LYNKKEY_SITE_URL overrides the site address (default https://lynkkey.codefastlabs.com), for a preview deployment.
# Exit status: 0 the bytes are equal and the header is right; 1 they are not or the download failed;
# 2 bad usage.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}

ref=origin/main
while (( $# )); do
  case $1 in
    --ref)     arg_value "$@"; ref=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
url=${LYNKKEY_SITE_URL:-https://lynkkey.codefastlabs.com}/appcast.xml

work=$(mktemp -d "${TMPDIR:-/tmp}/lynkkey-site-appcast.XXXXXX")
trap 'command rm -rf "$work"' EXIT

log_step "Appcast trong git ($ref) và trên trang"
git -C "$LYNKKEY_ROOT" show "${ref}:site/appcast.xml" > "$work/expected.xml" 2>"$work/git-error" \
  || log_die "Không đọc được site/appcast.xml ở $ref: $(<"$work/git-error")" "Đã fetch chưa? git fetch origin main"

# -f: an HTTP error status is a failure, not a body to compare. -D: the response headers.
curl -fsS --max-time 30 --retry 2 -D "$work/headers" -o "$work/served.xml" "$url" 2>"$work/curl-error" \
  || log_die "Không tải được $url: $(<"$work/curl-error")"

failed=0
if cmp -s "$work/expected.xml" "$work/served.xml"; then
  log_ok "Appcast trên trang giống từng byte site/appcast.xml ở $ref"
else
  log_error "Appcast trên trang khác site/appcast.xml ở $ref (trang $(wc -c < "$work/served.xml" | tr -d ' ') byte, git $(wc -c < "$work/expected.xml" | tr -d ' ') byte)."
  log_hint "Vercel chưa triển khai xong commit này, hoặc bản dựng đã đổi appcast. Xem diff: diff <(git show ${ref}:site/appcast.xml) <(curl -s $url)"
  failed=1
fi

# curl -D keeps every response of a redirect chain; the last block is the one that served the file.
cache_control=${(L)$(awk '/^HTTP\// { v = "" } tolower($1) == "cache-control:" { sub(/^[^:]*:[ \t]*/, ""); sub(/\r$/, ""); v = $0 } END { print v }' "$work/headers")}
max_age_zero='(^|[ ,])max-age=0($|[ ,])'
if [[ $cache_control =~ $max_age_zero && $cache_control == *must-revalidate* ]]; then
  log_ok "Cache-Control: $cache_control"
else
  log_error "Cache-Control là '${cache_control:-(không có)}', cần có max-age=0 và must-revalidate (site/vercel.json)."
  log_hint "Sparkle phải luôn đọc appcast mới; một header cache dài làm bản cập nhật tới chậm."
  failed=1
fi

# The newest item is the first enclosure. Overview.md says which release is the newest, and the publish commit
# changes both files together (docs/internal/Releasing.md, "Đường beta" step 7).
newest=$(sed -n 's|.*<enclosure url="[^"]*/download/\([^/"]*\)/.*|\1|p' "$work/expected.xml" | head -1)
if [[ -z $newest ]]; then
  log_error "Không đọc được tag của mục mới nhất trong site/appcast.xml ở $ref."
  failed=1
elif [[ $(git -C "$LYNKKEY_ROOT" show "${ref}:docs/Overview.md" 2>"$work/git-error") == *"\`$newest\`"* ]]; then
  log_ok "docs/Overview.md ở $ref nêu \`$newest\`, bản mới nhất của appcast"
else
  log_error "docs/Overview.md ở $ref không nêu \`$newest\`, bản mới nhất của site/appcast.xml."
  log_hint "Sửa mục \"Đang ở đâu\" trong docs/Overview.md (tag trong dấu huyền, ngày ra bản), trong cùng commit với appcast.xml (docs/internal/Releasing.md)."
  failed=1
fi

(( failed == 0 )) || exit 1
log_done "Appcast trên trang đúng"
