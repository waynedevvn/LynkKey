#!/bin/zsh
# Offline test of scripts/dev/install-app.sh's options and of the Release worktree helper
# Side effects: builds (build/install-app-test, deleted when it ends)
# No build and no install: the options are the calls that stop before anything happens, and the
# worktree is made in a temporary git repo.
# What it covers: --help exits 0; an unknown argument, --ref without a value, --ref with an
# unknown commit and every pair of flags that do not go together exit 2; the worktree is created
# detached, moved to another commit, left alone when tracked files in it have changes, created
# again after its directory was deleted, and the exclude line is written once.
# Usage: scripts/tests/install-app-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
source "$LYNKKEY_ROOT/scripts/lib/release-worktree.sh"
export LYNKKEY_OUTPUT=plain
dir=$LYNKKEY_ROOT/build/install-app-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir"

install=$LYNKKEY_ROOT/scripts/dev/install-app.sh

log_step "Trợ giúp và gọi sai"
expect_status "--help thoát 0" 0 $install --help
expect_status "tham số lạ" 2 $install --bogus
expect_status "--ref thiếu giá trị" 2 $install --ref
expect_status "--ref theo sau là một cờ khác" 2 $install --ref --debug
expect_status "--ref với commit không có trong repo" 2 $install --ref no-such-commit-0123456
expect_status "--no-build và --build-only" 2 $install --no-build --build-only
expect_status "--ref và --main" 2 $install --ref HEAD --main
expect_status "--ref và --debug" 2 $install --ref HEAD --debug
expect_status "--ref và --no-build" 2 $install --ref HEAD --no-build
expect_status "--ref và --build-only" 2 $install --ref HEAD --build-only
expect_status "--main và --debug" 2 $install --main --debug
expect_status "--main và --no-build" 2 $install --main --no-build
expect_status "--main và --build-only" 2 $install --main --build-only
expect_status "thứ tự cờ không đổi kết quả" 2 $install --debug --main

log_step "Worktree của bản Release"
repo=$dir/repo
wt=$repo/.claude/worktrees/release
git init -q $repo
g() { git -C $repo -c user.name=test -c user.email=test@example.com -c commit.gpgsign=false "$@"; }
print one > $repo/file.txt
mkdir -p $repo/Config
print "Config/Local.xcconfig" > $repo/.gitignore
g add -A; g commit -q -m "feat: first"
print two > $repo/file.txt
g commit -q -am "feat: second"
c1=$(g rev-parse HEAD~1); c2=$(g rev-parse HEAD)
print "DEVELOPMENT_TEAM = TESTTEAM" > $repo/Config/Local.xcconfig
exclude=$repo/.git/info/exclude

expect_status "tạo worktree ở commit cũ" 0 lynkkey_worktree_prepare $repo $wt $c1
expect_eq "worktree đang ở commit cũ" "$(git -C $wt rev-parse HEAD)" $c1
expect_status "HEAD của worktree không gắn với nhánh nào" 1 git -C $wt symbolic-ref -q HEAD
expect_eq "nội dung file ở commit cũ" "$(cat $wt/file.txt)" one
expect_eq "Config/Local.xcconfig được chép vào worktree" "$(cat $wt/Config/Local.xcconfig)" "DEVELOPMENT_TEAM = TESTTEAM"
expect_eq "dòng exclude được ghi một lần" "$(grep -c 'claude/worktrees' $exclude)" 1
expect_eq "cây chính không thấy worktree là file chưa theo dõi" "$(g status --porcelain | grep -c worktrees)" 0

expect_status "chuyển worktree sang commit khác" 0 lynkkey_worktree_prepare $repo $wt $c2
expect_eq "worktree đang ở commit mới" "$(git -C $wt rev-parse HEAD)" $c2
expect_eq "ghi lại dòng exclude không thêm dòng" "$(grep -c 'claude/worktrees' $exclude)" 1

print untracked > $wt/scratch.txt
expect_status "file chưa theo dõi không chặn" 0 lynkkey_worktree_prepare $repo $wt $c1
rm -f $wt/scratch.txt

print edited > $wt/file.txt
expect_status "worktree có thay đổi chưa commit thì dừng" 1 lynkkey_worktree_prepare $repo $wt $c2
expect_eq "worktree vẫn ở commit cũ khi dừng" "$(git -C $wt rev-parse HEAD)" $c1
expect_eq "thay đổi của người dùng còn nguyên" "$(cat $wt/file.txt)" edited
dirty_out=$(lynkkey_worktree_prepare $repo $wt $c2 2>&1)
expect_eq "câu báo lỗi nêu đường dẫn worktree" "$([[ $dirty_out == *"$wt"* ]] && print yes)" yes
git -C $wt checkout -q -- file.txt

rm -rf $wt
expect_status "tạo lại worktree sau khi xoá thư mục" 0 lynkkey_worktree_prepare $repo $wt $c2
expect_eq "worktree tạo lại ở đúng commit" "$(git -C $wt rev-parse HEAD)" $c2
expect_eq "dòng exclude vẫn chỉ một" "$(grep -c 'claude/worktrees' $exclude)" 1

expect_status "commit không có trong repo" 1 lynkkey_worktree_prepare $repo $wt no-such-commit
rm -rf $wt; mkdir -p $wt
expect_status "thư mục có sẵn không phải worktree" 1 lynkkey_worktree_prepare $repo $wt $c1
expect_eq "thư mục có sẵn không bị đụng tới" "$(ls -A $wt | wc -l | tr -d ' ')" 0

# The errors the helper printed above were the cases' expected answers, not this run's.
rm -f -- $_lynkkey_worst_file
test_done
