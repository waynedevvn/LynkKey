#!/bin/zsh
# Offline test of the XcodeGen pin (scripts/build/install-xcodegen.sh) on an archive that is not it.
# Side effects: none
# What it covers: an archive with another SHA-256 is refused and its path is never printed; a missing
# file and a bad call stop; both workflows take XcodeGen from the script, not from Homebrew.
# Usage: scripts/tests/install-xcodegen-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
root=${0:A:h:h:h}
source "$root/scripts/lib/log.sh"
source "$root/scripts/lib/test.sh"
script=$root/scripts/build/install-xcodegen.sh
work=$(mktemp -d "${${TMPDIR:-/tmp}%/}/lynkkey-xcodegen-test.XXXXXX")
trap 'command rm -rf "$work"' EXIT
print -r -- "not XcodeGen" > "$work/other.zip"

log_step "Gói tải về"
expect_status "SHA-256 khác bản ghim thì từ chối" 1 "$script" --input "$work/other.zip"
expect_eq "gói bị từ chối không in đường dẫn" "$("$script" --input "$work/other.zip" 2>/dev/null)" ""
expect_status "không có file thì dừng" 1 "$script" --input "$work/missing.zip"
expect_status "thiếu giá trị của --input" 2 "$script" --input

log_step "Workflow"
for workflow in release test; do
  text=$(grep -vE '^ *#' "$root/.github/workflows/$workflow.yml")
  expect_eq "$workflow.yml không cài XcodeGen bằng Homebrew" "$(( ${text[(I)brew install xcodegen]} ))" 0
  expect_eq "$workflow.yml dùng bản ghim" "$(( ${text[(I)scripts/build/install-xcodegen.sh]} > 0 ))" 1
done
test_done
