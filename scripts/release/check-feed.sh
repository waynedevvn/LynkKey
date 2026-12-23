#!/bin/zsh
# Compares the Sparkle feed users read with updates/appcast.xml of a commit.
# Side effects: network (one GET of the feed; writes only a temp file)
# Sparkle offers what the feed says, so a release is out only once the served bytes are those in git.
#
# Usage: scripts/release/check-feed.sh [--ref REF]
#   --ref REF   the commit whose file is expected (default origin/main: fetch first)
# Exit status: 0 same bytes; 1 different, or one of them cannot be read; 2 bad usage.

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
url=$(sed -n 's/^ *LYNKKEY_SPARKLE_FEED_URL: *//p' "$LYNKKEY_ROOT/project.yml")

work=$(mktemp -d "${TMPDIR:-/tmp}/lynkkey-feed.XXXXXX")
trap 'command rm -rf "$work"' EXIT

git -C "$LYNKKEY_ROOT" show "${ref}:updates/appcast.xml" > "$work/expected.xml" 2>"$work/error" \
  || log_die "Không đọc được updates/appcast.xml ở $ref: $(<"$work/error")" "Đã fetch chưa? git fetch origin main"
# The query makes the servers in between ask GitHub again.
curl -fsSL --max-time 30 --retry 2 -o "$work/served.xml" "$url?$RANDOM" 2>"$work/error" \
  || log_die "Không tải được $url: $(<"$work/error")"
cmp -s "$work/expected.xml" "$work/served.xml" \
  || log_die 1 "$url khác updates/appcast.xml ở $ref: GitHub Pages chưa phát commit này."
log_done "$url đúng là updates/appcast.xml ở $ref"
