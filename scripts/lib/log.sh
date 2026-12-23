#!/bin/zsh
# Terminal output shared by every script (sourced, not run): one look for steps, details,
# results, warnings and errors. The convention lives in scripts/README.md, "Đầu ra".
# Side effects: none
#
#   log_step TEXT        "==> TEXT"          a step starts (stdout)
#   log_detail TEXT      "    TEXT"          a detail of the current step (stdout)
#   log_ok TEXT          "✓ TEXT"            a check passed (stdout)
#   log_warn TEXT        "! TEXT"            something to look at; the script goes on (stderr)
#   log_error TEXT       "✗ TEXT"            a failure (stderr); the caller decides to stop
#   log_hint TEXT        "    TEXT"          what to do about the warning or error above (stderr)
#   log_die [CODE] TEXT  log_error, then exit CODE (default 1)
#   log_done [TEXT]      "==> TEXT · <time since the script started>" (default "Xong")
#   log_duration SECONDS "8 giây", "2 phút 14 giây"
#   log_usage FILE       the comment block at the top of FILE, without "# " and the shebang (stdout)
#
# Phases, for a script with a few long steps (scripts/README.md, "Đầu ra", "Bảng các bước"):
#   log_plan NAME...      the phases the run will go through, in order ("[2/4]" in the live view)
#   log_title TEXT DETAIL the header line of the live view; nothing in plain output
#   log_phase NAME [TEXT] a phase starts; plain output: "==> NAME · TEXT"
#   log_phase_status TEXT what the running phase does now (live view only)
#   log_phase_ok|warn|fail|skip TEXT [RIGHT]
#                         the phase ends, with one line of result and its duration, or RIGHT in
#                         that column in the live view (skip: a dim row without it, TEXT says why)
#   log_phase_info TEXT [RIGHT]
#                         the phase found something and changed nothing (a listing); RIGHT replaces
#                         the duration, e.g. what a later step will do with it
#   log_receipt TITLE KIND|TEXT...
#                         the end of the run; KIND is ok, warn, info or next. Live view: a time bar
#                         of the phases and a box; plain output: one ✓, ! or detail line per item
#   log_todo TITLE WHY|COMMAND...
#                         what the user does by hand, numbered, under the box: WHY, then COMMAND
#                         alone on its line (no box border), so it copies as is
#   log_facts "KEY: VALUE"...
#                         facts an assistant needs from the run (state before and after, what
#                         changed, how to put it back), agent output only, under "--- tóm tắt"
#
# Output mode, chosen once: LYNKKEY_OUTPUT=live|agent|plain when set; otherwise agent for an
# assistant's shell (CLAUDECODE or AI_AGENT set), live for a color terminal without CI, plain
# for the rest (CI, a pipe, a file). Agent output is plain without colors, made short: a phase is
# one line, its ✓ and detail lines are counted or shown only when it ends badly, warnings and
# errors print at once, and the last line is "==> ok|warn|fail · …".
#
# Colors only when that stream is a terminal, NO_COLOR is unset (https://no-color.org)
# and TERM is not "dumb"; the marks stay, so a log written to a file still reads and greps.
# Several lines in one call: each argument is a line, e.g. log_hint "line 1" "line 2".
# The live view (a spinner on the row of the running phase, redrawn in place) needs colors on
# stdout and no CI variable; anything else, an assistant's shell or a pipe included, gets the
# plain lines. In the live view nothing but log.sh may write to the terminal while a phase
# runs: capture the output of the commands a phase calls.
# The lines log.sh prints while a phase runs (warnings, errors, hints) go under that phase's row
# once it ends, behind a "│" gutter, like the lines right after it.

zmodload zsh/datetime
zmodload zsh/zselect
zmodload -F zsh/system p:sysparams
typeset -gF LYNKKEY_LOG_START=${LYNKKEY_LOG_START:-$EPOCHREALTIME}

_lynkkey_log_color() { # fd -> 0 when that stream gets colors
  (( ! ${LYNKKEY_LOG_AGENT:-0} )) && [[ -z ${NO_COLOR-} && ${TERM-} != dumb && -t $1 ]]
}

_lynkkey_worst_now() { # ok|warn|fail, whichever of this run's output was the worst so far
  [[ -s $_lynkkey_worst_file ]] && print -r -- "$(<$_lynkkey_worst_file)" || print -r -- ok
}

