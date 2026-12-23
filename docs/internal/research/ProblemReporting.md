# Báo lỗi từ trong app: các app khác làm thế nào

Tài liệu này ghi cách các app đã có tiếng làm luồng "báo lỗi" ngay trong app: khung chứa luồng đó, các trường hỏi người dùng, chẩn đoán gửi kèm, cách xử lý nội dung dài và cách tìm issue trùng. Người phát triển Lynk Key đọc tài liệu này trước khi sửa cửa sổ "Báo ứng dụng gõ lỗi" (mô tả ở [`docs/internal/UI.md`](../UI.md) mục "Báo ứng dụng gõ lỗi"). Mục 1 nêu năm chỗ vấp mà luồng báo lỗi của Lynk Key phải gỡ. Mục 10 ghép từng mẫu với các chỗ vấp đó. Mục 11 ghi mẫu Lynk Key đã chọn. Mọi mẫu đều phải theo D8 (Không telemetry).

## Hiện trạng (20/12/2026)

- **Lynk Key chọn cửa sổ riêng theo mẫu VS Code**, cộng ba ô ví dụ của Mozc và nút chép của iTerm2 (mục 11). Hành vi ghi ở `UI.md` mục "Báo ứng dụng gõ lỗi".
- **VS Code cắt URL ở 7.500 ký tự.** Hằng số `MAX_URL_LENGTH = 7500` nằm ở `issueFormService.ts` và `baseIssueReporterService.ts`. Comment cạnh hằng số ghi GitHub cho phép tới khoảng 8.000 nên VS Code chọn 7.500 cho an toàn ([microsoft/vscode#159191](https://github.com/microsoft/vscode/issues/159191), năm 2022). Khi URL dài hơn ngưỡng, VS Code hỏi người dùng bằng một hộp thoại cảnh báo, chép toàn bộ nội dung issue vào bảng nhớ tạm rồi mở URL mà phần thân chỉ còn một câu nhắc dán. Nếu người dùng đã đăng nhập GitHub trong VS Code, app thử tải phần chẩn đoán lên thành file đính kèm trước và chỉ dùng bảng nhớ tạm khi URL vẫn còn dài (mục 2.4).
- **GitHub trả `414 URI Too Long` khi URL vượt giới hạn của máy chủ, nhưng không công bố con số.** Tài liệu GitHub về tạo issue bằng tham số URL nói thẳng như vậy (mục 2.4).
- **Luồng báo lỗi mới của VS Code là một cửa sổ riêng và giữ bản nháp sau khi mở GitHub.** Bấm "Preview on GitHub" không đóng cửa sổ mà chỉ thêm nút "Close". Đóng cửa sổ khi còn chữ thì app hỏi "Discard issue report?". Luồng cũ thì đóng cửa sổ sau khi mở trình duyệt (mục 2.1, 2.2).
- **Apple coi sheet là chỗ cho việc ngắn, đơn giản.** HIG mục Sheets viết rằng với luồng phức tạp hay kéo dài, app macOS có thể mở một cửa sổ mới thay cho sheet. HIG mục Modality yêu cầu hỏi xác nhận trước khi đóng một khung modal có thể làm mất nội dung người dùng đã nhập (mục 7).
- **Feedback Assistant của Apple là một app riêng và có thư mục Drafts.** Người dùng lưu bản nháp bằng File > Save, xem và gỡ từng file đính kèm trước khi gửi, rồi bấm Accept sau khi đọc thông tin về dữ liệu sẽ gửi cho Apple (mục 7.1).
- **Không bộ gõ nào đã đọc tự ghi phím thô vào báo cáo ở bản phát hành, trừ Gõ Nhanh.** Mozc hỏi riêng chữ đã gõ (dạng đọc), kết quả mong đợi và kết quả thật. fcitx5 hỏi phím đã bấm trong ô "các bước". Gõ Nhanh có công tắc ghi log từng phím vào `/tmp`, cách mà D8 cấm (mục 8).
- **Không app nào đã đọc gộp dòng log lặp lại.** iTerm2 giới hạn phần hiện theo cả số ký tự và số hàng, còn Zed để người dùng tự dán log (mục 6, 3).

Nhãn nguồn:
- **[Mã]** là mã nguồn đã đọc: repo, commit, file và hàm. Các repo clone nông ra ngoài repo Lynk Key, chỉ đọc, không chạy.
- **[Tài liệu]** là trang tài liệu chính thức của nhà phát triển (Apple, GitHub).
- **[HIG]** là Human Interface Guidelines của Apple.
- **[Suy luận, cần kiểm chứng]** là điều mã hay tài liệu không viết thẳng.

## 1. Năm chỗ vấp luồng báo lỗi phải gỡ

Mỗi chỗ vấp dưới đây là một điều kiện mà khung báo lỗi của Lynk Key phải đáp ứng. Số đo lấy ngày 11/12/2026 trên khung báo lỗi dạng sheet của cửa sổ Cài đặt: bản Release `af244ac`, máy M1 Pro, macOS 27.2.1, nguồn đầu vào Lynk Key, Telex đơn giản, mở bằng script Accessibility ngay sau khi dùng TextEdit.
1. Nếu khung đóng ngay khi mở GitHub, bản nháp mất khi GitHub lỗi hay đòi đăng nhập.
2. GitHub không mở được URL dài. Khi chưa đăng nhập, URL 6.575 ký tự còn mở được, còn URL 7.075 ký tự nhận lỗi 500. Khi đã đăng nhập, URL 7.884 ký tự còn mở được, còn URL 9.084 ký tự nhận lỗi 414.
3. Một ô chữ thường không ghi được phím thô, vì Lynk Key đổi phím thành chữ ngay khi gõ vào ô.
4. Nhật ký đọc xong sau vài giây: chưa có ở giây 2,5, đã có ở giây 7,5. Vì vậy, nếu khung không giữ chỗ cho mục log thì khung đổi chiều cao khi mục đó hiện.
5. Nếu không gộp, các dòng log giống hệt nhau chiếm hết hạn mức 20 dòng. Nhật ký 7 ngày có 33 dòng, trong đó 28 dòng là cùng sự kiện `event=enable-failed kind=invalidSignature`.

## 2. VS Code: Issue Reporter

Nguồn: [Mã] `microsoft/vscode` commit `1cede91` (11/12/2026), thư mục `src/vs/workbench/contrib/issue/`. Lệnh mở là "Help: Report Issue…".

### 2.1. Khung chứa

VS Code có hai luồng, chọn bằng cài đặt `issueReporter.wizard.enabled`. Cài đặt này mặc định là `true`, có cờ thử nghiệm A/B `experiment: { mode: 'auto' }` và khai báo ở `electron-browser/issue.contribution.ts`.
- **Luồng mới (wizard)** mở trong một cửa sổ phụ gắn với cửa sổ làm việc hiện tại hoặc trong một tab editor nếu `issueReporter.wizard.openLocation` là `editor` (mặc định `window`). Mã ở `NativeIssueFormService.openNewReporter` (`electron-browser/nativeIssueFormService.ts`). Nếu đã có một báo cáo đang mở, lệnh chỉ đưa cửa sổ hay tab đó lên trước, không mở cái thứ hai.
- **Luồng cũ** cũng là cửa sổ phụ (`IssueFormService.openAuxIssueReporterLegacy`, `browser/issueFormService.ts`), tiêu đề "Issue Reporter".

Không luồng nào là sheet hay hộp thoại modal, nên cửa sổ làm việc vẫn dùng được trong lúc viết báo cáo.

### 2.2. Bản nháp

- **Luồng mới:** sau khi bấm "Preview on GitHub" và trình duyệt mở được, cửa sổ vẫn mở và vẫn sửa được. App gọi `markPreviewOpened()` và `showCloseButton()` để thêm nút "Close" cạnh nút xem trước (`IssueReporterController`, `electron-browser/issueReporterController.ts`). Khi người dùng đóng cửa sổ mà còn chữ hay file đính kèm, `IssueReporterEditorInput.closeHandler` hỏi "Discard issue report?" với nút "Discard". Ghi chú dưới nút xem trước nói rõ: "Preview uploads attachments and opens your report on GitHub. You can review it there before submitting."
- **Luồng cũ:** ⌘↩ xem trước rồi đóng cửa sổ (`BaseIssueReporterService`, trình xử lý phím). ⌘W khi còn chữ thì hỏi "Your input will not be saved. Are you sure you want to close this window?".
- Lần đọc không thấy bộ tuần tự hoá nào cho `IssueReporterEditorInput` trong thư mục `issue/`. [Suy luận, cần kiểm chứng] Bản nháp chỉ nằm trong bộ nhớ và mất khi thoát VS Code.

### 2.3. Trường và chẩn đoán

- **Luồng cũ** hỏi loại báo cáo ("This is a", gồm lỗi, đề xuất tính năng và hiệu năng), nơi nhận ("For", gồm VS Code, một extension hay Marketplace), extension (danh sách chọn), tiêu đề và mô tả bắt buộc. Form yêu cầu viết bằng tiếng Anh. Khi báo lỗi về extension, form gợi ý tái hiện sau khi tắt mọi extension và có nút làm việc đó (`reloadWithExtensionsDisabled`).
- **Luồng mới** bắt đầu bằng mô tả và ảnh chụp hay video. Kiểu "simple" tự chụp cửa sổ đang xem trước khi form che nó và tự sinh tiêu đề từ mô tả khi để trống. Kiểu "detailed" (mặc định) hỏi thêm nơi nhận, loại, tiêu đề và từng loại chẩn đoán. Mỗi loại có câu hướng dẫn riêng, ví dụ với lỗi: "Describe what happened, the steps to reproduce, what you expected, and what you observed instead."
- **Chẩn đoán và cách xem trước.** Mỗi khối có một checkbox bật sẵn: thông tin hệ thống, tiến trình đang chạy, metadata của workspace, extension đang bật, thử nghiệm A/B, dữ liệu riêng của extension (`IssueReporterModel`, `browser/issueReporterModel.ts`, các cờ `include…`). Ở luồng cũ, mỗi khối có liên kết "show" để mở đúng chữ sẽ gửi, chọn và chép được (`browser/issueReporterPage.ts`). Ở luồng mới, câu dẫn là "Choose which diagnostic information to include. Expand a section to review its details." Trong issue, mỗi khối nằm trong một thẻ `<details>` thu gọn (`generateSystemInfoMd` và các hàm cùng họ).
- **Chẩn đoán đọc chậm.** Luồng mới hiện "Loading system information…", "Loading diagnostics…" trong lúc đọc và khoá nút xem trước tới khi đọc xong, với chú thích "Waiting for performance diagnostics to finish loading" (`updatePreviewButton`, `browser/issueReporterOverlay.ts`).

### 2.4. URL dài

- **Ngưỡng:** `MAX_URL_LENGTH = 7500` đếm trên toàn bộ URL đã mã hoá phần trăm. Phần thân có thêm ngưỡng riêng `MAX_GITHUB_API_LENGTH = 65500` ở luồng cũ trên Electron, vì GitHub giới hạn thân issue ở 65.536 ký tự (comment trong `electron-browser/issueReporterService.ts`).
- **Luồng mới, `IssueFormService.submitIssue`:**
  1. App dựng URL với tiêu đề và toàn bộ thân.
  2. Nếu URL dài hơn 7.500 và người dùng đã đăng nhập GitHub trong VS Code, `tryCreateBodyWithIssueDataAttachment` tách phần chẩn đoán ra, tải lên thành file và thay bằng liên kết. URL mới vẫn dài quá thì bỏ cách này.
  3. Nếu URL vẫn dài hơn 7.500, `showClipboardDialog` hiện cảnh báo "There is too much data to send to GitHub directly. The data will be copied to the clipboard, please paste it into the GitHub issue page that is opened." với nút OK và Cancel. Bấm OK thì app chép toàn bộ thân vào bảng nhớ tạm và mở URL mà thân chỉ còn câu "We have written the needed data into your clipboard because it was too large to send. Please paste."
  4. App mở URL dạng chuỗi, không qua kiểu `URI`, để tránh mã hoá phần trăm hai lần (comment ngay trước lời gọi `openerService.open`).
- **Luồng cũ:** luồng này dùng cùng ngưỡng và cùng câu nhắc, trong `BaseIssueReporterService.createIssue` và `writeToClipboard`. Bản Electron nằm ở `IssueReporter.writeToClipboard`.
- **Phía GitHub:** [Tài liệu] trang [Creating an issue](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/creating-an-issue) mục tạo issue từ tham số URL ghi rằng URL vượt giới hạn máy chủ nhận `414 URI Too Long`, còn URL sai hay thiếu quyền nhận `404 Not Found`. Trang không nêu con số giới hạn. Tham số điền được cả các trường văn bản tự định nghĩa của issue form (theo `id`).

### 2.5. Tìm issue trùng và chọn extension

- Khi người dùng gõ tiêu đề, luồng cũ tìm issue tương tự và hiện danh sách "Similar issues". Với báo cáo về VS Code, app gọi dịch vụ riêng của Microsoft (`searchDuplicates`, máy chủ `vscode-probot`). Với báo cáo về extension và Marketplace, app gọi API tìm kiếm của GitHub không cần đăng nhập, với câu tìm `repo:<owner/name> <tiêu đề>`, sau khi chờ 300 ms kể từ phím cuối (`searchGitHub`, `IssueFormService.searchGitHubIssues`).
- Danh sách extension lấy từ các extension đã cài. Extension không khai báo URL báo lỗi thì form nói không tạo issue được và chỉ sang trang Marketplace.

## 3. Zed: "File Bug Report…"

Nguồn: [Mã] `zed-industries/zed` commit `7195139` (11/12/2026), `crates/feedback/src/feedback.rs` (`file_bug_report_url`, `init`), `crates/system_specs/src/system_specs.rs`, `.github/ISSUE_TEMPLATE/10_bug_report.yml`.

- **Khung chứa:** Zed chỉ dùng trình duyệt. Mục menu "File Bug Report…" dựng URL `issues/new?template=10_bug_report.yml&environment=…` rồi mở thẳng, không có form trong app.
- **Điền sẵn:** Zed chỉ điền trường `environment`, gồm phiên bản Zed kèm kênh và commit, hệ điều hành, bộ nhớ, kiến trúc CPU và GPU (`SystemSpecs` cài `Display`). URL ngắn nên không cần xử lý độ dài.
- **Chẩn đoán khác:** mẫu issue hướng dẫn người dùng tự mở log bằng lệnh "zed: open log" (1.000 dòng cuối) hay "zed: reveal log in file manager", rồi tự dán vào khối `<details>`. Mẫu nhắc người dùng xoá khoá API và token trước khi dán. Settings và keymap cũng dán tay theo cách này.
- **Lệnh chép:** "zed: copy system specs into clipboard" chép đúng khối thông tin hệ thống rồi hiện hộp thoại "Copied into clipboard" kèm chữ đã chép. Có lệnh tương tự cho danh sách extension.
- **Tìm issue trùng:** khối markdown đầu mẫu có liên kết tới trang tìm issue và nhắc người dùng thả 👍 thay vì mở issue mới.
- **Bản nháp:** GitHub giữ bản nháp, còn app không giữ gì.

## 4. GitHub Desktop: "Report Issue…"

Nguồn: [Mã] `desktop/desktop` commit `0aa0355` (10/12/2026), `app/src/main-process/menu/build-default-menu.ts` (`submitIssueItem`).

Mục menu Help "Report Issue…" chỉ mở `https://github.com/desktop/desktop/issues/new/choose` trong trình duyệt. App không điền sẵn gì, không gửi kèm chẩn đoán và không có form. Đây là mức tối thiểu của cách "chỉ trình duyệt".

## 5. AltTab: cửa sổ "Send feedback"

Nguồn: [Mã] `lwouis/alt-tab-macos` commit `9daadca` (03/12/2026), `src/secondary-windows/FeedbackWindow.swift` (`FeedbackWindow`).

AltTab là app macOS viết bằng Swift và AppKit, nên đây là mẫu gần Lynk Key nhất về khung chứa.
- **Khung chứa:** AltTab dùng một `NSWindow` riêng, có tiêu đề, đóng và thu nhỏ được, nhớ vị trí bằng autosave name. Ở bước đầu, người dùng chọn "Report a bug" hay "Suggest a change". Bước sau là form có tiêu đề và mô tả.
- **Bản nháp:** mỗi loại có một bản nháp trong bộ nhớ (`drafts`). Đóng hay mở lại cửa sổ đều giữ bản nháp (`captureCurrentDraft` chạy trong `close()` và `reset()`). Bản nháp chỉ xoá khi máy chủ trả 201. Khi gửi lỗi, app cảnh báo "Couldn't submit feedback … your draft is preserved."
- **Kiểm tra bản mới trước khi báo lỗi:** bấm "Report a bug" thì app hỏi Sparkle có bản mới không và chờ tối đa 5 giây. Nếu có bản mới, app hỏi người dùng chọn "Update now" hay "Report on current version" (`checkForUpdatesAndProceed`).
- **Xác nhận trước khi gửi:** một alert gắn vào cửa sổ nói báo cáo sẽ thành issue công khai trên GitHub và có kèm "debug profile" (phiên bản, cài đặt, phần cứng). Người dùng không xem được nội dung debug profile trước khi gửi.
- **Gửi:** app POST báo cáo tới máy chủ riêng của AltTab, rồi máy chủ tạo issue. Giới hạn độ dài (tiêu đề 256, thân 64 KB) khớp với máy chủ. Lynk Key không dùng được cách gửi này vì D8 không cho có máy chủ riêng, nhưng cách giữ bản nháp thì độc lập với cách gửi.
- ⌘↩ gửi kể cả khi con trỏ ở ô mô tả nhiều dòng (`performKeyEquivalent`).

## 6. iTerm2: báo lỗi điền sẵn kèm clipboard

Nguồn: [Mã] `gnachman/iTerm2` commit `108c8de` (11/12/2026), `sources/Workgroups/WorkgroupUsageToolbarItem.swift` (`presentReport`, `bugReportURL`, `displayedReport`), `sources/AboutWindow/iTermAboutWindowController.m` (`reportBug:`).

- Nút "Report a Bug" ở cửa sổ About chỉ mở `https://iterm2.com/bugs` trong trình duyệt.
- Riêng lỗi đọc báo cáo dùng AI, iTerm2 có luồng điền sẵn. Một cảnh báo hiện tóm tắt lỗi và chữ báo cáo. Bấm "Report a Bug" thì app **luôn** chép toàn bộ báo cáo vào bảng nhớ tạm trước, rồi mới mở trang tạo issue trên GitLab có điền sẵn tiêu đề và mô tả. Comment trong mã giải thích bảng nhớ tạm là đường lui chắc chắn, vì giới hạn độ dài URL có thể cắt phần URL mang theo.
- Mô tả trong URL cắt ở 2.000 ký tự, kèm câu "…(truncated; full report copied to your clipboard)".
- Phần hiện trong cảnh báo bị giới hạn theo cả số ký tự (2.000) lẫn số hàng (30 hàng, mỗi hàng tính 80 ký tự). Comment trong mã nêu lý do: chỉ giới hạn ký tự thì 2.000 ký tự của các dòng ngắn vẫn thành hàng nghìn hàng, đẩy nút bấm ra khỏi màn hình.

## 7. Apple: Feedback Assistant và HIG

### 7.1. Feedback Assistant

Nguồn: [Tài liệu] [Bug Reporting](https://developer.apple.com/bug-reporting/), [Create new feedback](https://support.apple.com/guide/feedback-assistant/fbad45b5bb25/mac), [Edit or delete draft feedback](https://support.apple.com/guide/feedback-assistant/fbae731feac1/mac).

- **Khung chứa:** Feedback Assistant là một app riêng. Người dùng bấm New Feedback, chọn chủ đề (ví dụ macOS), rồi xem lại chủ đề và nhóm. Người dùng có thể đổi chúng bằng nút Change.
- **Câu hỏi:** bộ câu hỏi thay đổi theo chủ đề. Câu bắt buộc chưa trả lời có mũi tên đánh dấu và chặn nút Submit.
- **Chẩn đoán:** app tự thu và đính kèm file chẩn đoán tuỳ câu trả lời (trong đó có sysdiagnose). Mục Attachments cho người dùng thêm chẩn đoán thiết bị, ảnh chụp hay file, xem từng file bằng Show Attachment và gỡ bằng Remove Attachment.
- **Bản nháp:** File > Save lưu báo cáo vào thư mục Drafts ở sidebar. Bản nháp mở lại bằng Edit Draft. Apple còn gợi ý bắt đầu báo cáo trên một máy rồi gửi từ máy khác. Trang hướng dẫn không nói bản nháp có tự lưu hay không.
- **Trước khi gửi:** bấm Submit thì app hiện thông tin về dữ liệu sẽ gửi cho Apple, rồi người dùng bấm Accept.
- **Báo cáo tốt** theo Apple chỉ nói một vấn đề, có tiêu đề cụ thể nêu công nghệ, nền tảng và phiên bản, có các bước đánh số, rồi tới "Actual results" và "Expected results".

### 7.2. HIG: sheet, cửa sổ, panel

Nguồn: [HIG] [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [Modality](https://developer.apple.com/design/human-interface-guidelines/modality), [Windows](https://developer.apple.com/design/human-interface-guidelines/windows), [Panels](https://developer.apple.com/design/human-interface-guidelines/panels). Nội dung dưới đây diễn lại ý, không dịch nguyên văn.

- **Sheet** dùng để xin một thông tin cụ thể hay làm một việc đơn giản rồi quay lại view cha. Trên macOS, sheet luôn modal với cửa sổ cha. Với luồng phức tạp hay kéo dài, HIG khuyên cân nhắc cách khác. Trên macOS, app có thể mở cửa sổ mới, vì một việc tự đứng riêng hợp với cửa sổ riêng. Sheet nên có cỡ mặc định hợp lý. Người dùng vẫn phải dùng được các cửa sổ khác của app khi sheet đang mở. Khi người dùng cần nhập nhiều lần và xem kết quả, app dùng panel thay cho sheet.
- **Modality:** một việc modal nên đơn giản, ngắn và gọn. Nếu đóng khung modal có thể mất nội dung người dùng đã tạo, app phải giải thích và cho cách giữ lại nội dung đó. Khung modal cần một tiêu đề nêu đúng việc của nó.
- **Windows:** cửa sổ phụ (auxiliary window) dành cho một việc cụ thể, không điều hướng sang phần khác của app và thường có nút đóng khi xong việc. HIG lấy ví dụ cửa sổ soạn thư của Mail, nơi cửa sổ mới giúp giữ ngữ cảnh khi làm song song.
- **Panels:** panel hợp với control điều chỉnh nhanh. HIG khuyên tránh ô nhập chữ trong panel. [Suy luận, cần kiểm chứng] Form báo lỗi nhiều ô chữ không hợp với panel, chỉ hợp với sheet hay cửa sổ.

### 7.3. API Apple liên quan

[Tài liệu] Các API dưới đây có trong tài liệu Apple. Chúng là chỗ bắt đầu nếu Lynk Key chọn mẫu tương ứng. Lynk Key chưa thử các API này.
- [`Window`](https://developer.apple.com/documentation/swiftui/window) (macOS 13+) là scene có một cửa sổ duy nhất. [`OpenWindowAction`](https://developer.apple.com/documentation/swiftui/openwindowaction) (macOS 13+) mở cửa sổ đó.
- [`interactiveDismissDisabled(_:)`](https://developer.apple.com/documentation/swiftui/view/interactivedismissdisabled(_:)) chặn cách đóng tương tác của sheet nhưng không chặn lời gọi `dismiss` từ mã. Trang tài liệu chỉ lấy ví dụ kéo sheet xuống. [Suy luận, cần kiểm chứng] Tài liệu không nói rõ phím Esc trên macOS có thuộc cách đóng tương tác hay không.
- [`SceneStorage`](https://developer.apple.com/documentation/swiftui/scenestorage) mất dữ liệu khi cửa sổ macOS bị đóng. Hệ thống cũng không hứa lúc nào lưu. Vì vậy `SceneStorage` không giữ được bản nháp qua lần đóng cửa sổ.
- [`NSPasteboard`](https://developer.apple.com/documentation/appkit/nspasteboard) là API bảng nhớ tạm mà iTerm2 dùng ở mục 6.

## 8. Bộ gõ và công cụ bàn phím

Bộ gõ có một vấn đề riêng. Chữ người dùng gõ vào ô báo lỗi cũng đi qua bộ gõ, nên ô đó không giữ được phím thô.

| Dự án | Cách lấy "phím đã gõ" và "chữ ra" | Nguồn |
|---|---|---|
| Mozc (Google Japanese Input bản mã mở) | Lỗi chuyển chữ không báo qua GitHub mà qua Google Form. Form tách ba ô: Input (dạng đọc bằng hiragana, như ゆうひ), Expected và Actual (không bắt buộc), kèm loại lỗi, phiên bản và liên kết tham khảo. Người dùng lấy phiên bản bằng cách gõ chữ "ばーじょん" rồi chuyển. Bộ gõ trả chuỗi phiên bản như một ứng viên. | [Mã] `google/mozc`, `.github/ISSUE_TEMPLATE/typing_issue.yml`; [Tài liệu] form ở `forms.gle/oXgwbqzvSyVHNBSc7` |
| fcitx5 | Ô "Steps to Reproduce" gợi ý ghi kiểu gõ và phím đã bấm, rồi chữ sai đã ra. Ô bắt buộc là đầu ra của lệnh `fcitx5-diagnose`, chạy trong lúc app gặp lỗi đang mở. | [Mã] `fcitx/fcitx5`, `.github/ISSUE_TEMPLATE/bug_report.yml` |
| IBus | Mẫu hỏi bản phân phối, desktop, Wayland hay X11, ứng dụng kèm phiên bản, phiên bản IBus và các bước. Mẫu có ví dụ tiêu đề tốt và tiêu đề xấu. | [Mã] `ibus/ibus`, `.github/ISSUE_TEMPLATE/bug_report.yml` |
| ibus-bamboo (tiếng Việt) | Mẫu Markdown tiếng Việt hỏi các bước (có ví dụ "Gõ abc … Thấy xyz"), kết quả mong muốn, ảnh hay video và môi trường. | [Mã] `BambooEngine/ibus-bamboo`, `.github/ISSUE_TEMPLATE/bug_report.md` |
| Gõ Nhanh (tiếng Việt, macOS) | Mẫu issue có ô "Gõ ra kết quả không như mong đợi", app lỗi, kiểu gõ, tần suất và ô dán debug log. Log bật bằng công tắc "Ghi log xử lý phím" trong cài đặt Nâng cao (hoặc tạo file `/tmp/gonhanh_debug.log`). Khi bật, bản phát hành ghi mã phím và ký tự của từng phím vào file đó. App có khung xem log và nút chép. | [Mã] `khaphanspace/gonhanh.org` commit `80a6ad5`: `.github/ISSUE_TEMPLATE/bug.yml`, `platforms/macos/RustBridge.swift`, `platforms/macos/LogViewer.swift` |
| OpenKey | Không có mẫu issue. Cửa sổ About chỉ có liên kết tới repo và trang phát hành. | [Mã] `tuyenvm/OpenKey`, `Sources/OpenKey/macOS/ModernKey/AboutViewController.m` |
| VS Code, lỗi phím tắt | Lệnh "Developer: Toggle Keyboard Shortcuts Troubleshooting" bật log từng phím trong phiên (modifier, `code`, `keyCode`, `key`, phím sau khi đổi, lệnh khớp) rồi tắt bằng chính lệnh đó. Wiki hướng dẫn đính kèm thêm kết quả của "Developer: Inspect Key Mappings". | [Mã] `src/vs/workbench/contrib/keybindings/browser/keybindings.contribution.ts`; [Tài liệu] [wiki Keybinding Issues](https://github.com/microsoft/vscode/wiki/Keybinding-Issues) |

Gõ Nhanh là dự án duy nhất ở trên có log từng phím trong bản phát hành. D8 cấm đúng điều này: bản Release không ghi gì theo từng phím. Nhật ký từng phím chỉ có ở bản Debug khi bật khoá `LynkKeyPerfLog`. Lynk Key không theo mẫu này. Log của VS Code chỉ chạy khi người dùng bật, nhưng nếu Lynk Key làm điều tương tự ở bản Release thì vẫn trái D8.

EVKey và GoTiengViet không có repo mã mở để đọc, nên tài liệu này không ghi gì về chúng.

## 9. Bảng so sánh

| App | Khung chứa | Bản nháp còn sau khi rời form | Chẩn đoán và cách xem trước | Nội dung dài | Tìm issue trùng |
|---|---|---|---|---|---|
| VS Code (luồng mới) | Cửa sổ phụ hoặc tab editor | Còn. Form mở tiếp sau khi xem trước và hỏi trước khi bỏ. Bản nháp mất khi thoát app (suy luận). | Từng khối có checkbox và mở ra xem được đúng chữ gửi. Issue dùng `<details>`. | Ngưỡng 7.500 ký tự. Nếu đã đăng nhập, app tải chẩn đoán lên thành file, rồi dùng bảng nhớ tạm kèm hộp thoại. | API tìm kiếm của GitHub và dịch vụ riêng, theo tiêu đề |
| VS Code (luồng cũ) | Cửa sổ phụ | Mất. Form đóng sau khi xem trước và hỏi khi đóng lúc còn chữ. | Như trên, với liên kết "show". | Như trên, không có bước tải file. | Như trên |
| Zed | Chỉ trình duyệt | GitHub giữ | Chỉ thông số hệ thống nằm trong URL. Log và settings dán tay, có lời nhắc xoá bí mật. | URL luôn ngắn | Liên kết trong mẫu issue |
| GitHub Desktop | Chỉ trình duyệt | GitHub giữ | Không có | Không có | Không có |
| AltTab | Cửa sổ riêng | Còn trong bộ nhớ tới khi gửi thành công | "Debug profile" gửi kèm. App chỉ mô tả profile này, người dùng không xem được. | Máy chủ riêng, giới hạn 64 KB | Liên kết "View existing discussions" |
| iTerm2 (lỗi AI) | Cảnh báo modal | Bảng nhớ tạm giữ toàn bộ | Chữ báo cáo hiện trong cảnh báo, cắt theo ký tự và hàng. | Luôn chép vào bảng nhớ tạm. URL mang 2.000 ký tự đầu. | Không có |
| Feedback Assistant | App riêng | Thư mục Drafts (File > Save) | Danh sách file, xem và gỡ được từng file | Gửi file, không qua URL | Có trạng thái "Recent Similar Reports" sau khi gửi |

## 10. Mẫu nào gỡ chỗ vấp nào của Lynk Key

Mục này ghép mọi mẫu đã xét với chỗ vấp ở mục 1. Mẫu Lynk Key đã chọn nằm ở mục 11. Mẫu nào chạm quyết định đã chốt thì có ghi chú.

1. **Bản nháp mất khi khung đóng lúc mở GitHub.**
   - Giữ form mở sau khi mở trình duyệt và thêm nút đóng riêng (VS Code luồng mới, mục 2.2).
   - Giữ bản nháp trong bộ nhớ của app tới khi người dùng tự bỏ (AltTab, mục 5). Lynk Key không biết khi nào issue đã gửi xong, vì bước gửi diễn ra trên GitHub. [Suy luận, cần kiểm chứng] Vì vậy thời điểm xoá bản nháp phải là lúc người dùng đóng form hay bấm bỏ, không phải lúc gửi thành công.
   - Chuyển form sang một cửa sổ riêng (VS Code, AltTab, Feedback Assistant). HIG ở mục 7.2 khuyên dùng cửa sổ cho luồng kéo dài. Hỏi xác nhận trước khi bỏ bản nháp (HIG Modality, VS Code).
2. **URL dài làm GitHub trả 500 hoặc 414.**
   - Đặt ngưỡng độ dài trước khi mở URL (VS Code dùng 7.500). Khi chưa đăng nhập, GitHub đã trả 500 ở 7.075 ký tự (mục 1), thấp hơn ngưỡng đó. GitHub cũng không công bố con số. Vì vậy ngưỡng của Lynk Key phải dưới số đo của mục 1, không lấy theo VS Code.
   - Quá ngưỡng thì chép toàn bộ thân vào bảng nhớ tạm, mở URL ngắn kèm câu nhắc dán và báo người dùng trước bằng hộp thoại (VS Code). Cách khác là luôn chép vào bảng nhớ tạm mỗi lần mở (iTerm2).
   - Để phần dài (log) ngoài URL, bằng cách hướng dẫn dán tay (Zed) hay chép riêng bằng một nút (lệnh chép của Zed). Cách tải file lên của VS Code cần token GitHub trong app, nên không hợp với D8 và N2 (Bộ gõ không có quyền mạng). N2 ghi kết nối mạng của app chủ là phần cập nhật.
3. **Ô "Ví dụ đã gõ" không ghi được phím thô.**
   - Tách ô theo kiểu mozc thành phím đã gõ, chữ mong đợi và chữ thật đã ra (mục 8). Ô "phím đã gõ" vẫn đi qua Lynk Key khi người dùng gõ vào. Ô đó chỉ giữ phím thô khi Lynk Key không biến đổi trong ô. `allowedInputSourceLocales` làm được điều đó nhưng đổi nguồn trên thanh menu mỗi lần con trỏ vào ô ([`IMKAPINotes.md`](IMKAPINotes.md) mục "Ô nhập không qua Lynk Key"), nên ô là ô thường.
   - Gợi ý cách viết như fcitx5 và ibus-bamboo: "gõ abc, thấy xyz".
   - Không dùng log từng phím ở bản Release như Gõ Nhanh (trái D8). Log phím tạm thời kiểu VS Code cũng trái D8 nếu chạy ở bản Release.
4. **Mục log hiện muộn và khung đổi chiều cao.**
   - Hiện ngay một hàng giữ chỗ "Đang đọc…" và khoá nút gửi tới khi đọc xong (VS Code luồng mới, mục 2.3). Hàng giữ chỗ đặt sẵn chỗ cho mục log nên khung không nhảy. [Suy luận, cần kiểm chứng] Khi không có lỗi nào, khung vẫn đổi cỡ một lần lúc hàng giữ chỗ biến mất, trừ khi hàng đó đổi thành câu "Không có lỗi".
   - Chẩn đoán thu gọn mặc định và người dùng mở ra khi muốn xem (khối "show" của VS Code, thẻ `<details>`). Lynk Key không theo mẫu này. Danh sách log của Lynk Key mở sẵn (`UI.md` mục "Báo ứng dụng gõ lỗi").
5. **Dòng log lặp chiếm hết 20 dòng.**
   - Không app nào đã đọc gộp dòng lặp. Mẫu gần nhất là cách iTerm2 giới hạn theo cả ký tự và hàng (mục 6).
   - [Suy luận, cần kiểm chứng] Gộp dòng giống nhau thành một dòng kèm số lần và giờ đầu, giờ cuối là cách Lynk Key tự nghĩ ra, không có app nào ở trên làm mẫu. D8 đã quy định lỗi lặp ở mỗi phím chỉ ghi một lần mỗi tiến trình, nên nguồn của dòng lặp chưa rõ. Có thể nhiều tiến trình ghi cùng một lỗi. Cũng có thể đó là một lỗi D8 chưa phủ tới.

**Chạm quyết định đã chốt:**
- Mẫu tìm issue trùng ngay trong app (VS Code) chạm D8, vì đó là một kết nối mạng mới của app chủ. N2 hiện chỉ cho app chủ kết nối mạng để cập nhật. Một liên kết mở trang tìm issue trên trình duyệt (Zed) thì không cần kết nối từ app.
- Theo D8, mọi mẫu gửi qua máy chủ riêng (AltTab) hay tải file lên bằng token (VS Code) đều bị loại.

## 11. Mẫu Lynk Key đã chọn

Lynk Key báo lỗi trong một cửa sổ riêng theo mẫu VS Code, cộng ba ô ví dụ của Mozc, nút chép của iTerm2 và liên kết tìm issue của Zed. Hành vi và các artboard ghi ở [`UI.md`](../UI.md) mục "Báo ứng dụng gõ lỗi". Bảng dưới ghép từng chỗ vấp ở mục 1 với cách Lynk Key gỡ nó.

| Chỗ vấp (mục 1) | Cách Lynk Key gỡ | Mẫu |
|---|---|---|
| 1. Bản nháp mất khi mở GitHub | Cửa sổ riêng ở lại sau khi mở GitHub. Bản nháp thuộc về app. App hỏi trước khi bỏ bản nháp. | VS Code, HIG Modality |
| 2. URL dài làm GitHub trả 500 hay 414 | Ngưỡng nằm dưới 6.575 ký tự. Quá ngưỡng thì app sao chép nhật ký vào bảng nhớ tạm và mở URL không có nhật ký. Vẫn quá ngưỡng thì app sao chép cả báo lỗi và mở issue trống. | VS Code |
| 3. Ô ví dụ không ghi được phím thô | Ba ô Phím đã gõ, Chữ hiện ra, Chữ đúng | Mozc |
| 4. Mục log hiện muộn, khung đổi chiều cao | Mục lỗi luôn hiện, với hàng giữ chỗ "Đang đọc…", hạn chờ và nút "Đọc lại". | VS Code |
| 5. Dòng lặp chiếm hết 20 dòng | Dòng cùng nguồn và nội dung gộp thành một dòng "×N". Giới hạn tính sau khi gộp. | Lynk Key tự nghĩ ra |

## 12. Chưa đọc

- Chưa đọc Firefox "Report Broken Site", Raycast và Obsidian. Obsidian không mở mã nguồn.
- Ở Ghostty (commit `90c6085`) và Rectangle (commit `99bfa54`), tìm `issues/new` trong bản clone nông không thấy luồng báo lỗi nào trong app.
- Gboard và bàn phím Microsoft không mở mã nguồn. Chưa tra tài liệu công khai của hai bàn phím này.
