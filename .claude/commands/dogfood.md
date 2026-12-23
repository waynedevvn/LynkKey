---
description: The orchestrating agent types Vietnamese with Lynk Key like a real user in real apps, looking for what is awkward when typing
argument-hint: [app, topic or duration]
disable-model-invocation: true
---
This command has the orchestrating agent type Vietnamese with Lynk Key like a real person (dogfooding) in real apps. This is a screen-taking run. Optional scope: $ARGUMENTS (app, topic, duration). If there is none, choose by the section "Choosing apps" below.

## Purpose

The measurement runs in `scripts/selftest/` answer questions known in advance (one key sequence, one expected answer, pass/fail). This run goes looking for the questions: use Lynk Key to write real text in real apps, at the typist's pace and habits, then record every place that trips. The output is a list of observations, not conclusions; any observation worth following becomes a reproducible case (section "After the typing run").

It does not replace tests: a bug found here must end as a unit test or a `scripts/selftest/typing/run.sh --apps <app> --keys … --expect …` command.

## Two typing modes

Each typing cell is run in both modes, with the same passage and the same key sequence, so the pair can be compared:
- **in-place replacement** (the default, D13 (Gạch chân là đường lui cuối cùng; Underline is the last-resort fallback));
- **underline**, turned on the way a user turns it on: a per-app rule for that app in Lynk Key's Settings window (D5 (Quy tắc theo ứng dụng; Per-app rules)). Record the list of rules before changing it and return it exactly as it was when done. Anything that gets in the way of turning it on that way is also an observation.

In underline mode, the thing to look for is the moment the user does something else while underlined text is still waiting to be committed. In this mode, spend the time on the actions in the section "How to type" that happen in the middle of an uncommitted word:
- ←/→, ↑/↓, Home/End, clicking elsewhere, selecting text with ⇧←;
- ⌫ backing across the boundary between underlined text and committed text, ⌫ through all the underlined text;
- going back to add or change a mark on an already committed word;
- shortcuts while underlined: ⌘Z, ⌘A, ⌘C/⌘V, ⌘S, ⌘F, Esc, Tab;
- Return, punctuation right after a word (`.` `,` `?` `)`), digits, capital letters in the middle of a word;
- the app's autocomplete or spelling correction appearing while text is still underlined;
- switching app, switching window, switching input source while text is still underlined, then coming back.

In in-place replacement mode, these actions must also be typed, because that is where in-place replacement depends on the cursor position the app reports. A row where the two modes give different results is a row worth recording.

## Before running (not a screen-taking run)

1. Record the installed input method and the values of the `defaults` keys containing `LynkKey`: the keys are restored when cleaning up, the installed build is reported (`docs/internal/RealRuns.md`, "Dọn sau mỗi lần chạy" (Clean up after every run)). `scripts/dev/lynkkey-version.sh` says whether the installed input method is a Release or Debug build, and of which commit. The default typing run uses the Release build of `HEAD` in this checkout, so fixes not yet pushed are typed too and fixed bugs are not found again. If the installed build differs from that, install that one first (`scripts/dev/install-app.sh`). If this run needs another build (a Debug build, a trial build), fold that into the same run.
2. Prepare the text to be typed (section "Text") and the app plan, and write them to `build/dogfood/<date>/plan.md`. Each passage has: the text to come out, the Telex key sequence to type (including deliberate mistakes and corrections), and the app and field.
3. Invoking `/dogfood` is the maintainer's go-ahead for this run (CLAUDE.md, section "Điều phối" (Orchestration)): tell them in one line "bắt đầu, khoảng N phút, dùng các app …" (starting, about N minutes, using apps …), then run. A run outside the scope they gave needs a new go-ahead.

## Choosing apps

Prefer apps the user types in every day and a variety of fields, 2–3 fields per run (each field typed in both modes), not a full matrix:
- long AppKit fields: Notes (new note, delete when done), Mail (new message, no recipient filled in, never sent);
- browsers: text fields and contenteditable fields of a local test page (as in `typing/run.sh`), the Chrome address bar (type then Esc, no Return);
- code editors: VS Code with an unsaved document (comment, string, commit message), with autocomplete on. If opening an existing file, first read `workbench.editorAssociations` in VS Code's User Settings: file types bound to a viewer (such as `.md` opened with Markdown preview) have no typing field and must be reopened through the Command Palette › "Reopen Editor With…" › "Text Editor"; take a screenshot to confirm the editing field before the first key burst;
- terminal: Ghostty, never Return on a command line;
- short fields: the Finder search field or an in-app find field (⌘F).