_lynkkey_set_worst() { # warn|fail: never lowers the level
  local now="$(_lynkkey_worst_now)"
  [[ $now == fail || $now == $1 ]] && return 0
  print -r -- "$1" >| $_lynkkey_worst_file
}

_lynkkey_log() { # fd mark color-code indent text...
  local fd=$1 mark=$2 code=$3 indent=$4 line on='' off='' text
  shift 4
  if _lynkkey_log_color $fd && [[ -n $code ]]; then on=$'\e['"${code}m"; off=$'\e[0m'; fi
  [[ $mark == '==>' ]] && _lynkkey_gutter=0
  case $mark in
    '!') _lynkkey_set_worst warn ;;
    '✗') _lynkkey_set_worst fail ;;
  esac
  for line in "$@"; do
    if [[ -n $mark ]]; then text="${on}${mark}${off} ${line}"; else text="${indent}${line}"; fi
    _lynkkey_note $fd "$text" || print -r -u $fd -- "$text"
  done
  return 0
}

# In the live view the lines a phase prints belong to its row: kept while it runs and printed
# under the row once it ends, then printed at once until the next phase or "==>" line, all
# behind a "│" gutter. Status 1: print the line as usual.
_lynkkey_note() { # fd line
  # Agent output: a phase's ✓ and detail lines (stdout) are kept until it ends; warnings and
  # errors (stderr) print at once, so a script stopped by set -e still shows them.
  if (( LYNKKEY_LOG_AGENT )); then
    [[ $1 == 1 && -n $_lynkkey_phase && -n $_lynkkey_notes_file ]] || return 1
    print -r -- "$2" >> $_lynkkey_notes_file
    return 0
  fi
  (( LYNKKEY_LOG_LIVE )) && [[ -t $1 ]] || return 1
  if [[ -n $_lynkkey_phase && -n $_lynkkey_notes_file ]]; then
    print -r -- "$2" >> $_lynkkey_notes_file
  elif (( _lynkkey_gutter )); then
    print -r -u $1 -- "  ${_lynkkey_e}[2m│${_lynkkey_e}[0m $2"
  else
    return 1
  fi
}

_lynkkey_notes_flush() { # the kept lines of the phase, under its row
  [[ -s $_lynkkey_notes_file ]] || return 0
  local l
  while IFS= read -r l; do print -r -- "  ${_lynkkey_e}[2m│${_lynkkey_e}[0m $l"; done < $_lynkkey_notes_file
  : >| $_lynkkey_notes_file
}

# --- Phases ------------------------------------------------------------------------------------
# Sourced again (scripts/lib/build.sh sources this file too): keep the state of the run.
if (( ! ${+LYNKKEY_LOG_LIVE} )); then
  typeset -gi LYNKKEY_LOG_LIVE=0 LYNKKEY_LOG_AGENT=0
  case ${LYNKKEY_OUTPUT-} in
    live)  LYNKKEY_LOG_LIVE=1 ;;
    agent) LYNKKEY_LOG_AGENT=1 ;;
    plain) ;;
    *)
      if [[ -n ${CLAUDECODE-}${AI_AGENT-} ]]; then LYNKKEY_LOG_AGENT=1
      elif [[ -z ${CI-} ]] && _lynkkey_log_color 1; then LYNKKEY_LOG_LIVE=1; fi
      ;;
  esac
  # The worst level of the run lives in a file named after this process: a command
  # substitution is a subshell that shares $$ but not variables, and a warning or an error
  # printed there must still change the last "==>" line. A script run by this one is another
  # process with its own file. Removed at the start so a file left by an earlier process
  # with the same pid says nothing.
  typeset -g _lynkkey_worst_file="${${TMPDIR:-/tmp}%/}/lynkkey-log-worst.$$"
  rm -f -- $_lynkkey_worst_file
  typeset -gi _lynkkey_done_said=0 _lynkkey_facts_said=0
  typeset -ga _lynkkey_plan=() _lynkkey_done_secs=()
  typeset -g _lynkkey_phase='' _lynkkey_phase_text='' _lynkkey_counter='' _lynkkey_spin_pid=''
  typeset -gF _lynkkey_phase_t0=0
  typeset -gi _lynkkey_cols=80 _lynkkey_name_w=12
  typeset -g _lynkkey_e=$'\e' _lynkkey_notes_file=''
  typeset -gi _lynkkey_main_pid=$$ _lynkkey_gutter=0
  zshexit_functions+=(_lynkkey_log_exit)
