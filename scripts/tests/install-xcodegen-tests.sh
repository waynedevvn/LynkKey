#!/bin/zsh
# Offline test of the XcodeGen pin (scripts/build/install-xcodegen.sh) on an archive that is not it.
# Side effects: none
# What it covers: an archive with another SHA-256 is refused and its path is never printed; a missing
# file and a bad call stop.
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

test_done
