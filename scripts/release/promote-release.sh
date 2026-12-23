#!/bin/zsh
# Promotes the last beta of a version to its stable release: a draft GitHub release for vX.Y.Z with the beta's DMG and dSYMs and the promoted appcast (D7).
# Side effects: builds (downloads the beta's assets into build/), network (reads GitHub through gh); unless --dry-run also: changes GitHub (creates a draft release)
# The stable release is the binary of the last beta, unchanged and not rebuilt (like an Apple
# release candidate): same DMG, same signature, same stapled notarization ticket, same CFBundleVersion. Only the file name changes (lynkkey-X.Y.Z-beta.N.dmg -> lynkkey-X.Y.Z.dmg),
# which the DMG signature and the ticket do not cover (they are over the contents, checked below
# with codesign, stapler and spctl on the renamed file; the signature type is read from the LynkKey.app inside).
# Only a Developer ID, notarized beta can be promoted: a beta with any other signature is refused,
# also with --dry-run (D6). The appcast gets NO new item: the
# beta's item is already there with the same sparkle:version. What changes is its channel tag:
# every beta item carries <sparkle:channel>beta</sparkle:channel> (build-release.sh), and an item
# without it is a stable release every channel sees (D7). So the script takes updates/appcast.xml
# from origin/main (what is published, as build-release.sh does), removes that one tag from the
# beta's item, leaves every other byte alone, checks the result (check-appcast.sh --promoted) and
# ships it as appcast.xml, an asset of the stable draft like on the beta path: publishing is
# copying that file into updates/appcast.xml. The EdDSA signature (sparkle:edSignature on the
# enclosure) covers the DMG, not the item's other elements, so it stays valid; an appcast that
# signs itself (SURequireSignedFeed) is refused, since editing it would break that signature.
# The beta's item must already be published in origin/main and still tagged beta.
#
# Usage:
#   scripts/release/promote-release.sh --tag vX.Y.Z [--dry-run] [--out DIR]
#     --tag      the stable tag. It must exist and point at the commit of a vX.Y.Z-beta.N tag
#                whose GitHub release is published; the beta with the largest N on that commit is
#                used. Anything else is refused: to change something after the last beta, make
#                another beta (build-release.sh).
#     --dry-run  download, check and make the promoted appcast, create nothing on GitHub.
#     --out      download directory (default build/promote; wiped first, must be inside build/;
#                a relative path is read from the current directory).
#   Without --tag it does nothing and exits 2.
# Before anything it runs check-release-gate.sh: the commit must be on origin/main and have passed the
# Test workflow. Needs the GitHub CLI (gh), logged in (GH_TOKEN on CI), and the tags and origin/main fetched.
# Output in --out: lynkkey-X.Y.Z.dmg, lynkkey-X.Y.Z.dSYMs.zip, appcast-before.xml (copy of origin/main's), appcast.xml,
# checksums-before.json (copy of origin/main's), checksums.json (the same plus the beta's entry if it was missing; the
# entry must equal the SHA-256 of the renamed DMG, else the script stops). checksums.json is attached to the draft like appcast.xml.
# The notes of the draft are scripts/release/notes/<X.Y.Z>.md through compose-notes.sh (release-notes.md in --out); the file must exist, checked before anything else.
# The draft is not a pre-release; publishing it and the Homebrew cask: docs/internal/Releasing.md.
# Exit status: 0 done; 1 a check failed; 2 bad usage (a tag that is not vX.Y.Z or an --out outside build/ included).

set -euo pipefail
source "${${(%):-%x}:A:h:h}/lib/build.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/checksums.sh"
source "${${(%):-%x}:A:h:h}/lib/dmg.sh"

tag="" dry=0 out=$LYNKKEY_ROOT/build/promote
while (( $# )); do
  case $1 in
    --tag)     arg_value "$@"; tag=$2; shift 2 ;;
    --dry-run) dry=1; shift ;;
    --out)     arg_value "$@"; out=$2; shift 2 ;;
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done
[[ -n $tag ]] || arg_missing "Cần --tag vX.Y.Z (bản chính thức)"
[[ $tag == v<->.<->.<-> ]] || log_die 2 "--tag cần dạng vX.Y.Z (bản chính thức); nhận '${tag}'. Bản beta dựng bằng build-release.sh."
out=${out:A}
[[ $out == $LYNKKEY_ROOT/build/?* ]] || log_die 2 "--out phải nằm trong build/ của repo (thư mục này bị xoá trước khi tải)."
command -v gh >/dev/null || log_die "Cần GitHub CLI: brew install gh"

