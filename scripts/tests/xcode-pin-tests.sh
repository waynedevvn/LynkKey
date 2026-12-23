#!/bin/zsh
# Offline test of the Xcode pin checks (scripts/lib/xcode-pin.sh).
# Side effects: none
# What it covers: version order past a two-digit minor, and a patch release.
# Usage: scripts/tests/xcode-pin-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
source "${${(%):-%x}:A:h:h}/lib/xcode-pin.sh"

log_step "So với bản ghim"
expect_eq "cùng bản" "$(xcode_against_pin 27.3 27.3)" same
expect_eq "mới hơn" "$(xcode_against_pin 27.4 27.3)" newer
expect_eq "mới hơn, số phụ hai chữ số" "$(xcode_against_pin 27.10 27.9)" newer
expect_eq "mới hơn, bản vá" "$(xcode_against_pin 27.3.1 27.3)" newer
expect_eq "cũ hơn" "$(xcode_against_pin 27.3 28.0)" older

test_done
