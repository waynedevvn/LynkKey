#!/bin/zsh
# Reading and merging site/src/data/checksums.json, the SHA-256 of each published DMG (sourced, not run).
# Side effects: none
# Callers: scripts/release/build-release.sh, promote-release.sh, scripts/tests/checksums-tests.sh.
# The file maps sparkle:version (the build number of an appcast item) to the lowercase hex SHA-256
# of that item's DMG. It travels like appcast.xml: the release scripts start from origin/main's
# copy and attach the result to the draft release as the asset checksums.json; the publish step
# copies it to site/src/data/checksums.json (docs/internal/Releasing.md). Needs jq (macOS ships it).
#
#   checksums_sha256 FILE            SHA-256 of FILE, lowercase hex (stdout)
#   checksums_from_ref REF           site/src/data/checksums.json at git ref REF (stdout), "{}" when
#                                    the ref does not exist. Status 1 when the ref exists but the
#                                    file is missing or not a JSON object: starting from "{}" then
#                                    would drop the SHA-256 of every published DMG.
#   checksums_get FILE VERSION       the SHA-256 recorded for VERSION, empty when none (stdout)
#   checksums_merge FILE VERSION SHA FILE with VERSION set to SHA, keys in numeric order, 2-space
#                                    indent, final newline (stdout). Status 1 when VERSION already
#                                    holds a different SHA: two builds with one number are one to Sparkle.

checksums_sha256() { # file
  shasum -a 256 "$1" | awk '{print $1}'
}

checksums_from_ref() { # ref
  local json
  if ! git -C "$LYNKKEY_ROOT" rev-parse --verify --quiet "${1}^{commit}" >/dev/null; then
    print -r -- '{}'
    return 0
  fi
  json=$(git -C "$LYNKKEY_ROOT" show "${1}:site/src/data/checksums.json" 2>/dev/null) || return 1
  print -r -- "$json" | jq -e 'type == "object"' >/dev/null 2>&1 || return 1
  print -r -- "$json"
}

checksums_get() { # file version
  jq -r --arg v "$2" '.[$v] // empty' "$1"
}

checksums_merge() { # file version sha
  local current
  current=$(checksums_get "$1" "$2")
  if [[ -n $current && $current != $3 ]]; then
    return 1
  fi
  jq --arg v "$2" --arg s "$3" '. + {($v): $s} | to_entries | sort_by(.key | tonumber) | from_entries' "$1"
}
