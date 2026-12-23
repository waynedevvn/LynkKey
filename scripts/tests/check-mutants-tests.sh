#!/bin/zsh
# Offline test of scripts/check-mutants/check.sh: data validation and --list, no swift build.
# Side effects: none (build/check-mutants-test, deleted when it ends)
# What it covers: a row with the wrong column count, a duplicate id, a missing file, an `old` that
# occurs 0 or 2 times, `old` equal to `new` and a bad id each exit 2 and name file:line; --list on
# valid data exits 0 and lists ids, packages and fixes; \n, \t and \\ in old decode (a match on
# a multi-line text); --only filters --list and an unknown id exits 2; no mutant is ever run.
# The script runs against a fixture: --input is the directory of the TSV files and the
# environment variable LYNKKEY_MUTANTS_ROOT the root its file paths are relative to.
# Usage: scripts/tests/check-mutants-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
check=$LYNKKEY_ROOT/scripts/check-mutants/check.sh
dir=$LYNKKEY_ROOT/build/check-mutants-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir"

src=Packages/Fixture/Sources/Fixture
mkdir -p $dir/root/$src
printf 'let a = 1\nlet limit = 2\n\tlet tabbed = 3\nlet path = "a\\\\b"\nlet limit2 = 2\n' > $dir/root/$src/Thing.swift

# run DATA_FILE_CONTENT...: one TSV file with the given lines (each argument a line; "\t" is a tab)
tsv() { # name lines...
  local name=$1; shift
  mkdir -p $dir/data-$name
  print -rl -- "$@" > $dir/data-$name/rows.tsv
  print -r -- $dir/data-$name
}
tab=$'\t'
run() { LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input "$@" 2>&1; }
row() { # id old new -> a valid row
  print -r -- "$1${tab}$src/Thing.swift${tab}$2${tab}$3${tab}abc1234${tab}Fixture mutant."
}

log_step "Dữ liệu sai"
d=$(tsv cols "# comment" "only${tab}three${tab}columns")
expect_status "sai số cột thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
expect_eq "sai số cột nêu file:dòng" "$(run $d --list | grep -c '^✗ rows.tsv:2: cần 6 cột')" 1

d=$(tsv dup "$(row same 'let a = 1' 'let a = 9')" "$(row same 'let a = 1' 'let a = 8')")
expect_status "id trùng thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
expect_eq "id trùng nêu file:dòng" "$(run $d --list | grep -c '^✗ rows.tsv:2: id «same» trùng')" 1

d=$(tsv nofile "missing${tab}$src/Nope.swift${tab}x${tab}y${tab}abc1234${tab}What.")
expect_status "file không tồn tại thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
expect_eq "file không tồn tại nêu file:dòng" "$(run $d --list | grep -c '^✗ rows.tsv:1: không có file')" 1

d=$(tsv zero "$(row zero 'let nothing = 0' 'let nothing = 1')")
expect_status "old xuất hiện 0 lần thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
expect_eq "old 0 lần nêu số lần" "$(run $d --list | grep -c '^✗ rows.tsv:1: old xuất hiện 0 lần')" 1

d=$(tsv twice "$(row twice 'let limit' 'let max')")
expect_status "old xuất hiện 2 lần thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
expect_eq "old 2 lần nêu số lần" "$(run $d --list | grep -c '^✗ rows.tsv:1: old xuất hiện 2 lần')" 1

d=$(tsv same "$(row same 'let a = 1' 'let a = 1')")
expect_status "old bằng new thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list

d=$(tsv badid "$(row Bad_Id 'let a = 1' 'let a = 2')")
expect_status "id không phải kebab-case thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list

d=$(tsv nonswift "other${tab}README.md${tab}x${tab}y${tab}abc1234${tab}What.")
expect_status "file ngoài Packages/*/Sources thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list

log_step "Dữ liệu đúng"
d=$(tsv ok "# comment" "" "$(row first 'let a = 1' 'let a = 2')" "$(row second 'limit2 = 2' 'limit2 = 3')")
expect_status "--list trên dữ liệu đúng thoát 0" 0 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
expect_eq "--list in id, gói và fix" "$(run $d --list | grep "^first${tab}")" "first${tab}Fixture${tab}abc1234"
expect_eq "--list in mọi mutant" "$(run $d --list | grep -c "${tab}Fixture${tab}")" 2
expect_eq "--only lọc --list" "$(run $d --list --only second | grep -c "${tab}Fixture${tab}")" 1
expect_status "--only với id lạ thoát 2" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list --only nope

log_step "Giải mã"
d=$(tsv esc "$(row newline 'let a = 1\nlet limit = 2' 'let a = 1\nlet limit = 3')")
expect_status "\\n trong old khớp xuống dòng" 0 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
d=$(tsv esc2 "$(row tabbed '\tlet tabbed = 3' '\tlet tabbed = 4')")
expect_status "\\t trong old khớp tab" 0 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
d=$(tsv esc3 "$(row backslash 'a\\\\b' 'a\\\\c')")
expect_status "\\\\ trong old khớp một dấu gạch ngược" 0 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list
d=$(tsv esc4 "$(row literaln 'a\\\\n' 'a\\\\m')")
expect_status "\\\\n là dấu gạch ngược rồi chữ n, không phải xuống dòng" 2 env LYNKKEY_OUTPUT=plain LYNKKEY_MUTANTS_ROOT=$dir/root $check --input $d --list

log_step "Gọi sai"
expect_status "tham số lạ thoát 2" 2 env LYNKKEY_OUTPUT=plain $check --bogus
expect_status "--help thoát 0" 0 env LYNKKEY_OUTPUT=plain $check --help
expect_status "--timeout không phải số thoát 2" 2 env LYNKKEY_OUTPUT=plain $check --timeout abc
expect_eq "không mutant nào bị chạy khi dữ liệu sai" "$([[ -e $dir/root/build/mutants ]] && print có || print không)" "không"

test_done
