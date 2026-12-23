#!/bin/zsh
# Checks that Swift code is formatted by swift-format with the repository's .swift-format.
# Side effects: none; with --fix: writes repo files
#
# Usage: scripts/check-format/check.sh [--all | --fix]
#
# Default: the staged Swift files, as the index holds them (.githooks/pre-commit runs this mode).
# The mode flags exclude one another.
#   --all        every tracked Swift file (scripts/dev/test-all.sh runs this mode)
#   --fix        format every tracked Swift file in place, then check them like --all
#   -h, --help   print this text
# swift-format is the one in the Swift toolchain of the selected Xcode (`xcrun swift format`).
# The check is `swift format lint --strict`: a file fails on any finding, including a rule that
# `swift format format` cannot fix by itself (a name that is not lowerCamelCase, a `forEach`).
# Exit status: 0 every file passes, 1 a finding (one line per finding as file:line), 2 a bad call
# or no swift-format in the toolchain.
# Output (Vietnamese, via scripts/lib/log.sh): the findings, then the verdict.
set -uo pipefail
here=${0:A:h}
root=${here:h:h}
source "$root/scripts/lib/log.sh"
source "$root/scripts/lib/args.sh"

mode=''
while (( $# )); do
  case $1 in
    --all)     arg_mode mode all; shift ;;
    --fix)     arg_mode mode fix; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
mode=${mode:-staged}
cd "$root"
config=$root/.swift-format
xcrun swift format --version >/dev/null 2>&1 \
  || log_die 2 "Không có swift-format trong toolchain (xcrun swift format); chọn Xcode bằng xcode-select"

if [[ $mode == staged ]]; then
  files=(${(f)"$(git diff --cached --name-only --diff-filter=ACMR -- '*.swift')"})
else
  files=(${(f)"$(git ls-files -- '*.swift')"})
fi
if (( $#files == 0 )); then
  log_done "Không có file Swift nào để kiểm"
  exit 0
fi

if [[ $mode == fix ]]; then
  xcrun swift format format --in-place --parallel --configuration $config -- $files \
    || log_die 1 "swift format format lỗi (xem trên)"
fi

# The staged mode checks the index, not the working tree: a copy of the staged files.
dir=$root
if [[ $mode == staged ]]; then
  dir=$(mktemp -d) || log_die 2 "Không tạo được thư mục tạm"
  trap 'rm -rf $dir' EXIT
  git checkout-index --prefix=$dir/ -- $files || log_die 2 "git checkout-index lỗi"
fi

out=$(cd $dir && xcrun swift format lint --strict --parallel --configuration $config -- $files 2>&1)
rc=$?
if (( rc == 0 )); then
  log_done "$#files file Swift đúng định dạng"
  exit 0
fi
typeset -i findings=0
for line in ${(f)out}; do
  line=${line#$dir/}
  if [[ $line == *': '(warning|error)': '* ]]; then
    findings+=1
    log_error "${line%%: (warning|error): *}: ${line#*: (warning|error): }"
  else
    log_detail "$line"
  fi
done
log_hint "sửa tự động: scripts/check-format/check.sh --fix; tên và forEach sửa tay"
log_die 1 "$findings chỗ chưa đúng định dạng trong $#files file Swift"
