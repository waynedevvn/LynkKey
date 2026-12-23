---
description: The project's advisor — reads the repo state and the decision record, and rewrites the maintainer's short request into a full prompt for the orchestrating agent
argument-hint: <short request>
disable-model-invocation: true
---
This command has the orchestrating agent act as advisor: it takes the maintainer's short request (**$ARGUMENTS**) and writes a more complete prompt for the orchestrating agent (this session or a new one) to follow. If the request is empty, ask the maintainer what they want to do, then stop.

This command does not do the requested work itself and does not edit any file in the repo. It only reads, then writes the prompt into `build/prompts/`.

## What the prompt adds

The maintainer writes the request from what they are thinking about. An agent that receives that request does not know what the repo already knows. A good prompt joins the two:
- the work in progress and what has already been narrowed down in `docs/internal/Progress.md` and the docs its items link to, so the agent does not probe from scratch;
- the N/D entries that apply to this work, including entries in "Đã biết nhưng không làm" (Known but not done), "Đã cân nhắc và loại bỏ" (Considered and rejected) and "Câu hỏi mở" (Open questions);
- the rules in the `CLAUDE.md` files that this work is most likely to trip on;
- scope, the agent that takes the work, verification commands, docs to fix in the same commit, stopping points and done criteria.

The prompt does not copy the root `CLAUDE.md`, because every session loads it. The prompt names the rule file the work needs (for a real run, a measurement or a diagnosis: `docs/internal/RealRuns.md`), the item that applies especially to this work (for example "Gốc trước, sửa sau" (Root first, fix after)) and why.

## 1. Identify the type of work

The type of work decides what to read and whom to hand it to. One request can belong to several types.

| Type of work | Read in addition | Agent that takes the work |
|---|---|---|
| Typing rules in the engine | `Packages/LynkKeyEngine/CLAUDE.md`, `docs/internal/research/OpenKeyNotes.md`, `docs/internal/Glossary.md` | main session, or `developer` for a parallel piece |
| Typing bug in one app, IMK, in-place replacement | `Apps/LynkKeyInputMethod/CLAUDE.md`, `scripts/CLAUDE.md`, `docs/internal/Compatibility.md`, the research doc for that app (by the link of the open item in `Progress.md`; if there is none, grep the app name in `docs/internal/research/`) | main session, or `developer` for a parallel piece |
| Host app UI | `Apps/LynkKey/CLAUDE.md`, `docs/internal/UI.md`, `docs/internal/UIChecks.md` | main session, or `developer` for a parallel piece |
| Website | `docs/canvas/CLAUDE.md`, `docs/internal/Website.md`, `docs/internal/Brand.md` | main session, or `developer` for a parallel piece |
| Release, CI, signing, updates | `docs/internal/Releasing.md`, `docs/internal/research/ReleaseSigning.md` | main session, or `developer` for a parallel piece |
| Research on Apple, OpenKey, other apps | `docs/internal/research/` (the "Hiện trạng" (Current state) section of each file) | `researcher` |
| Measuring, typing trial runs, diagnosis | `scripts/CLAUDE.md`, `scripts/README.md`, `docs/internal/Compatibility.md` | the main session |
| Docs | `docs/CLAUDE.md`, `docs/internal/research/VietnameseProse.md` | the orchestrating agent does it itself |

## 2. Read the current state

Read lean: grep and read by section, do not print whole large files.

1. `docs/internal/Progress.md`, the whole file. Note the current milestone. If the request matches an open item or a step of the milestone, read by the link of that item and the milestone's section in `docs/internal/Roadmap.md`, because the done criteria are often written there.
2. The table of contents of `docs/Decisions.md`, then the body of the related N/D entries. Read the last three sections of the record in full ("Đã biết nhưng không làm", "Đã cân nhắc và loại bỏ", "Câu hỏi mở"), not by grep, because rejected options often share no keywords with the request.
3. Grep the request's keywords (app name, feature, type name, script name) in `docs/`, `scripts/`, `Packages/`, `Apps/` and in `git log --oneline -n 40`. Do not grep the whole repo, because `.claude/worktrees/` holds old copies of every file. The goal is to know what has been measured, narrowed down, fixed and rejected.
4. The files in the "Read in addition" column for the type of work, by the relevant section.
5. For work that needs a real app run, note the installed Lynk Key build (`scripts/dev/lynkkey-version.sh`) and the target app's version, because the "Tái hiện trên mã mới nhất" (Reproduce on the latest code) rule of `docs/internal/RealRuns.md` compares against them.
6. Read code only to learn the names of the types, functions, files and scripts this work touches. Do not design the fix at this step.

When the request touches many areas and the reading is too broad, hand steps 3 and 5 to the `Explore` subagent (haiku model), telling it to return only paths, section names and one sentence per finding. Explore starts without `CLAUDE.md`, so the brief itself says to search with `git grep` and never inside `.claude/worktrees/`.

## 3. Challenge the request

