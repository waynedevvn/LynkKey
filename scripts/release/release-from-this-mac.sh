#!/bin/zsh
# Builds, signs and notarizes a beta on this Mac; with --draft, puts that build on GitHub as a draft (D6, D7).
# Side effects: builds, network (Xcode sends the app to Apple); with --draft also: changes GitHub (creates a draft release, which only the maintainer sees)
# For a Mac whose Xcode is signed in to the team, with the Developer ID certificate in an unlocked
# keychain on the search list and Sparkle's keys in the login keychain (docs/internal/Releasing.md):
# no secret leaves this Mac. Runs test-all.sh first when HEAD has not passed it. publish.sh makes the draft public.
#
# Usage:
#   scripts/release/release-from-this-mac.sh --tag vX.Y.Z-beta.N [--draft]
#     --tag     a beta tag that points at HEAD. It can stay on this Mac until --draft.
#     --draft   upload the build of the last run, after it was tried; the tag must be on GitHub.
#     -h, --help  print this text
# Exit status: 0 done; 1 a step failed; 2 bad usage.

set -euo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
team=5R3BP67QL8

tag="" draft=0
while (( $# )); do
  case $1 in
    --tag)     arg_value "$@"; tag=$2; shift 2 ;;
    --draft)   draft=1; shift ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $tag ]] || arg_missing "Cần --tag vX.Y.Z-beta.N"

out=$LYNKKEY_ROOT/build/release
version=${tag#v}
files=("$out/lynkkey-$version.dmg" "$out/lynkkey-$version.dSYMs.zip" "$out/checksums.json" "$out/appcast/appcast.xml")
if (( draft )); then
  for file in $files; do [[ -f $file ]] || log_die "Thiếu ${file#$LYNKKEY_ROOT/}."; done
  gh release create "$tag" --repo waynedevvn/LynkKey --verify-tag --draft --prerelease \
    --title "Lynk Key ${version/-beta./ beta }" --notes-file "$out/release-notes.md" $files >/dev/null
  log_done "bản nháp $tag trên GitHub; công bố bằng scripts/release/publish.sh --tag $tag"
  exit 0
fi

generate_keys=$LYNKKEY_ROOT/build/DerivedData.noindex/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
[[ -x $generate_keys ]] || log_die "Chưa có công cụ của Sparkle: dựng app một lần (scripts/dev/install-app.sh)."
public=$("$generate_keys" --account lynkkey -p) || log_die "Chưa có khoá Sparkle \"lynkkey\" trong keychain."
# generate_keys exports to a new file only.
folder=$(mktemp -d "${${TMPDIR:-/tmp}%/}/lynkkey-release.XXXXXX")
trap 'command rm -rf "$folder"' EXIT
"$generate_keys" --account lynkkey -x "$folder/key" >/dev/null || log_die "Không đọc được khoá Sparkle."
private=$(<"$folder/key")
command rm -f "$folder/key"

if [[ $(cat "$LYNKKEY_ROOT/build/test-all/passed" 2>/dev/null) != $(git -C "$LYNKKEY_ROOT" rev-parse HEAD) ]]; then
  "$LYNKKEY_ROOT/scripts/dev/test-all.sh" || log_die "Test chưa đạt: không phát hành."
fi

LYNKKEY_TEAM_ID=$team LYNKKEY_SPARKLE_PUBLIC_KEY=$public LYNKKEY_SPARKLE_PRIVATE_KEY=$private \
  "$LYNKKEY_ROOT/scripts/release/build-release.sh" --tag "$tag" --notarize-with-xcode
log_done "đã dựng ${files[1]#$LYNKKEY_ROOT/}; cài thử, rồi đẩy tag và chạy lại với --draft"
