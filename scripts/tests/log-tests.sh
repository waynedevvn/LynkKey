#!/bin/zsh
# Offline test of the live phase rows of scripts/lib/log.sh, through a sample script in a
# pseudo-terminal.
# Side effects: none (build/log-test, deleted when it ends)
# What it covers: a status set in a subshell shows and leaves no spinner behind when the phase
# ends; a script that exits with a phase open ends that row as stopped, once.
# Usage: scripts/tests/log-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
dir=$LYNKKEY_ROOT/build/log-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir"

cat > $dir/sample.sh <<EOF
#!/bin/zsh
set -euo pipefail
source "$LYNKKEY_ROOT/scripts/lib/log.sh"
log_plan Build Install
log_phase Build "start"
( log_phase_status "in subshell"; sleep 0.4 )
[[ \$1 == exit ]] && exit 3
log_phase_ok "built"
log_phase Install "copy"
sleep 0.4
log_phase_ok "installed"
EOF

live() { # case: the sample's terminal output
  LYNKKEY_OUTPUT=live script -q $dir/$1.out zsh $dir/sample.sh $1 </dev/null >/dev/null 2>&1
  cat $dir/$1.out
}
count() { # text pattern
  grep -o -- "$2" <<< "$1" | wc -l | tr -d ' '
}

log_step "Trạng thái đặt trong subshell"
out=$(live done)
expect_eq "chữ trạng thái hiện trên hàng của bước" \
  "$(( $(count "${out%%built*}" "in subshell") > 0 ))" 1
expect_eq "không hàng xoay nào của bước đó vẽ tiếp sau khi bước xong" \
  "$(count "${out#*built}" "in subshell")" 0

log_step "Script thoát khi bước còn mở"
expect_eq "hàng của bước kết thúc bằng một chữ dừng" "$(count "$(live exit)" "dừng")" 1

test_done