fi
# Widths count characters, not bytes: without a UTF-8 locale "đã" is four columns to zsh.
# Unexported, so the commands the script runs keep their own locale.
[[ ${${LC_ALL:-${LC_CTYPE:-${LANG-}}}:l} == *utf(-|)8* ]] || typeset -g LC_CTYPE=en_US.UTF-8

_lynkkey_fill() { # count [char]: the char (default a space) count times; nothing when count < 1
  (( $1 > 0 )) || return 0
  local c=${2:- }
  print -rn -- "${(pl:$1::$c:)${:-}}"
}

_lynkkey_width() { # columns of the terminal, at most 88 so the rows stay readable
  local -a size=(${=$(stty size </dev/tty 2>/dev/null)})
  local c=${size[2]-80}
  [[ $c == <-> ]] && (( c >= 40 )) || c=80
  print -r -- $(( c > 88 ? 88 : c ))
}

_lynkkey_row() { # color-code mark name text right: one phase row, cut to the width, no newline
  local code=$1 mark=$2 name=$3 text=$4 right=$5 e=$_lynkkey_e
  local -i room=$(( _lynkkey_cols - _lynkkey_name_w - 4 - ${#right} ))
  (( ${#text} > room )) && text="${text[1,room-1]}…"
  print -rn -- "${e}[2K"$'\r'"${e}[${code}m${mark}${e}[0m ${e}[1m${(r:_lynkkey_name_w:)name}${e}[0m ${text}$(_lynkkey_fill $(( room - ${#text} + 1 )))${e}[2m${right}${e}[0m"
}

# The row's text comes from a file, so a status set in a subshell reaches this spinner: one
# started there would have a pid this shell never learns, and nothing would stop it.
_lynkkey_spin_start() {
  (( LYNKKEY_LOG_LIVE )) && [[ -n $_lynkkey_phase ]] || return 0
  local parent=$$
  (
    trap 'exit 0' TERM
    local -a frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
    local -i i=0
    while kill -0 $parent 2>/dev/null; do
      IFS= read -r _lynkkey_phase_text 2>/dev/null < $_lynkkey_notes_file.status || true
      _lynkkey_row '1;34' ${frames[i % 10 + 1]} "$_lynkkey_phase" "$_lynkkey_phase_text" \
        "$_lynkkey_counter $(log_duration $(( EPOCHREALTIME - _lynkkey_phase_t0 )))"
      zselect -t 10 2>/dev/null || true
      i=$(( i + 1 ))
    done
    # The script is gone without stopping the spinner (set -e skips zshexit): end the row as
    # stopped, with the lines the phase kept.
    _lynkkey_row '1;31' ✗ "$_lynkkey_phase" "dừng" ""
    print
    _lynkkey_notes_flush
    rm -f -- $_lynkkey_notes_file{,.status}
  ) &!
  _lynkkey_spin_pid=$!
}

_lynkkey_spin_stop() { # the spinner is gone and its row cleared when this returns
  [[ -n $_lynkkey_spin_pid ]] || return 0
  local -i n=0
  kill $_lynkkey_spin_pid 2>/dev/null || true
  while kill -0 $_lynkkey_spin_pid 2>/dev/null && (( n++ < 50 )); do zselect -t 1 2>/dev/null || true; done
  _lynkkey_spin_pid=''
  print -rn -- "${_lynkkey_e}[2K"$'\r'
}

# A script that exits with a phase open (exit after log_error, ^C) leaves no spinner behind
# in the live view: the row ends as stopped. Plain output already holds the error lines.
# Agent output ends with "==> fail · dừng, mã thoát N" when the script exits with a status
# other than 0 without having said "==> …" itself.
# Subshells (the spinner, command substitutions) run these hooks too, and must not.
# zsh runs zshexit_functions on every exit except the one set -e causes, so the same
# work is also done by TRAPZERR, which zsh runs before set -e ends the script.
_lynkkey_finish() { # exit status
  local -i st=$1
  (( sysparams[pid] == _lynkkey_main_pid )) || return 0
  if (( LYNKKEY_LOG_AGENT )); then
    [[ -n $_lynkkey_phase ]] && _lynkkey_phase_end fail "dừng"
    [[ -z $_lynkkey_notes_file ]] || rm -f -- $_lynkkey_notes_file{,.status}
    if (( ! _lynkkey_done_said && st != 0 )); then
      _lynkkey_set_worst fail
      _lynkkey_done_said=1
      print -r -- "==> fail · dừng, mã thoát $st"
    fi
    rm -f -- $_lynkkey_worst_file
    return 0
  fi
  rm -f -- $_lynkkey_worst_file
  (( LYNKKEY_LOG_LIVE )) || return 0
  [[ -n $_lynkkey_phase ]] && _lynkkey_phase_end fail "dừng"
  [[ -z $_lynkkey_notes_file ]] || rm -f -- $_lynkkey_notes_file{,.status}
  return 0
}

_lynkkey_log_exit() { _lynkkey_finish $?; }

TRAPZERR() {
  local -i st=$?
  [[ -o errexit ]] && _lynkkey_finish $st
  return 0
}

log_plan() { # the name column is as wide as the longest name, at least 12
  _lynkkey_plan=("$@") _lynkkey_name_w=12
  local n
  for n in "$@"; do (( ${#n} > _lynkkey_name_w )) && _lynkkey_name_w=${#n}; done
  return 0
}

log_title() { # text detail
  (( LYNKKEY_LOG_LIVE )) || return 0
  local e=$_lynkkey_e
  _lynkkey_cols=$(_lynkkey_width)
  print -r -- "${e}[1;7m Lynk Key ${e}[0m ${e}[1m$1${e}[0m  ${e}[2m$2${e}[0m"
  print -r -- "${e}[2m$(_lynkkey_fill $_lynkkey_cols ─)${e}[0m"
}

log_phase() { # name [text]
  [[ -n $_lynkkey_phase ]] && _lynkkey_phase_end ok ""
  _lynkkey_phase=$1 _lynkkey_phase_text=${2-} _lynkkey_phase_t0=$EPOCHREALTIME _lynkkey_counter=''
  local -i n=${_lynkkey_plan[(ie)$1]}
  (( n <= ${#_lynkkey_plan} )) && _lynkkey_counter="$n/${#_lynkkey_plan}"
  if (( LYNKKEY_LOG_LIVE || LYNKKEY_LOG_AGENT )); then
    [[ -n $_lynkkey_notes_file ]] || _lynkkey_notes_file=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-log.XXXXXX")
    : >| $_lynkkey_notes_file
  fi
  if (( LYNKKEY_LOG_AGENT )); then
    :   # the phase prints one line when it ends
  elif (( LYNKKEY_LOG_LIVE )); then
    _lynkkey_cols=$(_lynkkey_width) _lynkkey_gutter=0
    print -r -- "$_lynkkey_phase_text" >| $_lynkkey_notes_file.status
    _lynkkey_spin_start
  elif [[ ${GITHUB_ACTIONS-} == true ]]; then
    # GitHub folds each phase into a group; the result line comes after it, so it shows folded.
    print -r -- "::group::$1${2:+ · $2}"
  else
    log_step "$1${2:+ · $2}"
  fi
  return 0
}

log_phase_status() { # text
  (( LYNKKEY_LOG_LIVE )) && [[ -n $_lynkkey_phase ]] || return 0
  print -r -- "$1" >| $_lynkkey_notes_file.status
}

_lynkkey_phase_end() { # ok|warn|fail|skip text
  local kind=$1 text=$2 took   # a third argument replaces the duration in the right column
  local -F secs=$(( EPOCHREALTIME - _lynkkey_phase_t0 ))
  took=$(log_duration $secs)
  if (( LYNKKEY_LOG_LIVE )); then
    _lynkkey_spin_stop
    case $kind in
      ok)   _lynkkey_row 32 ✓ "$_lynkkey_phase" "$text" "${3:-$took}" ;;
      warn) _lynkkey_row '1;33' ! "$_lynkkey_phase" "$text" "${3:-$took}" ;;
      fail) _lynkkey_row '1;31' ✗ "$_lynkkey_phase" "$text" "${3:-$took}" ;;
      skip) _lynkkey_row 2 · "$_lynkkey_phase" "$text" "" ;;
      info) _lynkkey_row '1;34' • "$_lynkkey_phase" "$text" "${3:-$took}" ;;
    esac
    print
    _lynkkey_notes_flush
    _lynkkey_gutter=1
  fi
  if (( LYNKKEY_LOG_AGENT )); then
    _lynkkey_agent_row $kind "$text" $secs
    _lynkkey_phase=''
    return 0
  fi
  _lynkkey_phase=''
  [[ $kind == (skip|info) ]] || _lynkkey_done_secs+=($secs)
  (( LYNKKEY_LOG_LIVE )) && return 0
  [[ ${GITHUB_ACTIONS-} == true ]] && print -r -- "::endgroup::"
  [[ ${GITHUB_ACTIONS-} == true && $kind == fail ]] && print -r -- "::error::$text"
  (( secs >= 1 )) && [[ -n $text && $kind != skip && $kind != info ]] && text+=" · $took"
  case $kind in
    ok)   [[ -z $text ]] || log_ok "$text" ;;
    warn) log_warn "$text" ;;
    fail) log_error "$text" ;;
    skip) log_detail "$text" ;;
    info) [[ -z $text ]] || log_detail "$text" ;;
  esac
  return 0
}
# Agent output: one line per phase, "<mark> <name>: <text>", with how many checks passed when the
# phase printed ✓ lines; when it ends badly, the detail lines it kept follow, indented.
_lynkkey_agent_row() { # kind text seconds
  local kind=$1 text=$2 mark l
  local -F secs=$3
  local -a kept=()
  [[ -s $_lynkkey_notes_file ]] && kept=("${(@f)$(<$_lynkkey_notes_file)}")
  : >| $_lynkkey_notes_file
  local -i passed=${#${(M)kept:#✓ *}}
  case $kind in
    ok) mark=✓ ;; warn) mark=! ;; fail) mark=✗ ;; skip) mark=· ;; info) mark=• ;;
  esac
  case $kind in
    warn|fail) _lynkkey_set_worst $kind ;;
  esac
  (( passed > 1 && ${#kept} == passed )) && [[ $kind == ok ]] && text+="${text:+ }($passed điều kiện đạt)"
  (( secs >= 1 )) && [[ $kind != (skip|info) ]] && text+=" · $(log_duration $secs)"
  print -r -- "$mark $_lynkkey_phase${text:+: $text}"
  if [[ $kind == (warn|fail) ]]; then
    for l in ${kept:#✓ *}; do print -r -- "    ${l#"${l%%[! ]*}"}"; done
  fi
  return 0
}

log_phase_ok()   { _lynkkey_phase_end ok "$1" "${2-}"; }
log_phase_warn() { _lynkkey_phase_end warn "$1" "${2-}"; }
log_phase_fail() { _lynkkey_phase_end fail "$1" "${2-}"; }
log_phase_skip() { _lynkkey_phase_end skip "$1"; }
log_phase_info() { _lynkkey_phase_end info "$1" "${2-}"; }

_lynkkey_time_bar() { # the phases as one bar, each as wide as its share of the time
  local -F total=0 s
  for s in $_lynkkey_done_secs; do (( total += s )); done
  # A run under two seconds has nothing to show in a bar.
  (( EPOCHREALTIME - LYNKKEY_LOG_START >= 2 && total > 0 )) || return 0
  local -i room=$(( _lynkkey_cols - 14 )) w i
  local bar='' e=$_lynkkey_e
  local -a colors=(34 36)
  for i in {1..${#_lynkkey_done_secs}}; do
    w=$(( _lynkkey_done_secs[i] / total * room + 0.5 ))
    (( w < 1 )) && w=1
    bar+="${e}[${colors[(i - 1) % 2 + 1]}m$(_lynkkey_fill $w █)${e}[0m"
  done
  print -r -- "$bar  ${e}[1m$(log_duration $(( EPOCHREALTIME - LYNKKEY_LOG_START )))${e}[0m"
}

log_receipt() { # title kind|text...
  local title=$1 item kind text
  shift
  _lynkkey_gutter=0
  if (( ! LYNKKEY_LOG_LIVE )); then
    for item in "$@"; do
      kind=${item%%|*} text=${item#*|}
      case $kind in
        ok)   log_ok "$text" ;;
        warn) log_warn "$text" ;;
        next) log_detail "Tiếp: $text" ;;
        *)    log_detail "$text" ;;
      esac
    done
    return 0
  fi
  local e=$_lynkkey_e title_code=32 mark code
  local -i inner=$(( _lynkkey_cols - 4 ))
  [[ -n ${(M)@:#warn\|*} ]] && title_code='1;33'
  print -r -- "${e}[2m$(_lynkkey_fill $_lynkkey_cols ─)${e}[0m"
  _lynkkey_time_bar
  print
  print -r -- "${e}[2m╭─${e}[0m ${e}[${title_code}m$title${e}[0m ${e}[2m$(_lynkkey_fill $(( _lynkkey_cols - 5 - ${#title} )) ─)╮${e}[0m"
  for item in "$@"; do
    kind=${item%%|*} text=${item#*|}
    case $kind in
      ok)   mark=✓ code=32 ;;
      warn) mark=! code='1;33' ;;
      next) mark=› code='1;34' ;;
      *)    mark=' ' code=2 ;;
    esac
    (( ${#text} > inner - 2 )) && text="${text[1,inner-3]}…"
    print -r -- "${e}[2m│${e}[0m ${e}[${code}m${mark}${e}[0m ${text}$(_lynkkey_fill $(( inner - 2 - ${#text} ))) ${e}[2m│${e}[0m"
  done
  print -r -- "${e}[2m╰$(_lynkkey_fill $(( _lynkkey_cols - 2 )) ─)╯${e}[0m"
}

log_todo() { # title why|command...
  local title=$1 item e=$_lynkkey_e
  local -i n=0
  shift
  (( $# )) || return 0
  _lynkkey_gutter=0
  if (( ! LYNKKEY_LOG_LIVE )); then
    log_step "$title"
    for item in "$@"; do
      n+=1
      log_detail "$n. ${item%%|*}" "   ${item#*|}"
    done
    return 0
  fi
  # Live view: a numbered badge and the reason, then the command bold on its own line, indented
  # only by spaces so that a copied line runs as is.
  print
  print -r -- "${e}[2m── ${e}[0m${e}[1m$title${e}[0m ${e}[2m$(_lynkkey_fill $(( _lynkkey_cols - 4 - ${#title} )) ─)${e}[0m"
  for item in "$@"; do
    n+=1
    print -r -- " ${e}[1;7;34m $n ${e}[0m ${item%%|*}"
    print -r -- "     ${e}[1m${item#*|}${e}[0m"
  done
}

log_step()   { _lynkkey_log 1 '==>' '1;34' '' "$@"; }
log_detail() { _lynkkey_log 1 ''    ''     '    ' "$@"; }
log_ok()     { _lynkkey_log 1 '✓'   '32'   '' "$@"; }
log_warn()   { _lynkkey_log 2 '!'   '1;33' '' "$@"; }
log_error()  { _lynkkey_log 2 '✗'   '1;31' '' "$@"; }
log_hint()   { _lynkkey_log 2 ''    ''     '    ' "$@"; }

log_die() {
  local code=1
  [[ $1 == <-> ]] && { code=$1; shift; }
  if [[ -n $_lynkkey_phase ]]; then
    log_phase_fail "$1"
    shift
    (( $# )) && log_error "$@"
  else
    log_error "$@"
  fi
  exit $code
}

log_duration() { # seconds (may be fractional)
  local s=${1%.*}
  (( s < 60 )) && { print -r -- "$s giây"; return; }
  print -r -- "$(( s / 60 )) phút $(( s % 60 )) giây"
}

log_done() {
  if (( LYNKKEY_LOG_AGENT )); then
    _lynkkey_done_said=1
    print -r -- "==> $(_lynkkey_worst_now) · ${1:-Xong} · $(log_duration $(( EPOCHREALTIME - LYNKKEY_LOG_START )))"
    return 0
  fi
  log_step "${1:-Xong} · $(log_duration $(( EPOCHREALTIME - LYNKKEY_LOG_START )))"
}

log_facts() { # "key: value"...
  (( LYNKKEY_LOG_AGENT )) || return 0
  (( _lynkkey_facts_said )) || { print -r -- "--- tóm tắt"; _lynkkey_facts_said=1; }
  print -rl -- "$@"
}

log_usage() { # file: prints its leading comment block, for -h/--help
  local line first=1
  while IFS= read -r line; do
    (( first )) && { first=0; continue; }
    [[ $line == '#'* ]] || break
    line=${line#\#}; print -r -- "${line# }"
  done < "$1"
}
