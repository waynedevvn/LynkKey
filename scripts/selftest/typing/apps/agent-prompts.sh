# Part of typing/run.sh, sourced by it, never run alone: the prompt boxes of Cursor Agents, Antigravity and Cursor's agent panel.
# Side effects: as typing/run.sh, which sources it
# Return is never sent to any of these boxes: nothing goes to an agent.

# The prompt box of the "Cursor Agents" window of Cursor (one app and process, two kinds of
# window: this one and the IDE windows, see run_cursorchat). ⌘N starts a new agent with an empty
# prompt; a prompt that is not empty (the user's draft) stops the run before anything is typed.
# The prompt is emptied at the end. From 3.34 the app is called Grok Build and titles that
# window "Grok Build <version>".
run_cursoragents() {
  open -b "$CURSOR_ID"
  local agents
  agents="$(osascript -e 'tell application "System Events" to tell process "Cursor"
    set frontmost to true
    set w to first window whose name is "Cursor Agents" or name starts with "Grok Build "
    perform action "AXRaise" of w
    return name of w
  end tell' 2>/dev/null)"
  agents="${agents:-Cursor Agents}"
  wait_until -i 0.3 15 front_ok Cursor "$agents"
  send_keys Cursor "$agents" '{cmd+n}' \
    >/dev/null || return 0
  sleep 0.5  # Fixed: time for Cursor to open the new draft; read back next
  local draft
  draft="$(COPY_ALLOW_EMPTY=1 copy_all Cursor "$agents")"
  if [[ -n "$draft" ]]; then
    log_error "Dừng: ô nhập của Cursor Agents không trống — không gõ gì"
    stop_run front "ô nhập của Cursor Agents không trống"
    return 0
  fi
  select_lynkkey; type_keys Cursor "$agents"
  copy_all Cursor "$agents"
  send_keys Cursor "$agents" '{cmd+a}{wait:100}{delete}' >/dev/null
}

# The message box of Antigravity 2.x (an Electron agent app: one window, no editor of its own).
# Seen in 2.33.0: ⌘N starts a new conversation and moves the focus into the box, AXTextArea
# "Message input". A box that is not empty (a draft) stops the run before anything is typed.
# The box is emptied at the end. The tree of the window's web content is asked for once
# (AXManualAccessibility), before ⌘N: asked again on every check, a freshly started app (2.42.0)
# never reported the box, and asked once it did within seconds.
ag_focus() {
  [[ "$(osascript -e 'tell application "System Events" to tell process "Antigravity" to get {role, description} of (value of attribute "AXFocusedUIElement")' 2>/dev/null)" == "AXTextArea, Message input" ]]
}
run_antigravity() {
  open -a Antigravity
  osascript -e 'tell application "System Events" to tell process "Antigravity"
    set frontmost to true
    perform action "AXRaise" of (first window whose name is "Antigravity")
  end tell' >/dev/null 2>&1
  wait_until -i 0.3 15 front_ok Antigravity Antigravity
  osascript -e 'tell application "System Events" to tell process "Antigravity" to set value of attribute "AXManualAccessibility" to true' >/dev/null 2>&1
  send_keys Antigravity Antigravity '{cmd+n}' \
    >/dev/null || return 0
  if ! wait_until -i 0.5 15 ag_focus; then
    log_error "Dừng: focus của Antigravity không ở ô Message input sau ⌘N — không gõ gì"
    stop_run front "focus của Antigravity không ở ô Message input"
    return 0
  fi
  local draft
  draft="$(COPY_ALLOW_EMPTY=1 copy_all Antigravity Antigravity)"
  if [[ -n "$draft" ]]; then
    log_error "Dừng: ô nhập của Antigravity không trống — không gõ gì"
    stop_run front "ô nhập của Antigravity không trống"
    return 0
  fi
  select_lynkkey; type_keys Antigravity Antigravity
  shot_window Antigravity antigravity
  copy_all Antigravity Antigravity
  send_keys Antigravity Antigravity '{cmd+a}{wait:100}{delete}' >/dev/null
}

# The same prompt box in an IDE window of Cursor: ⌘L opens a "New Agent" tab on the left of the
# window, with the same prompt box, and the editor moves to the right; that is where IDE users
# write to the agent. Steps: the IDE window on an empty file of this run (raised, as Cursor may
# keep the agents window focused); ⌘L through the guard, so the key only goes to that window; the
# focus must be in the prompt box before anything is typed (Accessibility: AXTextArea
# "Prompt"); a box that is not empty stops the run. At the end the box is emptied, the agent
# tab closed with ⌘W and the window closed without saving (the file is this run's own and
# empty). Seen in Cursor 3.30.14: ⌘L moves the focus into the box by itself; the placeholder is
# not exposed through any accessibility attribute. Status 0 when the focused element of Cursor
# is the agent prompt box.
cursor_chat_focus() {
  local out
  # Electron builds its accessibility tree only when asked: without AXManualAccessibility
  # the process has no focused element at all (seen). Setting it lasts for this
  # Cursor process only.
  osascript -e 'tell application "System Events" to tell process "Cursor" to set value of attribute "AXManualAccessibility" to true' >/dev/null 2>&1
  out="$(osascript -e 'tell application "System Events" to tell process "Cursor" to get {role, description} of (value of attribute "AXFocusedUIElement")' 2>/dev/null)"
  [[ "$out" == "AXTextArea, Prompt" ]]
}
run_cursorchat() {
  local file="$WORK/lynkkey-selftest.txt" draft
  open_editor_window Cursor "$(cursor_cli)" "$file"
  # The window takes a moment to load after it is in front: a ⌘L sent at once was lost.
  osascript -e 'tell application "System Events" to tell process "Cursor" to set value of attribute "AXManualAccessibility" to true' >/dev/null 2>&1
  sleep 3
  send_keys Cursor lynkkey-selftest '{cmd+l}' \
    >/dev/null || { cursorchat_close; return 0; }
  if ! wait_until -i 0.3 10 cursor_chat_focus; then
    log_error "Dừng: focus của Cursor không nằm trong ô nhập của agent (phần tử focus không phải ô \"Prompt\") — không gõ gì"
    stop_run front "focus không nằm trong ô nhập agent của cửa sổ IDE Cursor, hoặc ô không trống"
    cursorchat_close
    return 0
  fi
  draft="$(COPY_ALLOW_EMPTY=1 copy_all Cursor lynkkey-selftest)"
  if [[ -n "$draft" ]]; then
    log_error "Dừng: ô nhập agent của Cursor không trống — không gõ gì"
    stop_run front "ô nhập agent của cửa sổ IDE Cursor không trống"
    cursorchat_close
    return 0
  fi
  select_lynkkey; type_keys Cursor lynkkey-selftest
  copy_all Cursor lynkkey-selftest
  cursorchat_close
}
# Empties the box, closes the agent tab, then the window without saving. The keys go
# through the guard; if the guard refuses (the window is not the front one), nothing is
# sent and the window is left for the user to close.
cursorchat_close() {
  send_keys Cursor lynkkey-selftest '{cmd+a}{wait:100}{delete}{wait:200}{cmd+w}' && sleep 0.5
  osascript -e 'tell application "System Events" to tell process "Cursor" to click (first button of (first window whose name contains "lynkkey-selftest") whose subrole is "AXCloseButton")' >/dev/null 2>&1
}


