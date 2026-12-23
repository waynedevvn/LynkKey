# Part of typing/run.sh, sourced by it, never run alone: --shot pictures, and the xterm.js and TipTap pages in Chrome.
# Side effects: as typing/run.sh, which sources it

# --shot: a picture of the window of process $1 to SAVE_DIR/$2.png, taken right after the keys
# (before a word end commits marked text), to see how marked text is drawn. The window alone with
# its shadow, without whatever lies over it; when its number cannot be read, the screen area
# of its focused window.
shot_window() { # process name
  (( SHOT )) || return 0
  local b id front_window
  if front_window="$(lynkkey_swift_tool front-window "$HERE/FrontWindow.swift")" \
      && [[ "$(osascript -e 'tell application "System Events" to get name of first process whose frontmost is true' 2>/dev/null)" == "$1" ]] \
      && id="$("$front_window")" && [[ $id == <-> ]]; then
    /usr/sbin/screencapture -x -l"$id" "$SAVE_DIR/$2.png" && return 0
    log_warn "$1: chụp riêng cửa sổ $id không được, chụp vùng màn hình của nó"
  fi
  b="$(osascript -e "tell application \"System Events\" to tell process \"$1\" to get {position, size} of (value of attribute \"AXFocusedWindow\")" 2>/dev/null)"
  b="${b//[[:space:]]/}"
  [[ "$b" =~ '^-?[0-9]+,-?[0-9]+,[0-9]+,[0-9]+$' ]] || { log_warn "$1: không đọc được khung cửa sổ, không chụp"; return 0; }
  /usr/sbin/screencapture -x -R"$b" "$SAVE_DIR/$2.png" || log_warn "$1: chụp cửa sổ không được"
}

# xterm: the terminal of Electron apps (xterm.js in a Chromium page), rebuilt as a local page in
# Chrome: xterm.js 5.5.0 from jsDelivr (needs the network), as many columns and rows as the page's
# field holds. In place of a shell, a line editor in the page: DEL erases one character, other data
# is appended, as a shell prompt does. ⌘C is answered with that line and, on a second line, every
# chunk xterm.js sent to the "shell" (onData). The focus title is set only while xterm.js's own
# text area has the focus.
XTERM_PAGE="$WORK/lynkkey-xterm.html"
{
  page_open "$PAGE_TITLE" "Terminal xterm.js" "$PAGE_NOTE" '<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/@xterm/xterm@5.5.0/css/xterm.css">
<script src="https://cdn.jsdelivr.net/npm/@xterm/xterm@5.5.0/lib/xterm.js"></script>
<script src="https://cdn.jsdelivr.net/npm/@xterm/addon-fit@0.10.0/lib/addon-fit.js"></script>
<style>#t { height: 100%; } .xterm .xterm-viewport { overflow-y: hidden; }</style>'
  print -r -- '<div class="field terminal"><div id="t"></div></div>'
  page_close "$PAGE_EXPECT"
  cat <<HTML
<script>
var term = new Terminal({ fontSize: 18, scrollback: 0, fontFamily: "Menlo, monospace", theme: { background: "#10182b", foreground: "#f6f1e7" } });
var fit = new FitAddon.FitAddon();
term.loadAddon(fit);
term.open(document.getElementById("t"));
fit.fit();
window.addEventListener("resize", function () { fit.fit(); });
term.write("\x1b[?45h");  // lets \b go back over a wrapped line
term.focus();
var line = [], chunks = [];
function show(s) {
  return s.replace(/[\x00-\x1f\x7f]/g, function (c) { return c === "\x7f" ? "⌫" : "<" + c.charCodeAt(0).toString(16).padStart(2, "0") + ">"; });
}
term.onData(function (d) {
  chunks.push(show(d));
  for (var c of d) {
    if (c === "\x7f") { if (line.length) { line.pop(); term.write("\b \b"); } }
    else if (c === "\r") { line.push("↩"); term.write("\r\n"); }
    else if (c >= " ") { line.push(c); term.write(c); }
  }
});
window.addEventListener("copy", function (e) {
  e.clipboardData.setData("text/plain", line.join("") + "\n" + chunks.join(" | "));
  e.preventDefault(); e.stopImmediatePropagation();
}, true);
function mark() {
  document.title = document.hasFocus() && document.activeElement === term.textarea ? "$FOCUS_TITLE" : "$PAGE_TITLE";
}
["focus", "blur"].forEach(function (e) { window.addEventListener(e, mark, true); });
setInterval(mark, 200);
mark();
</script>
HTML
} > "$XTERM_PAGE"
run_xterm() {
  local got
  open -a "Google Chrome" "$XTERM_PAGE"
  wait_until -i 0.3 15 front_ok "Google Chrome" "$PAGE_TITLE"
  focus_test_field "Google Chrome"; select_lynkkey; type_keys "Google Chrome" "$FOCUS_TITLE"
  shot_window "Google Chrome" xterm
  got="$(copy_all "Google Chrome" "$FOCUS_TITLE")"
  close_test_tab "Google Chrome"
  log_detail "xterm.js gửi cho shell: \"${got#*$'\n'}\"" >&2
  [[ -n "$SAVE_DIR" ]] && print -r -- "${got#*$'\n'}" > "$SAVE_DIR/xterm.data"
  print -r -- "${got%%$'\n'*}"
}

