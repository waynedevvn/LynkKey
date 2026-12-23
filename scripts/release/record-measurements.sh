#!/bin/zsh
# Writes the heavy load numbers of a selftest/load/heavy.sh run into site/src/data/measurements.json.
# Side effects: writes repo files (the heavyLoad object of site/src/data/measurements.json, or --out)
# Called by `heavy.sh --record --tag TAG`; run it by hand on an evidence directory the same way.
#
# Usage:
#   scripts/release/record-measurements.sh --evidence DIR --tag vX.Y.Z[-beta.N] [--out FILE]
#     --evidence  a heavy.sh evidence directory (build/load/heavy-YYYYMMDD-HHMMSS): summary.tsv,
#                 stats.tsv, input-method-commit.txt and the perf log of every Lynk Key cell under load.
#     --tag       the release tag the numbers are for (heavyLoad.tag, which check-measurements.sh compares).
#     --out       the JSON file to update (default site/src/data/measurements.json). Only its
#                 heavyLoad object is replaced; engineTests stays as it is.
# It refuses to write (exit 1) unless the run satisfies D42: no cell with a wrong text or without
# a result, every Lynk Key replace_p50_us at most 3000 and replace_p99_us at most 20000 (a missing
# value counts as a failure), the input method's highest RSS at most 96000 KB, and the commit
# of the measured input method known (7 hex characters; a trailing "+" means the build had
# uncommitted changes, so the numbers belong to no commit). The p50 and p99 of D42 are per cell; a cell
# has about 40 replacing keys, so its p99 is its slowest key.
# heavyLoad.p99Ms, the number the site shows for a busy Mac, is the p99 of every replacing key of the
# Lynk Key cells under load taken as one sample (perf-report.sh --pool), with its sample count in
# p99Samples. Machine and macOS are read from the Mac running this script, which is the measured one
# when heavy.sh calls it.
# A relative path is read from the current directory.
# Exit status: 0 written; 1 refused or unreadable evidence; 2 bad usage (an --evidence directory that does
# not exist included).

set -uo pipefail
source "${${(%):-%x}:A:h:h}/lib/log.sh"
source "${${(%):-%x}:A:h:h}/lib/args.sh"
LYNKKEY_ROOT=${${(%):-%x}:A:h:h:h}
REPORT=$LYNKKEY_ROOT/scripts/perf/perf-report.sh

P50_LIMIT_US=3000   # D42
P99_LIMIT_US=20000  # D42
RSS_LIMIT_KB=96000  # D42

out_given=0 evidence="" tag="" output=$LYNKKEY_ROOT/site/src/data/measurements.json
while (( $# )); do
  case $1 in
    --evidence) arg_value "$@"; evidence=$2; shift 2 ;;
    --tag)      arg_value "$@"; tag=$2; shift 2 ;;
    --out)      arg_value "$@"; output=$2; out_given=1; shift 2 ;;
    -h|--help)  arg_help ;;
    *)          arg_unknown "$1" ;;
  esac
done
[[ -n $evidence ]] || arg_missing "Cần --evidence DIR"
[[ -d $evidence ]] || log_die 2 "Không thấy thư mục $evidence (--evidence)."
[[ -n $tag ]] || arg_missing "Cần --tag vX.Y.Z[-beta.N]"
[[ $tag == v<->.<->.<-> || $tag == v<->.<->.<->-beta.<-> ]] || log_die 2 "--tag cần dạng vX.Y.Z[-beta.N]; nhận '${tag}'."
command -v jq >/dev/null || log_die 1 "Cần jq."

evidence=${evidence:A}
summary=$evidence/summary.tsv stats=$evidence/stats.tsv commit_file=$evidence/input-method-commit.txt
for f in $summary $stats; do [[ -f $f ]] || log_die 1 "Thư mục bằng chứng thiếu ${f:t}: $evidence"; done
[[ -f $output ]] || log_die $(( out_given ? 2 : 1 )) "Không thấy $output."
jq -e 'type == "object"' "$output" >/dev/null 2>&1 || log_die 1 "$output không phải JSON object hợp lệ."

log_step "Ghi số đo của $tag từ ${evidence:t}"
refusals=()

# Commit of the measured input method.
commit=""
if [[ ! -f $commit_file ]]; then
  refusals+=("thiếu input-method-commit.txt: không biết số đo thuộc commit nào")
