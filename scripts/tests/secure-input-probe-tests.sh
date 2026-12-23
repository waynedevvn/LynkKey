#!/bin/zsh
# Offline test of how scripts/research/secure-input/probe.sh checks its call: every bad call exits 2 before anything is built, held or registered.
# Side effects: none (build/secure-input-probe-test, deleted when it ends)
# What it covers: --help exits 0; no mode, an unknown argument, two modes, --hold without a
# number, out of 1…600 or not a number, --register on a missing path, a folder that is not a
# .app, and an .app that is not an InputMethodKit bundle all exit 2. No valid --hold or
# --register call runs here: those change the input source.
# Usage: scripts/tests/secure-input-probe-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
probe=$LYNKKEY_ROOT/scripts/research/secure-input/probe.sh
dir=$LYNKKEY_ROOT/build/secure-input-probe-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir/Plain.app/Contents" "$dir/NotAnApp"
/usr/libexec/PlistBuddy -c 'Add :CFBundleIdentifier string test.plain' "$dir/Plain.app/Contents/Info.plist" >/dev/null

expect_status "--help in phần đầu rồi thoát 0" 0 $probe --help
expect_status "không có chế độ thì thoát 2" 2 $probe
expect_status "tham số lạ thì thoát 2" 2 $probe --bogus
expect_status "hai chế độ cùng lúc thì thoát 2" 2 $probe --list --current
expect_status "--hold thiếu số giây thì thoát 2" 2 $probe --hold
expect_status "--hold 0 thì thoát 2" 2 $probe --hold 0
expect_status "--hold 601 thì thoát 2" 2 $probe --hold 601
expect_status "--hold không phải số thì thoát 2" 2 $probe --hold abc
expect_status "--register thiếu đường dẫn thì thoát 2" 2 $probe --register
expect_status "--register đường dẫn không có thì thoát 2" 2 $probe --register "$dir/Missing.app"
expect_status "--register thư mục không phải .app thì thoát 2" 2 $probe --register "$dir/NotAnApp"
expect_status "--register .app không phải bộ gõ thì thoát 2" 2 $probe --register "$dir/Plain.app"
test_done
