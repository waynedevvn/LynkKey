# Part of typing/run.sh, sourced by it, never run alone: the page with one text field that the browser cells type into.
# Side effects: as typing/run.sh, which sources it

PAGE="$WORK/lynkkey-selftest.html"
# The window title the guards look for; also the page's <title>.
PAGE_TITLE="Lynk Key self test"
# The title the page shows only while its text area has the keyboard focus. Keys and ⌘A ⌘C are
# sent only under it: a window title alone does not say where the focus is (keys sent while the
# address bar had it went into the address bar, and ⌘A ⌘C read the same text back from there).
FOCUS_TITLE="$PAGE_TITLE [focus]"
# What the pages say about the run: the typing method (or the other source) and the pace.
case "${SOURCE_ID:-$TYPING_METHOD}" in
  telex) PAGE_NOTE=Telex ;;
  vni) PAGE_NOTE=VNI ;;
  simpleTelex) PAGE_NOTE="Simple Telex" ;;
  *) PAGE_NOTE="${SOURCE_ID##*.}" ;;
esac
PAGE_NOTE+=", $DELAY_MS ms mỗi phím"
# No answer to show for custom keys without --expect.
PAGE_EXPECT="$EXPECT"
(( NO_ANSWER )) && PAGE_EXPECT=""
{
  page_open "$PAGE_TITLE" "Ô nhập thường" "$PAGE_NOTE"
  print -r -- '<textarea class="field" autofocus spellcheck="false" autocomplete="off"></textarea>'
  page_close "$PAGE_EXPECT"
  cat <<HTML
<script>
var t = document.querySelector("textarea");
function mark() {
  document.title = document.hasFocus() && document.activeElement === t ? "$FOCUS_TITLE" : "$PAGE_TITLE";
}
["focus", "blur"].forEach(function (e) { t.addEventListener(e, mark); window.addEventListener(e, mark); });
setInterval(mark, 200);
mark();
</script>
HTML
} > "$PAGE"
if (( BUSY_MS > 0 )); then
  cat >> "$PAGE" <<HTML
<script>
setInterval(function () {
  var end = performance.now() + $BUSY_MS;
  while (performance.now() < end) {}
}, $BUSY_PERIOD);
</script>
HTML
fi