The advisor does not relay messages. Before writing the prompt, answer each question below; any question that has an answer goes into the prompt.
- Is the request already an open item or a step of the milestone? If so, what closes it according to `Progress.md` and `Roadmap.md`? The honest result may not be a code fix, for example recording "chưa tái hiện sau N lượt" (not reproduced after N runs).
- Does the request contradict any N/D entry? If so, a contradiction with a typing-behaviour decision is settled by the agent (root `CLAUDE.md`, "Hành vi gõ chọn theo ý người gõ"); any other is a stopping point the maintainer needs to know right when the prompt is handed over (section "Quyết định" (Decisions) of the root `CLAUDE.md`).
- Does the request rest on a premise that has been refuted, work that is already done, or an option that has been rejected? If so, say so and cite where it is recorded.
- Is the request a question or a decision? For a question, the prompt requires answering with a proposal, not editing `Decisions.md` or the canvas. A question about typing behavior is settled by the agent itself (root `CLAUDE.md`, "Hành vi gõ chọn theo ý người gõ").
- Is there a cheaper way to answer the same question? For example a unit test instead of a real app run, or an existing measurement.
- Does the diagnosis need data that the log does not record, for example read-back text that D8 (Không telemetry; No telemetry) keeps out of the Release build? If so, the prompt states how to get that data in the Debug build and remove it before committing.
- Does another feature act on the same input? If so, the prompt requires listing the inputs that give conflicting results.
- Where would the agent have to guess? Settle in the prompt whatever can be settled by existing principles. Only what changes the product or needs the maintainer's authority becomes a question, each with a proposal.

## 4. Write the prompt

The prompt is written in Vietnamese per D44 (Văn xuôi tiếng Việt; Vietnamese prose), in the voice of a task given to the orchestrating agent. The prompt must stand on its own: a new session without this session's context can read it and still do the work. The prompt stands on its own through links, not through copying. Each fact in the "Hiện trạng" (Current state) section is one line with where it is kept, and the detail lives there. Aim for the prompt to stay under about 800 words; if longer, cut what already has a home elsewhere. A section with no content is dropped.

```markdown
# <Tên việc>

## Mục tiêu
<Một, hai câu: kết quả người bảo trì nhìn thấy khi việc xong.>

## Hiện trạng
<Điều repo đã biết về việc này, mỗi ý dẫn nơi chứa (file và mục, commit). Chẩn đoán bắt đầu từ đây.>

## Quyết định áp dụng
<Mỗi dòng: số và tên mục N/D, một câu vì sao mục đó áp vào việc này. Không chép luật.>

## Phạm vi
<Làm gì và không làm gì. File, thư mục dự kiến chạm tới. Agent nhận từng phần, nếu có ("Bản giao việc" trong mục "Điều phối" của `CLAUDE.md` gốc).>

## Cách làm
<Các bước theo thứ tự từ rẻ tới đắt. Với chẩn đoán: các giả thuyết và mỗi giả thuyết dự đoán gì. Lần chạy chiếm màn hình nào, và trạng thái nào phải ghi lại trước khi đổi bản cài.>

## Luật dễ vấp ở việc này
<Tên mục trong các `CLAUDE.md` và lý do nó áp vào đây, nhiều nhất năm dòng.>

## Kiểm chứng và tiêu chí xong
<Lệnh cụ thể sẽ chạy và kết quả phải ra. Điều kiện để commit.>

## Ghi kết quả
<Kết quả ghi vào đâu (`Compatibility.md`, `docs/internal/research/`, `Progress.md`). Tài liệu nào phải sửa cùng commit, và grep gì để tìm cách nói cũ.>

## Điểm dừng
<Chỗ phải hỏi người bảo trì. Dấu hiệu phải dừng sửa và quay về tìm gốc.>
```

Before handing over, check the prompt:
- Every path, section number, script name, agent name and command in the prompt exists. Verify with `ls` or `grep`, do not write from memory. Script options come from the top of that script or from `scripts/README.md`.
- Each verification step has an expected result. A test that only prints a value without asserting anything is not yet a verification step.
- The prompt does not claim more than the measurements. What is unclear is written "chưa rõ" (unclear).
- The prompt does not copy content that already has a home elsewhere. The prompt links to that place.
- The prompt does not contradict itself and does not open work beyond the request. Work that comes up outside the scope gets one line at the end of the prompt, marked as a proposal.

## 5. Hand over the prompt

1. Write the prompt to `build/prompts/<YYYY-MM-DD>-<short-name>.md`. The `build/` directory is not in git.
2. In chat, show the prompt in full, then summarize in at most five points what the prompt adds compared with the original request. A contradiction with the decision record comes first.
3. Questions in the prompt (if any) are only items from the list in root `CLAUDE.md`, section "Việc của agent và việc của người bảo trì", each with a proposal; ask them now. Work belonging to a completely different line than this session gets a proposal for a new session ("Mỗi mạch việc một phiên" (One session per line of work) of the root `CLAUDE.md`).

This command only writes the prompt: the maintainer runs it by asking for it, so do not end with a menu of how to run it.
