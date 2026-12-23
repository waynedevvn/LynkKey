# Tài liệu

Trang này là mục lục của thư mục `docs/`: người mới tới tìm tài liệu để đọc, người phát triển Lynk Key tìm tài liệu tra cứu và nghiên cứu. Lịch sử của mọi tài liệu nằm trong `git log`.

## Đọc

| Tài liệu | Nội dung |
|---|---|
| [`Overview.md`](Overview.md) | Lynk Key là gì, đang ở đâu, tiếp theo là gì và các quyết định chính. |
| [`Decisions.md`](Decisions.md) | Sổ nguyên tắc (N) và quyết định (D), nguồn chuẩn duy nhất cho mọi quy tắc. |
| [`README.md`](../README.md) | Giới thiệu Lynk Key và cách cài bản beta. |
| [`CONTRIBUTING.md`](../CONTRIBUTING.md) | Cách build, cài bản tự dựng, chạy test và gửi PR. |

## Tài liệu làm việc — `docs/internal/`

Thư mục `docs/internal/` là tài liệu cho người phát triển Lynk Key (người góp mã, người bảo trì và agent làm việc trên repo): tra cứu và nghiên cứu. Theo dõi dự án không cần đọc lớp này. Luật ghi và luật viết nằm ở [`CLAUDE.md`](../CLAUDE.md) mục "Nguồn chuẩn" và [`docs/CLAUDE.md`](CLAUDE.md).

### Tra cứu

| Tài liệu | Nội dung |
|---|---|
| [`Progress.md`](internal/Progress.md) | Trạng thái mốc đang làm, việc tiếp theo và việc mở. |
| [`Roadmap.md`](internal/Roadmap.md) | Các mốc và tiêu chí xong. |
| [`Architecture.md`](internal/Architecture.md) | Thành phần, thư mục, build và luồng một phím. |
| [`UI.md`](internal/UI.md) | Nội dung và bố cục từng màn hình. |
| [`UIChecks.md`](internal/UIChecks.md) | Tiêu chí kiểm giao diện và lệnh kiểm. |
| [`CodeConventions.md`](internal/CodeConventions.md) | Quy ước Swift, Xcode, script, test và tên file. |
| [`CodeComments.md`](internal/CodeComments.md) | Luật viết mã tự nói và comment. |
| [`RealRuns.md`](internal/RealRuns.md) | Luật chạy thật, đo và chẩn đoán lỗi. |
| [`Brand.md`](internal/Brand.md) | Biểu tượng, màu, chữ và file nhận diện. |
| [`Website.md`](internal/Website.md) | Nội dung và quy tắc của trang web. |
| [`Compatibility.md`](internal/Compatibility.md) | Lynk Key gõ đúng hay sai ở từng ứng dụng, cách thử và giới hạn đã biết. |
| [`Glossary.md`](internal/Glossary.md) | Thuật ngữ Anh – Việt cho chuỗi giao diện. |
| [`Releasing.md`](internal/Releasing.md) | Cách phát hành, secret, tag và chứng chỉ. |
| [`Troubleshooting.md`](internal/Troubleshooting.md) | Sự cố thường gặp khi dùng và khi phát triển. |
| [`canvas/README.md`](canvas/README.md) | Bản chụp các artboard đã duyệt. |
| [`scripts/README.md`](../scripts/README.md) | Cách dùng script, tác dụng phụ và quy ước viết script. |

### Nghiên cứu

Mỗi file có mục "Hiện trạng" ghi kết luận và ngày ở đầu.