Do not use: password fields, pages or apps signed in to a real account, any field where Return or ⌘↩ sends something (Messages, Slack, chat fields).

## Text

Compose it on the spot, a different topic each run, like a real writer: a work email, meeting notes, a short story passage, a code comment, a search query. It includes:
- long sentences, capitalized sentence starts, proper names (Hà Nội, Nguyễn Thị Thuỷ), numbers, dates and times, punctuation, quotation marks, bullet points;
- English words and product names mixed into sentences (email, deadline, GitHub, iPhone), abbreviations (HN, ok, k), URLs or file names;
- tricky words: uơ, ươ, gi/qu (giường, quyển, quốc), unmarked words inserted between marked words.

Every sentence is meaningful and carries a positive idea, even a sentence built for one specific case (`scripts/CLAUDE.md`, "Đo độ đúng khi gõ" (Measuring typing accuracy)). Before typing, check that each key sequence produces the intended text.

## How to type

Type like a person, not like a machine:
- human pace: within a word 50–110 ms per key, a pause after each word (as in `typing/run.sh --delay 80 --jitter 30 --word-pause 250`), 0.5–3 seconds between sentences; a perfectly even pace per key is not how people type;
- free mark placement: tone at the end of the word (`tieengs`), in the middle of the word (`tiesng`), changing a tone (`as` then `f`), removing a tone (`z`), mistyping and then ⌫ a few keys, ⌫ a whole word and retyping;
- going back to fix: ← to the middle of an already typed word to add or change a mark, double-click to select a word then type over it, ⌥⌫ to delete a word, ⌘Z then keep typing;
- mixing in other actions: paste a passage and keep typing right after it, Return for a new line in the middle of a passage, Tab to accept autocomplete (VS Code), switch to another app and come back to keep typing mid-sentence, switch to U.S. with the system's input source shortcut to type one English word and switch back, as D2 (Chuyển Việt/Anh; Switching Vietnamese/English) directs.

Tooling: every key and shortcut goes out through the key sender of `typing/run.sh` (`scripts/lib/KeySender.swift`; its header lists the characters, marks and `{…}` tokens it takes), never through System Events: it posts synthetic CGEvents at `kCGHIDEventTap`, where events from HID devices enter the system, each modifier pressed and released around its key, at the pace asked for (`docs/internal/Compatibility.md` 4.2 says how keys are sent and why). Shortcuts are tokens in the same burst as the text, so "⌘Z right after a key" really is right after it: `{cmd+z}`, `{cmd+a}`, `{opt+delete}`, `{cmd+v}`, `{esc}`, `{home}`, `{appswitch}` (⌘⇥ away and back), the input source shortcut as `{mods+kc:N}` read from the user's settings (`next_source_keys` in `scripts/lib/source-shortcut.sh`). Build it once with `source scripts/lib/log.sh; source scripts/lib/swift-tool.sh; lynkkey_swift_tool key-sender scripts/lib/KeySender.swift` (prints the binary's path), then send each burst as `<key-sender> --keys "…" --delay 80 --jitter 30 --word-pause 250 --trace build/dogfood/<date>/<burst>.sent`. Exit 3 means the app in front changed during the burst: stop as below. Clicks and double-clicks go through `scripts/selftest/typing/Pointer.swift` (CGEvent mouse moves and clicks). Send in short bursts, never a whole passage at once. Before each burst, check that the target app is in front (as in "Safety" at the top of `typing/run.sh`); if another app comes to the front, stop completely and send nothing further. The bursts sent, with their pace, are appended to `build/dogfood/<date>/keys.log` so they can be reconstructed.

## Observation

