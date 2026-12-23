#!/bin/zsh
# Offline test of scripts/selftest/typing/regression-ledger.sh, the ledger behind
# regression.sh --changed, in a throwaway git repository.
# Side effects: none
#
# Usage: scripts/tests/regression-ledger-tests.sh
#
# Cases: no ledger; a pass on the same commit; a pass on a commit that changed only a document, a
# test or a CLAUDE.md file; a pass on a commit that changed product code; a newer wrong row after a
# pass; a newer pass after a wrong row; a wrong row on other product code that does not hide a
# pass; another key; a commit the repository does not have; the key covers every field.
#
# Exit status: 0 every case passed; 1 at least one failed.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/test.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT
REPO=$WORK/repo
REGRESSION_LEDGER_REPO=$REPO
source $ROOT/scripts/selftest/typing/regression-ledger.sh

git init -q $REPO
g() { git -C $REPO -c user.name=test -c user.email=test@example.invalid "$@"; }
commit_file() { # path text → prints the new commit
  mkdir -p $REPO/${1:h}
  print -r -- "$2" > $REPO/$1
  g add -A && g commit -q -m "$1" && g rev-parse --short=7 HEAD
}
C1=$(commit_file Apps/LynkKeyInputMethod/Sources/Controller.swift one)
C2=$(commit_file docs/Notes.md note)
C3=$(commit_file Apps/LynkKeyInputMethod/Tests/ControllerTests.swift test)
C4=$(commit_file Apps/LynkKeyInputMethod/CLAUDE.md rules)
C5=$(commit_file Packages/LynkKeyEngine/Sources/LynkKeyEngine/Engine.swift two)

LEDGER=$WORK/ledger.tsv
KEY=$(regression_ledger_key 26C62 "Apple M3 Max" settings system pace chrome 159 word-edits keys expect)
OTHER=$(regression_ledger_key 26C62 "Apple M3 Max" settings system pace safari 27.3 word-edits keys expect)
row() { regression_ledger_append $LEDGER "2026-12-20 10:00:0$1" $2 $3 Debug $4 chrome word-edits build/regression/x; }
unchanged() { regression_ledger_unchanged $LEDGER $1 $KEY; }

expect_status "chưa có sổ: gõ lại" 1 unchanged $C1

row 1 pass $C1 $KEY
expect_eq "đạt trên cùng commit: bỏ qua, in commit và giờ" "$(unchanged $C1)" "$C1 2026-12-20 10:00:01"
expect_eq "sổ mới có dòng tiêu đề" "$(head -1 $LEDGER | cut -f1-3)" $'date\tresult\tcommit'
expect_status "commit sau chỉ đổi tài liệu, test và CLAUDE.md: bỏ qua" 0 unchanged $C4
expect_status "commit sau đổi mã engine: gõ lại" 1 unchanged $C5

row 2 wrong $C2 $KEY
expect_status "dòng sai mới hơn trên cùng mã sản phẩm: gõ lại" 1 unchanged $C4

row 3 pass $C3 $KEY
expect_status "dòng đạt mới hơn dòng sai: bỏ qua" 0 unchanged $C4

row 4 wrong $C5 $KEY
expect_status "dòng sai trên mã sản phẩm khác không che dòng đạt" 0 unchanged $C1

row 5 pass $C1 $OTHER
expect_status "khoá khác (app khác) không tính" 1 regression_ledger_unchanged $LEDGER $C5 $OTHER

expect_status "commit không có trong repo: gõ lại" 1 unchanged deadbee

expect_status "khoá đổi khi một trường đổi" 1 test "$KEY" = "$(regression_ledger_key 26C62 "Apple M3 Max" settings system pace chrome 160 word-edits keys expect)"
expect_status "khoá không lẫn ranh giới giữa các trường" 1 test "$(regression_ledger_key ab c)" = "$(regression_ledger_key a bc)"

test_done
