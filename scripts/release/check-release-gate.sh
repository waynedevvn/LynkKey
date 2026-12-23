#!/bin/zsh
# Checks that a release tag may be built or promoted: its commit is on origin/main and every test passed on it on this Mac.
# Side effects: none
# Shared by build-release.sh (signed mode) and promote-release.sh, so the same rule holds for
# both. Without it a tag on a commit nobody tested, or one that never reached
# main, would ship to everyone through the appcast.
#
# Usage:
#   scripts/release/check-release-gate.sh --tag vX.Y.Z[-beta.N] [--commit SHA]
#     --tag     the release tag. Its commit is the one checked (the tag must exist, unless --commit).
#     --commit  check this commit instead of the tag's: for a build before the tag exists.
# Needs origin/main fetched (git fetch origin main) and the record scripts/dev/test-all.sh leaves in
# build/test-all/passed.
# Exit status: 0 both checks pass; 1 a check fails (a tag or commit the repo does not have included); 2 bad usage
# (a tag of the wrong shape included).

set -euo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}

tag="" commit=""
while (( $# )); do
  case $1 in
    --tag)     arg_value "$@"; tag=$2; shift 2 ;;
    --commit)  arg_value "$@"; commit=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $tag ]] || arg_missing "Cần --tag vX.Y.Z[-beta.N]"
[[ $tag == v<->.<->.<->(|-beta.<->) ]] || log_die 2 "--tag cần dạng vX.Y.Z hoặc vX.Y.Z-beta.N; nhận '$tag'."
if [[ -z $commit ]]; then
  commit=$(git -C "$LYNKKEY_ROOT" rev-list -n1 "$tag" 2>/dev/null) || log_die 1 "Không thấy tag $tag trong repo (đã fetch tag chưa?)."
else
  full=$(git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet "$commit^{commit}") || log_die 1 "Không thấy commit $commit trong repo."
  commit=$full
fi
short=${commit[1,9]}

git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet origin/main >/dev/null \
  || log_die 1 "Không thấy origin/main: chạy 'git fetch origin main' rồi thử lại."
git -C "$LYNKKEY_ROOT" merge-base --is-ancestor "$commit" origin/main \
  || log_die 1 "Commit $short của $tag không nằm trong origin/main: chỉ phát hành commit đã lên main (đã đẩy main chưa? 'git fetch origin main')."
log_ok "Commit $short nằm trong origin/main"

passed=$(cat "$LYNKKEY_ROOT/build/test-all/passed" 2>/dev/null) || passed=""
[[ $passed == "$commit" ]] \
  || log_die 1 "Chưa có lần chạy đủ test đạt trên commit $short: chạy scripts/dev/test-all.sh trên đúng commit đó."
log_ok "Mọi test đã đạt trên commit $short"
