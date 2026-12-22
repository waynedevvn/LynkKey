#!/bin/zsh
# Remembers a user default exactly (absent, or its type and value) and puts it back (sourced, not
# run), for a script that sets it for the length of a run.
# Side effects: changes user settings
#
#   defaults_save DOMAIN KEY      remembers the key. DOMAIN is what `defaults` takes: -g, a bundle ID
#                                 or the path of a plist. Status 1 for a type it cannot put back (an
#                                 array, a dictionary, a date, data): the caller stops before it
#                                 writes the key
#   defaults_restore DOMAIN KEY   puts the remembered state back; status 1 when that failed. Does
#                                 nothing for a key that was not remembered

typeset -gA _defaults_type _defaults_value

defaults_save() { # domain key
  local id="$1 $2" type
  if ! type="$(defaults read-type "$1" "$2" 2>/dev/null)"; then
    _defaults_type[$id]=absent
    return 0
  fi
  type=${type#Type is }
  [[ $type == (boolean|integer|float|string) ]] || return 1
  if [[ $type == string ]]; then
    # `defaults read` of macOS 26 prints "một" as "m\u1ed9t". plutil splits its key path at dots.
    _defaults_value[$id]="$(defaults export "$1" - | plutil -extract "${2//./\\.}" raw -o - -)" || return 1
  else
    _defaults_value[$id]="$(defaults read "$1" "$2")"
  fi
  _defaults_type[$id]=$type
}

defaults_restore() { # domain key
  local id="$1 $2"
  local value=${_defaults_value[$id]:-}
  case ${_defaults_type[$id]:-} in
    "") return 0 ;;
    absent)
      defaults delete "$1" "$2" >/dev/null 2>&1
      ! defaults read "$1" "$2" >/dev/null 2>&1 ;;
    boolean) defaults write "$1" "$2" -bool "$([[ $value == 1 ]] && print true || print false)" ;;
    *) defaults write "$1" "$2" "-${_defaults_type[$id]}" "$value" ;;
  esac
}