| Tài liệu | Chủ đề |
|---|---|
| [`OpenKeyNotes.md`](internal/research/OpenKeyNotes.md) | Mã OpenKey, việc Lynk Key làm hay không làm và chỗ Lynk Key cố ý khác. |
| [`IMKAPINotes.md`](internal/research/IMKAPINotes.md) | Điều Apple nói về các API InputMethodKit mà bộ gõ dùng. |
| [`IMKCapabilities.md`](internal/research/IMKCapabilities.md) | API InputMethodKit cho từng việc mở và phép đo rẻ nhất. |
| [`InputMethodInstall.md`](internal/research/InputMethodInstall.md) | macOS cài, bật, nâng cấp và gỡ bộ gõ thế nào. |
| [`ReleaseSigning.md`](internal/research/ReleaseSigning.md) | Bản ký chưa notarize với Sparkle, Homebrew và Gatekeeper. |
| [`StablePromotion.md`](internal/research/StablePromotion.md) | Quảng bá beta cuối thành bản chính thức: tên DMG, mục appcast và kế hoạch sửa. |
| [`DiagnosticLogging.md`](internal/research/DiagnosticLogging.md) | Log riêng tư, thời gian giữ log, `OSLogStore`, MetricKit và báo cáo crash trên máy người dùng. |
| [`SystemSettingsReference.md`](internal/research/SystemSettingsReference.md) | Số đo bố cục của System Settings. |
| [`SwiftUIWindowAPI.md`](internal/research/SwiftUIWindowAPI.md) | API của Apple cho sidebar, thanh công cụ, ô tìm kiếm và giới hạn cỡ của cửa sổ có nội dung SwiftUI. |
| [`external-test-inputs/`](internal/research/external-test-inputs/README.md) | Chuỗi phím thử lấy từ test của các bộ gõ khác ([ghi công](internal/research/external-test-inputs/NOTICE.md)). |
| [`CompetitorComparison.md`](internal/research/CompetitorComparison.md) | Lynk Key so với Telex của macOS, Telex của iOS và các bộ gõ khác. |
| [`TypingCorrectionHabits.md`](internal/research/TypingCorrectionHabits.md) | Bộ gõ khác xử lý ⌫ và gõ đúp thế nào, người dùng muốn gì khi sửa chữ. |
| [`BackspacePolicy.md`](internal/research/BackspacePolicy.md) | Bốn cách xử lý ⌫ so trên mọi âm tiết; cơ sở của D32. |
| [`CompetitorPrivacy.md`](internal/research/CompetitorPrivacy.md) | Bộ gõ khác gửi gì ra mạng và ghi gì trên máy. |
| [`TerminalAndUnderline.md`](internal/research/TerminalAndUnderline.md) | Gõ trong terminal dựng bằng xterm.js, các hướng để thay tại chỗ đúng ở đó và sửa chữ ở chế độ gạch chân. |
| [`GhosttyInput.md`](internal/research/GhosttyInput.md) | Ghostty nhận chữ của bộ gõ thế nào và các hướng để gõ đúng trong đó. |
| [`JetBrainsInput.md`](internal/research/JetBrainsInput.md) | Đường ký tự vào terminal và trình soạn thảo WebStorm. |
| [`WebInputDelay.md`](internal/research/WebInputDelay.md) | Trang web bận khi gõ và rủi ro với cách thay tại chỗ. |
| [`LateAnswerFixes.md`](internal/research/LateAnswerFixes.md) | Hướng sửa cho các ca ứng dụng trả lời chậm. |
| [`ChromeShortcutOrder.md`](internal/research/ChromeShortcutOrder.md) | ⌘A, ⌘Z, ⌘⇧Z ở Chrome chạy sau các phím gõ tiếp: cơ chế và hướng sửa. |
| [`ChromeStaleAnswerPastEditLimit.md`](internal/research/ChromeStaleAnswerPastEditLimit.md) | Chẩn đoán lượt Chrome 1 ms sai ngày 13/12/2026: câu trả lời cũ giữ lâu hơn 256 thao tác Lynk Key nhớ. |
| [`UnseenEdits.md`](internal/research/UnseenEdits.md) | Phím mà app tự xử lý, không đưa cho bộ gõ, làm phép chứng minh app chậm sai; luật sửa D11 đã đo và đã loại. |
| [`WebsiteStack.md`](internal/research/WebsiteStack.md) | Công nghệ, cấu hình và số đo của trang web. |
| [`TanStackRedact.md`](internal/research/TanStackRedact.md) | TanStack Redact (phần chạy thay React) có nên dùng cho trang web không. |
| [`MonacoInput.md`](internal/research/MonacoInput.md) | Monaco (VS Code, Cursor) đưa chữ cho bộ gõ thế nào. |
| [`EditingTypedText.md`](internal/research/EditingTypedText.md) | Cách người gõ sửa chữ đang gõ và chỗ Lynk Key sai. |
| [`WebEditorInput.md`](internal/research/WebEditorInput.md) | Bộ gõ nhập chữ vào Google Docs thế nào. |
| [`VietnameseProse.md`](internal/research/VietnameseProse.md) | Thói quen câu tiếng Anh trong văn tiếng Việt và cách sửa. |
| [`ProblemReporting.md`](internal/research/ProblemReporting.md) | Các app khác làm luồng báo lỗi trong app thế nào, mẫu nào gỡ năm chỗ vấp của luồng báo lỗi và mẫu Lynk Key đã chọn. |
| [`AppleVietnameseWebsite.md`](internal/research/AppleVietnameseWebsite.md) | Cách Apple dựng trang giới thiệu phần mềm (bố cục, chữ, hiệu ứng) và cách nào hợp với trang Lynk Key. |
| [`TypingTestAppReuse.md`](internal/research/TypingTestAppReuse.md) | Bộ hồi quy gõ mở lại cửa sổ cho từng ô hay gõ nhiều ca trong một cửa sổ: thời gian của mỗi ô, lỗi nào cần cách nào và phép thử bằng bản đột biến. |
