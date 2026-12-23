#!/bin/zsh
# Downloads the XcodeGen release that CI and official builds use, and checks it before it runs.
# Side effects: builds, network
#
# Usage: scripts/build/install-xcodegen.sh [--input ZIP]
#   --input ZIP  read the archive from ZIP instead of downloading it; it must have the same SHA-256
#   -h, --help   print this text
# Prints the folder that holds the xcodegen binary, for $GITHUB_PATH; messages go to stderr.
# Exit status: 0 installed, 1 the download failed or the SHA-256 differs (nothing is unpacked), 2 a
# bad call.
#
# Why not Homebrew: the release job runs XcodeGen next to the signing keys, and `brew install` takes
# whatever version is newest that day. To move the pin, change both values below in one commit; the
# SHA-256 is the "digest" GitHub lists for xcodegen.zip of that release.
set -euo pipefail
source "${0:A:h:h}/lib/log.sh"
source "${0:A:h:h}/lib/args.sh"

# Only the folder goes to stdout: log.sh writes its closing line there too.
exec 3>&1 1>&2

version=2.49.1
sha256=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b

input=""
while (( $# )); do
  case $1 in
    --input)   arg_value "$@"; input=$2; shift 2 ;;
    -h|--help) arg_help >&3 ;;
    *)         arg_unknown "$1" ;;
  esac
done

work=$(mktemp -d "${${TMPDIR:-/tmp}%/}/lynkkey-xcodegen.XXXXXX")
trap 'command rm -rf "$work"' EXIT
zip=$work/xcodegen.zip
if [[ -n $input ]]; then
  cp "$input" "$zip" || log_die "Không đọc được $input"
else
  curl -fsSL --retry 3 --max-time 120 -o "$zip" \
    "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip" \
    || log_die "Không tải được XcodeGen $version."
fi
actual=${$(shasum -a 256 "$zip")[1]}
[[ $actual == $sha256 ]] \
  || log_die "XcodeGen $version có SHA-256 $actual, khác bản ghim $sha256: không dùng."

out=${0:A:h:h:h}/build/tools/xcodegen-$version
command rm -rf "$out"
mkdir -p "$out"
ditto -x -k "$zip" "$out"
[[ -x $out/xcodegen/bin/xcodegen ]] || log_die "Gói XcodeGen $version không có bin/xcodegen."
print -r -u3 -- "$out/xcodegen/bin"
