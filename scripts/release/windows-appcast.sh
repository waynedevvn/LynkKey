#!/bin/zsh
# Makes the update feed of the Windows app: a new beta signed with the Sparkle key, or a beta that becomes the stable release (D7).
# Side effects: builds (writes the feed into build/release/)
# The feed has the form of the Mac one, in a file of its own: updates/windows-appcast.xml is the
# published one, and this script never writes it. Publishing is docs/internal/Releasing.md, "Bản Windows".
# The build number comes from the installer itself (LynkKey.iss writes it into the version of the
# file): the app installs an update only when the two agree, so a wrong one is refused here first.
#
# Usage:
#   scripts/release/windows-appcast.sh --tag vX.Y.Z-beta.N --installer FILE [--feed FILE] [--out FILE] [--sign-tools DIR]
#   scripts/release/windows-appcast.sh --tag vX.Y.Z-beta.N --promote [--feed FILE] [--out FILE]
#     --tag         the beta tag whose release on GitHub holds the installer under its own name.
#     --installer   LynkKey-X.Y.Z-windows-x64.exe of build.ps1 -UpdateKey, from the commit of the tag.
#     --promote     only removes the beta tag of the item: every channel gets it.
#     --feed        the feed to add to (default updates/windows-appcast.xml; the first release has none).
#     --out         the new feed (default build/release/windows-appcast.xml).
#     --sign-tools  the folder with Sparkle's sign_update and generate_keys (default: that of the built app).
# The private key stays in the keychain (account lynkkey), where sign_update reads it.
# Exit status: 0 done; 1 the installer, its signature or the feed is not right; 2 bad usage.

set -euo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
source "${${(%):-%x}:A:h:h}/lib/appcast.sh"
source "${${(%):-%x}:A:h:h}/lib/swift-tool.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}

tag="" installer="" promote=0
feed=$LYNKKEY_ROOT/updates/windows-appcast.xml out=$LYNKKEY_ROOT/build/release/windows-appcast.xml
tools=$LYNKKEY_ROOT/build/DerivedData.noindex/SourcePackages/artifacts/sparkle/Sparkle/bin
while (( $# )); do
  case $1 in
    --tag)        arg_value "$@"; tag=$2; shift 2 ;;
    --installer)  arg_value "$@"; installer=$2; shift 2 ;;
    --promote)    promote=1; shift ;;
    --feed)       arg_value "$@"; feed=$2; shift 2 ;;
    --out)        arg_value "$@"; out=$2; shift 2 ;;
    --sign-tools) arg_value "$@"; tools=$2; shift 2 ;;
    -h|--help)    arg_help ;;
    *)            arg_unknown "$1" ;;
  esac
done
[[ $tag == v<->.<->.<->-beta.<-> ]] || log_die 2 "--tag cần dạng vX.Y.Z-beta.N; nhận '$tag'."
[[ -n $installer ]] || (( promote )) || arg_missing "Cần --installer FILE hoặc --promote"
[[ -z $installer ]] || (( ! promote )) || arg_conflict --installer --promote
[[ ${out:A} != ${feed:A} ]] || log_die 2 "--out phải khác --feed."
mkdir -p "${out:h}"

if (( promote )); then
  [[ -f $feed ]] || log_die "Không thấy $feed."
  appcast_untag "$feed" "$tag" > "$out" \
    || { command rm -f "$out"; log_die "$feed không có mục beta của $tag."; }
  log_done "$out: $tag là bản chính thức"
  exit 0
fi

[[ -f $installer ]] || log_die 2 "Không thấy $installer (--installer)."
version=${${tag#v}%%-*}
[[ ${installer:t} == LynkKey-$version-windows-x64.exe ]] \
  || log_die "Tên ${installer:t} không phải LynkKey-$version-windows-x64.exe."
# Text in the version of a Windows file has two bytes for each character; the zero ones become `nul`,
# which grep can match.
nul=$'\x01'
wide() { local -a letters=(${(s::)1}); print -rn -- "${(j::)letters[@]/%/$nul}"; }
found=(${(fu)"$(LC_ALL=C tr '\000' '\001' < "$installer" \
  | LC_ALL=C grep -aoE "$(wide ProductVersion)$nul+$(wide "$version" | sed 's/\./[.]/g')[.]$nul([0-9]$nul)+" \
  | tr -d '\001' || true)"})
(( ${#found} == 1 )) || log_die "Không đọc được số build của $version trong ${installer:t}."
build=${found[1]##*.}
if [[ -f $feed ]]; then
  for line in ${(f)"$(appcast_summary "$feed")"}; do
    (( ${line%%|*} < build )) || log_die "Số build $build không lớn hơn ${line%%|*} đã có trong $feed: app không cài bản đó."
  done
fi

notes=$("$LYNKKEY_ROOT/scripts/release/compose-notes.sh" --tag "$tag" --html) || exit 1
[[ -x $tools/sign_update ]] || log_die "Chưa có công cụ của Sparkle: dựng app Mac một lần (scripts/dev/install-app.sh)."
public=$("$tools/generate_keys" --account lynkkey -p) || log_die "Chưa có khoá Sparkle \"lynkkey\" trong keychain."
signature=$("$tools/sign_update" --account lynkkey -p "$installer") || log_die "Không ký được ${installer:t}."
verify=$(lynkkey_swift_tool ed-signature "$LYNKKEY_ROOT/scripts/lib/EdSignature.swift") || exit 1
"$verify" verify "$public" "$signature" "$installer" || log_die "Chữ ký vừa tạo không khớp ${installer:t}."

item="        <item>
            <title>$version</title>
            <pubDate>$(LC_ALL=C date '+%a, %d %b %Y %H:%M:%S %z')</pubDate>
            <sparkle:channel>beta</sparkle:channel>
            <sparkle:version>$build</sparkle:version>
            <sparkle:shortVersionString>$version</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>10.0.17763</sparkle:minimumSystemVersion>
            <description><![CDATA[$notes]]></description>
            <enclosure url=\"https://github.com/waynedevvn/LynkKey/releases/download/$tag/${installer:t}\" length=\"$(wc -c < "$installer" | tr -d ' ')\" type=\"application/octet-stream\" sparkle:os=\"windows\" sparkle:edSignature=\"$signature\"/>
        </item>"
older=""
[[ ! -f $feed ]] || older=$(awk '/<item>/ { on = 1 } on { print } /<\/item>/ { on = 0 }' "$feed")
{
  print -r -- '<?xml version="1.0" encoding="utf-8"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
    <channel>
        <title>Lynk Key</title>'
  print -r -- "$item"
  [[ -z $older ]] || print -r -- "$older"
  print -r -- '    </channel>
</rss>'
} > "$out"
log_facts "tag: $tag" "build: $build" "khoá công khai: $public" "feed: $out"
log_done "Đã thêm $tag; chưa công bố"
