#!/bin/zsh
# Offline test of scripts/lib/bundle-info.sh on hand-made bundles.
# Side effects: none
#
# Usage: scripts/tests/bundle-info-tests.sh
#
# Cases: the commit of a bundle; a bundle without one prints nothing and returns 1; a bundle signed
# with get-task-allow is Debug, one signed without it Release, an unsigned one unknown.
#
# Exit status: 0 every case passed; 1 at least one failed.
set -uo pipefail
ROOT=${0:A:h:h:h}
source $ROOT/scripts/lib/log.sh
source $ROOT/scripts/lib/test.sh
source $ROOT/scripts/lib/bundle-info.sh
[[ ${1:-} == (-h|--help) ]] && { log_usage $0; exit 0; }

WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT
bundle() { # name
  mkdir -p $WORK/$1.app/Contents/{MacOS,Resources}
  cp /usr/bin/true $WORK/$1.app/Contents/MacOS/$1
  print -r -- "<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>CFBundleExecutable</key><string>$1</string><key>CFBundleIdentifier</key><string>lynkkey.test.$1</string></dict></plist>" > $WORK/$1.app/Contents/Info.plist
}
bundle debug; bundle release; bundle unsigned
codesign --remove-signature $WORK/unsigned.app/Contents/MacOS/unsigned 2>/dev/null
print -r -- "1234567+" > $WORK/debug.app/Contents/Resources/BuildCommit.txt
print -r -- '<?xml version="1.0"?><plist version="1.0"><dict><key>com.apple.security.get-task-allow</key><true/></dict></plist>' > $WORK/debug.entitlements
codesign -f -s - --entitlements $WORK/debug.entitlements $WORK/debug.app 2>/dev/null || { log_error "Không ký được gói thử."; exit 2; }
codesign -f -s - $WORK/release.app 2>/dev/null || { log_error "Không ký được gói thử."; exit 2; }

expect_eq "commit của gói" "$(bundle_commit $WORK/debug.app)" "1234567+"
expect_status "gói không ghi commit" 1 bundle_commit $WORK/release.app
expect_eq "gói không ghi commit thì không in gì" "$(bundle_commit $WORK/release.app)" ""
expect_eq "có get-task-allow" "$(bundle_config $WORK/debug.app)" Debug
expect_eq "không có get-task-allow" "$(bundle_config $WORK/release.app)" Release
expect_eq "chưa ký" "$(bundle_config $WORK/unsigned.app)" "cấu hình không rõ"

test_done
