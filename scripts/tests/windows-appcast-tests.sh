#!/bin/zsh
# Offline test of the update feed of the Windows app (scripts/release/windows-appcast.sh), with a made-up installer and a key made here.
# Side effects: builds (build/windows-appcast-test, deleted when it ends, and build/tools/ed-signature; no network, no Sparkle key)
# Usage: scripts/tests/windows-appcast-tests.sh
# Exit status: 0 every case passed; 1 at least one failed; 2 the signing tool did not build.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/swift-tool.sh"
source "${${(%):-%x}:A:h:h}/lib/test.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
dir=$LYNKKEY_ROOT/build/windows-appcast-test
trap 'command rm -rf "$dir"' EXIT
rm -rf "$dir"; mkdir -p "$dir/tools" "$dir/other"
tool=$(lynkkey_swift_tool ed-signature "$LYNKKEY_ROOT/scripts/lib/EdSignature.swift") || exit 2
keys=(${(f)"$("$tool" keygen)"})

# Sparkle's tools, with the key of this test in place of the keychain.
make_tools() { # folder public private
  print -r -- "#!/bin/zsh
print -r -- '$2'" > "$1/generate_keys"
  print -r -- "#!/bin/zsh
'$tool' sign '$3' \"\${@[-1]}\"" > "$1/sign_update"
  chmod +x "$1/generate_keys" "$1/sign_update"
}
make_tools "$dir/tools" $keys
others=(${(f)"$("$tool" keygen)"})
make_tools "$dir/other" $keys[1] $others[2]

installer=$dir/LynkKey-0.1.0-windows-x64.exe
make_installer() { # version with build: two bytes for each character, as in a Windows file
  local text=ProductVersion c
  { print -n 'MZ\x01\xff'
    for c in ${(s::)text}; do print -n -- "$c\x00"; done
    print -n '\x00\x00\x00\x00'
    for c in ${(s::)1}; do print -n -- "$c\x00"; done
    # The length of the next entry, which can look like a digit.
    print -n '\x00\x004\x00more'
  } > "$installer"
}
run() { "$LYNKKEY_ROOT/scripts/release/windows-appcast.sh" "$@"; }

log_step "Bản đầu và bản sau"
make_installer 0.1.0.100
expect_status "bản đầu, chưa có feed" 0 run --tag v0.1.0-beta.6 --installer $installer --feed $dir/none.xml --out $dir/first.xml --sign-tools $dir/tools
expect_eq "số build đọc từ bộ cài" "$(appcast_item_version $dir/first.xml v0.1.0-beta.6)" 100
expect_eq "mang thẻ beta" "$(appcast_item_channel $dir/first.xml v0.1.0-beta.6)" beta
expect_status "có ghi chú" 0 appcast_item_has_description $dir/first.xml v0.1.0-beta.6
expect_status "chữ ký khớp bộ cài" 0 $tool verify $keys[1] "$(appcast_item_signature $dir/first.xml v0.1.0-beta.6)" $installer
make_installer 0.1.0.110
expect_status "bản sau" 0 run --tag v0.1.0-beta.7 --installer $installer --feed $dir/first.xml --out $dir/second.xml --sign-tools $dir/tools
expect_eq "bản mới đứng đầu, bản cũ còn" "$(appcast_summary $dir/second.xml | cut -d'|' -f1 | tr '\n' ' ')" "110 100 "

log_step "Bản chính thức"
expect_status "bỏ thẻ beta" 0 run --tag v0.1.0-beta.7 --promote --feed $dir/second.xml --out $dir/stable.xml
expect_eq "không còn thẻ" "$(appcast_item_channel $dir/stable.xml v0.1.0-beta.7)" -
expect_eq "bản cũ giữ thẻ" "$(appcast_item_channel $dir/stable.xml v0.1.0-beta.6)" beta
expect_status "tag không có trong feed" 1 run --tag v0.1.0-beta.9 --promote --feed $dir/second.xml --out $dir/no.xml

log_step "Từ chối"
add=(--installer $installer --feed $dir/second.xml --out $dir/no.xml)
expect_status "số build đã có" 1 run --tag v0.1.0-beta.7 $add --sign-tools $dir/tools
make_installer 0.1.0.90
expect_status "số build thấp hơn" 1 run --tag v0.1.0-beta.7 $add --sign-tools $dir/tools
make_installer 0.2.0.120
expect_status "bộ cài của phiên bản khác" 1 run --tag v0.1.0-beta.7 $add --sign-tools $dir/tools
make_installer 0.1.0.120
expect_status "ký bằng khoá khác" 1 run --tag v0.1.0-beta.7 $add --sign-tools $dir/other
expect_status "không có bộ cài" 2 run --tag v0.1.0-beta.7
expect_status "tag bản chính thức" 2 run --tag v0.1.0 $add
expect_status "ghi đè feed" 2 run --tag v0.1.0-beta.7 --installer $installer --feed $dir/second.xml --out $dir/second.xml
[[ ! -e $dir/no.xml ]]; expect_eq "không để lại feed sai" $? 0
test_done
