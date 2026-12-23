#!/bin/zsh
# Offline test of scripts/release/readiness.sh and scripts/lib/release-tags.sh
# Side effects: builds (build/readiness-test, deleted when it ends)
# The five check scripts are stand-ins in a temporary directory (LYNKKEY_RELEASE_CHECKS) that exit with
# the status each case sets, so no network and no measurement is used.
# What it covers: --help exits 0; an unknown argument, --tag without a value, a tag of the wrong
# shape and an unknown commit exit as documented; the next beta of a beta tag and none after a
# stable one; every check passing gives 0 and ready: yes; one failing check gives 1, names it and
# its fix; a due beta is a warning, not a failure. The summary block is read in the agent output.
# Usage: scripts/tests/readiness-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
source "$LYNKKEY_ROOT/scripts/lib/release-tags.sh"
export LYNKKEY_OUTPUT=plain
dir=$LYNKKEY_ROOT/build/readiness-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir/checks"

readiness=$LYNKKEY_ROOT/scripts/release/readiness.sh
head=$(git -C "$LYNKKEY_ROOT" rev-parse HEAD)

log_step "Trợ giúp và gọi sai"
expect_status "--help thoát 0" 0 $readiness --help
expect_status "tham số lạ" 2 $readiness --bogus
expect_status "--tag thiếu giá trị" 2 $readiness --tag
expect_status "--tag sai dạng" 2 $readiness --tag 0.1.0-beta.6 --commit $head
expect_status "--commit không có trong repo" 1 $readiness --tag v0.1.0-beta.6 --commit no-such-commit-0123456

log_step "Tag tiếp theo"
expect_eq "beta tiếp theo của beta.5" "$(release_next_beta v0.1.0-beta.5)" v0.1.0-beta.6
expect_eq "beta tiếp theo của beta.9 là beta.10" "$(release_next_beta v1.2.3-beta.9)" v1.2.3-beta.10
expect_status "bản chính thức không có beta tiếp theo" 1 release_next_beta v0.1.0
expect_status "tag beta đúng dạng" 0 release_is_tag v0.1.0-beta.6
expect_status "tag chính thức đúng dạng" 0 release_is_tag v0.1.0
expect_status "thiếu chữ v là sai dạng" 1 release_is_tag 0.1.0

# Stand-in for one check script: exits with the status in $dir/status/<name> (0 when absent).
stub() { # name [extra lines printed before exiting]
  mkdir -p "$dir/status"
  {
    print '#!/bin/zsh'
    print -r -- "${2-}"
    print -r -- "exit \$(cat $dir/status/$1 2>/dev/null || print 0)"
  } > "$dir/checks/$1"
  chmod +x "$dir/checks/$1"
}
stub pending.sh 'print "due: ${DUE:-no}"; print "waited_days: 3"'
stub compose-notes.sh 'print "✗ Thiếu file ghi chú" >&2'
stub check-measurements.sh
stub check-release-gate.sh
stub check-appcast.sh
run() { LYNKKEY_OUTPUT=agent LYNKKEY_RELEASE_CHECKS=$dir/checks $readiness --tag v9.9.9-beta.1 --commit $head 2>&1; }

log_step "Gộp kết quả"
expect_status "mọi bước đạt thì thoát 0" 0 run
expect_eq "mọi bước đạt thì ready: yes" "$(run | sed -n 's/^ready: //p')" yes
print 1 > $dir/status/compose-notes.sh
expect_status "một bước không đạt thì thoát 1" 1 run
out=$(run)
expect_eq "tóm tắt ghi bước không đạt" "$(print -r -- "$out" | sed -n 's/^notes: //p')" fail
expect_eq "tóm tắt ghi ready: no" "$(print -r -- "$out" | sed -n 's/^ready: //p')" no
expect_eq "in lỗi của script kiểm" "$(print -r -- "$out" | grep -c 'Thiếu file ghi chú')" 1
expect_eq "in cách sửa" "$(print -r -- "$out" | grep -c 'sửa: viết scripts/release/notes/9.9.9-beta.1.md')" 1
rm $dir/status/compose-notes.sh
expect_status "tới hạn beta không làm lần kiểm hỏng" 0 env DUE=yes LYNKKEY_RELEASE_CHECKS=$dir/checks $readiness --tag v9.9.9-beta.1 --commit $head
expect_eq "tới hạn beta ghi due: yes" "$(DUE=yes run | sed -n 's/^due: //p')" yes

test_done
