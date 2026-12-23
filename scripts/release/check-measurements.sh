#!/bin/zsh
# Checks that the numbers in site/src/data/measurements.json were measured on the code a release tag ships.
# Side effects: none (reads git only; no network)
# Shared by the release preflight (before the commit that is tagged) and build-release.sh (signed
# mode), so the "Đo được" section of the download page never shows numbers for other code.
#
# Usage:
#   scripts/release/check-measurements.sh --tag vX.Y.Z[-beta.N] [--commit SHA | --input FILE]
#     --tag     the release tag the numbers must carry (heavyLoad.tag).
#     --commit  the commit being tagged: the file is read as stored at that commit.
#     --input   preflight only, so not with --commit: the file to read instead of the working-tree
#               site/src/data/measurements.json. A relative path is read from the current directory.
# Without --commit it is the preflight before committing: the target is HEAD, the file is the
# working-tree one, and any change under the product paths (staged, unstaged or untracked) fails,
# since it would land in the commit that is tagged.
# Checks: heavyLoad.tag equals --tag; heavyLoad.commit (the heavy load run, D42) and
# engineTests.commit (the engine test count) are ancestors of the target; no product change
# (scripts/lib/product-paths.sh) lies between each of them and the target. Otherwise the run or the
# count was made on other code and must be redone on the new code.
# Exit status: 0 every check passes; 1 a check fails; 2 bad usage (a tag of the wrong shape or an --input
# that does not exist included).

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/product-paths.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
measurements_path=site/src/data/measurements.json

tag="" commit="" file=""
while (( $# )); do
  case $1 in
    --tag)     arg_value "$@"; tag=$2; shift 2 ;;
    --commit)  arg_value "$@"; commit=$2; shift 2 ;;
    --input)   arg_value "$@"; file=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $tag ]] || arg_missing "Cần --tag vX.Y.Z[-beta.N]"
[[ $tag == v<->.<->.<-> || $tag == v<->.<->.<->-beta.<-> ]] || log_die 2 "--tag cần dạng vX.Y.Z[-beta.N]; nhận '${tag}'."
[[ -z $commit || -z $file ]] || arg_conflict --commit --input
[[ -z $file || -f $file ]] || log_die 2 "Không thấy $file (--input)."

preflight=0; [[ -z $commit ]] && preflight=1
if (( preflight )); then
  target=$(git -C "$LYNKKEY_ROOT" rev-parse --verify HEAD) || log_die 1 "Không đọc được HEAD."
  file=${file:-$LYNKKEY_ROOT/$measurements_path}
  [[ -f $file ]] || log_die 1 "Không thấy $file."
  json=$(<"$file")
  source_label="$file (cây làm việc)"
else
  target=$(git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet "${commit}^{commit}") || log_die 1 "Không thấy commit $commit trong repo."
  json=$(git -C "$LYNKKEY_ROOT" show "${target}:${measurements_path}" 2>/dev/null) \
    || log_die 1 "Commit ${target[1,7]} không có $measurements_path."
  source_label="$measurements_path tại ${target[1,7]}"
fi
target_short=${target[1,7]}
jq -e 'type == "object"' <<< "$json" >/dev/null 2>&1 || log_die 1 "$source_label không phải JSON object hợp lệ."

log_step "Số đo của $tag so với ${target_short}"
log_detail "đọc $source_label"
failed=0
fail() { log_error "$1"; shift; (( $# )) && log_hint "$@"; failed=1; }

if (( preflight )); then
  changed=("${(@f)$(git -C "$LYNKKEY_ROOT" status --porcelain --untracked-files=all -- $product_paths)}")
  changed=(${changed:#})
  if (( ${#changed} )); then
    fail "Cây làm việc hoặc index có ${#changed} thay đổi sản phẩm chưa commit; chúng sẽ nằm trong commit được tag, ngoài số đo:" "${(@)changed}"
  else
    log_ok "Cây làm việc và index không có thay đổi sản phẩm so với HEAD"
  fi
fi

recorded_tag=$(jq -r '.heavyLoad.tag // empty' <<< "$json")
if [[ -z $recorded_tag ]]; then
  fail "heavyLoad.tag trống hoặc không có trong $source_label: số đo không gắn với bản phát hành nào." \
    "chạy scripts/selftest/load/heavy.sh --record --tag $tag"
elif [[ $recorded_tag != "$tag" ]]; then
  fail "heavyLoad.tag là $recorded_tag, không phải $tag: số đo thuộc bản phát hành khác." \
    "chạy lại bài tải nặng trên commit sẽ tag: scripts/selftest/load/heavy.sh --record --tag $tag"
else
  log_ok "heavyLoad.tag là $tag"
fi

# check_measured_commit LABEL JQ_PATH REDO: the measured commit is an ancestor of the target with no product change since.
check_measured_commit() {
  local label=$1 jq_path=$2 redo=$3 measured full offending
  measured=$(jq -r "$jq_path // empty" <<< "$json")
  if [[ ! $measured =~ ^[0-9a-f]{7,40}$ ]]; then
    fail "$label không phải mã commit (nhận '${measured:-trống}')."
    return
  fi
  if ! full=$(git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet "${measured}^{commit}"); then
    fail "$label ($measured) không phải commit có trong repo."
    return
  fi
  if ! git -C "$LYNKKEY_ROOT" merge-base --is-ancestor "$full" "$target"; then
    fail "$label (${full[1,7]}) không phải tổ tiên của ${target_short}: số đo không thuộc lịch sử của commit được tag."
    return
  fi
  offending=("${(@f)$(git -C "$LYNKKEY_ROOT" log --format='%h %s' "$full..$target" -- $product_paths)}")
  offending=(${offending:#})
  if (( ${#offending} )); then
    fail "Từ $label (${full[1,7]}) tới ${target_short} có ${#offending} commit đổi sản phẩm, nên số đo không phải của mã sẽ phát hành: $redo" "${(@)offending}"
  else
    log_ok "$label (${full[1,7]}): không có thay đổi sản phẩm tới ${target_short}"
  fi
}
check_measured_commit "heavyLoad.commit" '.heavyLoad.commit' "chạy lại bài tải nặng trên mã mới (scripts/selftest/load/heavy.sh --record --tag $tag)."
check_measured_commit "engineTests.commit" '.engineTests.commit' "đếm lại ca test engine trên mã mới (swift test --package-path Packages/LynkKeyEngine) và ghi engineTests."

log_facts "tag: $tag" "target: $target_short" "mode: $( (( preflight )) && print preflight || print commit )" \
  "heavy_load_tag: ${recorded_tag:-none}" "failed: $failed"
if (( failed )); then
  log_done "Số đo không khớp mã của $tag"
  exit 1
fi
log_done "Số đo khớp mã của $tag"
