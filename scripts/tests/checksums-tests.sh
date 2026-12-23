#!/bin/zsh
# Offline test of the checksums.json merge (scripts/lib/checksums.sh) on hand-made files.
# Side effects: none (build/checksums-test, deleted when it ends; reads git only)
# What it covers: the SHA-256 format, a merge into an empty and into an existing file (key order,
# indent, final newline), the same build merged twice, a build number that already holds another
# SHA-256, and reading the file at a git ref that does not exist, lacks it, or has it. The ref
# without the file is the repository's first commit: a shallow clone has none to read.
# Usage: scripts/tests/checksums-tests.sh
# Exit status: 0 every case passed; 1 at least one failed.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/checksums.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
dir=$LYNKKEY_ROOT/build/checksums-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir"

log_step "SHA-256"
print -rn -- "$(head -c 2048 /dev/zero | tr '\0' 'x')" > $dir/fake.dmg
fake_sha=$(checksums_sha256 $dir/fake.dmg)
sha_ok() { [[ $fake_sha == $(shasum -a 256 $dir/fake.dmg | cut -d' ' -f1) && $fake_sha =~ ^[0-9a-f]{64}$ ]]; }
expect_status "SHA-256 là 64 chữ số hex thường, khớp shasum" 0 sha_ok

log_step "Hợp nhất"
print -r -- '{}' > $dir/cs-empty.json
checksums_merge $dir/cs-empty.json 1230 $fake_sha > $dir/cs-one.json
expect_eq "merge vào {} ghi đúng mục" "$(checksums_get $dir/cs-one.json 1230)" "$fake_sha"
print -r -- '{
  "990": "aaa"
}' > $dir/cs-old.json
checksums_merge $dir/cs-old.json 1230 $fake_sha > $dir/cs-two.json
{ print '{'; print "  \"990\": \"aaa\","; print "  \"1230\": \"$fake_sha\""; print '}'; } > $dir/cs-two.want
expect_same_file "merge giữ mục cũ, khoá xếp theo số, thụt 2 dấu cách, có xuống dòng cuối" $dir/cs-two.json $dir/cs-two.want
checksums_merge $dir/cs-two.json 1230 $fake_sha > $dir/cs-again.json
expect_same_file "merge cùng số, cùng SHA-256 thì không đổi gì" $dir/cs-two.json $dir/cs-again.json
expect_status "merge cùng số build, SHA-256 khác thì lỗi" 1 checksums_merge $dir/cs-two.json 1230 deadbeef

log_step "Đọc theo git ref"
expect_eq "ref không tồn tại thì ra {}" "$(checksums_from_ref no-such-ref)" '{}'
expect_status "ref có thật mà thiếu file thì lỗi" 1 checksums_from_ref "$(git -C $LYNKKEY_ROOT rev-list --max-parents=0 HEAD | head -1)"
expect_eq "ref có file thì đọc được" "$(checksums_from_ref HEAD | jq -r 'type')" object

test_done
