# Part of typing/run.sh, sourced by it, never run alone: the input method's log of one cell, and the files the cell leaves.
# Side effects: as typing/run.sh, which sources it

perf_filter() { # app
  case "$1" in
    safari) echo Safari ;; chrome|xterm|tiptap) echo Chrome ;;
    vscode|vscodeterm|vscodeswitch) echo VSCode ;; terminal) echo Terminal ;;
    *) bundle_id "$1" ;;
  esac
}
# Why the per-key timings of a cell are there or not, in words, from what the log holds; the
# load matrices print it when they find none.
timing_state() { # app
  local f lines_all lines_app lines_t
  f="$(perf_filter "$1")"
  if (( ! LYNKKEY_RUN )); then print -r -- "không áp dụng (nguồn khác Lynk Key)"; return; fi
  if [[ "$IM_CONFIG" == Release ]]; then print -r -- "bộ gõ đã cài là bản Release: không ghi nhật ký từng phím (D8)"; return; fi
  if (( ! PERF_LOG_OK )); then print -r -- "bộ gõ đã cài là bản $IM_CONFIG, nhưng log stream của bộ gõ đã dừng: không đọc được nhật ký"; return; fi
  if [[ -n "$CELL_DIAG" && "$CELL_DIAG" != ok* && "$CELL_DIAG" != "none bản Debug"* ]]; then
    print -r -- "nhật ký chẩn đoán của ô không dùng được ($CELL_DIAG)"; return
  fi
  lines_all="$(grep -c ' kind=' "$WORK/perf.log" || true)"
  if (( lines_all == 0 )); then
    print -r -- "bộ gõ đã cài là bản $IM_CONFIG, nhật ký không có dòng phím nào (log tới muộn, hoặc LynkKeyPerfLog chưa có hiệu lực)"; return
  fi
  lines_app="$(grep ' kind=' "$WORK/perf.log" | grep -ci "app=[^ ]*$f" || true)"
  if (( lines_app == 0 )); then
    print -r -- "bộ gõ đã cài là bản $IM_CONFIG, nhật ký có $lines_all dòng phím nhưng không dòng nào của app $f (lọc app không khớp; app trong nhật ký: $(grep -o 'app=[^ ]*' "$WORK/perf.log" | sort -u | sed 's/^app=//' | tr '\n' ' '))"; return
  fi
  lines_t="$(grep ' kind=' "$WORK/perf.log" | grep -i "app=[^ ]*$f" | grep -c 't_ns=' || true)"
  if (( lines_t == 0 )); then
    print -r -- "bộ gõ đã cài là bản $IM_CONFIG, có $lines_app dòng phím của app $f nhưng không dòng nào có t_ns (bản Debug cũ hơn thay đổi ghi t_ns)"; return
  fi
  print -r -- ok
}
# A Debug Lynk Key's diagnostics log (DiagnosticLog) is cut per cell by record number between two
# drains the script asks for (CellLog.swift): one before the cell's first key, one after its last.
# `notifyutil -p` returns before the input method has drained, so each drain is waited for in
# the log stream. A Debug build without DiagnosticLog writes no `drain` line: the first cell that
# shows it sets DIAG_CUT to 0 and the run reads the log by time.
DIAG_CUT=$PERF_LOG_ON
CELL_DIAG=""
# The cell's lines of the given categories: those the stream wrote since the cell began
# (CELL_LOG_FROM, a byte offset) and stamped at its start second or later.
cell_log() { # start category...
  log_stream_alive || return 1
  typing_log_window "$LOG_STREAM" "${CELL_LOG_FROM:-0}" "$@"
}
cell_window() { # start
  cell_log "$1" perf diag > "$WORK/perf.window.log"
}
drain_seen() { # since cell-start
  cell_window "$2" || return 1
  "$CELL_LOG" drained "$1" < "$WORK/perf.window.log"
}
diag_cell() { (( LYNKKEY_RUN && DIAG_CUT )) && [[ "$IM_CONFIG" != Release ]]; }
# Asks for a drain and waits for its `drain` line, at most $2 s.
# Sets CELL_<START|END>_POST. Not seen in time: CellLog.swift says what is missing.
request_drain() { # start|end timeout
  local since="$("$UPTIME_NS")"
  [[ $1 == start ]] && CELL_START_POST="$since" || CELL_END_POST="$since"
  /usr/bin/notifyutil -p "$IM_ID.diagnosticDrain"
  wait_until -i 0.1 "$2" drain_seen "$since" "$start"
}
# Everything of the cell that is read after it, to EVID, before any verdict or stop check: a
# cell that stopped leaves its evidence too. Sets PERF_LOG_OK to 0 when the log stream stopped, and
# CELL_DIAG to CellLog.swift's verdict when the log is cut per cell.
save_cell_evidence() { # app start text
  local app="$1" start="$2" raw_file=""
  print -r -- "$3" > "$EVID/$app.txt"
  case "$app" in
    ghostty*) raw_file="$GHOSTTY_RAW" ;;
    vscodeterm|vscodeswitch|webstormterm) raw_file="$VSCODE_RAW" ;;
  esac
  [[ -n "$raw_file" && -e "$raw_file" ]] && cp "$raw_file" "$EVID/$app.raw"
  [[ "$app" == vscodeswitch && -e "$VSCODE_EDITOR_TEXT" ]] && cp "$VSCODE_EDITOR_TEXT" "$EVID/$app.editor.txt"
  [[ ( "$app" == vscodeterm || "$app" == vscodeswitch || "$app" == webstormterm ) && -s "$VSCODE_PHASES" ]] \
    && cp "$VSCODE_PHASES" "$EVID/$app.phases"
  PERF_LOG_OK=1
  CELL_DIAG=""
  cell_window "$start" || PERF_LOG_OK=0
  if diag_cell && (( PERF_LOG_OK )); then
    cp "$WORK/perf.window.log" "$EVID/$app.perf-window.log"
    if [[ "$(grep -c ' kind=' "$WORK/perf.window.log")" != 0 && "$(grep -c ' drain trigger=' "$WORK/perf.window.log")" == 0 ]]; then
      DIAG_CUT=0
      CELL_DIAG="none bản Debug này không có DiagnosticLog (không có dòng drain): nhật ký cắt theo giờ"
      cp "$WORK/perf.window.log" "$WORK/perf.log"
    else
      "$CELL_LOG" cut "$CELL_START_POST" "$CELL_TYPED_FROM" "$CELL_END_POST" "$WORK/cell-diag" \
        < "$WORK/perf.window.log" > "$WORK/perf.log" \
        || print -r -- "none cell-log thoát $?, không cắt được nhật ký của ô" > "$WORK/cell-diag"
      CELL_DIAG="$(<"$WORK/cell-diag")"
      # Only a complete cell gives per-key numbers: a partial one would skew them.
      [[ "$CELL_DIAG" == ok* ]] || : > "$WORK/perf.log"
    fi
  else
    cp "$WORK/perf.window.log" "$WORK/perf.log" 2>/dev/null || : > "$WORK/perf.log"
  fi
  cp "$WORK/perf.log" "$EVID/$app.perf.log"
  CELL_TIMING="$(timing_state "$app")"
  if (( LYNKKEY_RUN )) && [[ "$IM_CONFIG" != Release ]]; then
    "$ROOT/scripts/perf/perf-report.sh" --input "$WORK/perf.log" --app "$(perf_filter "$app")" > "$EVID/$app.perf-report.txt" 2>&1
  fi
}
cell_status() { # app word [underline line]
  { print -r -- "$2"; [[ -z "${3:-}" ]] || print -r -- "$3"; print -r -- "timing: ${CELL_TIMING:-ok}"
    [[ -z "$CELL_DIAG" ]] || print -r -- "diagnostics: $CELL_DIAG"
    [[ -z "${CELL_SYSTEM_CORRECTION:-}" ]] || print -r -- "system_correction: $CELL_SYSTEM_CORRECTION"; } > "$EVID/$1.status"
}
# What the app showed when its cell could not type (or, with --probe, instead of typing): in
# <app>.ax.txt and in the output, so one failed run says what changed in the app. Read at the
# moment the cell stops, before it closes anything; once per cell.
cell_app_report() { # app
  local bid="$(bundle_id "$1")"
  [[ -n "$bid" && ! -e "$EVID/$1.ax.txt" ]] || return 0
  app_report "$bid" > "$EVID/$1.ax.txt"
  # To stderr, as every line here: a cell's stdout is the text read back.
  log_detail "$1, app lúc đó ($EVID/$1.ax.txt):" >&2
  sed 's/^/      /' "$EVID/$1.ax.txt" >&2
}
