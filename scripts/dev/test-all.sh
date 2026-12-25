#!/bin/zsh
# Runs every offline test and static check of the repo, and the unsigned Release build.
# Side effects: builds
# A clean tree that passes is recorded in build/test-all/passed: check-release-gate.sh lets only
# that commit be released.
#
# Usage: scripts/dev/test-all.sh
#   -h, --help  print this text
# The suites run at the same time, each with its own log in build/test-all/. PerformanceTests are
# in the engine suite, so that one runs alone, last.
# Exit status: 0 all pass; 1 at least one failed; 2 bad usage.

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
while (( $# )); do
  case $1 in
    -h|--help) arg_help ;;
    *)         arg_unknown "$1" ;;
  esac
done

cd "$LYNKKEY_ROOT" || exit 1
logs=$LYNKKEY_ROOT/build/test-all
mkdir -p "$logs"
command rm -f "$logs"/*.log(N) "$logs"/*.status(N) "$logs/passed"
# SwiftPM keeps its plan of a package it depends on by path and misses a file added there.
command rm -f {Packages/*,Apps/*/Tests}/.build/{debug.yaml,debug/description.json}(N)
commit=$(git rev-parse HEAD)

suite() { # name command...
  local name=$1; shift
  "$@" > "$logs/$name.log" 2>&1
  print -r -- $? > "$logs/$name.status"
}
script_tests() {
  local file failed=0
  for file in scripts/tests/*-tests.sh; do "$file" || { print -r -- "✗ $file"; failed=1; }; done
  return $failed
}
release_build() {
  local tools
  tools=$(scripts/build/install-xcodegen.sh) || return 1
  "$tools/xcodegen" generate --quiet || return 1
  xcodebuild build -project LynkKey.xcodeproj -scheme LynkKey -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath build/test-all/DerivedData.noindex \
    LYNKKEY_OFFICIAL=YES LYNKKEY_SPARKLE_PUBLIC_KEY=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA= \
    CODE_SIGNING_ALLOWED=NO -quiet
}

log_step "Chạy mọi test trên ${commit[1,8]}"
suite format scripts/check-format/check.sh --all &
suite comments scripts/check-comments/check.sh --all &
suite l10n scripts/check-l10n/check.sh &
(( $+commands[node] )) && suite site site/tests/telex.sh &
suite scripts script_tests &
suite shared swift test --package-path Packages/LynkKeyShared &
suite refine swift test --package-path Packages/LynkKeyRefine &
suite windows swift test --package-path Packages/LynkKeyWindowsCore &
suite helper swift test --package-path Apps/LynkKeyRefine/Tests &
wait
suite core swift test --package-path Packages/LynkKeyInputMethodCore &
suite app swift test --package-path Apps/LynkKey/Tests &
suite build release_build &
wait
suite engine swift test --package-path Packages/LynkKeyEngine

failed=()
for name in format comments l10n site scripts shared refine windows helper core app engine build; do
  if [[ ! -f $logs/$name.status ]]; then log_warn "$name: bỏ qua, máy không có node"; continue; fi
  if [[ $(<"$logs/$name.status") == 0 ]]; then log_ok "$name"
  else
    failed+=$name
    log_error "$name: xem build/test-all/$name.log"
    grep -E '✗|error:|recorded an issue' "$logs/$name.log" | head -5 | while IFS= read -r line; do log_hint "${line[1,200]}"; done
  fi
done
(( ! ${#failed} )) || log_die 1 "Không đạt: ${(j:, :)failed}"
if [[ $(git rev-parse HEAD) == $commit && -z $(git status --porcelain --untracked-files=no) ]]; then
  print -r -- "$commit" > "$logs/passed"
  log_done "Mọi test đạt trên ${commit[1,8]}"
else
  log_done "Mọi test đạt, nhưng cây làm việc khác commit nên không ghi nhận cho phát hành"
fi
