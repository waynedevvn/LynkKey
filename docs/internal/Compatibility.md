# Tương thích ứng dụng

Trang này ghi Lynk Key gõ đúng hay sai trong từng ứng dụng đã gõ thử, ở điều kiện nào, các giới hạn còn lại và cách thử. Người dùng Lynk Key đọc mục "Hiện trạng" để biết ứng dụng mình dùng đã gõ thử chưa và kết quả ra sao. Người phát triển Lynk Key đọc các mục sau khi sửa lỗi gõ ở một ứng dụng, đo lại nó hay đổi nhãn "Đề xuất". Mỗi số đo ghi máy, ngày và phiên bản ứng dụng ngay cạnh nó. Ô nào chưa thử thì ghi "chưa đo". Trang này không phải lời hứa (N5 (Chỉ hứa điều đã kiểm chứng)); trang web chỉ dùng kết quả theo [`Website.md`](Website.md).

## Hiện trạng (21/12/2026)

Lynk Key đưa chữ vào ứng dụng theo hai cách. Cách mặc định là thay tại chỗ: Lynk Key thay chữ ngay trong ô gõ và không gạch chân. Cách thứ hai là gạch chân, dành cho ứng dụng mà thay tại chỗ còn sai. Người dùng bật gạch chân cho từng ứng dụng (D5 (Quy tắc theo ứng dụng)). Nhãn "Đề xuất" đánh dấu ứng dụng mà Lynk Key khuyên bật gạch chân, theo tiêu chí của D13 (Gạch chân là đường lui cuối cùng).

Bảng dưới đây tóm tắt kết quả của từng ứng dụng. "Đúng" nghĩa là chữ cuối cùng khớp đáp án ở mọi lượt đã đo, trừ các lỗi ghi ở cột cuối. Số lượt, nhịp và bản Lynk Key của từng ô nằm ở mục được dẫn. Ứng dụng không có trong bảng thì chưa gõ thử.

| Ứng dụng | Thay tại chỗ | Gạch chân | "Đề xuất" | Lần đo gần nhất | Lỗi và giới hạn còn lại |
|---|---|---|---|---|---|
| Safari | đúng | đúng | không | 21/12/2026, máy M3 Max, Safari 27.3 | |
| Chrome | đúng ở nhịp người gõ, trừ ⌘A rồi gõ đè khi trang rất bận | đúng | không | 21/12/2026, máy M3 Max, Chrome 159.0.8154.112 | ⌘A rồi gõ đè khi trang treo từ 600:1000; lượt thay nhầm chữ ở 1 ms; cả hai là mức 3 của D13 (mục 5.2, 6.11) |
| Edge | đúng | đúng | không | 12/12/2026, máy M3 Max, Edge 158.0.4370.61 | không có (mục 5.2) |
| Firefox | đúng | đúng | không | 12/12/2026, máy M3 Max, Firefox 162.0 | không có (mục 5.2) |
| Brave | đúng | chưa đo | không | 15/12/2026, máy M3 Max, Brave 159.1.101.63 | không có (mục 5.2) |
| Vivaldi | đúng | chưa đo | không | 15/12/2026, máy M3 Max, Vivaldi 8.3.4191.57 | không có (mục 5.2) |
| Zen | đúng | chưa đo | không | 15/12/2026, máy M3 Max, Zen 1.26b | không có (mục 5.2) |
| VS Code | đúng | đúng | không | 21/12/2026, máy M3 Max, VS Code 1.151.1 | Khi app bận chưa đo (mục 5.3) |
| Terminal tích hợp của VS Code (xterm.js) | sai | đúng | không (D43) | 03/12/2026, máy M1 Pro, VS Code 1.149.0 | Ô bỏ qua vùng thay (mục 6.8) |
| xterm.js (trang thử trong Chrome) | sai | đúng | không | 03/12/2026, máy M1 Pro, Chrome 158, xterm.js 5.5.0 | Ô bỏ qua vùng thay (mục 6.8) |
| Cursor | đúng | chưa đo | không | 20/12/2026, máy M3 Max | Hai ca hiếm ở cài đặt `off` (mục 5.4) |
| Zed | đúng | chưa đo | không | 21/12/2026, máy M3 Max, Zed 1.33.0 | Return không tới bộ gõ; Lynk Key nhận ra ranh giới qua chữ đọc được (mục 5.13) |
| Sublime Text | đúng | không thêm dấu được cho từ đã chốt | không | 20/12/2026, máy M3 Max, Build 4215 | Tab tới thành lời đòi chốt từ (mục 5.13) |
| Xcode | đúng | chưa đo | không | 12/12/2026, máy M3 Max, Xcode 27.2 | không có (mục 5.11) |
| WebStorm, trình soạn thảo | đúng | đúng | không | 21/12/2026, máy M3 Max, WebStorm 2026.3.2 | Vệt vùng chọn một khung hình (mục 6.10) |
| WebStorm, terminal | sai | đúng | không (D43) | 17/11/2026, WebStorm 2026.3 | Ô bỏ qua vùng thay (mục 6.8) |
| Terminal | sai khi phím dồn, từ 30 ms trở xuống | đúng ở 5–20 ms | **có** | 20/12/2026, máy M3 Max, Terminal 2.15 | ⌫ và các phím không phải ký tự không tới bộ gõ (mục 5.5, 6.5) |
| Ghostty | sai | đúng, nhưng Return ngay sau từ bị nuốt | **có** | 02/12/2026, máy M3 Max (cách gửi phím cũ) | Ô bỏ qua vùng thay (mục 5.6, 6.8) |
| Notes | đúng | chưa đo | không | 21/12/2026, máy M3 Max, Notes 4.13 | ⌘⇧Z của Notes không trả lại từ (mục 5.8); tự sửa chính tả của macOS (mục 6.1) |
| TextEdit | đúng | chưa đo | không | 21/12/2026, máy M3 Max, TextEdit 1.21 | Tự sửa chính tả của macOS (mục 6.1) |
| Mail | đúng | chưa đo | không | 12/12/2026, máy M3 Max, Mail 16.0 | Tự sửa chính tả của macOS (mục 6.1) |
| Telegram | đúng | chưa đo | không | 28/11/2026, máy M3 Max | không có (mục 5.8) |
| Zalo | đúng | chưa đo | không | 06/12/2026, máy M3 Max, Zalo 26.11.20 | không có (mục 5.12) |
| Facebook (Chrome, Safari) | đúng | chưa đo | không | 06/12/2026, máy M3 Max, Chrome 158, Safari 27.2 | không có (mục 5.12) |
| Messenger (`messenger.com`, Chrome, Safari) | đúng | chưa đo | không | 06/12/2026, máy M3 Max, Chrome 158, Safari 27.2 | không có (mục 5.12) |
| Discord | đúng | chưa đo | không | 06/12/2026, máy M3 Max, Discord 0.0.425 | không có (mục 5.12) |
| Antigravity | đúng | chưa đo | không | 21/12/2026, máy M1 Pro, Antigravity 2.42.0 | không có (mục 5.11) |
| Obsidian | đúng | chưa đo | không | 21/12/2026, máy M3 Max, Obsidian 1.15.1 | không có (mục 5.11) |
| Notion | đúng | chưa đo | không | 21/12/2026, máy M1 Pro, Notion 7.48.0 | không có (mục 5.11) |
| Warp | sai: chữ ra nguyên chuỗi phím | đúng, nhưng Return ngay sau từ bị nuốt | **có** | 21/12/2026, máy M1 Pro, Warp 0.2026.12.16 | Ô lệnh luôn báo con trỏ ở `{0,0}` (mục 5.14, 6.8) |
| Word trên web (Chrome) | đúng | mất ký tự đầu khi tài liệu trống vừa bị chọn hết | không | 26/11/2026, máy M1 Pro, Chrome 157.0.8103.79 | không có (mục 5.10) |
| Google Docs (Chrome, Safari) | sai | chữ gõ liền đúng, nhưng không thêm dấu cho từ đã chốt | không | 26/11/2026, máy M1 Pro, Chrome 157.0.8103.79, Safari 27.2 | Giới hạn đã biết: trang chỉ đưa bộ gõ một ký tự (mục 5.10) |

- Nhịp là khoảng nghỉ giữa hai phím khi script tự gõ (`--delay` của `scripts/selftest/typing/run.sh`). Khoảng cách thật lúc phím tới bộ gõ có thể khác nhịp này (mục 4.2). Gửi cả chuỗi một lần (0 ms) không là tiêu chí (D13).
- Arc và các app Electron khác chưa đo, nên chưa có nhãn (D13). Kết quả của Chrome, Edge, VS Code hay Cursor không suy ra cho chúng, vì kết quả đo ở app này không suy ra cho app kia. Nếu đo mà thấy sai thì gắn nhãn theo D13.
- 28 trong 46 ứng dụng ở mục 3 có số đo (với JetBrains IDE thì chỉ có WebStorm). Danh sách chưa đo nằm ở mục 7.

## 1. Danh sách tương thích

- Danh sách nằm trong bản build, ở `Apps/LynkKey/Resources/CompatibilityList.json`. Model của danh sách là `CompatibilityList` trong LynkKeyShared. Mỗi mục gồm bundle ID, cờ `suggestUnderline` và ghi chú cho người bảo trì. Comment của `CompatibilityList` ghi các trường chỉ trang web đọc. Khi đo lại một ứng dụng, sửa các trường đó cùng lúc với bảng ở mục "Hiện trạng".
- Danh sách đi kèm app và đổi theo bản cập nhật app (D7 (Cập nhật và loại bản dựng), N2 (Bộ gõ không có quyền mạng)).
- Ứng dụng có `suggestUnderline` hiện ở mục "Đề xuất" của trang Ứng dụng (D5, D13). Hành vi của trang nằm ở [`UI.md`](UI.md), mục "Ứng dụng".
- Ứng dụng nào mang nhãn thì theo D13. Bundle ID lấy từ mục 3.

## 2. Vì sao ghi công nghệ giao diện

Ở mỗi phím có thay chữ, Lynk Key hỏi `selectedRange` một lần rồi gọi `insertText(_:replacementRange:)` (D11 (Kiểm tra ngữ cảnh), N3 (Ít lời gọi vào ứng dụng đích)). Cách này chỉ đúng khi ứng dụng trả đúng vị trí con trỏ lúc Lynk Key hỏi và thay đúng vùng Lynk Key gửi. Công nghệ giao diện giúp chọn chỗ cần đo và giải thích kết quả đã đo. Công nghệ không thay cho phép đo, vì kết quả của app này không suy ra cho app khác (D13). Các nhóm đã đo cho kết quả như sau.

- AppKit (Notes) áp phím ngay. Chưa thấy lỗi ở nhóm này.
- WebKit (Safari) giữ các phím đi thẳng trong một hàng riêng khi trang bận hay khi phím dồn. Vì vậy Lynk Key tự chèn ký tự (N3; mục 5.1, 5.10).
- Chromium và Electron áp phím bất đồng bộ. Khi phím dồn hay app bận, chúng trả vị trí cũ (mục 6.2). Terminal dựng bằng AppKit nhưng cũng làm vậy, nên cùng một công nghệ không cho cùng kết quả.
- Terminal tự vẽ (Ghostty) và xterm.js bỏ qua vùng thay (mục 6.8).
- Client không hỗ trợ TSMDocumentAccess trả `NSNotFound` cho `selectedRange` và bỏ qua vùng thay ([`IMKAPINotes.md`](research/IMKAPINotes.md)). Bộ gõ đếm trường hợp này là `unsupported`. Chưa ứng dụng nào gặp trường hợp này. Tài liệu phía ứng dụng nằm ở https://developer.apple.com/documentation/appkit/nstextinputclient/selectedrange() và https://developer.apple.com/documentation/appkit/nstextinputclient/inserttext(_:replacementrange:)
- Gạch chân dùng `setMarkedText(_:selectionRange:replacementRange:)` và không hỏi vị trí, nên không vướng lỗi bất đồng bộ. Đổi lại, chế độ này không có D20 (Thêm dấu cho từ đã gõ).

## 3. Ứng dụng và công nghệ giao diện

Cột công nghệ đọc từ bundle (`Contents/Frameworks`, `otool -L`), không mở app, trên máy M3 Max ngày 15/12/2026. App không có trên máy đó ghi "suy luận". "web" nghĩa là thử trong trình duyệt. Cột cuối ghi kết quả đo (mục 5), kèm phiên bản app lúc đo khi số đo có ghi, hoặc ghi "chưa đo".