- Capture the app window (`screencapture -l <window id>`) after each sentence and right after each correction, and view the image with Read: is the text right, does the underline appear, where is the cursor, does macOS autocomplete or spelling correction butt in.
- The macOS correction suggestion bubble (suggested text with a ×) appears under a word when the typist pauses after the word; the space bar accepts the suggestion. A real person sees it, a script does not: take a screenshot before the space at the pause after a word, record the suggestion as an observation, and compose the next step like someone who has seen it (keep typing, click ×, or accept it and then correct).
- At the end of each field read back all the text (⌘A ⌘C, restoring the clipboard as `typing/run.sh` does) and compare word by word with the intended text.
- Also record "correct but annoying": having to retype, having to think about how to type, underline where it is not needed, text that jumps, visibly slow, behavior that differs from Apple's Telex that someone used to Apple's Telex would find surprising.
- Suspicious spots: retype exactly that passage once more with Lynk Key (does it repeat), then with Apple's Telex in the same field, switching with the system's input source shortcut once the field has focus (`scripts/CLAUDE.md`, "Đo độ đúng khi gõ"). If Apple's Telex gives the same result in a feature both have, record it as app or macOS behavior. Apple's Telex has no D4 restore and no D20, so for those features its output is no reference and the row stays a Lynk Key bug (`scripts/CLAUDE.md`, "Đo độ đúng khi gõ"). Apple's Telex also shows text with an underline, so it is the closest control for Lynk Key's underline mode.

Know the limits of the method: posted keys are not keys from a keyboard (no HID device behind them, no key repeat, keys never overlap, and each event carries the PID of the process that posted it: the limits are in `docs/internal/Compatibility.md` 4.2); screenshots do not see text that flickers between two captures. Record these limits next to the related observation.

## Putting the machine back

Right after the typing, as in `docs/internal/RealRuns.md`, "Dọn sau mỗi lần chạy": delete the typed text, close windows without saving (in Notes delete the note, in Mail choose "Don't Save"), restore the clipboard and the input source, return Lynk Key's per-app rule list to how it was before the run, then return the `defaults` keys containing `LynkKey` to exactly what was recorded in step 1 if this run changed them; the installed build stays as the run left it. Keep `build/dogfood/`: "After the typing run" still needs its screenshots, `plan.md` and `keys.log`, and evidence is deleted only when the maintainer asks for a cleanup (`docs/internal/RealRuns.md`). Tell the maintainer at the start, at the end, and what was cleaned up.

## After the typing run

1. An observation table, each row: app và ô (app and field); chế độ (mode: thay tại chỗ, gạch chân; in-place replacement, underline); đang làm gì (what was being done); phím đã gõ (keys typed); muốn ra (intended output); ra gì (actual output); lặp lại được không (reproducible or not); Telex của Apple ra gì (what Apple's Telex gives); mức độ (severity: sai chữ, phải sửa tay, chỉ khó chịu; wrong text, needed manual fix, merely annoying). The labels stay Vietnamese (D44) because rows worth following become Vietnamese open items.
2. Write the table to `build/dogfood/<date>/observations.md`, drawing no conclusions (`docs/internal/RealRuns.md`, "Bản thử không phải kết luận" (A trial build is not a conclusion)). Each row worth following becomes one line in the "Việc mở" section of `docs/internal/Progress.md`, carrying its key sequence; a typing bug seen only under contrived conditions, with its boundary measured and its mechanism known, goes to `docs/internal/Compatibility.md` section 6.11 instead (D13, "Mức của lỗi gõ").
3. A row that is reproducible and is a Lynk Key bug under the rule above: reproduce offline first (an engine test with that key sequence), and if that is not possible, one `typing/run.sh --apps <app> --keys … --expect …` command; then propose a fix, not a fallback such as underline (D13), checking against `docs/Decisions.md`.
4. A row that is correct behavior according to a decision but still annoying to the typist: decide by what the typist wants (CLAUDE.md, "Hành vi gõ chọn theo ý người gõ"), measure, change the decision and the code, and report the choice; do not hand the maintainer a list of options.
5. Any typing action that appears many times and that `typing/run.sh --keys` cannot yet express (a double-click, or pasting a chosen text; ⌥⌫, ⌘Z and switching app are already the tokens `{opt+delete}`, `{cmd+z}` and `{appswitch}`) goes into the proposal; do not build tooling before there is a bug that needs it.

## Checking the evidence

Check every observation in the table against its screenshot or read-back text before the rows worth following go into `docs/internal/Progress.md`. `build/dogfood/` is deleted only when the maintainer asks for a cleanup (`docs/internal/RealRuns.md`, "Dọn sau mỗi lần chạy"). An observation whose screenshot or text could not be read is recorded as "not measured", not filled in from memory (`docs/internal/RealRuns.md`, section "Bằng chứng").
