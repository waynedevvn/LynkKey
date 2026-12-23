#!/bin/zsh
# Says whether a beta can be tagged on a commit: runs, in one place, every check of the beta path that needs no build and no screen.
# Side effects: network (reads git and, through gh, GitHub; creates nothing; does not fetch)
#
# Usage:
#   scripts/release/readiness.sh [--tag vX.Y.Z[-beta.N]] [--commit SHA]
#     --tag     the tag the commit would get (default: the beta after the newest v* tag; required
#               when that tag is a stable release)
#     --commit  the commit that would be tagged (default origin/main)
# Run 'git fetch origin main --tags' first: the answer is about the refs this clone has.
#
# Checks, each by the script that owns it (docs/internal/Releasing.md, "Đường beta"):
#   due           pending.sh: whether a beta is due (a warning, never a failure)
#   notes         compose-notes.sh --check: the notes file of the version
#   measurements  check-measurements.sh --commit: heavy load (D42) and engine test count carry the tag
#                 and were measured on the commit's product code
#   gate          check-release-gate.sh --commit: the commit is on origin/main and Test passed on it
#   appcast       check-appcast.sh: the appcast on origin/main holds the newest published beta
# Not checked, as no script can: the L3 run before a release (CONTRIBUTING.md, "Chọn test theo thay
# đổi") and the releaser's approval to tag.
# Environment: LYNKKEY_RELEASE_CHECKS, a directory holding the five scripts above in place of
# scripts/release; only scripts/tests/readiness-tests.sh sets it.
# Exit status: 0 every check passes; 1 a check fails or the commit is not found; 2 bad usage (a tag of
# the wrong shape, or no --tag after a stable release, included).

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/release-tags.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
checks_dir=${LYNKKEY_RELEASE_CHECKS:-$LYNKKEY_ROOT/scripts/release}

tag="" commit=origin/main
while (( $# )); do
  case $1 in
    --tag)     arg_value "$@"; tag=$2; shift 2 ;;
    --commit)  arg_value "$@"; commit=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done

sha=$(git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet "$commit^{commit}") \
  || log_die 1 "Không thấy commit $commit" "    chạy 'git fetch origin main --tags' rồi thử lại"
short=${sha[1,8]}

if [[ -z $tag ]]; then
  latest=$(git -C "$LYNKKEY_ROOT" tag -l 'v*' --sort=-creatordate | head -n1)
  [[ -n $latest ]] || log_die 2 "Chưa có tag v* nào: cần --tag."
  tag=$(release_next_beta "$latest") \
    || log_die 2 "Tag mới nhất $latest là bản chính thức: cần --tag cho bản tiếp theo."
fi
release_is_tag "$tag" || log_die 2 "--tag cần dạng vX.Y.Z hoặc vX.Y.Z-beta.N; nhận '$tag'."

log_step "Kiểm $tag trên commit $short"

# Runs one check script and keeps its output; prints the script's own warnings and errors when it fails.
typeset -A result
run_check() { # name fix script args...
  local name=$1 fix=$2 script=$3; shift 3
  local out rc
  out=$(LYNKKEY_OUTPUT=plain NO_COLOR=1 "$checks_dir/$script" "$@" 2>&1); rc=$?
  if (( rc == 0 )); then
    result[$name]=ok
    log_ok "$name: đạt"
  else
    result[$name]=fail
    log_error "$name: không đạt ($script, mã $rc)"
    print -r -- "$out" | grep -E '^(✗|!) |^    ' | grep -v '^    [0-9a-f]\{7,\} ' | head -n 8 | while IFS= read -r line; do
      log_hint "${line#    }"
    done
    log_hint "sửa: $fix"
  fi
  return 0
}

pending_out=$(LYNKKEY_OUTPUT=agent "$checks_dir/pending.sh" --ref "$sha" 2>&1)
due=$(print -r -- "$pending_out" | sed -n 's/^due: //p' | head -n1)
waited=$(print -r -- "$pending_out" | sed -n 's/^waited_days: //p' | head -n1)
case $due in
  yes) log_warn "due: tới hạn beta, thay đổi sản phẩm cũ nhất đã chờ $waited ngày" ;;
  no)  log_ok "due: chưa tới hạn beta" ;;
  *)   due=unknown; log_warn "due: pending.sh không trả lời"; log_hint "chạy scripts/release/pending.sh để xem lỗi" ;;
esac

version=${tag#v}
run_check notes "viết scripts/release/notes/$version.md (docs/internal/Releasing.md, \"Đường beta\", bước 2)" \
  compose-notes.sh --tag "$tag" --check
run_check measurements "cài bản Debug của commit rồi chạy scripts/selftest/load/heavy.sh --record --tag $tag (chiếm màn hình, cần người bảo trì đồng ý) và cập nhật engineTests" \
  check-measurements.sh --tag "$tag" --commit "$sha"
run_check gate "đẩy commit lên main và đợi workflow Test đạt trên đúng commit đó" \
  check-release-gate.sh --tag "$tag" --commit "$sha"
run_check appcast "công bố xong bản trước bằng scripts/release/publish.sh" \
  check-appcast.sh

failed=(${(ok)result[(R)fail]})
ready=$(( ${#failed} == 0 ))
log_facts "tag: $tag" "commit: $short" "due: $due" \
  "notes: ${result[notes]}" "measurements: ${result[measurements]}" "gate: ${result[gate]}" "appcast: ${result[appcast]}" \
  "ready: $( (( ready )) && print yes || print no )" \
  "not_checked: L3 run, approval to tag"
if (( ready )); then
  log_done "Đủ điều kiện tag $tag trên $short (còn lượt L3 và lời đồng ý tag)"
  exit 0
fi
log_done "Chưa tag được $tag: ${(j:, :)failed} không đạt"
exit 1