# tiptap: the message box of the Claude desktop app and claude.ai (a TipTap/ProseMirror
# contenteditable, which handles beforeinput and composition itself), rebuilt as a local page in
# Chrome: TipTap 2.26.1 (core + starter-kit, pinned) from esm.sh as ES modules (needs the
# network), in a div.tiptap.ProseMirror like the real one. esm.sh serves one copy of each shared
# prosemirror package; jsDelivr's +esm builds load prosemirror-model twice, and Enter then throws
# and makes no paragraph. ⌘C is answered with the editor's text
# (editor.getText() with "\n" between paragraphs, not the HTML; a no-break space, which a browser
# may put for a typed space, counts as a space) and, after a U+001E that cannot be in the text,
# the inputType of every beforeinput the editor received ("insertText", "insertReplacementText",
# "deleteContentBackward"…, with the data for the replacing ones). The focus title is set only
# while the editor itself has the focus. ↩ starts a new paragraph.
TIPTAP_PAGE="$WORK/lynkkey-tiptap.html"
{
  page_open "$PAGE_TITLE" "Ô soạn TipTap" "$PAGE_NOTE" \
    '<style>.ProseMirror { outline: none; min-height: 100%; } .ProseMirror p { margin: 0 0 .5em; }</style>'
  print -r -- '<div id="e" class="field"></div>'
  page_close "$PAGE_EXPECT"
  cat <<HTML
<script type="module">
import { Editor } from "https://esm.sh/@tiptap/core@2.26.1";
import StarterKit from "https://esm.sh/@tiptap/starter-kit@2.26.1";
var editor = new Editor({
  element: document.getElementById("e"),
  extensions: [StarterKit],
  content: "<p></p>",
  autofocus: "end",
  editorProps: { attributes: { spellcheck: "false", autocomplete: "off", autocorrect: "off" } }
});
var dom = editor.view.dom, events = [];
dom.addEventListener("beforeinput", function (e) {
  events.push(e.inputType + (e.data && e.inputType !== "insertText" ? "(" + e.data + ")" : ""));
}, true);
window.addEventListener("copy", function (e) {
  var text = editor.getText({ blockSeparator: "\n" }).replace(/\u00a0/g, " ");
  e.clipboardData.setData("text/plain", text + "\u001e" + events.join(" | "));
  e.preventDefault(); e.stopImmediatePropagation();
}, true);
function mark() {
  document.title = document.hasFocus() && dom.contains(document.activeElement) ? "$FOCUS_TITLE" : "$PAGE_TITLE";
}
["focus", "blur"].forEach(function (e) { window.addEventListener(e, mark, true); });
setInterval(mark, 200);
mark();
window.lynkKeyEditor = editor;
</script>
HTML
} > "$TIPTAP_PAGE"
run_tiptap() {
  local got
  open_test_page_of "$TIPTAP_PAGE" "Google Chrome" "Google Chrome"
  focus_test_field "Google Chrome"; select_lynkkey; type_keys "Google Chrome" "$FOCUS_TITLE"
  shot_window "Google Chrome" tiptap
  got="$(copy_all "Google Chrome" "$FOCUS_TITLE")"
  close_test_tab "Google Chrome"
  local sep=$'\x1e'
  log_detail "beforeinput của editor: \"${got#*$sep}\"" >&2
  [[ -n "$SAVE_DIR" ]] && print -r -- "${got#*$sep}" > "$SAVE_DIR/tiptap.events"
  print -r -- "${got%%$sep*}"
}