version=${tag#v}
commit=$(git -C "$LYNKKEY_ROOT" rev-list -n1 "$tag" 2>/dev/null) || log_die "Không thấy tag $tag trong repo (đã fetch tag chưa?)."
"$LYNKKEY_ROOT/scripts/release/compose-notes.sh" --tag "$tag" --check >/dev/null || exit 1   # before anything is downloaded or created

# --- find the beta ---------------------------------------------------------------
betas=(${(f)"$(git -C "$LYNKKEY_ROOT" tag --points-at "$commit" -l "v$version-beta.*")"})
(( ${#betas} )) || log_die "Tag $tag trỏ vào commit ${commit[1,9]}, nơi không có tag v$version-beta.N nào. Bản chính thức phải đúng commit của beta cuối; cần sửa gì thì phát thêm một beta (D7)."
beta=${${(On)betas}[1]}   # largest N
"$LYNKKEY_ROOT/scripts/release/check-release-gate.sh" --tag "$tag" || exit 1
log_step "Quảng bá $beta thành $tag (commit ${commit[1,9]})"
(( ${#betas} == 1 )) || log_warn "Commit có nhiều tag beta (${(j:, :)betas}); dùng $beta."

gh release view "$tag" >/dev/null 2>&1 && log_die "Bản phát hành $tag đã có trên GitHub."
state=$(gh release view "$beta" --json isDraft,isPrerelease --jq '"\(.isDraft) \(.isPrerelease)"' 2>/dev/null) \
  || log_die "$beta chưa có bản phát hành trên GitHub."
[[ ${state%% *} == false ]] || log_die "Bản phát hành $beta vẫn là bản nháp: công bố nó trước (item của nó phải đã nằm trong appcast)."
[[ ${state##* } == true ]] || log_warn "Bản phát hành $beta không đánh dấu pre-release."

# --- download, rename --------------------------------------------------------------
rm -rf "$out"; mkdir -p "$out"
gh release download "$beta" --dir "$out" --pattern "lynkkey-*.dmg" --pattern "lynkkey-*.dSYMs.zip"
src_dmg=(${out}/lynkkey-*.dmg(N)) src_dsyms=(${out}/lynkkey-*.dSYMs.zip(N))
(( ${#src_dmg} == 1 && ${#src_dsyms} == 1 )) || log_die "$beta cần đúng một DMG và một dSYM; có ${#src_dmg} và ${#src_dsyms}."
[[ $src_dmg[1] != *-unsigned.dmg ]] || log_die "${src_dmg[1]:t} là bản không ký, không quảng bá."
dmg=$out/lynkkey-$version.dmg dsyms=$out/lynkkey-$version.dSYMs.zip
mv "$src_dmg[1]" "$dmg"; mv "$src_dsyms[1]" "$dsyms"
log_ok "Đã tải ${beta} và đổi tên: ${dmg:t}, ${dsyms:t}"
notes=$out/release-notes.md
"$LYNKKEY_ROOT/scripts/release/compose-notes.sh" --tag "$tag" --markdown > "$notes"

# --- check: the renamed file is still the signed beta ---------------------
mnt=$(mktemp -d "${TMPDIR:-/tmp}/lynkkey-mnt.XXXXXX")
trap 'dmg_detach "$mnt"' EXIT
hdiutil attach "$dmg" -nobrowse -readonly -mountpoint "$mnt" >/dev/null 2>&1 || log_die "Không mở được DMG."
shown=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$mnt/LynkKey.app/Contents/Info.plist")
[[ $shown == $version ]] || log_die "LynkKey.app trong DMG hiển thị '$shown', cần '$version'."
# The signature is read from the app inside.
app_info=$(codesign -dvv "$mnt/LynkKey.app" 2>&1)
if [[ $app_info == *"Authority=Developer ID Application"* ]]; then
  codesign --verify --strict "$dmg" || log_die "Chữ ký DMG không hợp lệ."
  # The ticket that counts is the app's: a DMG built with --notarize-with-xcode has none of its own.
  xcrun stapler validate "$mnt/LynkKey.app" >/dev/null || log_die "App trong DMG chưa có vé notarize."
  spctl --assess --type execute --verbose=2 "$mnt/LynkKey.app" || log_die "spctl từ chối app trong DMG."
else
  log_die "LynkKey.app trong $beta không ký bằng Developer ID Application: bản chính thức chỉ quảng bá từ một beta ký Developer ID và đã notarize (D6). Cần sửa gì thì phát thêm một beta."
fi
log_ok "Chữ ký Developer ID, vé notarize và spctl đạt; LynkKey.app hiển thị $shown"
dmg_detach "$mnt"; trap - EXIT

# --- the promoted appcast ----------------------------------------------------------------
# From origin/main, not from the beta's own appcast asset: that one lacks anything published since.
log_step "Appcast: bỏ thẻ kênh beta khỏi mục của $beta"
git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet origin/main >/dev/null \
  || log_die "Không thấy origin/main: chạy 'git fetch origin main' rồi thử lại."
before=$out/appcast-before.xml appcast=$out/appcast.xml
git -C "$LYNKKEY_ROOT" show origin/main:updates/appcast.xml > "$before" || log_die "origin/main không có updates/appcast.xml."
! appcast_is_feed_signed "$before" || log_die "Appcast mang chữ ký của chính nó (SURequireSignedFeed): sửa nó làm chữ ký hỏng."
channel=$(appcast_item_channel "$before" "$beta")
case $channel in
  missing) log_die "updates/appcast.xml trên origin/main không có mục của $beta: công bố $beta xong (chép appcast.xml của nó, đẩy lên main) rồi quảng bá." ;;
  beta)    ;;
  -)       log_die "Mục của $beta đã không còn thẻ kênh: đã quảng bá rồi, hoặc appcast sai." ;;
  *)       log_die "Mục của $beta ghi kênh '$channel', không phải beta." ;;
esac
appcast_untag "$before" "$beta" > "$appcast"
"$LYNKKEY_ROOT/scripts/release/check-appcast.sh" --promoted --tag "$beta" --appcast "$appcast" --before "$before" || exit 1

# --- the checksums ---------------------------------------------------------------------------
# The stable DMG is the beta's, byte for byte, so it has the beta's sparkle:version and, once the
# beta was published, the beta's entry in origin/main's checksums.json. The entry must match the
# renamed DMG; a missing entry (beta published before checksums.json existed) is added.
log_step "checksums.json: SHA-256 của $beta khớp DMG đã đổi tên"
checksums=$out/checksums.json
beta_version=$(appcast_item_version "$before" "$beta") || log_die "Không đọc được sparkle:version của $beta trong appcast."
dmg_sha256=$(checksums_sha256 "$dmg")
base_checksums=$out/checksums-before.json
checksums_from_ref origin/main > "$base_checksums" \
  || log_die "origin/main không có updates/checksums.json hợp lệ: không ghi được SHA-256 mà không mất các bản đã công bố."
recorded=$(checksums_get "$base_checksums" "$beta_version")
[[ -z $recorded || $recorded == $dmg_sha256 ]] \
  || log_die "checksums.json của origin/main ghi SHA-256 $recorded cho build $beta_version, nhưng ${dmg:t} là $dmg_sha256: DMG của bản chính thức không phải DMG đã công bố."
[[ -n $recorded ]] || log_warn "checksums.json của origin/main chưa có build $beta_version: thêm vào từ DMG đã tải."
checksums_merge "$base_checksums" "$beta_version" "$dmg_sha256" > "$checksums"
log_ok "checksums.json: build $beta_version = ${dmg_sha256[1,16]}… (${dmg:t})"

# --- draft release ---------------------------------------------------------------------
if (( dry )); then
  log_done "Chạy thử xong: chưa tạo gì trên GitHub (${out#$LYNKKEY_ROOT/})"
  exit 0
fi
gh release create "$tag" --verify-tag --draft --title "Lynk Key $version" --notes-file "$notes" "$dmg" "$dsyms" "$appcast" "$checksums"
log_done "Đã tạo bản nháp $tag từ $beta, kèm appcast.xml đã bỏ thẻ beta và checksums.json; công bố theo docs/internal/Releasing.md"
