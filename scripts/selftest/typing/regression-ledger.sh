#!/bin/zsh
# The record of every cell regression.sh types, and the lookup behind its --changed (sourced, not run).
# Side effects: as regression.sh, which sources it
#
# A cell's result depends on Lynk Key's code and on the conditions the key holds: the macOS build, the
# chip, Lynk Key's settings, the text settings of macOS and the enabled input sources, the pace, the app
# and its version, the case's keys and expect. Lynk Key's code is compared through git: two builds give
# the same result when no product path (scripts/lib/product-paths.sh, what goes into the DMG)
# differs between their commits. The build configuration is recorded but not compared: Release and
# Debug, with its per-key log on or off, type the same text (docs/internal/Compatibility.md,
# the pace scale at the start of section 5).
#
#   regression_ledger_key FIELD...     prints the key of a cell: a hash of its fields
#   regression_ledger_append FILE DATE RESULT COMMIT CONFIG KEY APP CASE EVIDENCE
#                                      appends one row, after the header when FILE is new
#   regression_ledger_unchanged FILE COMMIT KEY
#                                      takes the newest row with KEY whose commit has the same
#                                      product as COMMIT; when that row passed, prints "COMMIT DATE"
#                                      of it, status 0; status 1 when there is none or it did not pass
#   REGRESSION_LEDGER_REPO             the checkout the commits are read in (default: this one)

source "${${(%):-%x}:A:h:h:h}/lib/product-paths.sh"
REGRESSION_LEDGER_REPO=${REGRESSION_LEDGER_REPO:-${${(%):-%x}:A:h:h:h:h}}
typeset -gA REGRESSION_SAME_PRODUCT

regression_ledger_key() {
  print -rn -- "${(pj:\0:)@}" | shasum -a 256 | cut -c1-16
}

regression_ledger_append() {
  local file=$1; shift
  [[ -s $file ]] || print -r -- $'date\tresult\tcommit\tconfig\tkey\tapp\tcase\tevidence' > "$file"
  print -r -- "${(pj:\t:)@}" >> "$file"
}

# Status 0 when commits A and B exist and no product path differs between them.
regression_same_product() {
  local a=$1 b=$2 repo=$REGRESSION_LEDGER_REPO
  [[ $a == "$b" ]] && return 0
  if [[ -z ${REGRESSION_SAME_PRODUCT[$a:$b]:-} ]]; then
    if git -C "$repo" rev-parse --verify --quiet "$a^{commit}" >/dev/null \
      && git -C "$repo" rev-parse --verify --quiet "$b^{commit}" >/dev/null \
      && git -C "$repo" diff --quiet "$a" "$b" -- $product_paths; then
      REGRESSION_SAME_PRODUCT[$a:$b]=1
    else
      REGRESSION_SAME_PRODUCT[$a:$b]=0
    fi
  fi
  (( REGRESSION_SAME_PRODUCT[$a:$b] ))
}

regression_ledger_unchanged() {
  local file=$1 commit=$2 key=$3 date result row_commit config row_key rest
  [[ -r $file ]] || return 1
  while IFS=$'\t' read -r date result row_commit config row_key rest; do
    [[ $row_key == "$key" ]] || continue
    regression_same_product "$row_commit" "$commit" || continue
    [[ $result == pass ]] || return 1
    print -r -- "$row_commit $date"
    return 0
  done < <(tail -r "$file")
  return 1
}