else
  commit=${$(<"$commit_file")//[[:space:]]/}
  [[ $commit =~ ^[0-9a-f]{7}$ ]] \
    || { refusals+=("input-method-commit.txt ghi '${commit}': cần đúng 7 ký tự hex, không có '+' (bộ gõ đã build từ mã chưa commit thì số đo không thuộc commit nào)"); commit=""; }
fi

# D42: texts. A Lynk Key cell is 0 or 1; Apple Telex is ref or 1; 0 and none are never accepted.
bad_cells=("${(@f)$(awk -F'\t' 'NR > 1 && ($5 == "0" || $5 == "none") { print "nhóm " $1 ", " $2 ", " $3 ", " $4 ": text_ok " $5 }' "$summary")}")
bad_cells=(${bad_cells:#})
for c in $bad_cells; do refusals+=("chữ gõ ra không đạt ($c)"); done

# D42: per-key times of the Lynk Key cells.
lynkkey_rows=$(awk -F'\t' 'NR > 1 && $2 == "lynkkey"' "$summary")
[[ -n $lynkkey_rows ]] || refusals+=("summary.tsv không có dòng nào của Lynk Key")
over=("${(@f)$(awk -F'\t' -v p50="$P50_LIMIT_US" -v p99="$P99_LIMIT_US" '
  NR > 1 && $2 == "lynkkey" {
    cell = "nhóm " $1 ", " $3 ", " $4
    if ($12 !~ /^[0-9.]+$/) print cell ": replace_p50_us không đọc được (" $12 ")"
    else if ($12 + 0 > p50) print cell ": replace_p50_us " $12 " > " p50
    if ($13 !~ /^[0-9.]+$/) print cell ": replace_p99_us không đọc được (" $13 ")"
    else if ($13 + 0 > p99) print cell ": replace_p99_us " $13 " > " p99
  }' "$summary")}")
over=(${over:#})
for c in $over; do refusals+=("vượt ngưỡng D42 ($c)"); done

# D42: memory of the input method process.
max_rss_kb=$(awk -F'\t' 'NR > 1 && $5 ~ /^[0-9]+$/ && $5 + 0 > m { m = $5 + 0 } END { if (m) print m }' "$stats")
if [[ -z $max_rss_kb ]]; then
  refusals+=("stats.tsv không có số RSS nào của bộ gõ")
elif (( max_rss_kb > RSS_LIMIT_KB )); then
  refusals+=("RSS cao nhất $max_rss_kb KB vượt ngưỡng D42 $RSS_LIMIT_KB KB")
fi

# Apps of the Lynk Key cells, in first-seen order.
apps=()
for key in ${(f)"$(awk -F'\t' 'NR > 1 && $2 == "lynkkey" && !($4 in seen) { seen[$4] = 1; print $4 }' "$summary")"}; do
  case $key in
    safari)     apps+=(Safari) ;;
    chrome)     apps+=(Chrome) ;;
    vscodefile) apps+=("VS Code") ;;
    *)          refusals+=("app '$key' trong summary.tsv chưa có tên hiển thị (thêm vào record-measurements.sh)") ;;
  esac
done

# The busy-Mac number: every replacing key of the Lynk Key cells under load as one sample. A cell's log may
# hold lines of another app typed meanwhile: only the cell's app is kept, matched as heavy.sh --app does.
pooled=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-pooled.XXXXXX")
trap 'command rm -f "$pooled"' EXIT
for cell in ${(f)"$(awk -F'\t' 'NR > 1 && $2 == "lynkkey" && $3 == "load" { print $1 "-lynkkey-load/" $4 }' "$summary")"}; do
  log_file=$evidence/$cell.perf.log
  if [[ ! -s $log_file ]]; then refusals+=("thiếu log của ô dưới tải: ${cell}.perf.log"); continue; fi
  key=${${cell:t}%file}
  grep -i " app=[^ ]*$key" "$log_file" >> "$pooled"
done
# Concatenated logs can repeat a line; each key counts once.
pooled_line=$(awk '!seen[$0]++' "$pooled" | "$REPORT" --input /dev/stdin --pool 2>/dev/null | grep -E '^  handle_replace_us ')
p99_samples=${${pooled_line#*n=}%% *}
p99_us=${${pooled_line#*p99=}%% *}
[[ $p99_samples == <-> && $p99_samples -gt 0 && $p99_us =~ '^[0-9.]+$' ]] \
  || refusals+=("không tính được p99 gộp của các ô dưới tải (handle_replace_us): ${pooled_line:-không có dòng nào}")

# Date from the directory name heavy-YYYYMMDD-HHMMSS.
date_iso=""
if [[ ${evidence:t} =~ ^heavy-([0-9]{4})([0-9]{2})([0-9]{2})-[0-9]{6}$ ]]; then
  date_iso="${match[1]}-${match[2]}-${match[3]}"
else
  refusals+=("tên thư mục ${evidence:t} không có dạng heavy-YYYYMMDD-HHMMSS: không biết ngày đo")
fi

if (( ${#refusals} )); then
  log_error "Không ghi số đo: lần chạy không đạt D42 hay thiếu bằng chứng (${#refusals} lý do)" "${(@)refusals}"
  log_facts "written: no" "refusals: ${#refusals}" "evidence: $evidence"
  log_done "Từ chối ghi số đo"
  exit 1
fi

p99_ms=$(awk -v us="$p99_us" 'BEGIN { printf "%.2f", us / 1000 }')
rss_mb=$(( max_rss_kb / 1000 ))
machine=$(sysctl -n machdep.cpu.brand_string) || log_die 1 "Không đọc được tên chip."
machine=${machine#Apple }
macos=$(sw_vers -productVersion) || log_die 1 "Không đọc được phiên bản macOS."

tmp=$(mktemp "${${TMPDIR:-/tmp}%/}/lynkkey-measurements.XXXXXX")
trap 'command rm -f "$tmp" "$pooled"' EXIT
jq --arg tag "$tag" --argjson apps "$(printf '%s\n' "${apps[@]}" | jq -R . | jq -s .)" \
  --argjson p99 "$p99_ms" --argjson samples "$p99_samples" --argjson rss "$rss_mb" --arg machine "$machine" --arg macos "$macos" \
  --arg date "$date_iso" --arg commit "$commit" '
  .heavyLoad = {
    tag: $tag, apps: $apps, p99Ms: $p99, p99Samples: $samples, p99Build: "Debug", rssMB: $rss, rssBuild: "Debug",
    machine: $machine, macOS: $macos, date: $date, commit: $commit
  }' "$output" > "$tmp" || log_die 1 "jq không ghi được heavyLoad."
cat "$tmp" > "$output"
log_ok "Đã ghi heavyLoad vào $output"

log_facts "written: $output" "tag: $tag" "apps: ${(j:, :)apps}" "p99Ms: $p99_ms" "p99Samples: $p99_samples" "rssMB: $rss_mb" \
  "machine: $machine" "macOS: $macos" "date: $date_iso" "commit: $commit" \
  "next: kiểm chứng bằng scripts/release/check-measurements.sh --tag $tag, rồi commit file này cùng mã đã đo"
log_done "Đã ghi số đo của $tag"
