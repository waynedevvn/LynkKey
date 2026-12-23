# Part of typing/run.sh, sourced by it, never run alone: the Warp cell.
# Side effects: as typing/run.sh, which sources it

# Warp: a new window on a folder of this run, opened through Warp's documented URI scheme
# (warp://action/new_window?path=…), so its title names that folder and the guard tells it from
# the user's windows. Warp has no AppleScript dictionary.
WARP_PROC=stable
# Keys from an input method (Lynk Key, Apple's Telex) are lost in the window the URI opens in a Warp that
# has just launched: none arrive, or they stop partway through, while a keyboard layout's keys arrive. A Warp that has run
# for some seconds takes them, so a Warp this cell must launch is launched first and given time.
warp_launch() {
  [[ "$(osascript -e 'application id "dev.warp.Warp-Stable" is running' 2>/dev/null)" == true ]] && return 0
  open -b dev.warp.Warp-Stable || return 1
  wait_until -i 0.5 30 eval '[[ -n "$(window_names "$WARP_PROC")" ]]' || return 1
  sleep 8  # Fixed: Warp shows no readable sign of when input method keys start to arrive
}
run_warp() {
  local dir="$WORK/$SELFTEST_TITLE-warp" title
  mkdir -p "$dir"
  warp_launch || { no_result "Warp không mở được"; return 0; }
  open "warp://action/new_window?path=$dir" || { no_result "Warp không mở được URI new_window"; return 0; }
  wait_until -i 0.5 30 is_frontmost "$WARP_PROC" || { no_result "Warp không lên trước sau 30 giây"; return 0; }
  wait_until -i 0.5 10 eval '[[ "$(front_window_name "$WARP_PROC")" == *"$SELFTEST_TITLE-warp"* ]]'
  title="$(front_window_name "$WARP_PROC")"
  if [[ "$title" != *"$SELFTEST_TITLE-warp"* ]]; then
    no_result "cửa sổ trước của Warp là \"$title\", không phải cửa sổ mở trên thư mục của lượt chạy"
    return 0
  fi
  select_lynkkey; type_keys "$WARP_PROC" "$SELFTEST_TITLE-warp"
  shot_window "$WARP_PROC" warp
  # Keys that end with Return ran the line in the shell: a line that wrote out.txt gives the text.
  # No file means Return did not run it, and the line is still in the input to read.
  if [[ "$KEYS" == *(↩|\{return\}) ]] && wait_until 5 test -s "$dir/out.txt"; then
    print -rn -- "$(<"$dir/out.txt")"
  else
    copy_all "$WARP_PROC" "$SELFTEST_TITLE-warp"
  fi
  send_keys "$WARP_PROC" "$SELFTEST_TITLE-warp" '{cmd+a}{wait:100}{delete}{wait:200}{cmd+w}' >/dev/null || return 0
  sleep 1.5
  [[ "$(window_names "$WARP_PROC")" != *"$SELFTEST_TITLE-warp"* ]] || log_warn "Còn cửa sổ Warp \"$title\" của lượt chạy, đóng tay giúp"
}