| Nhóm | Ứng dụng | Bundle ID | Công nghệ giao diện | Kết quả |
|---|---|---|---|---|
| Trình duyệt | Safari | `com.apple.Safari` | WebKit | đã đo, mục 5.1 (lúc đo gần nhất: 27.3 ngày 21/12/2026) |
| Trình duyệt | Chrome | `com.google.Chrome` | Chromium | đã đo, mục 5.2 (lúc đo gần nhất: 159.0.8154.112 ngày 21/12/2026) |
| Trình duyệt | Firefox | `org.mozilla.firefox` (Nightly: `org.mozilla.nightly`) | Gecko | đã đo, mục 5.2 (lúc đo gần nhất: 162.0 ngày 12/12/2026) |
| Trình duyệt | Edge | `com.microsoft.edgemac` | Chromium (`Microsoft Edge Framework`) | đã đo, mục 5.2 (lúc đo gần nhất: 158.0.4370.61 ngày 12/12/2026) |
| Trình duyệt | Arc | `company.thebrowser.Browser` | Chromium (suy luận) | chưa đo |
| Trình duyệt | Brave | `com.brave.Browser` | Chromium (`Brave Browser Framework`) | đã đo, mục 5.2 (lúc đo: 159.1.101.63 ngày 15/12/2026) |
| Trình duyệt | Vivaldi | `com.vivaldi.Vivaldi` | Chromium (`Vivaldi Framework`) | đã đo, mục 5.2 (lúc đo: 8.3.4191.57 ngày 15/12/2026) |
| Trình duyệt | Zen | `app.zen-browser.zen` | Gecko (`XUL`, dựng từ Firefox) | đã đo, mục 5.2 (lúc đo: 1.26b ngày 15/12/2026) |
| Soạn mã | VS Code | `com.microsoft.VSCode` | Electron | đã đo, mục 5.3 (lúc đo gần nhất: 1.151.1 ngày 21/12/2026) |
| Soạn mã | Cursor (từ 3.33 tên app là Grok Build) | `com.todesktop.230313mzl4w4u92` | Electron (dựng từ VS Code) | đã đo, mục 5.4 (lúc đo gần nhất: 3.33.23) |
| Soạn mã | Zed | `dev.zed.Zed` | tự vẽ bằng Metal (GPUI, Rust), vỏ AppKit | đã đo, mục 5.11 và 5.13 (lúc đo gần nhất: 1.33.0 ngày 21/12/2026) |
| Soạn mã | Sublime Text | `com.sublimetext.4` | tự vẽ, vỏ AppKit | đã đo, mục 5.7 (lúc đo: Build 4215) |
| Soạn mã | JetBrains IDE | `com.jetbrains.WebStorm`; khác: `com.jetbrains.intellij`, `com.jetbrains.intellij.ce`, `com.jetbrains.pycharm`, `com.jetbrains.goland`, `com.google.android.studio` | Java (JetBrains Runtime); terminal Reworked dựng trên trình giả lập Ghostty VT | WebStorm đã đo, mục 5.9 (lúc đo gần nhất: 2026.3.2 ngày 21/12/2026) |
| Soạn mã | Xcode | `com.apple.dt.Xcode` | AppKit, trình soạn mã riêng | đã đo trên tệp văn bản và tệp Swift có gợi ý hoàn thành mã, mục 5.11 (lúc đo: 27.2) |
| Trợ lý AI | Antigravity | `com.google.antigravity` | Electron; bản 2.x là app agent, chỉ có ô nhắn tin | đã đo, mục 5.11 (lúc đo gần nhất: 2.42.0 ngày 21/12/2026) |
| Terminal | Terminal | `com.apple.Terminal` | AppKit, chờ shell in lại chữ | đã đo, mục 5.5 (lúc đo gần nhất: 2.15 ngày 13/12/2026) |
| Terminal | iTerm2 | `com.googlecode.iterm2` | AppKit (suy luận) | chưa đo |
| Terminal | Warp | `dev.warp.Warp-Stable` | tự vẽ bằng Metal, Rust (suy luận) | đã đo, mục 5.14 (lúc đo: 0.2026.12.16 ngày 21/12/2026) |
| Terminal | Ghostty | `com.mitchellh.ghostty` | AppKit + SwiftUI, vẽ bằng Metal | đã đo, mục 5.6 (lúc đo: 1.4.0) |
| Chat | Zalo | `com.vng.zalo` | Electron | đã đo, mục 5.12 |
| Chat | Messenger | web (`messenger.com`, `facebook.com`) | trình duyệt | đã đo ô soạn tin của `messenger.com` và ô soạn bài viết của `facebook.com` trong Chrome và Safari, mục 5.12. Meta ngừng app Messenger cho Mac từ 15/12/2025 ([TechCrunch](https://techcrunch.com/2025/10/16/meta-to-shut-down-messenger-desktop-apps-for-mac-and-windows/), [AppleInsider](https://appleinsider.com/articles/25/12/15/facebook-messenger-for-macos-departs-the-desktop)) |
| Chat | Telegram | `ru.keepcoder.Telegram` | AppKit, Swift ("Telegram for macOS") | đã đo, mục 5.8 (lúc đo: 13.1.0) |
| Chat | Telegram Desktop | `org.telegram.desktop` | Qt (suy luận) | chưa đo; đại diện nhóm Qt |
| Chat | Discord | `com.hnc.Discord` | Electron | đã đo, mục 5.12 (lúc đo: 0.0.425) |
| Chat | Slack | `com.tinyspeck.slackmacgap` | Electron (suy luận) | chưa đo |
| Chat | Microsoft Teams | `com.microsoft.teams2` (bản cũ `com.microsoft.teams`) | web view (suy luận) | chưa đo |
| Văn phòng | Word | `com.microsoft.Word` | vỏ AppKit, bộ soạn chữ riêng (suy luận) | chưa đo |
| Văn phòng | Excel | `com.microsoft.Excel` | như Word (suy luận) | chưa đo; ô bảng tính có chế độ sửa riêng |
| Văn phòng | PowerPoint | `com.microsoft.Powerpoint` | như Word (suy luận) | chưa đo |
| Văn phòng | Pages | `com.apple.Pages` (bản Creator Studio); bản iWork cũ: `com.apple.iWork.Pages` | AppKit, bộ soạn chữ riêng của iWork | chưa đo; quy tắc phải ghi cả hai ID |
| Văn phòng | Numbers | `com.apple.Numbers` (bản Creator Studio); bản iWork cũ: `com.apple.iWork.Numbers` | như Pages | chưa đo; ô bảng tính |
| Văn phòng | Keynote | `com.apple.Keynote` (bản Creator Studio); bản iWork cũ: `com.apple.iWork.Keynote` | như Pages | chưa đo |
| Văn phòng | Google Docs | web | trình duyệt; vẽ bằng canvas từ 2021 ([Google Workspace Updates](https://workspaceupdates.googleblog.com/2021/05/Google-Docs-Canvas-Based-Rendering-Update.html)), chữ nhập qua một ô ẩn (suy luận) | đã đo, mục 5.10: sai (lúc đo: Chrome 157.0.8103.79) |
| Văn phòng | Word trên web | web | trình duyệt | đã đo, mục 5.10: đúng (lúc đo gần nhất: Chrome 157.0.8103.79 ngày 26/11/2026) |
| Văn phòng | Google Sheets | web | trình duyệt | chưa đo |
| Văn phòng | Notion | `notion.id` | Electron, trình soạn khối riêng | đã đo, mục 5.11 (lúc đo gần nhất: 7.48.0 ngày 21/12/2026) |
| Văn phòng | Obsidian | `md.obsidian` | Electron, trình soạn thảo CodeMirror | đã đo, mục 5.11 (lúc đo gần nhất: 1.15.1 ngày 21/12/2026) |
| Apple | Ghi chú (Notes) | `com.apple.Notes` | AppKit | đã đo, mục 5.8 (lúc đo gần nhất: 4.13 ngày 21/12/2026) |
| Apple | TextEdit | `com.apple.TextEdit` | AppKit (`NSTextView`) | đã đo, đầu mục 5 (bộ hồi quy; lúc đo: 1.21 ngày 21/12/2026) |
| Apple | Mail | `com.apple.mail` | AppKit; khung soạn thư dùng WebKit (suy luận) | đã đo, mục 5.8 (lúc đo: 16.0) |
| Apple | Tin nhắn (Messages) | `com.apple.MobileSMS` | Mac Catalyst | chưa đo |
| Apple | Spotlight | `com.apple.Spotlight` | giao diện hệ thống | chưa đo; ô tìm có gợi ý tự hoàn thành |
| Apple | Finder (đổi tên tệp) | `com.apple.finder` | AppKit | chưa đo |
| Khác | Figma | `com.figma.Desktop` | Electron, nội dung vẽ bằng canvas | chưa đo |
| Khác | Raycast | `com.raycast.macos` | AppKit (suy luận) | chưa đo; ô tìm có gợi ý |
| Khác | Alfred | `com.runningwithcrayons.Alfred` | AppKit (suy luận) | chưa đo; ô tìm có gợi ý |

Bundle ID mà bộ gõ thật sự nhận có thể khác cột trên, ví dụ khi ô gõ thuộc một tiến trình con của trình duyệt. Khi thử, đọc ID từ `scripts/perf/perf-report.sh` (mục 4.4) và sửa cột nếu khác.

## 4. Cách thử

### 4.1 Chuẩn bị

1. Thoát các bộ gõ tiếng Việt khác đang chạy (OpenKey, EVKey, GoTiengViet…), kể cả các bộ gõ trong Mục đăng nhập.
2. Đo độ đúng bằng bản Release (`scripts/dev/install-app.sh`), vì người dùng gõ bằng bản đó (mục 4.2). Khi cần nhật ký từng phím để chẩn đoán hay đo thời gian (mục 4.4), cài bản Debug bằng `scripts/dev/install-app.sh --debug`, vì chỉ bản Debug có nhật ký đó (D8 (Không telemetry)). Thử xong, bộ gõ giữ bản mà lượt thử đã cài. Muốn về bản Release mới nhất của `main` thì chạy `scripts/dev/install-app.sh --main`.
3. Lần đầu trên một máy, mở Lynk Key trong `/Applications`, bấm "Bật Lynk" rồi bấm Allow (D37 (Cài bộ gõ)). Nếu không bật được thì theo đường lui của D37 là tự thêm Lynk Key bằng "+" trong danh sách nguồn đầu vào của System Settings. Nếu "+" không có Lynk Key thì đăng xuất một lần ([`InputMethodInstall.md`](research/InputMethodInstall.md) mục 1.3, 3.2).
4. Giữ U.S. (hoặc một nguồn tiếng Anh khác) trong danh sách nguồn, vì Lynk Key chỉ có nguồn tiếng Việt (D2 (Chuyển Việt/Anh)).
5. Nếu máy bật "Automatically switch to a document’s input source", mỗi ứng dụng nhớ nguồn riêng, còn Chrome nhớ riêng cho từng tab (`scripts/research/input-source-memory/run.sh`, đo ngày 26/11/2026). Khi đó phải chọn lại Lynk Key sau khi chuyển sang ứng dụng hay tab cần thử.
6. Nếu bộ gõ không chạy, xem log bằng `/usr/bin/log stream --predicate 'process == "LynkKeyInputMethod"'`. Trong zsh, `log` là một lệnh có sẵn khác.
7. Chỉ gõ vào ô nháp, như tài liệu mới không lưu, Saved Messages của Telegram hay ô soạn tin không gửi. Không gửi tin và không lưu tệp khi chưa được phép.
8. Ghi lại ngày, commit của Lynk Key, phiên bản ứng dụng, phiên bản macOS và chế độ gạch chân của ứng dụng đó.

### 4.2 Gõ

- Phép thử của Lynk Key là chữ cuối cùng mà app thật giữ sau khi bản Release của Lynk Key gõ. Gửi phím thành công hay phím tổng hợp giống phím của bàn phím không phải là phép thử.
- `scripts/selftest/typing/regression.sh` chạy bộ ca hồi quy `scripts/selftest/typing/regression-cases.tsv` trên nhiều app, mỗi ô một lần gọi `run.sh`. Bộ ca gồm gõ liền, đổi dấu, ⌫ và ⌥⌫, Return, hoàn tác rồi làm lại, hoàn tác rồi gõ tiếp, thêm dấu cho từ đã gõ sau ⌫ và sau mũi tên, chọn một từ hay chọn hết rồi gõ đè, chuyển app và chuyển nguồn bằng phím tắt của macOS. Script ghi môi trường vào thư mục bằng chứng, rồi in bảng app × ca. Tệp `environment.txt` của mỗi lượt ghi bản Lynk Key đã cài, cài đặt gõ, phiên bản macOS và phiên bản từng app. Mỗi ô gõ xong được ghi vào sổ của máy, và `--changed` chỉ gõ lại ô có khoá đổi ([`CONTRIBUTING.md`](../../CONTRIBUTING.md) đoạn "Chỉ gõ lại ô đã đổi").
- Mỗi kết quả ghi theo mức bằng chứng của nó. Các mức là test đơn vị đạt, phím tổng hợp đạt (`check-key-sender.sh`), tích hợp trên app thật đạt (`regression.sh`, `run.sh`), dưới tải đạt (`--busy`, `load/heavy.sh`) và chưa kiểm. Kết quả ở một mức không dùng để kết luận cho mức khác.
- Với ứng dụng có trong `scripts/selftest/typing/run.sh`, script tự gõ. Đầu script ghi các ứng dụng script hỗ trợ, câu mẫu và đáp án, các tuỳ chọn (`--delay`, `--keys`, `--underline`, `--source`, `--busy`…), cách mở và đọc chữ cùng các quyền cần cấp. Script chiếm màn hình, nên chỉ chạy khi người bảo trì đã đồng ý trong chat (CLAUDE.md, mục "Điều phối").
- Với trình duyệt, script chỉ gõ khi ô của trang có focus. Mọi số đo trình duyệt vì vậy là gõ vào ô của trang.
- Bộ hồi quy gõ ở 80 ± 30 ms, nhịp của người gõ nhanh. Một phiên gõ tay tiếng Việt ngày 02/12/2026 trên máy M1 Pro cho 601 khoảng cách giữa hai phím (bỏ các khoảng trên 1 giây), với p10 là 77 ms, p25 là 117 ms và trung vị là 163 ms. Nhịp 120 ms mà một số lượt dưới đây dùng vì vậy vẫn nhanh hơn nhịp gõ thường. Các nhịp từ 30 tới 1 ms dùng để tìm ngưỡng phím dồn, còn `--busy` dựng trang bận.
- Từ ngày 12/12/2026, mọi phím và phím tắt trong lượt gõ thử đi qua `KeySender.swift` bằng CGEvent, kể cả ⌘A, ⌘Z, ⌥⌫, Esc, ⌘⇥ chuyển app và phím tắt chuyển nguồn. Mỗi phím có phím bổ trợ là một lần nhấn riêng: phím bổ trợ xuống, phím xuống, phím lên, rồi phím bổ trợ lên theo thứ tự ngược lại. Thứ tự này theo mô tả của Apple cho `CGEventCreateKeyboardEvent`. Cú bấm chuột trong lượt gõ đi qua `Pointer.swift`. AppleScript và Accessibility chỉ còn dùng để dựng cảnh (mở app, mở cửa sổ, đặt focus) và đọc trạng thái.
- Ô có chữ đọc lại chỉ khác đáp án ở những từ macOS tự đổi sau khi bộ gõ gõ xong tính là đạt, kèm ghi chú, và `regression.sh` đếm riêng các ô này (`pass_system_correction`). Tự đổi gồm viết hoa chữ đầu câu và sửa chính tả tự động. `scripts/selftest/typing/SystemCorrection.swift` hỏi `NSSpellChecker` xem macOS có sửa đúng từ của đáp án thành từ đã đọc lại không. Từ đúng mà macOS để yên không có bản sửa nào, nên một từ Lynk Key gõ sai vẫn là ô sai (`scripts/tests/system-correction-tests.sh`).
- Khi có `--out`, script ghi khoảng cách lúc gửi vào `<app>.sent`. `scripts/selftest/typing/check-key-sender.sh` ghi lại các sự kiện `KeySender` gửi mà không để chúng tới app nào, rồi kiểm thứ tự, cờ phím bổ trợ, mốc giờ và nhịp.
- Phím gửi bằng CGEvent khác phím của bàn phím ở vài chỗ đã biết (đầu `KeySender.swift`). Không phép thử nào cần so hai loại phím. `scripts/selftest/typing/record-keyboard.sh` là công cụ nghiên cứu tuỳ chọn, dùng khi một lỗi chỉ gặp lúc gõ tay.
- CGEvent gửi được nhịp nhanh nhất là 1 ms. Khi gửi không nghỉ (`--delay 0`), chỉ hai phím đầu tới bộ gõ ở Safari, Chrome, VS Code và Terminal, với cả Lynk Key lẫn Telex của Apple (02/12/2026, máy M1 Pro). Vì vậy script báo lỗi khi gặp `--delay 0`.
- Số đo trước ngày 12/12/2026 dùng một trong hai cách gửi khác, nên không so thẳng với số đo từ ngày đó. Trước ngày 02/12/2026, mọi phím đi qua System Events. Cách này cộng thêm khoảng 20 ms vào mỗi khoảng nghỉ: ở Safari, nhịp ghi 30, 50 và 100 ms có khoảng cách thật trung bình 50,0, 70,5 và 120,9 ms (02/12/2026, máy M3 Max), còn ở Terminal, nhịp ghi 1 và 5 ms có khoảng cách thật trung bình khoảng 23 ms (01/12/2026, máy M3 Max). Từ ngày 02/12 tới 12/12/2026, phím chữ đi bằng CGEvent nhưng chưa mang cờ phím bổ trợ.
- Đối chứng là Telex của Apple trong cùng điều kiện (`--source`), theo [`scripts/CLAUDE.md`](../../scripts/CLAUDE.md) mục "Đo độ đúng khi gõ".
- Với ứng dụng khác, gõ tay ở tốc độ bình thường rồi gõ nhanh hết sức. Cách thử ghi rõ ở mục 5.

### 4.3 Những gì cần kiểm tra

| Kiểm tra | Cách làm | Mong đợi |
|---|---|---|
| Chữ đúng | So từng ký tự với đáp án. | Chữ khớp hoàn toàn. |
| Gạch chân, nhảy chữ | Nhìn trong lúc gõ. | Ở chế độ thường không có gạch chân; chữ không lặp, không mất, không đảo và con trỏ không nhảy. |
| Backspace (D32 (Backspace)) | Gõ `hoaf` rồi ⌫. | "hoà" rồi "ho". |
| Click reset (D4 (Từ nước ngoài), D11) | Gõ `tooi`, click sau dấu cách hoặc ở đầu dòng, rồi gõ `s`. | Chỉ thêm "s" ở chỗ mới. Nếu click ngay sau một chữ thì D20 có thể đặt dấu vào chữ đó. |
| Mũi tên reset (D4 × D20) | Gõ `tooi`, bấm ←, nghỉ một nhịp, rồi gõ `s`. | Khi D20 bật: "tối" (dấu vào chữ trước con trỏ, "i" giữ nguyên). Khi D20 tắt: "tôsi". |
| Thêm dấu cho từ đã gõ (D20) | Gõ `hoc`, dấu cách, ⌫, rồi `j`. | "học", ở mọi nhịp gõ; ở ứng dụng gạch chân thì ra "hocj". |
| Tự sửa chính tả (D4) | Gõ một câu tiếng Việt rồi `Sunrise carr␣`. | "car". Nếu thành "cả" thì đó là macOS sửa, không phải Lynk Key, vì Telex của Apple cũng bị (mục 6.1). |

### 4.4 Số đo

- Chạy `scripts/perf/perf-report.sh --last 5m --app <tên app hoặc một phần bundle ID>` ngay sau khi gõ; `typing/run.sh` tự in báo cáo này. Đầu script ghi các cột, cách bật nhật ký từng phím (`LynkKeyPerfLog`) và cách tắt nó sau khi đo.
- Ghi lại `selectedRange` p50 / p99 µs, `count_mismatch` (vị trí khác dự đoán) và `count_unsupported` (ứng dụng trả `NSNotFound`).
- Nếu `event_client-changed` tăng theo từng phím hay `event_client-not-text-input` khác 0 thì báo lại ngay.
- Nhật ký của bản Debug không gọi thêm vào app, nên số đo chỉ gồm các lời gọi phím vốn có. Bản Release không ghi gì theo từng phím (D8), nên số đo lấy từ bản Debug. Muốn p99 đáng tin thì gõ thêm vài trăm phím có dấu.

## 5. Số đo theo ứng dụng

Các ý dưới đây không ghi giờ đo. Bản Debug dựng từ thay đổi chưa commit ghi là "bản Debug của bản sửa" hay "bản Debug có …". Số µs là `selectedRange` p50 / p99 ở 30 ms, với phím có thay chữ, trên bản Debug.

### Bài đo chung cho nhiều ứng dụng

**Thang nhịp ngày 13/12/2026.** Trên máy M3 Max, macOS 27.2.1, với cách gửi phím hiện nay, script gõ câu thử khi máy rảnh ở 30, 20, 10, 5, 2 và 1 ms. Bảng có hai nhóm lượt đo cùng ngày. Nhóm thứ nhất dùng bản Debug của `9c3553a`, ba lượt mỗi nhịp. Nhóm thứ hai đo ba bản, mỗi bản ba lượt mỗi nhịp: bản Release `5e4b222`, bản Debug tắt log và bản Debug bật log.

| Ứng dụng | Bản Debug `9c3553a` | Ba bản: Release, Debug tắt log, Debug bật log |
|---|---|---|
| Safari 27.2 | đúng 18/18 ở 30–1 ms | đúng mọi lượt ở 30–1 ms |
| Chrome 158.0.8127.109 | đúng 15/15 ở 30–2 ms; 1 ms ở mục 5.2 | đúng mọi lượt ở 30–2 ms; 1 ms ở mục 5.2 |
| VS Code 1.150.0 | đúng 18/18 ở 30–1 ms | đúng mọi lượt ở 30–1 ms |
| Terminal 2.15 | đúng 3/3 ở 30 và 20 ms, 0/3 ở 10 ms | đúng 9/9 ở 30 ms, 8/9 ở 20 ms, 0/9 ở mỗi nhịp 10, 5, 2 và 1 ms |

**Bài tải nặng.** `scripts/selftest/load/heavy.sh` là bài đo của D42 (Ngưỡng hiệu năng) trước mỗi bản phát hành. Bài này gõ vào Safari, Chrome và VS Code khi cả máy chịu tải, ở 50 ms giữa hai phím. Lượt gần nhất chạy ngày 21/12/2026 trên máy M3 Max, macOS 27.3, với bản Debug của `3660d27`: 14 ô đạt, không ô nào sai, tải trung bình 1 phút lên tới 73,2. Thời gian thay chữ có p50 cao nhất 1,48 ms ở Safari lúc rảnh và p99 cao nhất 4,08 ms ở VS Code lúc rảnh. Bộ nhớ bộ gõ cao nhất là 37 MB. Mọi số đều trong ngưỡng D42. Ô Safari vừa mở có thể sai ở bài này, với cả Telex của Apple (mục 5.1, đoạn "Safari vừa mở").

Ở các nhịp nhanh hơn, Lynk Key cũng đúng mọi ô dưới tải. Ngày 13/12/2026, bản Debug của `9c3553a` đúng 14/14 ô ở mỗi nhịp 20, 10, 5, 2 và 1 ms. Cùng ngày, bản Debug bật log chẩn đoán đúng mọi ô ở 30–1 ms, gồm 36 ô trong pha tải. Riêng ở 1 ms, Telex của Apple trong Safari dưới tải ra chữ khác chữ của chính nó lúc rảnh: dấu phẩy sau "không" dời xuống cuối câu. Theo D42 (Ngưỡng hiệu năng), lượt 1 ms đó vì vậy không hợp lệ, và kết quả dưới tải của Lynk Key chỉ có đối chứng hợp lệ ở 30–2 ms. Mọi số đo dưới tải ở các nhịp này là của bản Debug, vì `heavy.sh` cần số đo theo phím, nên chưa có số đo dưới tải của bản Release. Câu của bài không có ⌫ hay phím di chuyển, nên không phím nào phải chờ.



**Bộ hồi quy ngày 21/12/2026.** `regression.sh --all --changed` (mục 4.2) chạy trên máy M3 Max, macOS 27.3, với bản Release của `0e44da0`, chế độ Telex, nhịp 80 ± 30 ms, một lượt mỗi ô; mã sản phẩm đã đổi từ lượt trước nên mọi ô đều gõ lại. Bài có 13 ca trên TextEdit 1.21, Safari 27.3, Chrome 159.0.8154.112, trang thử TipTap trong Chrome, VS Code 1.151.1, WebStorm 2026.3.2, Zed 1.33.0, Notes 4.13 và Obsidian 1.15.1. Kết quả: 98 ô đạt, 1 ô sai, 18 ô bỏ qua theo cột app của ca. Ô sai là `undo-redo` ở Notes ("Hôm nay trời đ quá "), lỗi đã ghi ở mục 5.8. Hai ô `source-switch` ở TextEdit và Notes đạt kèm ghi chú macOS tự đổi "coffee" thành "Coffee" (ý dưới). Lượt chạy mất 18 phút 59 giây.

- Ở TextEdit và Notes, "coffee" gõ bằng U.S. giữa câu tiếng Việt có lượt thành "Coffee". Đây là sửa chính tả tự động của macOS: bộ kiểm chính tả coi câu là tiếng Việt, đánh dấu "coffee" là sai và gợi ý "Coffee", rồi dấu cách nhận gợi ý đó. Ngày 18/12/2026, `NSSpellChecker` nhận câu "Tôi thích coffee " là tiếng Việt và đánh dấu "coffee" là sai chính tả, còn với "I like coffee " gợi ý đầu cho "coffee" là "Coffee". Gợi ý chỉ kịp hiện khi bộ kiểm chạy xong trước dấu cách, nên lỗi lúc có lúc không: chạy riêng ô này ở TextEdit ra "Coffee" 1/60 lượt. Lúc đó nguồn là U.S. Log của Lynk Key không có phím nào trong khoảng đó, tức Lynk Key không xử lý phím nào. Ca này cùng loại với "đi" thành "dì" ở mục 6.1. Người dùng tránh bằng cách nhấn Esc hay bấm × trên gợi ý trước dấu cách. Bộ hồi quy tính ô đó là đạt, kèm ghi chú (mục 4.2).

**Phím tắt ⌘ rồi gõ tiếp, ngày 20/12/2026.** Các ca `select-all` (`Hoom nay trowif ddepj{cmd+a}Chucs muwngf `), `select-all-mid-word` (`Banj thaatj gioi{cmd+a}Chucs muwngf `), `undo-redo`, `undo-type` và `undo-type-run` của `regression.sh` chạy trên máy M3 Max, chế độ Telex. Lynk Key có cách giữ chữ tới bản sao ⌘ (D11 ý "Bản sao phím bổ trợ").

- Ở TextEdit, Notes, Safari và VS Code (tệp), năm ca đúng ở 80 ± 30, 30 và 10 ms (bản Release `7429492`, macOS 27.2.1, một lượt mỗi nhịp), trừ `undo-redo` ở Notes, là cách Notes làm lại chữ (mục 5.8). TextEdit đúng lại 6/6 ô `select-all` và `undo-redo` ở 80 ± 30 và 10 ms với bản Debug `21ea67e` (macOS 27.3).
- Ở TextEdit và Notes, ⌘A là phím tắt của menu nên bộ gõ không thấy nó. Lynk Key chỉ ra đúng vì dựng lại từ trong loạt phím dồn khi câu trả lời được chứng minh là mới (D11, ý "Dựng lại khi lệch"); nếu không, bộ đệm còn từ cuối của câu cũ và chữ ra "Chucs mừng".
- Ở Chrome 159.0.8154.112 khi trang rảnh, `select-all`, `select-all-mid-word` và `undo-redo` đúng 12/12 ô ở 80 ± 30 và 10 ms (bản Debug `21ea67e`, macOS 27.3, hai lượt mỗi ô). Ca `undo-redo` ở 10 ms sai 6/6 lượt ở bản `9faad69` ("Hôm nay trời đẹpáqua"), và chưa tái hiện sau 4 lượt ở 10 ms (bản `3b5d408` và `21ea67e`). Khi trang bận, kết quả ở mục 5.2.
- Ở Safari, WebStorm, Terminal, VS Code (tệp) và Cursor, `select-all` đúng 1/1 mỗi app (bản Debug `21ea67e`). Chrome, VS Code và Cursor đưa bộ gõ bản sao của mỗi sự kiện phím bổ trợ, nên cách giữ chữ chạy ở ba app này. Safari, WebStorm, Terminal và TextEdit không gửi bản sao, nên Lynk Key không giữ chữ ở đó.
- Ở Chrome, lần hỏi `selectedRange` khi nhả ⌘ (D11, ý "Sau phím tắt") còn ở 1/12 ô khi trang rảnh, sau phím tắt mà bộ gõ đã thấy; lần hỏi đó trả đúng vị trí đang theo dõi và không làm sai ô nào. Bản sao ⌘ nhả không tới lần hỏi này.
- Ở Chrome và VS Code, Telex của Apple ra "Hôm nay trời đẹpChúc mừng" ở `select-all`: ⌘A không có tác dụng khi ô có chữ đánh dấu ([`ChromeShortcutOrder.md`](research/ChromeShortcutOrder.md) mục 1.5).
- Câu "Ddiaj chir address ⌫⌫⌫⌫⌫⌫⌫e⌫ddress nayf " gõ vào TextEdit bằng `run.sh` ra đúng ở 80 ms và ở 10 ms (bản Release `ba63c5e`).

Cơ chế ở Chrome, đọc từ mã nguồn Chromium: Blink không gán ⌘A, ⌘Z, ⌘⇧Z, nên trình duyệt chỉ gửi lệnh SelectAll, Undo hay Redo cho trang khi trang đã trả phím tắt về, và chữ bộ gõ chèn trước lúc đó tới trang trước lệnh. Bản sao ⌘ nhả tới bộ gõ sau lúc lệnh đã gửi, nên Lynk Key giữ chữ tới bản sao đó ([`ChromeShortcutOrder.md`](research/ChromeShortcutOrder.md) mục 1 và 4; các cách sửa đã đo và bị loại ở mục 3 của tài liệu đó).

Khi trang bận (`--busy 300:1000`), các lỗi của Safari và Chrome ghi ở mục 5.1 và 5.2.

### 5.1 Safari

Safari gõ đúng khi trang rảnh, ở mọi nhịp từ 30 ms xuống 1 ms (Safari 27.2) và ở mọi ca của bộ hồi quy (Safari 27.3; đầu mục 5). Khi trang bận, Safari gõ đúng ở nhịp người gõ nhanh, ở 10 ms và ở ca ⌫ rồi phím dấu. Khi trang bận, ca mũi tên rồi thêm dấu cũng đúng, vì Lynk Key chờ tới khi trang áp cả loạt phím ← (đoạn "Bộ hồi quy khi trang bận"). Ngay sau khi Safari mở, hai phím đầu có thể tới trang ngược thứ tự, nhưng Telex của Apple cũng gặp ca này. Gạch chân đúng. Safari không có nhãn "Đề xuất".

WebKit giữ các phím đi thẳng trong hàng, còn lần thay của bộ gõ tới trang trước các phím đó; vì vậy Lynk Key tự chèn ký tự (N3). Cơ chế và các hướng đã xét nằm ở [`LateAnswerFixes.md`](research/LateAnswerFixes.md) mục 5. Lý do Lynk Key tự chèn cho mọi app, để ⌫ đi thẳng và chờ ⌫ chưa áp nằm ở N3 (ý 2 và đoạn "Vì sao Lynk Key tự chèn ký tự").

#### Trang rảnh

- Lệnh đo là `scripts/selftest/typing/run.sh` với chuỗi `edit` hoặc `std` lấy từ `scripts/selftest/load/run.sh --text edit|std --print keys|expect`. "Trang bận, nhịp người gõ nhanh" là `--busy 300:1000 --delay 40 --jitter 20 --word-pause 150`, còn "trang bận 10 ms" là `--busy 300:1000 --delay 10`.
- `selectedRange` của Safari là 622 / 1.057 µs. `mismatch` là 0.
- Thang nhịp ngày 13/12/2026 nằm ở đầu mục 5.
- Gạch chân khi gửi cả chuỗi `std` một lần (`--underline`) đúng 2/2 và dấu cách không dời chỗ. Lượt này đo ngày 22/11/2026 trên máy M3 Max, macOS 27.2.x, Safari 27.2, với bản Debug có thay đổi tự chèn.

#### Safari vừa mở

- Đo ngày 06/12/2026 trên máy M3 Max, macOS 27.2.1, Safari 27.2, bản Debug của `0c44efd`. Mỗi lượt thoát Safari rồi mở lại, rồi gõ "Chieeuf nay anh " bằng `--cgevent` ở 50 ms.
  - Qua `scripts/selftest/typing/run.sh`, Lynk Key hỏng 1/4 lượt có kết quả và ra "hCieeuf".
  - Trên trang ghi sự kiện của ô (`scripts/research/safari-first-keys/run.sh`), Lynk Key hỏng 3/12. Ở cả ba lượt, trang nhận chữ "h" trước chữ "C". Con trỏ không lùi. Bản Release `b712a57` qua cùng script hỏng 1/3.
  - Telex của Apple qua `typing/run.sh --source com.apple.inputmethod.VietnameseIM.VietnameseTelex` hỏng 2/12, cũng ra "hCieeuf".
- Ở mọi lượt hỏng của Lynk Key, hai phím đầu tới bộ gõ cách nhau dưới 1 ms (0,12–0,95 ms), vì phím đầu bị giữ lại. Ở mọi lượt đạt, khoảng cách đó từ 5 ms trở lên. Bài tải nặng của D42 ngày 06/12/2026 cũng gặp ca này một lần, ở ô Safari đầu tiên. Lượt chạy lại khi Safari đã mở sẵn đúng ở mọi ô.
- Khi Safari đã chạy sẵn, phím dồn dưới 1 ms không đảo thứ tự: từ đầu đúng 6/6 lượt ở 1 ms cùng ngày. Cơ chế và lần đọc mã WebKit nằm ở [`LateAnswerFixes.md`](research/LateAnswerFixes.md) mục 5.5.

#### Trang bận và ⌫

Khi trang bận, ⌫ rồi phím dấu gõ đúng ở Safari. Theo D32 (Backspace), ⌫ xoá chữ cùng mọi dấu trên chữ đó và luôn đi thẳng tới app. Phím đến ngay sau ⌫ chờ ⌫ áp, với hạn 20 ms (N3, ý "Ngoại lệ sau ⌫ chưa áp" và đoạn "Vì sao ngoại lệ sau ⌫ chưa áp"; hằng số nằm trong `InPlaceComposer`).

- Luật ⌫ của D32 đo ngày 30/11/2026 trên máy M3 Max, macOS 27.2.1, với bản Debug dựng từ `e6518d8` kèm luật đó. Ô `hoaf⌫ ` (`--keys "hoaf⌫ " --expect "ho "`, 30 ms) ra "ho" ở cả Safari và Chrome. Chuỗi `edit` khi trang bận, nhịp người gõ nhanh, đúng 3/3 ở Safari và 3/3 ở Chrome. Đoạn sáu lần sửa bằng ⌫ ([`CompetitorComparison.md`](research/CompetitorComparison.md) mục 4.2) ra đúng chữ của luật ở cả hai app, 1/1 mỗi app.
- Chờ ⌫ chưa áp đo ngày 22/11/2026 trên máy M3 Max, với bản Debug có phần chờ. Lệnh như ở đoạn "Trang rảnh", thêm `--out <dir>`. Thời gian chờ đọc từ các trường `bksp`, `bksp_asks` và `bksp_wait_ns` trong log perf của bản Debug.
  - Ở Safari, lần hỏi `selectedRange` đầu tiên bị chặn tới khi trang rảnh (`sel_ns` khoảng 195 ms ở phím đầu khi trang bận). Sau đó ⌫ áp trong khoảng 3 ms. Cả 5 lần chờ ở Safari đều thấy ⌫ áp, mỗi lần 3 ms.
  - Ô trang bận 10 ms, "khoong⌫g", đúng 3/3, với 3 lần chờ đều áp. Nếu không chờ, ô này sai: bản Release cùng commit, không có phần chờ, ra "khôngg kó" hay "khôngg khó" ở 2/3 lượt cùng ngày.
  - Ô trang bận, nhịp người gõ nhanh, đúng 3/3 và không lần chờ nào bật.
  - Ở Chrome, mỗi lần chờ hết hạn sau 21–22 ms và chữ không đổi. Câu trả lời của Chrome không đổi trong lúc bộ gõ chờ, vì bộ đệm của Chrome không cập nhật khi bộ gõ đang chặn. Hạn dài hơn không giúp: với hạn 0,3 s, mọi lần chờ ở Chrome hết hạn sau 402–414 ms, và các phím dồn lại sau lúc đứng làm sai chữ ở từ khác.
- Câu `edit` có "Hoc ⌫j" khi trang bận 10 ms đúng 2/2 (23/11/2026, máy M1 Pro, macOS 27.2.1, Safari 27.2, bản Release của bản sửa "Hocj").

#### Bộ hồi quy khi trang bận

- Ngày 13/12/2026, bộ hồi quy chạy khi trang bận trên máy M3 Max, macOS 27.2.1, Safari 27.2 (`regression.sh --all --busy 300:1000`, 80 ± 30 ms). Với một lượt mỗi ô, bản Release `5c52b8b` đúng 11/11 ca. Với ba lượt mỗi ô cùng ngày, hai ca có lượt sai, ghi ở hai ý dưới.
- Ca `arrow-edit` (`Tooi yeeu Ha Nooij←←←←f`) đúng 5/5 lượt khi trang bận và 1/1 khi trang rảnh. Đo ngày 20/12/2026 trên máy M3 Max, macOS 27.3, Telex, bản Debug của `c0cf1df`, Safari 27.3 (`regression.sh --cases arrow-edit --apps safari --busy 300:1000 --runs 5`). Hàng phím của WebKit gửi trang mỗi lần một phím, nên câu trả lời đầu sau loạt ← có thể chỉ có vài phím đầu của loạt. Lynk Key chờ tới khi câu trả lời là vị trí cuối loạt (N3, ý "Ngoại lệ sau phím di chuyển chưa áp"); ở mỗi lượt, phím `f` chờ một lần, từ 2,4 đến 6,5 ms. Đối chứng là bản Debug của `ac5f876`, chỉ chờ sau đúng một phím di chuyển: cùng ô sai 2/3 lượt ("Tôi yêu Haf Nội", "Tôi yêu Ha Nồi"), với câu trả lời đầu của `f` là 13 hay 12 thay vì 10.
- Ca `undo-type` (`Hoom nay ddepj{cmd+z} quas `) có lượt ra "Hôm nay  quá ", vì ⌘Z của Safari khi trang bận xoá cả "đẹp" thay vì chỉ phần vừa thay. Ở mọi lượt, Lynk Key thay đúng vị trí Safari trả. Neo sau phím tắt không đổi tần suất: trong 15 cặp lượt xen kẽ, bản Debug `cb9ad63` ra như vậy 3 lần, còn bản Debug có neo ra 4 lần.

### 5.2 Chrome, Edge, Firefox, Brave, Vivaldi, Zen

Chrome gõ đúng ở phần lớn ô đã đo, khi trang rảnh lẫn khi trang bận, kể cả trong trình soạn thảo TipTap. Còn hai lỗi. Ở 1 ms khi trang rảnh, bản Release có lượt thay nhầm chữ ở đầu câu. Khi trang bận 600:1000 trở lên, ca ⌘A rồi gõ đè có lượt sai ở từ đang gõ hay từ sau nó. Cả hai chỉ gặp ở điều kiện dựng ra và là lỗi mức 3 của D13 (mục 6.11). Edge, Firefox, Brave, Vivaldi và Zen gõ đúng ở mọi ô đã đo. Không trình duyệt nào mang nhãn "Đề xuất".

Cơ chế Chrome trả lời chậm, phép chứng minh app chậm và các bản sửa nằm ở [`LateAnswerFixes.md`](research/LateAnswerFixes.md) mục 1 và 3. [`Architecture.md`](Architecture.md) mục "App trả lời chậm" cũng tả cơ chế đó.

#### Chrome khi trang rảnh

- Gạch chân ở 0 ms đúng ở Chrome, Edge và Firefox.
- `selectedRange` của Chrome là 415 / 694, của Edge là 369 / 6.828 và của Firefox là 265 / 1.174 µs.
- Thang nhịp ngày 13/12/2026 nằm ở đầu mục 5. Ở 1 ms, Chrome chưa đúng ổn định. Bản Debug `9c3553a` đúng 2/3. Ở nhóm 10 lượt mỗi bản cùng ngày, bản Release `5e4b222` sai 2/10, bản Debug tắt log sai 0/10 và bản Debug bật log sai 0/10. Số lượt này chưa đủ để nói các bản khác nhau. Lượt sai thay nhầm chữ ở đầu câu, cùng dạng với lượt sai đã chẩn đoán ở [`ChromeStaleAnswerPastEditLimit.md`](research/ChromeStaleAnswerPastEditLimit.md). Cơ chế chưa kiểm trên các lượt sai này, vì không lượt nào có log.
- Ca mũi tên rồi thêm dấu (`arrow-edit` của bộ hồi quy) đúng khi trang rảnh (21/12/2026, đầu mục 5).
- Chữ ngay sau Return trong TipTap (ca `return` của bộ hồi quy, `Hoom nay vui lawms↩Chucs muwngf `) ra "Hôm nay vui lắm", xuống dòng, rồi "Chúc mừng " (21/12/2026, đầu mục 5).

#### Chrome khi trang bận

- Câu có "một" ở từ thứ ba của văn bản đo ngày 23/11/2026 trên máy M3 Max, Chrome 158.0.8127.37, với bản Debug lấy vị trí neo đầu tiên làm một mốc như câu trả lời đúng lúc ([`LateAnswerFixes.md`](research/LateAnswerFixes.md) mục 3.3). Khi trang bận, Chrome đúng 6/6 ở nhịp người gõ nhanh và 3/3 ở 10 ms. Nếu không có mốc đó, "một" ra "mọot". Telex của Apple trong cùng điều kiện ra đúng chữ của nó ("mêting", "Hocj"). Thời gian phím có thay chữ ở Chrome có p50 0,77 ms và p99 1,8 ms.
- Lần đọc của D20 sau ⌫ khi Chrome trả lời chậm đo ngày 23/11/2026 trên máy M1 Pro, macOS 27.2.1, Chrome 157.0.8103.79, với tải trung bình 1 phút 10–35. Câu `edit` gõ ở 10 ms khi trang bận (`--busy 300:1000`). Bản Debug của bản sửa đúng 10/10. Bản Release trước bản sửa, chạy xen kẽ, đúng 1/4, và ba lượt sai đều ra "Hocj tiếng".
  - Ở 2 trong 10 lượt, lần đọc của D20 trả vị trí chậm 6 và 7 thao tác. Lynk Key chứng minh được các câu trả lời đó ở dạng bộ đệm Chromium và từ được gieo. Ở 8 lượt còn lại, vị trí trả trùng vị trí Lynk Key theo dõi.
- Câu `edit` có "Hoc ⌫j" đo ngày 23/11/2026 trên máy M1 Pro, macOS 27.2.1, với bản Release của bản sửa "Hocj", Chrome 157.0.8103.79, Edge 157.0.4341.60 và Firefox 160.0.1. Khi trang bận (`--busy 300:1000`), Chrome đúng 3/3 ở 10 ms, 2/2 ở 5 ms và 2/2 ở 10 ms khi máy thêm 8 tiến trình chiếm CPU. Edge đúng 2/2 ở 10 ms. Firefox đúng 3/3 ở 10 ms và 1/1 ở nhịp người gõ nhanh. Khi trang rảnh ở 10 ms, Firefox đúng 1/1. Ô `tiptap` 10 ms đúng 1/1.
- Câu `edit` khi trang bận 10 ms đúng 2/2 với Chrome 158.0.8127.88 (01/12/2026, máy M1 Pro, macOS 27.2.1, bản Debug có bản sửa cho câu trả lời là vùng thay còn chọn của [`MonacoInput.md`](research/MonacoInput.md) mục 6.7). Không lượt nào gặp câu trả lời là vùng thay còn chọn.
- Luật ⌫ của D32 và chuỗi `edit` khi trang bận, nhịp người gõ nhanh, đo ở Chrome ngày 30/11/2026 (mục 5.1, đoạn "Trang bận và ⌫"). Chờ ⌫ chưa áp của N3 hết hạn sau 21–22 ms ở Chrome và không đổi chữ (cùng đoạn).
- Ca ⌘A rồi gõ đè khi trang bận đo ngày 20/12/2026 trên máy M3 Max, macOS 27.3, Chrome 159.0.8154.112, 80 ± 30 ms, ba lượt mỗi ô (`regression.sh --cases select-all,select-all-mid-word,undo-redo --apps chrome --runs 3 --busy <độ bận>`). Bản Debug `21ea67e` và `42c7290` có cách giữ chữ tới bản sao ⌘; hai bản chỉ khác nhau ở cách nhận lần nhấn ⌘ của ⌘⇧Z. Đối chứng là bản Release `3b5d408`, chưa có cách giữ chữ, chạy xen ở cùng giờ.

  | Ca, độ bận | `3b5d408` | Bản giữ chữ |
  |---|---|---|
  | `select-all`, 900:1000 | 0/3: "cs mừng", " ưungf", "s mừng" | 0/6: "Chúc mưngf" năm lượt, "Chúư mùng" |
  | `select-all-mid-word`, 900:1000 | 0/3: "ưngf", "Chucs mừng", "húc mừng" | 5/6: lượt sai "Chucs mừng" |
  | `undo-redo`, 900:1000 | 3/3 | 6/6 |
  | `select-all`, 600:1000 | chưa đo | 2/3: lượt sai "Chucs mừng" |
  | `select-all`, 300:1000 | chưa đo | 3/3 |

  - Với cách giữ chữ, phần đầu từ sau ⌘A không còn mất: chữ gõ trong lúc trang chưa trả ⌘A được giữ rồi chèn sau lệnh. Từ còn sai vì sau phím tắt Lynk Key chỉ cho câu trả lời chậm tối đa hai thao tác so với vị trí neo (D11 ý "Sau phím tắt"), còn trang bận 900:1000 chậm tới bốn thao tác (`reject=limit` ở phím dấu bị bỏ). Lượt sai của `select-all-mid-word` và của `select-all` ở 600:1000 không có lần giữ nào, nên giới hạn đó không do cách giữ chữ.
  - Ở bản `3b5d408`, chữ mất là phần đầu từ ("C", "Ch", "Chu"): Chrome áp ⌘A sau khi đã chèn vài chữ gõ sau nó, rồi phím kế tiếp gõ đè vùng chọn ([`ChromeShortcutOrder.md`](research/ChromeShortcutOrder.md) mục 2).
  - Telex của Apple ra "Hôm nay trời đẹpChúc mừng": chữ cũ còn nguyên vì ⌘A không có tác dụng khi ô có chữ đánh dấu.
- Bộ hồi quy khi trang bận chạy ngày 13/12/2026 trên máy M3 Max, macOS 27.2.1, Chrome 158.0.8127.109 và Safari 27.2, với bản Release của `5c52b8b` (`regression.sh --all --busy 300:1000`). Kết quả của Safari nằm ở mục 5.1. Ca ⌘A rồi gõ đè ở Chrome đo lại ngày 20/12/2026 (ý trên).
  - Ca `undo-redo` (⌘Z, ⌘⇧Z, rồi gõ " quas") đúng 11/11 lượt với bản Debug có neo của D11 ý "Sau phím tắt": Lynk Key neo vị trí theo dõi tại câu trả lời ở dấu cách. Ở một lượt, Chrome trả 18 trong khi chữ thật dài 20, và phép chứng minh app chậm vẫn thay đúng chỗ. Nếu không neo, Lynk Key không theo dõi vị trí con trỏ sau ⌘Z ⌘⇧Z, nên câu trả lời 18 ở phím `s` làm Lynk Key thay "q" thành "á" ("Hôm nay trời đẹp qáa "; bản Release `5c52b8b` sai 1 trong 7 lượt).
  - Ca `undo-type` (⌘Z rồi gõ tiếp) đúng 11/11 lượt với bản có neo. Bản không neo có lượt ra "Hôm nay đẹpquá ", mất dấu cách (3 trong 12 lượt). Log không đủ để biết neo có liên quan tới chỗ khác nhau này hay không.

#### Edge, Firefox, Brave, Vivaldi và Zen

- Edge đúng ở 5 ms, 20 ms và 20 ms khi trang bận (28/11/2026, máy M3 Max, Edge 158.0.4370.45, bản phát hành 0.0.1 (7510)).
- Firefox 161.0 đo ngày 03/12/2026 trên máy M1 Pro, macOS 27.2.1, với bản Debug của `b845cb8`, ba lượt mỗi ô. Luật thử của [`UnseenEdits.md`](research/UnseenEdits.md) mục 3 tắt trong lượt này. Câu `std` ở 120 ms khi trang bận (`--busy 300:1000`) đúng 3/3. Cùng câu có ⌫ ở từ thứ hai đúng 3/3. Câu `std` khi trang rảnh ở 80 ± 30 ms, nghỉ 250 ms sau dấu cách, đúng 3/3. Khi trang rảnh, một lượt có 3 phím mà Firefox trả lời chậm (kind `late`), nên Firefox có lúc chậm cả ở nhịp người trên trang rảnh. Phép chứng minh app chậm xử lý đúng các phím đó.
- Ngày 12/12/2026, trên máy M3 Max với bản Debug, Edge 158.0.4370.61 và Firefox 162.0 đúng 1/1 với câu mẫu mặc định và 1/1 với câu Return sau từ khôi phục (mục 5.13).
- Brave, Vivaldi và Zen đo ngày 15/12/2026 trên máy M3 Max, macOS 27.2.1, với bản Release của `3e12d4f`, chế độ Telex, 80 ± 30 ms và một lượt mỗi ô (`regression.sh --apps brave,vivaldi,zen`). Mỗi trình duyệt đúng 11/11 ca áp dụng, kể cả ca `arrow-edit`. Ca hoàn tác rồi gõ tiếp chỉ chạy ở app đã biết chữ mà lần hoàn tác để lại. Ô `zen` nạp trang thử trong cửa sổ chính của Zen; lý do ghi ở `open_zen_tab` trong `scripts/selftest/typing/run.sh`.

### 5.3 VS Code

VS Code gõ đúng ở mọi nhịp từ 30 ms xuống 1 ms ngày 13/12/2026, khi máy rảnh lẫn khi cả máy chịu tải, và đúng mọi ca của bộ hồi quy ngày 21/12/2026 (VS Code 1.151.1; đầu mục 5). Câu `edit` có "Hoc ⌫j", nên các lượt này kiểm cả ⌫ (D32) lẫn thêm dấu cho từ đã gõ (D20). Gạch chân đúng ở 0 ms. VS Code không có nhãn "Đề xuất". Terminal tích hợp (xterm.js) bỏ qua vùng thay, nên thay tại chỗ ở đó sai (D43 (Ô bỏ qua vùng thay chữ); mục 6.8). VS Code khi app bận chưa đo.

Trình soạn thảo của VS Code nhận chữ qua EditContext, nên kiểu vị trí không đi theo chế độ hỗ trợ trình đọc màn hình như ở Cursor ([`MonacoInput.md`](research/MonacoInput.md) mục 1).

- Các lượt ngày 13/12/2026 đo VS Code 1.150.0 trên máy M3 Max, với bản Release `5e4b222`, bản Debug tắt log và bản Debug bật log, ba lượt mỗi nhịp mỗi bản.
- Ô `vscodefile` với câu `edit` ở 10 ms đúng 1/1 (23/11/2026, máy M1 Pro, macOS 27.2.1, bản Release của bản sửa "Hocj").
- Ở 120 ms, ⌫ và thêm dấu cho từ đã gõ đều đúng. `selectedRange` là 230 / 885 µs.

### 5.4 Cursor

Khung agent và ô nhập Agents của Cursor gõ đúng ở mọi lượt đã đo. Trình soạn thảo gõ đúng ở nhịp gõ thật, với cả cài đặt `editor.accessibilitySupport` là `on` lẫn mặc định `auto` (05/12/2026, Grok Build 3.33.23). Kiểu vị trí Cursor trả đi theo cài đặt đó. Lynk Key gõ đúng ở cả ba cài đặt đã đo (cơ chế ở [`MonacoInput.md`](research/MonacoInput.md) mục 2 và 5). Ở cài đặt `off` còn hai ca hiếm chưa sửa: thế hoà ở đầu văn bản và ca "đeeuf". Gạch chân và terminal tích hợp chưa đo. Cursor không có nhãn "Đề xuất".

Cursor là một app với một bundle ID nhưng có hai kiểu cửa sổ. Cửa sổ Agents mở khi chạy app và có ô nhập ở giữa. Cửa sổ IDE có giao diện kiểu VS Code, gồm trình soạn thảo và khung agent (mở bằng ⌘L). Từ bản 3.33, gói app mang tên Grok Build (`Grok Build.app`, cask Homebrew `grok-build-app`). Bundle ID và tên tiến trình vẫn như cũ, nên `typing/run.sh` tìm app theo bundle ID.

#### Trình soạn thảo

- Với cài đặt `on`, hoặc `off` kèm `editor.experimentalEditContextEnabled`, Cursor tính vị trí từ đầu văn bản (log ngày 23/11/2026, Cursor 3.31.15). Với `off` kèm `editor.experimentalEditContextEnabled`, câu `edit` đúng 2/2 ngày đó. Số đo mới nhất với `on` nằm ở ý Grok Build 3.33.23 dưới đây.
- Với cài đặt `off`, ô chỉ giữ từ trước con trỏ. Lynk Key tính vị trí theo ý "Ô chỉ giữ từ trước con trỏ" của D11. Đo ngày 01/12/2026 trên máy M1 Pro, macOS 27.2.1, Cursor 3.32.10, với bản Debug có bản sửa cho câu trả lời là vùng thay còn chọn ([`MonacoInput.md`](research/MonacoInput.md) mục 6.7).
  - Câu `edit` ở 5 ms đúng 10/10. Trong cả 10 lượt, Lynk Key ở hệ ô giữ và nhận ra loại ô ở từ đầu tiên có câu trả lời khác vị trí theo dõi. Không phím nào lệch. Không lượt nào gặp câu trả lời là vùng thay còn chọn (`mid_replace=1`: 0) hay ca "đeeuf".
  - Đối chứng Telex của Apple ở 10 ms (1 lượt) chỉ khác đáp án ở "mêting" và "Hocj", tức D4 và D20 mà nó không có, nên ô đo hợp lệ.
  - Lượt "5 ms" này gửi qua System Events, nên nhịp thật khoảng 23 ms (mục 4.2).
- Với cài đặt `auto` (mặc định), ngày 02/12/2026 trên máy M1 Pro, trình soạn thảo của Cursor 3.32.24 là ô chỉ giữ từ trước con trỏ. Với bản có sửa của D11 và phím chữ gửi bằng CGEvent chưa mang cờ phím bổ trợ (mục 4.2), câu `edit` sai 1 từ ở 10 ms và sai 13–32 từ ở 5 ms (4/4 lượt). Ở 5 ms, các phím dồn ngay từ đầu văn bản trống, nên Lynk Key không nhận ra loại ô. Ca 5 ms này cần 200 phím mỗi giây đều đặn từ đầu một văn bản trống, nhịp mà người gõ thật không tạo ra (mục 4.2), nên không ghi là giới hạn của Lynk Key.
- Điều gì bật chế độ hỗ trợ trình đọc màn hình khi cài đặt là `auto` thì chưa rõ. Ở các lượt buổi sáng ngày 17/11/2026 (Cursor 3.30.14, cài đặt `auto`), Cursor cũng tính vị trí từ đầu văn bản.
- Grok Build 3.33.23 đo ngày 05/12/2026 trên máy M3 Max, macOS 27.2.1, với bộ gõ bản Release `b712a57` và câu `edit` gửi bằng CGEvent. Với cài đặt `"editor.accessibilitySupport": "on"`, câu đúng 3/3 ở 30 ms và 2/2 ở 20 ms. Với mặc định `auto`, câu cũng đúng 3/3 ở 30 ms và 2/2 ở 20 ms. Bản Release không ghi log theo phím (D8), nên lượt này không cho biết Cursor trả vị trí theo kiểu nào. Lệnh là `scripts/selftest/typing/run.sh --delay 30 --keys "$(scripts/selftest/load/run.sh --text edit --print keys)" --expect "$(scripts/selftest/load/run.sh --text edit --print expect)" --apps cursor`, với `--delay 20` cho nhịp 20 ms.

#### Hai ca còn mở ở cài đặt `off`

- Thế hoà ở đầu văn bản làm một từ thiếu dấu ("mot"). Ca này gặp 2 lần trong 49 lượt `edit` ở 5 ms trên Cursor 3.31.15 ([`MonacoInput.md`](research/MonacoInput.md) mục 6.7).
- Ca "đeeuf" gặp 1 lần trong 10 lượt trên Cursor 3.31.15 và không gặp lại trong 10 lượt trên Cursor 3.32.10. Cơ chế của nó chưa rõ.
- Ca câu trả lời là vùng thay còn chọn ("trươcs") chưa tái hiện sau 10 lượt trên Cursor 3.32.10 với bản có cách xử lý của [`MonacoInput.md`](research/MonacoInput.md) mục 6.7.
- Khi đổi chế độ giữa câu ở 100 ms, đổi từ `on` sang `off` có 1/2 lượt thiếu dấu một từ ở lúc đổi. Với bản có cách tính cho ô chỉ giữ từ trước con trỏ (23/11/2026), "Hoc ⌫j" ra "Học" ở mọi lượt.

#### Khung agent và ô nhập Agents

| Chuỗi, nhịp | `cursorchat` | `cursoragents` | Ngày, bản Cursor, điều kiện |
|---|---|---|---|
| câu mẫu mặc định, 5 ms | đúng | đúng | 17/11/2026, 3.30.14, máy M1 Pro, macOS 27.2, bản Debug fa5ce8f+; nguồn chuyển bằng phím tắt hệ thống, có xác nhận bộ gõ trong ô |
| `std`, 5 ms | đúng 1/1 | đúng 1/1 | như trên |
| `edit`, 100 ± 30 ms | đúng 1/1 | đúng 1/1 | như trên |
| `edit`, 5 ms | đúng 1/1 (17/11/2026, 3.30.14) | đúng 1/1 (22/11/2026, máy M3 Max, trang rảnh) | bản Debug của mã lúc đo |
| `edit`, 10 ms | đúng cả câu 2/2 | đúng cả câu 2/2 | 23/11/2026, máy M1 Pro, 3.31.15, bản Release `179b3b6` |
| không ghi | đúng 1/1 | đúng 1/1 | 23/11/2026, máy M1 Pro, 3.31.15, bản Debug của bản sửa cho ô chỉ giữ từ trước con trỏ |

- Ngày 17/11/2026 (Cursor 3.30.14), khung agent và ô nhập Agents luôn trả vị trí tính từ đầu văn bản. Vị trí đó bằng vị trí Lynk Key theo dõi, hoặc chậm 1–4 thao tác kiểu bộ đệm Chromium (`kind=late`). Chữ vẫn đúng.
- Gạch chân chưa đo trên Cursor 3.30.14 và các bản sau. Terminal tích hợp của Cursor dùng xterm.js như VS Code nhưng chưa đo (D43, mục 6.8).

### 5.5 Terminal

Terminal mang nhãn "Đề xuất" (D13), vì thay tại chỗ còn sai khi phím dồn, còn gạch chân thì đúng ở 5, 10 và 20 ms. Ngày 13/12/2026, Lynk Key gõ đúng mọi lượt ở 30 ms, đúng 8/9 lượt ở 20 ms và sai mọi lượt từ 10 ms trở xuống (đầu mục 5). Telex của Apple cũng sai từ 10 ms trở xuống, còn ở 20 ms nó đúng chữ của nó. Terminal không đưa ⌫, ⌃W, ⌃U, các mũi tên và ⇥ cho bộ gõ, nên thêm dấu cho từ đã gõ sau ⌫ (D20) ra "hocj" và chữ đã xoá có thể hiện lại (mục 6.5). Terminal áp phím bất đồng bộ (mục 6.2).

- Thang nhịp ngày 13/12/2026 (máy M3 Max, Terminal 2.15, cách gửi phím hiện nay) nằm ở bảng đầu mục 5. Telex của Apple, một lượt mỗi nhịp, ở 20 ms chỉ khác đáp án ở "mêting", tức đúng chữ của nó. Ở 10, 5, 2 và 1 ms, nó cũng sai và sai nhiều từ hơn Lynk Key. Phép đo chưa tách được phần do Terminal và phần do macOS.
- Gạch chân ở 0 ms sai. Chữ chốt đúng, nhưng Terminal còn vẽ marked text cũ tới phím sau. Ở 5, 10 và 20 ms thì gạch chân đúng (3/3 ngày 17/11/2026). 0 ms không phải tiêu chí (D13).
- `selectedRange` của Terminal là 408 / 637 µs.
- Ngày 03/12/2026, trên máy M1 Pro, macOS 27.2.1, Terminal 2.15, với Lynk Key bản Release `495145b` (phần bộ gõ khớp `main`), một lượt mỗi câu. Ở 120 ms, ⌫ vẫn không tới bộ gõ. `tooi dungf windows ddeer hoaf⌫f hats vowis banj ` ra "hoaf" thay cho "hò". Câu `hoom nay tooi ddi hoc ⌫j vui ver ` ra "hocj" thay cho "học" (mục 6.5). Telex của Apple ở hai câu này ra "hof" và "hocj". Telex của Apple không có D20, nên "hocj" là chữ của chính nó.
- Ngày 21/12/2026, trên máy M1 Pro, macOS 27.2.1, Terminal 2.15, Lynk Key bản Release `1313fa3`, ở 30 ms, câu mặc định của `run.sh` đúng 2/3 lượt. Lượt sai ra "cảar" thay cho "car": từ "carr" không được khôi phục (D4). Cùng lượt quét đó, 17 app khác đều đúng câu này ở 30 ms.

### 5.6 Ghostty

Ghostty bỏ qua vùng thay và luôn báo `selectedRange` là `{0,0}`. Vì vậy thay tại chỗ sai ở mọi nhịp đã đo, còn gạch chân đúng ngay từ từ đầu, kể cả trong shell thật của người dùng. Lynk Key không xử lý riêng Ghostty (D43). Ghostty mang nhãn "Đề xuất" (D13). Return nhấn ngay sau từ đang gạch chân bị nuốt, với cả Lynk Key lẫn Telex của Apple. Đây là lỗi của Ghostty (mục 6.8).

Khi thay tại chỗ, kiểu chữ sai đi theo nhịp thật. Ở nhịp nhanh, phần thay bị nối thêm ("toôi yeêu"). Ở nhịp chậm hơn, chữ ra nguyên phím ("carr tooi yeeu"). Ngày 02/12/2026 trên máy M3 Max, macOS 27.2.1, với bản Debug của `40f050b` và câu mẫu mặc định của `typing/run.sh`, phím gửi bằng CGEvent ở 30 ms ra "toôi yeêu", còn ở 50 ms ra "carr tooi yeeu" (3/3 lượt). Cơ chế, các bộ gõ khác trong Ghostty, bản sửa phía Ghostty và các hướng để Ghostty gõ đúng nằm ở [`GhosttyInput.md`](research/GhosttyInput.md).

- Ghostty 1.4.0 đo ngày 11/11/2026 bằng `scripts/research/terminal-underline/run.sh` và `typing/run.sh` (`ghostty`, `ghosttyvim`), ở dấu nhắc của trình sửa dòng zsh và trong vim, có đối chứng Telex của Apple. Thay tại chỗ sai ở 120 ms (`dd` → "dđ", `toois` → "toôis", `vieetj` → "vieetj"). `selectedRange` luôn là `{0,0}`. Telex của Apple thì đúng.
- Ngày 12/11/2026, gạch chân cho chữ đúng, kể cả trong shell thật của người dùng ngay từ từ đầu. Return ngay sau từ đang gạch chân bị nuốt, kể cả với Telex của Apple (mục 6.8).

### 5.7 Sublime Text

Sublime Text gõ đúng, kể cả thêm dấu cho từ đã gõ sau ⌫ và sau ←. ⌫ cũng tới bộ gõ (mục 5.11). Tab gõ ngay sau một từ cần khôi phục cũng khôi phục từ đó: Sublime không đưa Tab cho bộ gõ mà đòi bộ gõ chốt từ, và Lynk Key kết thúc từ ở lời đòi đó (D4, ý "Khi app đòi chốt từ"; mục 5.13). Gạch chân không thêm dấu được cho từ đã chốt, giống Telex của Apple (mục 6.8). Vì vậy ở Sublime Text không nên bật gạch chân. Sublime Text không có nhãn "Đề xuất".

- Build 4215 đo ngày 11/11/2026 ở 120 ms (`scripts/research/terminal-underline/run.sh`). Thay tại chỗ đúng, kể cả thêm dấu cho từ đã gõ sau ⌫ và sau ←.
- Build 4215 đo ngày 23/11/2026 trên máy M3 Max ở 30 ms (cách đo ở mục 5.11). Câu `edit` và `hoaf⌫` đều đúng 1/1.
- Khi gõ tay ngày 29/10/2026, `selectedRange` là 334 / 3.718 µs (n=35, sơ bộ).

### 5.8 Notes, Mail, Telegram

Notes, Mail và Telegram gõ đúng ở mọi ô đã đo. Notes đúng mọi ca của bộ hồi quy ngày 21/12/2026 trừ `undo-redo` (đầu mục 5). Các ca sai ở Notes và Mail khi gõ hằng ngày (11/11/2026) là do tự sửa chính tả của macOS, mà mọi bộ gõ đều gặp (mục 6.1). Ở Notes, ⌘⇧Z không trả lại từ vừa hoàn tác, với cả Telex của Apple. Gạch chân chưa đo ở ba app này. Cả ba không có nhãn "Đề xuất".

- Notes đúng, Mail đúng và Telegram đúng ở 5 và 30 ms với chuỗi chuẩn (28/11/2026, máy M3 Max, bản phát hành 0.0.1 (7510)).
- Ở Notes, câu `edit` có "Hoc ⌫j" ở 10 ms đúng 1/1 (23/11/2026, máy M1 Pro, macOS 27.2.1, bản Release của bản sửa "Hocj").
- Notes 4.13 gõ ở 30 ms (30/10/2026): `mismatch` là 0 và Notes không tự sửa "car". `selectedRange` là 330 / 1.135 µs. `insertText` cao nhất trong các app đã đo (3.799 / 10.207 µs).
- Mail 16.0 gõ ở 30 ms (30/10/2026): `selectedRange` là 375 / 1.245 µs. Các kiểm tra khác của mục 4.3 ở Mail chưa thử. Số đo tự sửa chính tả của macOS ở Mail là ngày 11/11/2026 (120 ms) và 12/11/2026 (30 ms), ở mục 6.1.
- Telegram 13.1.0 gõ trong Saved Messages, không gửi (30/10/2026): `selectedRange` là 240 / 1.670 µs. Ô `telegram` của `typing/run.sh` là ô soạn tin của Saved Messages. Ở ô đó, câu `edit` đúng 1/1 ở 100 ± 30 ms (17/11/2026, máy M1 Pro, bản Debug của `8d3e93a`, chuyển nguồn bằng phím tắt hệ thống và có xác nhận trong ô).
- Notes 4.13, ⌘Z rồi ⌘⇧Z ngay sau một từ có dấu, đo ngày 13/12/2026 trên máy M3 Max, macOS 27.2.1, với bản Release của `5c52b8b` (ca `undo-redo` của `regression.sh`, 80 ± 30 ms). ⌘⇧Z không trả lại từ vừa hoàn tác. Lynk Key ra "Hôm nay trời đ quá " ở 4/4 lượt, còn Telex của Apple ra "Hôm nay trời  quá " ở 3/3 lượt. Cùng ca đúng ở TextEdit (Lynk Key 4/4, Telex của Apple 3/3) và ở 7 app khác của bộ hồi quy. Vậy đây là cách Notes làm lại chữ do bộ gõ đưa vào, không riêng Lynk Key. Cơ chế trong Notes chưa đọc. Bộ hồi quy ngày 20/12/2026 (Notes 4.13, macOS 27.3) vẫn ra "Hôm nay trời đ quá " (đầu mục 5).

### 5.9 WebStorm

Trong trình soạn thảo của WebStorm, Lynk Key gõ đúng ở 80 ± 30 ms và 30 ms, kể cả khôi phục từ tiếng Anh (D4). Trình soạn thảo này là ô chọn rồi gõ (D4, ý "Ô chọn rồi gõ"), nên Return và Tab ngay sau một từ cần khôi phục để nguyên chữ đang hiện mà không mất từ. Ca từ đầu tiên từ lúc kích hoạt cũng giữ chữ đang hiện, vì Lynk Key dò loại ô ở phím chữ đầu tiên mà sau nó từ sẽ đổi nếu kết thúc ngay (N3 (Ít lời gọi vào ứng dụng đích), ý "Ngoại lệ dò loại ô"). Terminal Reworked bỏ qua vùng thay, nên thay tại chỗ ở đó sai (mục 6.8), còn gạch chân đúng ở cả hai ô. WebStorm không có nhãn "Đề xuất" (D43).

Khi gõ nhanh, vùng sắp thay đôi khi hiện như vùng chọn trong một khung hình, còn chữ vẫn đúng (mục 6.10). Cơ chế và chẩn đoán nằm ở [`JetBrainsInput.md`](research/JetBrainsInput.md).

- Terminal Reworked (ô `webstormterm`, terminal mặc định của WebStorm 2026.3) đo ngày 17/11/2026 bằng `typing/run.sh`, với WebStorm 2026.3 (WS-263.7307.202, JetBrains Runtime 25.0.4.1 b635.79), câu mẫu mặc định, 80 ± 30 ms một phím, nghỉ 250 ms sau mỗi từ, một lượt mỗi ô, có đối chứng Telex của Apple. Cùng lượt đo cả trình soạn thảo (ô `webstorm`, tệp `.txt` trong một dự án tạm).
  - Ở terminal, thay tại chỗ ra "ưindows caảr toôi yeêu tieêngs Vieêtj, Sunủnise". Byte gửi xuống shell giống hệt chữ đó và không có ký tự xoá, nên đây là ô bỏ qua vùng thay (mục 6.8).
  - Gạch chân đúng ở cả hai ô. Telex của Apple ra "ưindows car tôi yêu tiếng Việt, Sủnise" ở cả hai ô, vì nó không khôi phục từ tiếng Anh.
- Trình soạn thảo đo ngày 01/12/2026 trên máy M1 Pro, macOS 27.2.1, WebStorm 2026.3 bản WS-263.7307.348 đang mở một dự án khác, với bản Debug có ghi `commitComposition` và `deactivateServer`, cùng câu mẫu mặc định. Lynk Key đúng 2/2 ở 80 ± 30 ms (nghỉ 250 ms sau mỗi từ) và 1/1 ở 30 ms, ra "windows car tôi yêu tiếng Việt, Sunrise". Trong lúc gõ không có reset nào. Chỉ phím đầu có lần đọc của D20. Log không có dòng `name=commit-composition` nào. Telex của Apple ra "ưindows car tôi yêu tiếng Việt, Sủnise" (1/1).
- Ô chọn rồi gõ (D4, ý "Ô chọn rồi gõ") đo ngày 12/12/2026 trên máy M3 Max, macOS 27.2.1, WebStorm 2026.3.1, 80 ± 30 ms, ba lượt mỗi câu, với bản Debug có bản sửa. Chế độ gõ đọc từ cài đặt trong App Group, trước và sau mỗi nhóm. Ở mọi lượt, lần hỏi `selectedRange` ngay sau lần thay đầu tiên trả đúng vùng vừa thay, nên Lynk Key nhận ô là ô chọn rồi gõ.
  - Ở Telex đơn giản, "Sunrise↩carr " ra "Sủnise↩car ", "Sunrise⇥carr " ra "Sủnise", Tab, "car " và "windows↩carr " ra "windows↩car " (3/3 mỗi câu). Lynk Key nhận ra ô ở phím "r" của "Sunrise", trước Return và Tab. "windows" không đổi khi gõ, nên Return đi thẳng (`pass`).
  - Ở Telex, "Sunrise↩carr " ra "Sủnise↩car ", "Chaof Sunrise↩carr " ra "Chào Sủnise↩car ", "Sunrise⇥carr " ra "Sủnise", Tab, "car " và "Chaof windows↩carr " ra "Chào ưindows↩car " (3/3 mỗi câu). Từ không mất. Return và Tab vẫn tới WebStorm, còn từ đứng trước chúng giữ chữ đang hiện. "Sunrise carr " ra "Sunrise car " (3/3), vì dấu cách vẫn khôi phục. Câu `edit` của `scripts/selftest/load/run.sh` ra đúng (1/1).
  - Ở Telex, "windows↩carr " gõ ngay sau lúc kích hoạt ra "ưindows↩car " (3/3). Đo ngày 20/12/2026 trên máy M3 Max, macOS 27.3, Telex, bản Debug của `c0cf1df`, WebStorm 2026.3.2. Telex đổi "w" đầu từ thành "ư", nên Return sẽ khôi phục "windows", và nếu đó là lần thay đầu tiên từ lúc kích hoạt thì Lynk Key chưa biết loại ô. Lần dò loại ô sớm (N3, ý "Ngoại lệ dò loại ô") chạy ở phím "n": log ghi `probe=S`, nên ô đã là ô chọn rồi gõ trước Return. Đối chứng là bản Debug của `ac5f876`, chưa có lần dò sớm: cùng câu ra "↩car " (3/3). Lần dò sớm cũng chạy ở Safari 27.3, Chrome 159, TextEdit và VS Code (tệp): mỗi app ghi `probe=A` và ra "windows↩car " (1/1 mỗi app; TextEdit tự viết hoa thành "Windows").
  - Lệnh: `scripts/selftest/typing/run.sh --delay 80 --jitter 30 --keys 'Sunrise⇥carr ' --apps webstorm` (đọc lại, không có đáp án).
- Bộ hồi quy ngày 21/12/2026 (đầu mục 5) đúng mọi ca ở WebStorm 2026.3.2.
- ⌘Z ngay sau một từ có dấu rồi gõ tiếp đo ngày 13/12/2026 trên máy M3 Max, macOS 27.2.1, WebStorm 2026.3.1, 80 ± 30 ms, với chuỗi `Hoom nay ddepj{cmd+z} quas `. ⌘Z có lúc hoàn tác cả lượt gõ và ra " quá ", có lúc chỉ hoàn tác "đẹp" và ra "Hôm nay  quá ". Bản Release `5c52b8b` và bản Debug có neo sau phím tắt đều ra mỗi kiểu 1 trong 2 lượt. Lynk Key thay đúng chỗ theo chữ WebStorm giữ ở mọi lượt. Vì chữ hoàn tác để lại không cố định, ca `undo-type-run` của bộ hồi quy không chạy ở WebStorm.

### 5.10 Google Docs, Word trên web

Word trên web (Chrome) gõ đúng ở 80 ± 30 ms một phím, kể cả thêm dấu cho từ đã gõ ở cả bốn chỗ D20 của câu thử. Gõ đè lên chữ đã chọn cũng đúng 3/3. Khi tài liệu trống vừa bị chọn hết ngay trước khi gõ, Word bỏ lần soạn chữ đánh dấu đầu tiên, nên Telex của Apple và gạch chân của Lynk Key đều mất chữ đầu. Người dùng bấm vào tài liệu rồi gõ không gặp điều kiện này. Word trên web không mang nhãn "Đề xuất".

Google Docs gõ sai ở cả Chrome và Safari, ở mọi lượt đã đo. Google Docs luôn báo vị trí con trỏ là `(1, 0)` và chỉ đưa bộ gõ đúng một ký tự trước con trỏ, nên Lynk Key chỉ thay được một ký tự. Lần thay một ký tự áp đúng chỗ, còn mọi lần thay hai, ba ký tự (dấu thanh trên vần "inh", "ơi"…) không gửi đi được. Vì vậy chữ gõ liền sai ("minhf", "buôỉ") và D20 không thêm dấu được cho từ đã gõ, trong khi Telex của Apple gõ đúng chữ gõ liền ở cùng ô. Google Docs là giới hạn đã biết và không mang nhãn "Đề xuất".

Gạch chân ở Google Docs trên Chrome cho chữ gõ liền đúng 5/5, nhưng không thêm dấu cho từ đã chốt (mục 6.8). Gạch chân áp theo app (D5 (Quy tắc theo ứng dụng)), nên bật cho Chrome thì áp cho mọi trang trong Chrome. Các cách sửa đã loại nằm ở [`docs/Decisions.md`](../Decisions.md) mục "Đã cân nhắc và loại bỏ". Cơ chế và các đường đã xét nằm ở [`WebEditorInput.md`](research/WebEditorInput.md) mục 8 và 10.

Google Docs trên Safari áp sai ký tự mà bộ gõ chèn khi ô có vùng chọn. Vì vậy phím gõ đè lên vùng chọn đi thẳng để app tự thay (N3, ý "Ngoại lệ gõ đè vùng chọn"). Với bản sửa đó, chữ đầu gõ đè giữ được 3/3 lượt (26/11/2026). Ở Safari khi trang bận, phím gõ ngay sau ⇧⌥← chờ trang áp phím di chuyển (N3, ý "Ngoại lệ sau phím di chuyển chưa áp"). Với ngoại lệ này và luật "Chỉ chờ khi có ích" của N3, Safari trang bận đúng 3/3 (01/12/2026).

#### Google Docs, tự nhận ra trang

- Đo ngày 23/12/2026, macOS 26.5, một tài liệu trống, phím cách nhau khoảng 90 ms. Khi gõ bằng chữ đánh dấu, đầu mọi từ Docs báo con trỏ `(1, 0)`, kể cả sau Return, mũi tên, hoàn tác và dán; ngay sau khi dán vào tài liệu trống, Docs báo vị trí cuối chữ đã dán và giữ nguyên khi con trỏ đi chỗ khác. Bôi đen thì Docs báo `(0, 1)`. Ô `textarea` và `contenteditable` cạnh đó báo đúng vị trí và đưa lại đúng từ vừa gõ.
- Với `HiddenText`, Docs ra đúng 2/2 câu gõ liền. Hai loại ô kia đúng 10/10 ca, gồm sáu ca sửa từ đã gõ (xoá dấu bằng z, đổi dấu sau mũi tên).
- Kết quả của AI trên vùng bôi đen, qua ⌘V: đúng 3/3 (một câu, hai dòng, yêu cầu tự gõ). Thay thẳng: Docs bỏ qua chữ mới, có lần làm mất đoạn đang chọn.

#### Google Docs, thay tại chỗ

- Script là `scripts/selftest/typing/typed-word-docs.sh` (ô `gdocs` và `wordweb` của `typing/run.sh`), gõ vào một tài liệu trống, tài khoản đã đăng nhập sẵn. Nhịp là 80 ± 30 ms một phím, nghỉ 250 ms sau mỗi từ, có đối chứng Telex của Apple. Câu thử có bốn lần ⌫ qua dấu cách rồi thêm dấu cho từ vừa gõ (D20) và một ⌫ trong từ tiếng Anh. Chuỗi phím và đáp án nằm ở đầu script.
- Ngày 23/11/2026, trên máy M3 Max, macOS 27.2.1, Chrome 158.0.8127.37, với bộ gõ Release `eae4d28` (`typed-word-docs.sh --apps gdocs`, giao diện Google Docs tiếng Việt), script gõ một chuỗi đánh dấu mở đầu bằng chữ số ("1qkpb ") trước câu thử. Lynk Key ra "Homo nay minhf hocj tiengé Vietẹ voiws banj, buôỉ học online râts vui." 3/3. D20 không đặt dấu ở cả bốn chỗ, và chữ gõ liền cũng sai ("minhf", "voiws banj", "buôỉ", "râts"). Telex của Apple ra "Homo nay mình hocj tiengé Vietẹ với bạn, buổi học online rất vui." 1/1, tức gõ đúng các từ gõ liền. Lượt ngày 17/11/2026 (Chrome 157.0.8103.79, bộ gõ Release `0b1a42d`, không chuỗi đánh dấu) ra cùng chữ 3/3.
- Số đo của lượt chẩn đoán ngày 17/11/2026 (bản Debug `34644a3`, cả Chrome và Safari) và của lượt dò ngày 22/11/2026 nằm ở [`WebEditorInput.md`](research/WebEditorInput.md) mục 10.8.
- Google Docs trên Chrome có thể ra một kiểu sai thứ hai: chữ mất dấu từ từ thứ hai, ví dụ "Hôm nay minhf hoc tiengs Viet voi ban, buoi hoc online rat vui." Điều gì quyết định kiểu sai nào thì chưa rõ. Các lượt dưới đây đo ngày 26/11/2026 trên máy M1 Pro, Chrome 157.0.8103.79, gõ thẳng vào tài liệu Google Docs trống.
  - Kiểu mất dấu gặp ở 9/9 lượt liền nhau, có hay không bấm chuột, có hay không ⌘A trước khi gõ. Telex của Apple ra đúng cả câu (2/2) trong cùng điều kiện.
  - Kiểu sai thứ nhất ("Hôm nay minhf học tiêngs Viêtj…") gặp ở một lượt trước đó trên tài liệu trống, không chuỗi đánh dấu, có ⌘A ⌘C rồi → trước khi gõ. Google Docs trên Safari cùng ngày cũng ra kiểu này. Vì vậy chuỗi đánh dấu và cách đặt focus không quyết định kiểu sai.
  - Trên một tài liệu mới do script tạo, lần gõ đầu ra kiểu sai ở ý trên ("Homo nay minhf hocj…"). Hai lần gõ sau vào chính tài liệu đó ra kiểu mất dấu.
  - Các giả thuyết còn mở là trạng thái của tài liệu sau nhiều lần xoá, một thay đổi của Google phía máy chủ và trạng thái của Chrome hay của tiến trình bộ gõ. Chưa có lượt nào phân định chúng, nên nguyên nhân chưa rõ.

#### Google Docs, gạch chân

- Gạch chân ở Google Docs trên Chrome đo ngày 23/11/2026 trên máy M3 Max, Chrome 158.0.8127.37. Bộ gõ là bản Debug của `064249e`, ép gạch chân bằng `typing/run.sh --underline`. Nhật ký có `underline-on` ở từng lượt. Câu không có ⌫ và có nhịp như lượt thay tại chỗ ở trên. Script gõ câu đó sau chuỗi đánh dấu.
  - Lynk Key đúng 5/5 ("Hôm nay mình học tiếng Việt với bạn, buổi học online rất vui."). Thay tại chỗ ở cùng ô và cùng giờ sai 1/1 ("minhf", "tiêngs", "buôỉ"). Gạch chân không hỏi vị trí, nên không vướng vị trí `(1, 0)` của Google Docs.
  - Câu của `typed-word-docs.sh` ra "Homo nay mình hocj tiengé Vietẹ với bạn, buổi học online rất vui." 1/1. Gạch chân không thêm dấu cho từ đã chốt (mục 6.8), giống Telex của Apple.

#### Word trên web

- Word trên web đo ngày 22/11/2026 trên máy M3 Max, Chrome 158.0.8127.37, cùng câu và nhịp của `typed-word-docs.sh`. Lynk Key đúng 9/9 ở cả bốn chỗ D20: 3 lượt với bộ gõ Release `fde2fe5` và 6 lượt với bản Debug của cùng mã. Telex của Apple ra "Homo nay mình hocj tiengé Vietẹ với bạn, buổi học online rất vui.", nên ô hợp lệ.
- Ô tài liệu web của `typing/run.sh` bấm vào tài liệu rồi gõ câu thử ngay, không chọn hay gõ gì trước đó, như người dùng làm. Điều kiện đo này quan trọng. Khi tài liệu Word trên web còn trống và vừa bị chọn hết (⌘A) ngay trước khi gõ, Word bỏ lần soạn chữ đánh dấu (marked text) đầu tiên. Telex của Apple khi đó ra "kpb" cho "qkpb" và "om nay" cho "Hom nay". Lynk Key ở chế độ gạch chân cũng mất chữ như vậy (22/11/2026, máy M3 Max, Chrome 158.0.8127.37).
- Ngày 26/11/2026 (máy M1 Pro, Chrome 157.0.8103.79, Telex của Apple, 3 lượt mỗi cách, xen kẽ), bấm vào tài liệu rồi gõ ngay thì đúng 3/3. Có ⌘A ⌘C trước khi gõ thì mất chữ đầu 3/3, kể cả khi bấm chuột lại sau đó. Với cách bấm vào tài liệu rồi gõ ngay, cùng ngày, Lynk Key và Telex của Apple đều đúng 3/3 (xen kẽ).
- Word trên web tự viết hoa chữ đầu câu và chữ sau dấu chấm cùng một dấu cách khi Lynk Key gõ (3/3, câu bắt đầu bằng chữ thường). Khi Telex của Apple gõ bằng chữ đánh dấu, Word không tự viết hoa (3/3, ra "hôm nay").

#### Gõ đè vùng chọn và phím ngay sau ⇧⌥←

- Gõ đè vùng chọn (N3, ý "Ngoại lệ gõ đè vùng chọn") đo ngày 26/11/2026 trên máy M1 Pro, macOS 27.2.1, Safari 27.2, Chrome 157.0.8103.79, với bản Debug có ngoại lệ đó. Lệnh là `scripts/selftest/typing/run.sh --delay 80 --jitter 30 --word-pause 250 --keys "Xem⇱Xin chaof banj " --expect "Xin chào bạn "`, mỗi lượt một tài liệu mới. ⇱ là ⇧⌥←, chọn từ "Xem" vừa gõ.
  - Ở `gdocssafari`, "Xin" giữ được ký tự đầu 3/3 lượt (kind `overtype` trong log). Phần sau sai theo giới hạn đã biết của Google Docs: cả ba lượt ra "Xin chaof bạn", như đối chứng cùng phím không có ⇱ (1/1).
  - Ở `gdocs`, 3/3 lượt ra "Xin chaò bạn", giống đối chứng không có ⇱ (3/3).
  - Ở `wordweb`, Lynk Key đúng 3/3.
- Phím gõ ngay sau ⇧⌥← ở Safari khi trang bận (N3, ý "Ngoại lệ sau phím di chuyển chưa áp") đo ngày 01/12/2026 trên máy M1 Pro, macOS 27.2.1, Safari 27.2, Chrome 158.0.8127.88. Lệnh là `scripts/selftest/typing/run.sh --busy 300:1000 --delay 10 --keys "Xem⇱Xin chaof banj, hoom nay raats vui " --expect "Xin chào bạn, hôm nay rất vui " --apps safari`.
  - Với bản Debug có ngoại lệ đó và luật "Chỉ chờ khi có ích", trừ bước cuối của luật, Safari trang bận đúng 3/3 với câu trên và 2/2 với câu `edit` (có ⌫). Mỗi lần chờ một lần hỏi, 2,7–4,8 ms. Không lần nào hết hạn. Chrome trang bận đúng 2/2 với câu trên và 2/2 với câu `edit`, và không phím nào phải chờ, nên lượt này chưa lần nào kích hoạt luật đó trên Chrome thật. Test đơn vị `MoveKeyTests` kiểm luật đó.
  - Bước cuối của luật là lần chờ sau phím di chuyển hết hạn thì không tính. Bước đó chỉ đổi kết quả khi một lần chờ hết hạn, mà lượt này không có lần nào.
  - Phím "X" sau ⇧⌥← luôn thấy vùng chọn `(0, 3)` và đi thẳng để Safari gõ đè (kind `overtype`). Câu trả lời đầu của "X" có lúc còn là vị trí trước ⇧⌥← (3/6 lượt với bản có ngoại lệ, chưa có luật "Chỉ chờ khi có ích"); khi đó "X" chờ một lần hỏi, 3,1–6,0 ms. Nếu không chờ, Safari ra "XemXin chào bạn, hôm nay rất vui" (bản Debug `99a52a3`, sai 2/3).
  - Ở nhịp người gõ (`--delay 80 --jitter 30 --word-pause 250`, trang bận), bản có ngoại lệ đúng 2/2 và không phím nào phải chờ.
  - Đối chứng Telex của Apple, trang bận, nhịp 10 ms, đúng 1/1, nên ô đo hợp lệ.

### 5.11 Zed, Xcode, Antigravity, Obsidian, Notion

Năm app này được đo để biết ngoài Terminal (mục 6.5) còn app nào không đưa ⌫ cho bộ gõ. Ở cả năm app, ⌫ tới bộ gõ và chữ đúng. Lynk Key gõ đúng ở 30 ms, kể cả ⌫ giữa từ và thêm dấu cho từ đã gõ (23/11/2026). Gạch chân chưa đo ở năm app này. Không app nào có nhãn "Đề xuất". Zed và Obsidian cũng đúng mọi ca của bộ hồi quy ngày 20/12/2026 (đầu mục 5).

Phép đo ngày 23/11/2026 chạy trên máy M3 Max với bộ gõ Release của `db57e09`, 30 ms một phím. Chuỗi thứ nhất là câu `edit` (`scripts/selftest/load/run.sh --text edit --print keys|expect`), có ⌫ giữa từ ("khoong⌫g") và ⌫ qua dấu cách rồi thêm dấu (D20, "Hoc ⌫j"). Chuỗi thứ hai là `--keys "hoaf⌫ " --expect "hò "`, theo luật D32 lúc đo; luật hiện nay ra "ho ". Kết luận ⌫ tới bộ gõ không phụ thuộc chữ gõ ra. Lệnh là `scripts/selftest/typing/run.sh` với ô `zed`, `xcode`, `antigravity`, `obsidian` hay `notion`; đầu script ghi ô nào gõ vào đâu. Bản Release không ghi nhật ký từng phím (D8), nên phép đo này không có số đo thời gian.

| Ứng dụng | Ô gõ | Câu `edit` | `hoaf⌫` |
|---|---|---|---|
| Zed 1.29.2 | trình soạn thảo, tệp văn bản trống | đúng 1/1 | đúng 2/2 |
| Xcode 27.2 | trình soạn mã, tệp văn bản trống mở bằng `xed` | đúng 1/1 | đúng 1/1 |
| Antigravity 2.33.0 | ô nhắn tin của app agent, không gửi | đúng 1/1 | đúng 1/1 |
| Obsidian 1.15.1 | ghi chú trong một kho tạm | đúng 1/1 | đúng 1/1 |
| Notion 7.44.1 | thân một trang riêng tư mới, đưa vào Trash sau khi đo | đúng 1/1 | đúng 1/1 |

- Sublime Text cũng đo trong phép đo này (mục 5.7).
- Xcode 27.2 trên tệp Swift, nơi Xcode gợi ý hoàn thành mã, đo ngày 05/12/2026 trên máy M3 Max, macOS 27.2.1, với bộ gõ bản Release `b712a57`, 30 ms, CGEvent. Ô `xcodeswift` mở một tệp `.swift` trống bằng `xed`. Câu `edit` sau `// ` (trong comment) đúng 3/3. Dòng mã `--keys 'let greeting = "Chucs banj mootj ngayf vui ver"' --expect 'let greeting = "Chúc bạn một ngày vui vẻ"'` đúng 3/3. Cùng dòng trong tệp văn bản (ô `xcode`) đúng 1/1. Lượt này không có ô đối chứng Telex của Apple dùng được.
- Notion 7.43.2, giao diện tiếng Việt, đo ngày 26/11/2026 trên máy M1 Pro với bản Debug của `cf1a29a`. Câu là câu thêm dấu cho từ đã gõ của `scripts/selftest/typing/typed-word-docs.sh` ("Hom ⌫o nay minhf hoc ⌫j tieng ⌫es Viet ⌫ej voiws banj, buooir hojc onlinr⌫e raats vui. "), gõ bằng `typing/run.sh --delay 80 --jitter 30 --word-pause 250 --apps notion`. Lynk Key đúng 3/3, cả bốn chỗ D20 và ⌫ giữa từ. Telex của Apple ra "Hm Ho nay mình hoc hoj tieng tiené Viet Vieẹ với bạn, buổi học online rất vui.", nên ô hợp lệ. Telex của Apple không có D20.

- Notion 7.48.0 và Antigravity 2.42.0, đo ngày 21/12/2026 trên máy M1 Pro, macOS 27.2.1, bộ gõ Release `1313fa3`, 120 ms, `--keys 'Tieengs Vieetj' --expect 'Tiếng Việt'`: đúng 1/1 ở mỗi app. Telex của Apple cùng phím ra "Têngs Việt" ở Notion và "Têngs Viêt" ở Antigravity, có gạch chân ([`IMKCapabilities.md`](research/IMKCapabilities.md) mục 5).

### 5.12 Zalo, Discord, Facebook, Messenger

Lynk Key gõ đúng ở mọi ô đã đo trong ô soạn tin của Zalo và Discord, ô soạn bài viết của Facebook và ô soạn tin của Messenger, trên cả Chrome và Safari. Các ô này gồm cả ⌫ giữa từ, thêm dấu cho từ đã gõ và từ tiếng Anh xen giữa câu. Các ô cần đăng nhập, nên script gõ bằng ô `focused` của `scripts/selftest/typing/run.sh`. Với ô này, ô gõ đã mở và có focus từ trước. Script không mở, không gửi và không đóng gì, rồi xoá trống ô sau khi đọc chữ. Gạch chân chưa đo. Không app nào có nhãn "Đề xuất".

Phép đo chạy ngày 06/12/2026 trên máy M3 Max, macOS 27.2.1, với bộ gõ bản Release `6e7d616`, gửi phím bằng CGEvent. Không tin nào được gửi và không bài nào được đăng.

- Zalo 26.11.20: ô soạn tin của My Documents (tên cũ "Cloud của tôi").
- Facebook: ô soạn bài viết của `facebook.com/post/create`, trên Chrome 158.0.8127.108 và Safari 27.2.
- Messenger: ô soạn tin của cuộc chat với chính tài khoản đang đăng nhập trên `messenger.com`, trên Chrome và Safari 27.2.
- Discord 0.0.425: ô soạn tin của một kênh thuộc chính tài khoản đang đăng nhập.

| Ô | Facebook (Chrome) | Facebook (Safari) | Messenger (Chrome) | Messenger (Safari) | Zalo | Discord |
|---|---|---|---|---|---|---|
| Câu `edit`, 80 ± 30 ms, nghỉ thêm 250 ms sau dấu cách | đúng 3/3 | đúng 3/3 | đúng 3/3 | đúng 3/3 | đúng 3/3 | đúng 3/3 |
| Câu `edit`, 30 ms | đúng 3/3 | đúng 3/3 | đúng 3/3 | đúng 3/3 | đúng 3/3 | đúng 3/3 |
| Câu `edit`, 10 ms | đúng 2/2 | đúng 2/2 | đúng 2/2 | đúng 2/2 | đúng 2/2 | đúng 2/2 |
| Chuỗi chuẩn "Hoom nay tooi vieets baif…", 80 ± 30 ms | đúng 1/1 | đúng 1/1 | đúng 1/1 | đúng 1/1 | đúng 1/1 | đúng 1/1 |
| Chuỗi chuẩn, Telex của Apple | đúng 1/1 | đúng 1/1 | đúng 1/1 | đúng 1/1 | sai 1/1: từ đầu ra "Hom" thay cho "Hôm" | đúng 1/1 |

- Câu `edit` là `EDIT_KEYS` của `scripts/selftest/load/run.sh`.
- Ở ô Telex của Apple trong Zalo, các từ sau từ đầu đều đúng, nên Telex có tác dụng và ô đo hợp lệ. Lỗi ở từ đầu của ô trống chỉ gặp 1 lượt và chưa đo thêm.
- Bản Release không ghi nhật ký từng phím (D8), nên phép đo này không có số đo thời gian.

### 5.13 Return ngay sau một từ khôi phục

Khi Return gõ ngay sau một từ cần khôi phục (D4), Lynk Key thay từ đó rồi để Return đi tiếp tới app (`InPlaceComposer`, nhánh `endWord`). Ở mọi app gõ đúng, chữ thay của Lynk Key áp trước khi app xử lý Return. Hai app gõ sai có hai cơ chế riêng, nên đây không phải lỗi chung của đường thay rồi để phím đi. Zed không đưa Return cho bộ gõ. Lynk Key nhận ra ranh giới đó qua chữ đọc được (D4, ý "Ranh giới từ không tới bộ gõ"). Sublime Text không đưa Tab cho bộ gõ mà đòi bộ gõ chốt từ (`commitComposition`), và Lynk Key kết thúc từ ở lời đòi đó (D4, ý "Khi app đòi chốt từ"). Với hai bản sửa đó, cả hai app gõ đúng (đoạn dưới bảng).

Phép đo chạy ngày 12/12/2026 trên máy M3 Max, macOS 27.2.1, với bản Debug của cây làm việc trên `feedaf5`, Telex đơn giản và 80 ± 30 ms. Câu thử là "Sunrise↩carr ". Đáp án là "Sunrise", xuống dòng, rồi "car ". Lệnh là `scripts/selftest/typing/run.sh --delay 80 --jitter 30 --keys 'Sunrise↩carr ' --expect $'Sunrise\ncar ' --apps <app>`.

| Ứng dụng | Kết quả | Ghi chú |
|---|---|---|
| Safari 27.2, Chrome 158.0.8127.109, Edge 158.0.4370.61, Firefox 162.0 (trang thử) | đúng 1/1 mỗi app | |
| VS Code 1.149.0 (`vscode`, `vscodefile`), Cursor, Sublime Text 4215, Xcode 27.2, Obsidian 1.15.1 | đúng 1/1 mỗi ô | |
| Notes 4.13, Mail 16.0 | đúng 1/1 mỗi app | macOS tự viết hoa chữ đầu dòng mới ("Car"); Lynk Key không viết chữ đó. |
| WebStorm 2026.3.1 | "Sủnise↩car " 3/3 | Ở ô này, Return không khôi phục (D4, ý "Ô chọn rồi gõ"; mục 5.9). Nếu Lynk Key khôi phục ở Return (`replace`), JBR chọn vùng thay, rồi action Enter chạy trên vùng đó và bỏ chữ thay, nên chữ ra "S↩car " (3/3 với bản không nhận ra ô chọn rồi gõ). |
| Zed | đoạn dưới bảng | Return không tới bộ gõ; log có đủ mọi phím trừ Return. |

Ca `restore-return` của bộ hồi quy ("Quans Sunrise↩Raats ngon ", Telex) đúng ở Safari 27.3, Chrome 159.0.8154.112, VS Code 1.151.1 (tệp), Zed 1.33.0, Notes 4.13, TextEdit 1.21 và Obsidian 1.15.1 ngày 21/12/2026 (đầu mục 5).

Hai bản sửa đo ngày 20/12/2026 trên máy M3 Max, macOS 27.3, Telex, 80 ± 30 ms (nghỉ 250 ms sau mỗi từ), bản Debug của `c0cf1df`. Ở Zed 1.33.0, "Quans Sunrise↩Raats ngon " ra "Quán Sunrise", xuống dòng, rồi "Rất ngon " (đúng 3/3); log ghi `unseen_word_end` ở cả ba lượt. Ở Sublime Text 4215, "Sunrise⇥carr " ra "Sunrise", hai dấu cách, rồi "car " (đúng 3/3; Sublime đổi Tab thành dấu cách theo cài đặt thụt dòng của nó); log ghi `commit-restore-whitespace` khoảng 39 ms sau `commitComposition`. Đối chứng là bản Debug của `ac5f876`, chưa có hai bản sửa: cùng hai câu ra "Quán Sủnise", xuống dòng, "Rất ngon " và "Sủnise", hai dấu cách, "car " (sai 3/3 mỗi app), còn câu dùng dấu cách thay cho Return hay Tab ra đúng ở cả hai app (1/1). Ca hồi quy `restore-return` (`scripts/selftest/typing/regression-cases.tsv`) chạy cả trên Zed, cùng ca đối chứng `restore-space`. Ô đó cũng chạy riêng được bằng `scripts/selftest/typing/run.sh --apps zed --delay 80 --jitter 30 --word-pause 250`, với chuỗi phím và đáp án của ca đó.

Mã nguồn của Zed 1.32.0 cho thấy vì sao Return không tới bộ gõ (`crates/gpui_macos/src/window.rs`, hàm `handle_key_event`). Khi ô không có chữ đánh dấu, Zed đưa phím có ký tự cho bảng phím tắt của nó trước. Return mang ký tự "\n", và trong trình soạn thảo Return gắn với `editor::Newline` (`assets/keymaps/default-macos.json`), nên Zed tự xuống dòng và không gửi phím cho bộ gõ. Zed chỉ gửi phím cho bộ gõ trước bảng phím tắt khi ô đang có chữ đánh dấu, khi phím không mang ký tự (mũi tên, Esc), hoặc khi nguồn đầu vào là chế độ nhập không gõ được chữ ASCII. Lynk Key báo với macOS là gõ được chữ ASCII, nên phím của Lynk Key không vào nhánh đó. Phím không có phím tắt nào nhận, như chữ cái và dấu cách, đi tiếp tới bộ gõ. Bảng phím tắt JetBrains (`base_keymap`) không gán lại Return trong trình soạn thảo. Tab mang ký tự "\t" và đi cùng đường với Return.

Log của lượt sai thứ nhất ngày 20/12/2026 cho thấy chỗ Lynk Key thấy được ranh giới. Phím "R" sau Return được chèn nguyên và không hỏi gì. Ở phím "a" kế tiếp, câu trả lời là 13 trong khi Lynk Key theo dõi 12, và Lynk Key đọc 13 đơn vị, tức "Quán Sủnise", xuống dòng và "R". Chữ đó đủ để thấy dòng mới nằm ngay sau "Sủnise" và ngay trước chữ "R" Lynk Key vừa gõ. Theo D4 (ý "Ranh giới từ không tới bộ gõ"), ở lần đọc đó Lynk Key khôi phục "Sunrise" và bắt đầu "Ra" trong cùng một lần thay. Với "windows↩carr ", lần đọc có ở phím "c", nơi từ dài quá 7 chữ cái (D33); Lynk Key khôi phục "windows" và bắt đầu "c" ở đó. Hai ca này đúng trong `UnseenWordEndTests`; ca "Sunrise" đúng trên Zed (đoạn trên). Ca còn lại (suy luận từ mã, chưa đo): khi mọi phím sau ranh giới đều được chèn nguyên rồi từ kết thúc bằng mũi tên, click hay phím tắt, Lynk Key không đọc lần nào, nên từ trước ranh giới giữ nguyên chữ đang hiện.

Cách nhận ra ô chọn rồi gõ (D4, ý "Ô chọn rồi gõ") đo cùng ngày, cùng máy, với bản Debug của bản sửa, ở Telex. Bảng trên đo ở Telex đơn giản. Các câu thử không có "w", nên ra cùng chữ ở hai chế độ.

- Ở mọi ô trong bảng trừ WebStorm, lần hỏi `selectedRange` ngay sau lần thay đầu tiên trả vị trí con trỏ ngay sau chữ mới. Lynk Key nhận ô là ô áp chữ ngay, nên Return vẫn khôi phục như trên. "Chaof Sunrise↩carr " cho kết quả như bảng ở 3/3 lượt mỗi ô. "Sunrise↩carr " cho kết quả như bảng ở 1/1 lượt mỗi ô (không chạy lại Zed).
- Câu `edit` của `scripts/selftest/load/run.sh` gõ 5 ms một phím ra đúng ở Cursor, VS Code, Chrome và Safari. Cursor và VS Code đúng 6/6 lượt mỗi app, còn Chrome và Safari đúng 3/3. Ở Cursor và VS Code, các lần hỏi phần lớn không trả câu nào rõ loại. Không lần nào trả vùng vừa thay.
- Không ô nào ngoài WebStorm được nhận là ô chọn rồi gõ.
- Tab ngay sau "Sunrise" (`'Sunrise⇥carr '`, đọc lại không có đáp án, Telex, bản sửa, 1/1 mỗi ô): VS Code, Cursor và Xcode ra "Sunrise", Tab, "car ". Ở Sublime Text 4215, log không có bản ghi phím nào cho Tab; ở chỗ của Tab, Lynk Key nhận `commitComposition`, còn lượt đối chứng với dấu cách không có lời gọi đó. Lynk Key kết thúc từ ở lời đòi đó (D4, ý "Khi app đòi chốt từ"), nên chữ ra "Sunrise" (đoạn trên). Keymap mặc định của Sublime gán Tab cho lệnh `insert` mà không kèm điều kiện, còn Return chỉ có các gán kèm điều kiện. Vì vậy giả thuyết mạnh nhất là Sublime tra keymap trước, chốt chữ đang soạn rồi tự chạy lệnh mà không đưa phím cho bộ gõ; giả thuyết này chưa kiểm bằng lần chạy gán Return không điều kiện.
- Lời đòi chốt từ cũng đến khi đổi ô nhập, ứng dụng hay nguồn đầu vào, và khi đó con trỏ vẫn ngay sau từ. Log Debug trên máy M3 Max, gồm các lượt hồi quy và đo tải từ ngày 18 đến 20/12/2026, có 166 lần `commitComposition` có `deactivateServer` theo ngay sau. Khoảng cách giữa hai lời gọi lâu nhất là 13,7 ms. Những lần có từ đang gõ đều thuộc ca đổi nguồn đầu vào (`source-switch`) ở chín ô của bộ hồi quy; những lần còn lại đến ngay sau `activateServer`, lúc chưa có từ. Ở ba lượt Tab của Sublime Text, không có `deactivateServer` nào theo sau, và phím kế tiếp tới sau 56 đến 109 ms. Vì vậy D4 chờ 30 ms trước khi xét lời đòi chốt từ.

### 5.14 Warp

Ô `warp` của `scripts/selftest/typing/run.sh` mở một cửa sổ Warp trên thư mục của lượt chạy bằng URI `warp://action/new_window`; focus nằm ở ô lệnh (`AXTextArea` "text entry area"). Cửa sổ mà URI mở trong một Warp vừa khởi động thì mất phím của bộ gõ: ngày 21/12/2026, ở 6/7 lượt không phím nào tới ô lệnh hoặc phím dừng giữa câu, cả với Lynk Key lẫn Telex của Apple, trong khi phím của bố cục U.S. vẫn tới. Khi Warp đã chạy vài giây, ô đọc đủ chữ ở 8/8 lượt, nên ô mở Warp trước và chờ 8 giây rồi mới mở cửa sổ. Người dùng mở Warp như bình thường thì không gặp lỗi này: mở bằng `open -a Warp` (đường LaunchServices mà Finder và Dock dùng, suy luận; Warp không nằm trên Dock của máy đo) rồi gõ ngay khi cửa sổ của Warp hiện ra, sau 0,6–0,9 giây, cả câu "banh mi ngon " tới đủ ở 3/3 lượt với Lynk Key, 1/1 với Telex của Apple và 1/1 với bố cục U.S. Đo ngày 21/12/2026 trên máy M1 Pro, macOS 27.2.1, Warp 0.2026.12.16, 120 ms, `--keys 'Tieengs Vieetj' --expect 'Tiếng Việt'`, mỗi ô 1 lượt:

| Ô | Kết quả |
|---|---|
| Lynk Key Release `1313fa3`, thay tại chỗ | sai: nguyên chuỗi phím "Tieengs Vieetj" |
| Lynk Key Debug cùng mã, thay tại chỗ | sai: nguyên chuỗi phím; nhật ký ghi `sel=0,0` ở mọi lần hỏi và `kind=mismatch` ở bốn phím đặt dấu |
| Lynk Key Debug, gạch chân (`--underline`) | đúng "Tiếng Việt" theo ảnh chụp; nhật ký ghi `kind=mark` rồi `kind=commit` ở mỗi từ |
| Telex của Apple | đúng "Tiếng Việt" bằng chữ đánh dấu, theo ảnh chụp |

Ô lệnh của Warp nhận phím qua bộ gõ nhưng luôn báo con trỏ ở `{0,0}`, khớp ghi chú thiết kế của XKeyIM ([`WebEditorInput.md`](research/WebEditorInput.md) mục 2). Chữ đọc được không khớp chữ Lynk Key vừa gõ, nên Lynk Key không thay mà để phím đi nguyên. Với chữ đánh dấu, ⌘A không chọn được chữ đang soạn nên script không đọc lại được chữ; ảnh chụp là bằng chứng. Warp mang nhãn "Đề xuất" (D13, D43).

Return ngay sau từ gạch chân bị nuốt, như ở Ghostty. Cùng ngày, máy và bản Debug, `--keys 'echo Vieetj > out.txt↩' --expect 'Việt'`: ô `warp` chạy dòng lệnh trong thư mục của lượt chạy và đọc chữ từ `out.txt`. Không có file thì dòng còn nằm trong ô lệnh và script đọc dòng đó.

| Ô | Kết quả |
|---|---|
| Lynk Key, gạch chân | Return bị nuốt 3/3: dòng "echo Việt > out.txt" còn trong ô lệnh |
| Telex của Apple | Return bị nuốt 1/1, như Lynk Key |
| Lynk Key, gạch chân, dấu cách trước Return (`… out.txt ↩`) | đúng "Việt" 1/1 |
| Lynk Key, thay tại chỗ | Return chạy dòng, file ghi "Vieetj" 1/1 (chữ sai như trên) |

## 6. Giới hạn đã biết

### 6.1 Tự sửa chính tả của macOS đè lên chữ đã giữ

- Ở ứng dụng bật tự sửa chính tả, khi phía trước là một câu tiếng Việt, macOS 27.2 có thể sửa chữ tiếng Anh vừa gõ thành chữ tiếng Việt ("…Sunrise car␣" → "cả"). Lynk Key và Telex của Apple đều gặp. Log của Lynk Key chỉ có `pass`. Hiện tượng hết khi tắt "Correct Spelling Automatically". Với bàn phím U.S. thì chưa kiểm. macOS sửa chữ sau khi Lynk Key đã trả đúng chữ, nên bản sửa đè lên kết quả gõ đúp ("carr" → "car").
- Chữ cái đứng một mình cũng bị đổi ("Mình chọn phương án d." → "Mình chọn phương án Đ.").
- Từ quên dấu có thể bị sửa thành một từ khác ý người gõ ("Bé xây lâu đài cat␣" → "cắt"). Nếu người gõ quay lại thêm dấu lúc đó, Lynk Key tính trên chữ đang hiện ("cắt" + ⌫s → "căts"). Lynk Key không đoán từ người gõ định viết.
- Tự sửa cũng sửa các từ trả về chuỗi phím (đo 12/11/2026 trên bản trả cả "ddep" và "vieet" về phím; D4 giờ giữ "đep", "viêt" và hai từ này chưa đo lại; `typing/run.sh --keys`, 30 ms, một lượt mỗi câu). Mail sửa "ddep" → "đẹp", "vieet" → "việt", "ddungsg" → "đúng". Notes sửa "vieet" → "việt", "ddungsg" → "đúng", nhưng "ddep" → "đé". Ở hai app này, với ba từ thử và một lượt mỗi câu, tự sửa che phần lớn nhóm lỗi K1 ([`EditingTypedText.md`](research/EditingTypedText.md) mục 3). Số đo này chưa đủ để nói cho các app khác có tự sửa. Ở ứng dụng không có tự sửa (Chrome, trình soạn thảo mã), nhóm lỗi này vẫn còn.
- Các ca đã thấy đều là chữ còn thiếu dấu lúc bấm dấu cách. Từ đã gõ dấu ngay trong từ không bị sửa ở lần đo nào ("Bé xây lâu đài cats␣" → "cát", gõ tay).
- Có một ngoại lệ. Ngày 23/11/2026 (máy M3 Max, macOS 27.2.1), Notes sửa "mình đi" thành "mình dì" trong chuỗi `std` ở 30 ms, với cả Lynk Key (3/3) lẫn Telex của Apple (1/1). Log của Lynk Key cho thấy "đ" được thay đúng chỗ và không còn phép thay nào ở từ đó. Ngày 22/11, cùng ô vẫn ra "đi". Ngày 13/12/2026 (máy M3 Max, macOS 27.2.1, bộ hồi quy với bản Release của `5c52b8b`), TextEdit cũng sửa "đi" thành "dì", với cả Telex của Apple. Vì sao hệ thống bắt đầu sửa từ này thì chưa rõ.
- Hệ thống hiện chữ định sửa trong một bong bóng dưới từ khi người gõ dừng sau từ đó. Dấu cách chấp nhận chữ trong bong bóng.
- Giới hạn và cách Lynk Key xử lý nằm ở D4 (đoạn "Giới hạn đã biết") và D20 (ý "Từ hệ thống vừa sửa"). Người dùng hoàn tác bằng ⌘Z hoặc bấm vào chữ bị sửa.
- Tự sửa là thuộc tính của từng ô, do ứng dụng quyết định (ví dụ `NSTextView.isAutomaticSpellingCorrectionEnabled`, https://developer.apple.com/documentation/appkit/nstextview/isautomaticspellingcorrectionenabled). Vì vậy ứng dụng không dùng hệ thống văn bản của Apple có thể không bị (suy luận).
- Câu mẫu của `typing/run.sh` đặt "carr" trước câu tiếng Việt để né hiện tượng này (chú thích đầu script).

### 6.2 Ứng dụng áp phím bất đồng bộ

- Chromium, Electron và Terminal áp phím bất đồng bộ. Khi phím đến dồn hay app bận, `selectedRange` trả vị trí cũ. Ảnh chụp cũ này không cập nhật trong lúc `handle` đang chạy: hỏi lại 10 lần, cách nhau 2 ms, vẫn y nguyên.
- Ngày 03/12/2026, trên máy M1 Pro, Lynk Key hỏi lại mỗi 2 ms trong 20 ms ngay sau lần đọc của phép chứng minh app chậm. Câu trả lời không đổi lần nào ở Terminal 2.15 khi phím dồn 10 ms (0/53, trong đó 33 lần app chậm thật), ở Chrome 158 (0/3) và ở Firefox 161 (0/19) khi trang bận ([`UnseenEdits.md`](research/UnseenEdits.md) mục 2).
- Nguyên nhân không phải do thiếu quyền Trợ năng. Bộ gõ không có quyền đó mà vẫn đúng khi phím không dồn, như Terminal đúng 9/9 ở 30 ms (13/12/2026, mục 5.5).
- Lynk Key xử lý theo D11 ý "App trả lời chậm" (cơ chế ở [`Architecture.md`](Architecture.md) mục "App trả lời chậm"). Lynk Key vẫn hỏi `selectedRange` ở phím có thay chữ và tự theo dõi vị trí con trỏ. Khi vị trí app trả khác, Lynk Key đọc chữ trước con trỏ một lần để chứng minh app chỉ chưa áp các thao tác vừa gõ, rồi thay ở vị trí tự theo dõi. Nếu không chứng minh được thì Lynk Key dựng lại hoặc reset.
- Ở các app đã đo, chữ tiếng Việt đúng, trừ app bỏ qua vùng thay (mục 6.8) và Terminal. Ở 30 ms, Terminal đúng trừ các phím nó không đưa cho bộ gõ. Ở 120 ms, ⌫, ⌃W và ⌃U đều làm Lynk Key ra sai chữ (mục 6.5). Khi phím dồn dưới 30 ms, Terminal còn có lượt sai (mục 5.5).
- Lynk Key không dùng ba hướng sau. Hướng thứ nhất tự cộng dồn vị trí từ một vị trí gốc thay vì hỏi, nhưng vị trí gốc cũng là ảnh chụp cũ. VS Code còn đổi gốc toạ độ. Hướng thứ hai chờ ứng dụng rồi hỏi lại. Hướng thứ ba so chữ trước con trỏ bằng `attributedSubstring` làm phép thay, nhưng Safari trả chữ cũ, nên cách này hỏng cả Safari.
- Dữ liệu công khai không cho biết người gõ tay có khi nào gõ hai phím cách nhau dưới 10 ms hay không ([`CompetitorComparison.md`](research/CompetitorComparison.md) mục 3). Một người gõ tiếng Việt trong một phiên (02/12/2026, máy M1 Pro) có 4 trong 601 khoảng cách dưới 10 ms. Lúc tới bộ gõ, không khoảng nào dưới 2 ms. Phím lặp khi giữ phím, máy dưới tải hay ứng dụng tạm đứng có thể làm phím đến dồn (suy luận).

### 6.3 Ô mật khẩu

Ở ô nhập bảo mật, ví dụ ô mật khẩu trong Safari, macOS giữ bàn phím `com.apple.keylayout.US` (nguồn mà TIS báo). Lynk Key không nhận phím nào. Đây là hành vi của hệ thống, không phải lỗi (gõ thử trên máy thật ngày 30/10/2026).

### 6.5 Terminal không gửi ⌫ và các phím không phải ký tự cho bộ gõ

Terminal xử lý ⌫ mà không đưa phím cho bộ gõ, nên Lynk Key không biết chữ đã bị xoá. Chữ ngay sau ⌫ vẫn như D32, vì Terminal cũng xoá chữ cuối cùng mọi dấu trên chữ đó. Nhưng phím gõ tiếp tính trên từ cũ ("tooi⌫s" ra "tôs"). D20 sau ⌫ cũng không chạy ("hocj"). Lỗi còn ở Terminal 2.15 ngày 03/12/2026 (120 ms, mục 5.5): "hoaf⌫f" ra "hoaf", "hoc ⌫j" ra "hocj". Ngày 12/11/2026 (`hoaf⌫` trong câu, 120 và 30 ms), Terminal ra "ho". Ở các app khác đã đo `hoaf⌫` (mục 5), ⌫ đều tới bộ gõ, kể cả các app có trình soạn thảo riêng như Zed, Xcode, Obsidian và Notion (mục 5.11).

Lỗi này còn làm chữ đã xoá hiện lại. Sau một ⌫ mà Lynk Key không thấy, chữ còn lại trong Terminal trùng một trạng thái cũ trong lịch sử thao tác của Lynk Key. Phép chứng minh app trả lời chậm (D11, ý "App trả lời chậm") coi đó là Terminal chưa áp các thao tác vừa gõ. Lynk Key vì thế thay ở vị trí nó theo dõi và đưa lại chữ đã bị xoá. Phép chứng minh đó giả định app áp đúng các thao tác Lynk Key gửi theo đúng thứ tự. Phép chứng minh không tính tới thao tác Lynk Key không thấy.

- Gõ `ha⌫as⌫as⌫as⌫` ở 120 ms (03/12/2026, máy M1 Pro, Terminal 2.15, Lynk Key bản Release `495145b`, mỗi đoạn đầu một lượt). Sau `ha⌫a`, chữ ra "hâ" thay cho "ha". Sau `ha⌫as`, chữ ra "hấ" thay cho "há". Sau `ha⌫as⌫as`, chữ ra đúng "há". Sau `ha⌫as⌫as⌫as`, chữ ra "hâs" thay cho "há". Cuối chuỗi, chữ ra "hâ" thay cho "h". Telex của Apple ra đúng "há" và "h" ở hai đoạn cuối.
- Bản Debug của `e19c903` ra "hâ" ở cả ba lượt của chuỗi đầy đủ. Log của ba lượt giống nhau. Ở phím a sau ⌫ thứ nhất và thứ ba, Lynk Key chứng minh được app chậm (kind `late`) và thay ở vị trí nó theo dõi. Ở phím a sau ⌫ thứ hai, phép chứng minh không qua, nên Lynk Key dựng lại từ chữ của Terminal (kind `resync_pass`) và ra đúng. Lệnh: `scripts/selftest/typing/run.sh --delay 120 --keys "ha⌫as⌫as⌫as⌫" --out DIR --apps terminal`.
- Các phím khác đo ngày 03/12/2026 trên máy M1 Pro, Terminal 2.15, 120 ms, zsh không plugin, với bản Debug có đầu dò tạm, một lượt mỗi ô, riêng ô ⌫ ba lượt. Log perf không có dòng nào cho ⌫, ⌃W, ⌃U, ←, →, ↑ và ⇥, nên Terminal không đưa các phím đó cho bộ gõ.
  - Lynk Key sai ở ⌫ ("hâ" thay cho "h", 3/3), ⌃W ("chào ânh" thay cho "chào anh") và ⌃U ("nh" thay cho "anh"). Telex của Apple đúng cả ba.
  - Ở ←, Lynk Key ra đúng "chào" dù phép chứng minh app chậm cũng qua sai, vì Terminal áp vùng thay theo chữ nó giữ. Ở →, ↑ và ⇥, cả hai bộ gõ đúng, vì chữ các phím này để lại không trùng trạng thái cũ nào.
  - Ở mọi lần phép chứng minh qua sai, chữ trước câu trả lời là phần đầu của chữ Lynk Key đã gõ (5/5), y như chữ Firefox trả khi trang bận. Cơ chế, các tín hiệu đã thử và đề xuất sửa D11 nằm ở [`UnseenEdits.md`](research/UnseenEdits.md). Lệnh: `scripts/research/terminal-unseen-keys/run.sh --all`.

### 6.8 Terminal bỏ qua vùng thay; gạch chân không sửa được từ đã chốt

- Cơ chế (đọc từ mã) và các hướng đã xét nằm ở [`GhosttyInput.md`](research/GhosttyInput.md) cho Ghostty và [`TerminalAndUnderline.md`](research/TerminalAndUnderline.md) cho xterm.js. Chuỗi phím và đáp án nằm ở `scripts/research/terminal-underline/run.sh`. Quyết định là D43.
- Ghostty 1.4.0 không thay theo `replacementRange` và báo `selectedRange` là `{0,0}`. Đây không phải trường hợp app trả lời chậm (mục 6.2), nên hỏi lại bao lâu cũng không đúng. Lynk Key không xử lý riêng (D43): thay tại chỗ sai và gạch chân đúng. Ghostty mang nhãn "Đề xuất". Số đo nằm ở mục 5.6.
- Terminal Reworked của WebStorm 2026.3 cùng loại. Thay tại chỗ ở đó sai, còn gạch chân đúng (mục 5.9). Terminal này không gắn nhãn (D43).
- Terminal dựng bằng xterm.js cho thay tại chỗ sai và gạch chân đúng, kể cả ở trình soạn thảo cùng cửa sổ khi chuyển ô. Số đo nằm ở mục 2 của `TerminalAndUnderline.md`. Terminal tích hợp của VS Code thuộc loại này. Cursor và app Claude dùng cùng cơ chế nhưng chưa đo. Các app này không gắn nhãn (D43).
- Ô lệnh của Warp 0.2026.12.16 cũng báo `selectedRange` là `{0,0}`. Ở đó Lynk Key không thay mà để phím đi nguyên, còn gạch chân đúng. Warp mang nhãn "Đề xuất" và cũng nuốt Return ngay sau từ gạch chân (mục 5.14).
- Ghostty nuốt Return ngay sau khi chốt chữ gạch chân, với Lynk Key và với Telex của Apple. Đây là lỗi của Ghostty. Tình trạng bản sửa của Ghostty nằm ở [`GhosttyInput.md`](research/GhosttyInput.md) mục 4.
- Gạch chân (D13) không có D20. Khi ⌫ về từ đã chốt hay ← vào giữa từ rồi gõ dấu, chữ ra là chữ gốc ("baj", "tôsi"). Telex của Apple cũng vậy. Ứng dụng thay tại chỗ đúng (như Sublime Text) không nên bật gạch chân.

### 6.10 WebStorm vẽ vùng thay như vùng chọn trong một khung hình

- Trong trình soạn thảo của WebStorm, vùng chữ Lynk Key sắp thay đôi khi hiện nền xanh của vùng chọn trong một khung hình hiển thị (khoảng 16 ms). Khung kế tiếp đã có chữ mới. Chữ cuối cùng luôn đúng. Vùng xanh trùng đúng vùng thay, như "ơi" trước khi thành "ời" ở phím `f` của "trowif" và "ep" trước khi thành "ẹp" ở phím `j` của "ddepj". Nền editor, các ký tự khác và con trỏ không đổi. Màn hình cũng không có gạch chân của chữ đang soạn.
- Đo ngày 12/12/2026 trên máy M3 Max, macOS 27.2.1, WebStorm 2026.3.1 (WS-263.8311.213, JetBrains Runtime 25.0.5.1 b635.102), với bản Release `5c52b8b` ở chế độ Telex. Phép đo quay màn hình ở 60 hay 120 khung một giây, rồi dò từng khung của dòng chữ tìm màu vùng chọn. Bộ dò bắt được vùng chọn ⌘A lúc script đọc lại chữ ở mọi khung.
  - Khi gõ nhanh, 50 ± 20 ms một phím, câu "Hoom nay trowif ddepj, chungs tooi cungf nhau hocj tieengs Vieejt vaf vieets max nguoonf mowr. " gõ hai lần vào tệp `.txt` trống của một dự án đã tin cậy. 2 trong khoảng 38 lần thay hiện vùng chọn. Cả hai rơi vào phím dấu giữa từ, ở lần thay thứ ba và thứ tư của lượt.
  - Khi gõ chậm, 400 ms một phím, câu "Tooi yeeu tieengs Vieejt " trong tệp `.txt` của dự án tạm và câu "Tooi yeeu tieengs Vieejt nhaats " trong tệp `.ts` của dự án đã tin cậy cho 0 trong 14 lần thay. Số lần còn ít, nên chưa nói được gõ chậm thì không bao giờ hiện.
  - Telex đơn giản chưa đo. Cả hai chế độ thay chữ qua cùng một đường, nên kết quả có lẽ giống nhau (suy luận).
- Cơ chế nằm ở [`JetBrainsInput.md`](research/JetBrainsInput.md) mục 1.2. JetBrains Runtime làm vùng thay bằng hai bước, chọn vùng rồi gõ chữ mới. Giữa hai bước có một lúc vùng thay đang được chọn. WebStorm đôi khi vẽ đúng lúc đó lên màn hình. Mọi bộ gõ gửi vùng thay vào WebStorm đều qua hai bước này. Ứng dụng áp vùng thay ngay (như VS Code) không có bước chọn.
- Lynk Key không xử lý riêng, vì chữ luôn đúng và vệt chỉ dài một khung hình. Mọi cách đổi ở phía Lynk Key đều đổi cơ chế đã chốt. Gạch chân (D13) hiện suốt lúc gõ. Vùng thay ngắn hơn vẫn phải chọn ít nhất một ký tự. Giả lập ⌫ thì trái với thay tại chỗ. Muốn hết vệt thì JetBrains Runtime phải chọn và gõ chữ trong cùng một việc trên luồng giao diện.
- Lệnh dựng lại: mở một tệp `.txt` trống trong WebStorm, quay màn hình chứa cửa sổ đó (ví dụ `ffmpeg -f avfoundation -framerate 120 -pixel_format nv12 -i "<số màn hình>:none" -c:v h264_videotoolbox -b:v 60M build/flash.mp4`), rồi chạy `scripts/selftest/typing/run.sh --delay 50 --jitter 20 --keys '<câu trên, hai lần>' --apps focused`.

### 6.11 Lỗi gõ chỉ gặp ở điều kiện dựng ra (mức 3 của D13)

Các lỗi dưới đây chỉ gặp ở điều kiện vượt mức dùng thật, nên theo D13 ý "Mức của lỗi gõ" chúng không chặn mốc hay bản phát hành. Mỗi lỗi ghi điều kiện sai, ranh giới mà Lynk Key đúng và cơ chế. Lỗi nào gặp ở điều kiện nhẹ hơn ranh giới hay có người dùng báo thì lên mức và thành việc mở ở [`Progress.md`](Progress.md).

- **Chrome, ⌘A rồi gõ đè khi trang treo.** Ở `--busy 900:1000`, hai ca ⌘A sai 7/12 lượt ("Chúc mưngf", "Chucs mừng"); ở 600:1000, `select-all` sai 1/3. Ranh giới: ở 300:1000 đúng 3/3, khi trang rảnh đúng 12/12. Cơ chế: sau phím tắt, Lynk Key chỉ cho câu trả lời chậm tối đa hai thao tác so với vị trí neo (D11 ý "Sau phím tắt"), còn trang treo chậm tới bốn thao tác. Telex của Apple ở cùng điều kiện mất ⌘A. Số đo ở mục 5.2.
- **Chrome ở 1 ms khi trang rảnh.** Bản Release có lượt thay nhầm chữ ở đầu câu (sai 2/10). Ranh giới: đúng mọi lượt ở 30–2 ms. Cơ chế: câu trả lời cũ kéo dài quá số thao tác Lynk Key nhớ, nên phép chứng minh app chậm không còn đủ thao tác ([`ChromeStaleAnswerPastEditLimit.md`](research/ChromeStaleAnswerPastEditLimit.md) mục 17; lượt sai ở 1 ms chưa có log). Số đo ở mục 5.2.
- **Chrome ở 10 ms, ⌘Z, ⌘⇧Z rồi gõ (`undo-redo`).** Sai 6/6 lượt ở bản `9faad69` ("Hôm nay trời đẹpáqua"), chưa tái hiện sau 4 lượt ở 10 ms từ khi Lynk Key giữ chữ tới bản sao ⌘. Ranh giới: đúng ở 80 ± 30 ms, khi trang rảnh lẫn khi trang bận 900:1000. Cơ chế: Chrome áp Undo, Redo sau các chữ gõ tiếp và không báo vùng chọn mới sau đó ([`ChromeShortcutOrder.md`](research/ChromeShortcutOrder.md) mục 1.4). Số đo ở đầu mục 5, đoạn "Phím tắt ⌘ rồi gõ tiếp".
- **VS Code ở 10 ms, mọi ca gõ trong một cửa sổ (`select-word`).** Sai 2/6 lượt ("tuyeetj"). Ranh giới: cách mở lại cửa sổ cho từng ô, là cách của bộ hồi quy, đúng 18/18 ô ở 10 ms, và Telex của Apple ở cùng cách đúng 3/3. Cơ chế chưa rõ ([`TypingTestAppReuse.md`](research/TypingTestAppReuse.md) mục 4.1).

## 7. Còn mở

Mục này là danh sách duy nhất các việc còn mở của trang. Lỗi của Lynk Key đang sửa trong M11 dẫn tới [`Progress.md`](Progress.md) mục "Việc mở". Lỗi gõ mức 3 của D13 nằm ở mục 6.11. Các việc còn lại chưa gắn mốc. Người thử báo lỗi thay vì đo trước ([`Roadmap.md`](Roadmap.md) mục "Tồn đọng chưa gắn mốc").

Lỗi của Lynk Key trong M11:

- Ở Zed, khi mọi phím sau Return đều được chèn nguyên rồi từ kết thúc bằng mũi tên, click hay phím tắt, Lynk Key không đọc lần nào, nên từ trước Return giữ nguyên chữ đang hiện (suy luận từ mã, chưa đo; mục 5.13).
- Ở trình soạn thảo của Cursor, cài đặt `off`, còn thế hoà ở đầu văn bản và ca "đeeuf" (mục 5.4).

Chưa gắn mốc:

- Ở Chrome, lần hỏi khi ⌘ nhả ra (D11, ý "Sau phím tắt") còn chạy sau phím tắt mà bộ gõ đã thấy ở 1/12 ô khi trang rảnh; chữ không sai, nên đây là lời gọi thừa theo N3 chứ không phải lỗi gõ (đầu mục 5, đoạn "Phím tắt ⌘ rồi gõ tiếp").
- Với Google Docs (Chrome và Safari), cần tìm cách sửa khi bộ gõ chỉ thấy một ký tự trước con trỏ (mục 5.10). Các đường đã xét nằm ở [`WebEditorInput.md`](research/WebEditorInput.md) mục 10. Sửa nhiều bước và gửi thẳng vùng thay rộng hơn đều đã đo và không được (mục 10.6 của file đó).
- Các ứng dụng chưa đo (mục 3) là Arc, JetBrains IDE trừ WebStorm, iTerm2, Telegram Desktop, Slack, Microsoft Teams, Word, Excel, PowerPoint, Pages, Numbers, Keynote, Google Sheets, Messages, Spotlight, Finder, Figma, Raycast, Alfred và phần còn lại của Mail. Các ứng dụng Electron đáng thử thêm là Claude (`com.anthropic.claudefordesktop`), GitHub Desktop (`com.github.GitHubClient`) và Postman (`com.postmanlabs.mac`). Ngoài ra còn Zoom (`us.zoom.xos`).
- VS Code khi app bận chưa đo.
- Click reset chưa đo. Mũi tên rồi thêm dấu (D4 × D20) là ca `arrow-edit` của bộ hồi quy, đã đo ở 9 ô ngày 21/12/2026 và ở Brave, Vivaldi, Zen ngày 15/12/2026 (đầu mục 5, mục 5.1, 5.2).
- Ở thanh địa chỉ tab mới của Chrome, "vieetj" giữ nguyên một lần khi gõ tay (02/11/2026, phiên bản Chrome không ghi). Lỗi chưa tái hiện ở các lượt thử lại cùng ngày, nhịp 150 tới 15 ms, có và không có ⌘L.
- Với tự sửa chính tả của macOS (mục 6.1), còn phải biết ứng dụng nào bật nó và từ nào bị sửa.
