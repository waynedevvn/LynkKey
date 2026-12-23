#!/bin/zsh
# Offline test of the shared argument parsing (scripts/lib/args.sh) through a sample script.
# Side effects: none (build/args-test, deleted when it ends)
# What it covers: --help prints the header and exits 0; an unknown argument, a flag at the end
# with no value, a flag followed by another flag, a value that is not a whole number and two
# flags or modes that do not go together all exit 2; a comma list splits into an array; a value read
# after the script changed directory still finds the header.
# Usage: scripts/tests/args-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
dir=$LYNKKEY_ROOT/build/args-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir"

cat > $dir/sample.sh <<EOF
#!/bin/zsh
# Sample script for args-tests.sh.
# Usage: sample.sh [--runs N] [--apps A,B] [--out DIR] [--dry-run] [--list] [--check | --html]

set -uo pipefail
source "$LYNKKEY_ROOT/scripts/lib/log.sh"
source "$LYNKKEY_ROOT/scripts/lib/args.sh"
cd /
runs=1 out="" dry=0 list=0 mode="" apps=()
while (( \$# )); do
  case \$1 in
    --runs)    arg_int "\$@"; runs=\$2; shift 2 ;;
    --apps)    arg_list apps "\$@"; shift 2 ;;
    --out)     arg_value "\$@"; out=\$2; shift 2 ;;
    --dry-run) dry=1; shift ;;
    --list)    list=1; shift ;;
    --check)   arg_mode mode check; shift ;;
    --html)    arg_mode mode html; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "\$1" ;;
  esac
done
(( dry && list )) && arg_conflict --dry-run --list
print -r -- "runs=\$runs out=\$out apps=\${(j:|:)apps} mode=\$mode"
EOF
chmod +x $dir/sample.sh
sample() { LYNKKEY_OUTPUT=plain $dir/sample.sh "$@" 2>&1; }

log_step "Trợ giúp"
expect_status "--help thoát 0" 0 $dir/sample.sh --help
expect_eq "--help in phần đầu file sau khi script đổi thư mục" \
  "$(sample --help | sed -n 1p)" "Sample script for args-tests.sh."

log_step "Gọi sai thoát 2"
expect_status "tham số lạ" 2 sample --bogus
expect_status "cờ ở cuối thiếu giá trị" 2 sample --out
expect_status "cờ theo sau là một cờ khác" 2 sample --out --dry-run
expect_status "giá trị là -h" 2 sample --out -h
expect_status "số không phải số nguyên" 2 sample --runs 3x
expect_status "hai cờ không đi cùng nhau" 2 sample --dry-run --list
expect_eq "câu báo tham số lạ chỉ tới --help" \
  "$(sample --bogus | grep -c 'Tham số không hợp lệ: --bogus (xem .*sample.sh --help)')" 1

log_step "Giá trị"
expect_eq "đọc số, danh sách và đường dẫn" "$(sample --runs 3 --apps safari,,notes --out -x)" \
  "runs=3 out=-x apps=safari|notes mode="
expect_eq "cờ chọn chế độ" "$(sample --html)" "runs=1 out= apps= mode=html"
expect_eq "cùng một chế độ hai lần" "$(sample --check --check)" "runs=1 out= apps= mode=check"
expect_status "hai chế độ khác nhau" 2 sample --check --html

test_done
