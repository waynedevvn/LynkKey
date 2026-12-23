#!/bin/zsh
# Compare Lynk Key's output on the external test inputs with the other projects' expected output.
# Side effects: builds
#
# Usage: scripts/research/external-tests/compare.sh [--sources A,B] [--set FILE]...
#   --sources A,B  e.g. gonhanh,uvie-rs (default: every TSV in docs/internal/research/external-test-inputs)
#   --set FILE     hand classifications to apply (TSV: source, id, class, rule_notes); repeatable
#   -h, --help     argparse's own help (this script is the one Python tool, scripts/README.md "Ngôn ngữ");
#                  a bad call exits 2
# Takes no positional argument. A bare run is allowed: it only reads and writes under build/.
#
# Reads docs/internal/research/external-test-inputs/<source>.tsv (keys), build/external-lynkkey-output/<source>.tsv
# (Lynk Key's output, written by the engine's ExternalCasesTests) and build/external-answers/<source>.tsv
# (their expected output, written by extract.sh), joins them by id, normalises by their_note
# (what their test checks), compares in NFC, and writes build/external-review/<source>.tsv
# (git-ignored; it holds their answers). A disagreement keeps the class (A–E, X) of the previous
# review file when keys, Lynk Key output and their expected text are unchanged; otherwise it is
# "unreviewed" (with the old class in rule_notes). Prints the per-source counts and the
# per-class table of docs/internal/research/external-test-inputs/README.md section 1.
# Writes only under build/ (git-ignored), nothing is compiled. Runs nothing
# from the other projects.
set -euo pipefail
source "${0:A:h:h:h}/lib/log.sh"
python3 -I ${0:A:h}/compare.py "$@"
log_done
