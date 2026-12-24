#!/bin/zsh
# Offline test of the appcast channel logic (scripts/lib/appcast.sh, check-appcast.sh --beta and
# --promoted) and of the Ed25519 key and signature checks (scripts/lib/EdSignature.swift).
# Side effects: builds (build/appcast-test, deleted when it ends, and build/tools/ed-signature; no network, no Sparkle key)
# Uses a hand-made appcast in the shape generate_appcast writes (one element per line, no final
# newline), never a real key or archive. What it covers: the beta item is found by tag (beta.1 is
# not beta.10), promotion removes only that item's channel tag and changes no other byte (with and
# without a final newline), the EdDSA signature line is untouched, a new beta may drop only the
# oldest items of a branch (generate_appcast --maximum-versions), and the checks accept the right
# files and refuse the wrong ones. The Ed25519 checks run on a key pair made in the test.
# Usage: scripts/tests/appcast-tests.sh
# Exit status: 0 every case passed; 1 at least one failed; 2 the signing tool did not build.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/swift-tool.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
check=$LYNKKEY_ROOT/scripts/release/check-appcast.sh
dir=$LYNKKEY_ROOT/build/appcast-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir"

item() { # version tag [channel] [description: any value adds one]; MINOS sets the minimum macOS
  print -r -- "        <item>
            <title>0.1.0</title>
            <pubDate>Tue, 17 Nov 2026 10:00:00 +0700</pubDate>"
  [[ -n ${3-} ]] && print -r -- "            <sparkle:channel>$3</sparkle:channel>"
  [[ -n ${4-} ]] && print -r -- "            <description><![CDATA[<h3>Co gi moi</h3>]]></description>"
  print -r -- "            <sparkle:version>$1</sparkle:version>
            <sparkle:shortVersionString>0.1.0</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>${MINOS:-12.0}</sparkle:minimumSystemVersion>
            <enclosure url=\"https://github.com/waynedevvn/LynkKey/releases/download/$2/lynkkey-${2#v}.dmg\" length=\"100\" type=\"application/octet-stream\" sparkle:edSignature=\"SIG$1==\"/>
        </item>"
}
wrap() { # items on stdin; no final newline, like generate_appcast
  local body; body=$(cat)
  print -rn -- "<?xml version=\"1.0\" standalone=\"yes\"?>
<rss xmlns:sparkle=\"http://www.andymatuschak.org/xml-namespaces/sparkle\" version=\"2.0\">
    <channel>
        <title>Lynk Key</title>
$body
    </channel>
</rss>"
}

# before: beta.10 (build 100) newest, beta.1 (build 10) older, both tagged beta
{ item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1 beta; } | wrap > $dir/before.xml
before=$dir/before.xml

log_step "Đọc"
expect_eq "beta.1 mang thẻ beta" "$(appcast_item_channel $before v0.1.0-beta.1)" beta
expect_eq "beta.10 mang thẻ beta" "$(appcast_item_channel $before v0.1.0-beta.10)" beta
expect_eq "beta.2 không có mục" "$(appcast_item_channel $before v0.1.0-beta.2)" missing
expect_status "số build 100 có trong appcast" 0 appcast_has_version $before 100
expect_status "số build 50 không có" 1 appcast_has_version $before 50

