#!/bin/zsh
# The look of every local page a script opens to type into (sourced, not run): the Lynk Key icon, a
# reminder to leave the keyboard alone, one field, and the text that should come out.
# Side effects: none
#
#   page_open TITLE KIND [NOTE [HEAD]]   prints the page up to its field: TITLE is the <title>, KIND
#                                        names the field, NOTE goes under it, HEAD is markup for the
#                                        page's head, taken as it is
#   page_close [EXPECT]                  prints the line with the expected text; nothing without it
#   html_text TEXT                       TEXT escaped for HTML
#
# The caller prints the field between the two, with the class "field" (and "terminal" for a dark
# one), and its scripts after page_close. The field is the only thing that takes the focus, and it
# covers the middle of the window: typing/apps/browsers.sh reaches it with one Tab or one click
# there. Nothing here runs a script or loads a file, so a page is ready as soon as it is parsed.
# Colours: docs/internal/Brand.md.

_page_icon="${0:A:h:h:h}/Resources/Brand/AppIcon.svg"

html_text() { # text
  local text="${1//&/&amp;}"
  text="${text//</&lt;}"
  print -r -- "${text//>/&gt;}"
}

page_open() { # title kind [note [head]]
  cat <<HTML
<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="color-scheme" content="light dark"><title>$(html_text "$1")</title>
${4:-}
<style>
:root { --page: #f6f1e7; --field: #fff; --text: #1d1d1f; --dim: #5c5c63; --edge: #10285a; --ring: rgb(16 40 90 / .14); }
@media (prefers-color-scheme: dark) {
  :root { --page: #0b0f1a; --field: #141a2b; --text: #f6f1e7; --dim: #afb6c8; --edge: #afc2e8; --ring: rgb(175 194 232 / .18); }
}
* { box-sizing: border-box; }
html, body { height: 100%; margin: 0; }
body { display: flex; flex-direction: column; gap: 24px; padding: 32px 40px; background: var(--page); color: var(--text);
  font: 15px/1.5 -apple-system, system-ui, sans-serif; }
header { display: flex; align-items: center; gap: 16px; }
header svg { flex: none; width: 48px; height: 48px; }
h1, header p, footer { margin: 0; }
h1 { font-size: 22px; line-height: 1.25; font-weight: 700; }
header p, footer span { color: var(--dim); }
header .kind { margin-left: auto; text-align: right; }
header .kind b { display: block; color: var(--text); font-weight: 600; }
.field { flex: 1; min-height: 0; width: 100%; margin: 0; padding: 20px 24px; resize: none; overflow: auto; outline: none;
  font: 20px/1.6 -apple-system, system-ui, sans-serif; color: var(--text); background: var(--field);
  border: 1.5px solid var(--ring); border-radius: 16px; }
.field:focus, .field:focus-within { border-color: var(--edge); box-shadow: 0 0 0 4px var(--ring); }
.field.terminal { overflow: hidden; background: #10182b; }
footer { display: flex; align-items: baseline; gap: 16px; }
footer span { flex: none; }
footer b { max-height: 4.8em; overflow: hidden; font-size: 20px; line-height: 1.6; font-weight: 400; white-space: pre-line; }
</style>
<header>
$(sed -n '/<svg/,$p' "$_page_icon")
<div><h1>Lynk Key đang gõ thử</h1><p>Đừng chạm bàn phím hay chuột. Trang tự đóng khi xong.</p></div>
<p class="kind"><b>$(html_text "$2")</b>$(html_text "${3:-}")</p>
</header>
HTML
}

page_close() { # [expect]
  [[ -n "${1:-}" ]] || return 0
  print -r -- "<footer><span>Chữ cần ra</span><b>$(html_text "$1")</b></footer>"
}
