#!/bin/zsh
# Compares this Mac's Xcode with the pinned one (sourced, not run).
# Side effects: none
#
# .xcode-version is the oldest Xcode the code must build with (CONTRIBUTING.md, "Chuẩn bị máy").
#
#   xcode_against_pin VERSION PINNED
#       Prints same, newer or older: VERSION relative to PINNED.
autoload -Uz is-at-least

xcode_against_pin() {
  if [[ $1 == $2 ]]; then print -r -- same
  elif is-at-least "$2" "$1"; then print -r -- newer
  else print -r -- older
  fi
}