log_step "Quảng bá: bỏ thẻ của beta.1, không đụng beta.10"
appcast_untag $before v0.1.0-beta.1 > $dir/promoted.xml
expect_eq "beta.1 hết thẻ" "$(appcast_item_channel $dir/promoted.xml v0.1.0-beta.1)" -
expect_eq "beta.10 giữ thẻ" "$(appcast_item_channel $dir/promoted.xml v0.1.0-beta.10)" beta
tagline="            <sparkle:channel>beta</sparkle:channel>"
removed=$(( $(wc -c < $before) - $(wc -c < $dir/promoted.xml) ))   # wc pads with spaces: compare as numbers
expect_eq "chỉ mất đúng một dòng thẻ kênh" "$removed" $(( ${#tagline} + 1 ))
expect_eq "chữ ký EdDSA còn nguyên" "$(grep -o 'sparkle:edSignature="[^"]*"' $dir/promoted.xml | tr '\n' ' ')" 'sparkle:edSignature="SIG100==" sparkle:edSignature="SIG10==" '
expect_eq "không có dòng cuối, như bản gốc" "$(tail -c1 $dir/promoted.xml)" ">"
expect_status "mục đã quảng bá thì không quảng bá lại" 1 appcast_untag $dir/promoted.xml v0.1.0-beta.1
expect_status "tag không có mục thì từ chối" 1 appcast_untag $before v0.1.0-beta.2
print -r -- "$(cat $before)" > $dir/nl.xml
appcast_untag $dir/nl.xml v0.1.0-beta.1 > $dir/nl-promoted.xml
{ print -r -- "$(cat $dir/promoted.xml)"; } > $dir/nl-expected.xml
expect_same_file "file có dòng cuối: kết quả khớp" $dir/nl-promoted.xml $dir/nl-expected.xml

log_step "check-appcast.sh --promoted"
expect_status "appcast quảng bá đúng thì đạt" 0 $check --promoted --tag v0.1.0-beta.1 --appcast $dir/promoted.xml --before $before
expect_status "appcast chưa quảng bá (còn thẻ) thì lỗi" 1 $check --promoted --tag v0.1.0-beta.1 --appcast $before --before $before
sed 's/SIG10==/SIGX==/' $dir/promoted.xml > $dir/tampered.xml
expect_status "đổi chữ ký hay chỗ khác ngoài thẻ thì lỗi" 1 $check --promoted --tag v0.1.0-beta.1 --appcast $dir/tampered.xml --before $before
{ item 20 v0.1.0-beta.2; item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1; } | wrap > $dir/added.xml
expect_status "thêm một mục khi quảng bá thì lỗi" 1 $check --promoted --tag v0.1.0-beta.1 --appcast $dir/added.xml --before $before

log_step "check-appcast.sh --beta"
{ item 110 v0.1.0-beta.11 beta desc; item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1 beta; } | wrap > $dir/new-ok.xml
expect_status "mục mới gắn beta, mục cũ giữ nguyên thì đạt" 0 $check --beta --tag v0.1.0-beta.11 --appcast $dir/new-ok.xml --base $before
{ item 110 v0.1.0-beta.11 beta; item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1 beta; } | wrap > $dir/new-nodesc.xml
expect_status "mục mới không có <description> thì lỗi" 1 $check --beta --tag v0.1.0-beta.11 --appcast $dir/new-nodesc.xml --base $before
expect_status "appcast_item_has_description thấy mục có ghi chú" 0 appcast_item_has_description $dir/new-ok.xml v0.1.0-beta.11
expect_status "ghi chú của mục khác không tính cho beta.10" 1 appcast_item_has_description $dir/new-ok.xml v0.1.0-beta.10
{ item 110 v0.1.0-beta.11; item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1 beta; } | wrap > $dir/new-untagged.xml
expect_status "mục mới thiếu thẻ beta thì lỗi" 1 $check --beta --tag v0.1.0-beta.11 --appcast $dir/new-untagged.xml --base $before
{ item 110 v0.1.0-beta.11 beta; item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1; } | wrap > $dir/old-changed.xml
expect_status "mục cũ mất thẻ thì lỗi" 1 $check --beta --tag v0.1.0-beta.11 --appcast $dir/old-changed.xml --base $before
{ item 110 v0.1.0-beta.11 beta; item 10 v0.1.0-beta.1 beta; } | wrap > $dir/old-lost.xml
expect_status "gỡ mục mới hơn mà giữ mục cũ hơn cùng nhánh thì lỗi" 1 $check --beta --tag v0.1.0-beta.11 --appcast $dir/old-lost.xml --base $before
{ item 100 v0.1.0-beta.11 beta; item 100 v0.1.0-beta.10 beta; item 10 v0.1.0-beta.1 beta; } | wrap > $dir/dup-build.xml
expect_status "số build trùng mục cũ thì lỗi" 1 $check --beta --tag v0.1.0-beta.11 --appcast $dir/dup-build.xml --base $before

# generate_appcast --maximum-versions 3 prunes the oldest items of each branch.
# full: three betas, a stable 0.0.9 and a beta for an older macOS, each its own branch.
{ item 30 v0.1.0-beta.3 beta; item 20 v0.1.0-beta.2 beta; item 10 v0.1.0-beta.1 beta; item 5 v0.0.9
  MINOS=11.0 item 4 v0.0.9-beta.9 beta; } | wrap > $dir/full.xml
{ item 40 v0.1.0-beta.4 beta desc; item 30 v0.1.0-beta.3 beta; item 20 v0.1.0-beta.2 beta; item 5 v0.0.9
  MINOS=11.0 item 4 v0.0.9-beta.9 beta; } | wrap > $dir/pruned.xml
expect_status "gỡ mục cũ nhất của nhánh beta thì đạt" 0 $check --beta --tag v0.1.0-beta.4 --appcast $dir/pruned.xml --base $dir/full.xml
{ item 40 v0.1.0-beta.4 beta desc; item 30 v0.1.0-beta.3 beta; item 10 v0.1.0-beta.1 beta; item 5 v0.0.9
  MINOS=11.0 item 4 v0.0.9-beta.9 beta; } | wrap > $dir/pruned-middle.xml
expect_status "gỡ mục giữa nhánh thì lỗi" 1 $check --beta --tag v0.1.0-beta.4 --appcast $dir/pruned-middle.xml --base $dir/full.xml
{ item 40 v0.1.0-beta.4 beta desc; item 30 v0.1.0-beta.3 beta; item 20 v0.1.0-beta.2 beta; item 10 v0.1.0-beta.1 beta
  MINOS=11.0 item 4 v0.0.9-beta.9 beta; } | wrap > $dir/pruned-stable.xml
expect_status "gỡ bản chính thức duy nhất thì lỗi" 1 $check --beta --tag v0.1.0-beta.4 --appcast $dir/pruned-stable.xml --base $dir/full.xml
{ item 40 v0.1.0-beta.4 beta desc; item 30 v0.1.0-beta.3 beta; item 20 v0.1.0-beta.2 beta; item 10 v0.1.0-beta.1 beta
  item 5 v0.0.9; } | wrap > $dir/pruned-oldos.xml
expect_status "gỡ mục cuối cho macOS cũ thì lỗi" 1 $check --beta --tag v0.1.0-beta.4 --appcast $dir/pruned-oldos.xml --base $dir/full.xml
{ item 40 v0.1.0-beta.4 beta desc; item 20 v0.1.0-beta.2 beta; item 30 v0.1.0-beta.3 beta; item 5 v0.0.9
  MINOS=11.0 item 4 v0.0.9-beta.9 beta; } | wrap > $dir/pruned-reordered.xml
expect_status "đổi thứ tự mục cũ thì lỗi" 1 $check --beta --tag v0.1.0-beta.4 --appcast $dir/pruned-reordered.xml --base $dir/full.xml
expect_status "appcast_branches tách nhánh theo kênh và macOS tối thiểu" 0 test "$(appcast_branches $dir/full.xml | cut -d'|' -f2 | sort -u | wc -l | tr -d ' ')" = 3
expect_status "mục đầu không phải của tag thì lỗi" 1 $check --beta --tag v0.1.0-beta.1 --appcast $dir/new-ok.xml
sed 's/ sparkle:edSignature="SIG110=="//' $dir/new-ok.xml > $dir/new-unsigned.xml
expect_status "mục mới không có chữ ký EdDSA thì lỗi" 1 $check --beta --tag v0.1.0-beta.11 --appcast $dir/new-unsigned.xml --base $before
expect_eq "appcast_item_signature đọc chữ ký của beta.11" "$(appcast_item_signature $dir/new-ok.xml v0.1.0-beta.11)" SIG110==
expect_eq "beta.1 không lẫn với beta.11" "$(appcast_item_signature $dir/new-ok.xml v0.1.0-beta.1)" SIG10==
expect_eq "mục không ký thì không in gì" "$(appcast_item_signature $dir/new-unsigned.xml v0.1.0-beta.11)" ""

log_step "Bản beta mới nhất của macOS trên GitHub"
# A stand-in for gh that answers from releases.json with the filter the script passes.
mkdir -p $dir/bin
print -r -- '#!/bin/zsh
exec jq -r "${@[-1]}" "'$dir'/releases.json"' > $dir/bin/gh
chmod +x $dir/bin/gh
release() { # tag day draft asset...
  local tag=$1 day=$2 draft=$3; shift 3
  jq -n --arg t $tag --arg d "2026-12-${day}T00:00:00Z" --argjson draft $draft \
    '{tag_name: $t, published_at: $d, draft: $draft, assets: [$ARGS.positional[] | {name: .}]}' --args "$@"
}
newest() { PATH=$dir/bin:$PATH $check --appcast $before; }   # $before holds beta.10 and beta.1
{ release v0.1.0-beta.10 10 false lynkkey-0.1.0-beta.10.dmg appcast.xml
  release v0.1.0-beta.11 11 false LynkKey-0.1.0-windows-x64.exe; } | jq -s . > $dir/releases.json
expect_status "bản chỉ có Windows không cần mục trong appcast của macOS" 0 newest
{ release v0.1.0-beta.10 10 false lynkkey-0.1.0-beta.10.dmg
  release v0.1.0-beta.11 11 false lynkkey-0.1.0-beta.11.dmg LynkKey-0.1.0-windows-x64.exe; } | jq -s . > $dir/releases.json
expect_status "bản có cả hai hệ mà thiếu mục thì lỗi" 1 newest
{ release v0.1.0-beta.10 10 false lynkkey-0.1.0-beta.10.dmg
  release v0.1.0-beta.11 11 false; } | jq -s . > $dir/releases.json
expect_status "bản không có tệp nào vẫn phải có mục" 1 newest
{ release v0.1.0-beta.10 10 false lynkkey-0.1.0-beta.10.dmg
  release v0.1.0-beta.11 11 true lynkkey-0.1.0-beta.11.dmg; } | jq -s . > $dir/releases.json
expect_status "bản nháp không tính" 0 newest

log_step "Khoá công khai và chữ ký Ed25519"
ed=$(lynkkey_swift_tool ed-signature "$LYNKKEY_ROOT/scripts/lib/EdSignature.swift") || { log_error "Không dựng được ed-signature."; exit 2; }
keys=(${(f)"$($ed keygen)"}); pub=$keys[1] priv=$keys[2]
other=(${(f)"$($ed keygen)"})
expect_status "khoá công khai thật được nhận" 0 appcast_is_ed25519_public_key $pub
expect_status "một từ thường không phải khoá" 1 appcast_is_ed25519_public_key release
expect_status "base64 hợp lệ nhưng không đủ 32 byte thì lỗi" 1 appcast_is_ed25519_public_key "$(print -rn -- short | base64)"
expect_status "chuỗi rỗng thì lỗi" 1 appcast_is_ed25519_public_key ""
head -c 4096 /dev/zero > $dir/payload.dmg   # zeros: the byte replaced below is never already an X
sig=$($ed sign $priv $dir/payload.dmg)
expect_status "chữ ký đúng thì đạt" 0 $ed verify $pub $sig $dir/payload.dmg
{ head -c 100 $dir/payload.dmg; print -rn -- X; tail -c +102 $dir/payload.dmg; } > $dir/flipped.dmg
expect_status "đổi một byte của DMG thì lỗi" 1 $ed verify $pub $sig $dir/flipped.dmg
expect_status "khoá công khai của cặp khác thì lỗi" 1 $ed verify $other[1] $sig $dir/payload.dmg
expect_status "khoá công khai sai dạng thì lỗi đầu vào" 2 $ed verify release $sig $dir/payload.dmg

log_step "Số build của một mục"
expect_eq "sparkle:version của mục beta.10 là 100" "$(appcast_item_version $before v0.1.0-beta.10)" 100
expect_status "tag không có mục thì appcast_item_version lỗi" 1 appcast_item_version $before v9.9.9-beta.1

test_done
