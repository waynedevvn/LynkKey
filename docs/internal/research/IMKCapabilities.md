# Khả năng của InputMethodKit so với cách Lynk Key đang dùng

Tài liệu này kiểm toán các API của InputMethodKit (IMK) và phía app (`NSTextInputClient`, `NSTextInputContext`) để tìm API của Apple có thể sửa các lỗi đang mở thay cho cách vá vòng. Danh sách lỗi đang mở nằm ở [`docs/internal/Progress.md`](../Progress.md) mục "Việc mở". Tài liệu không chép lại điều đã ghi ở [`docs/internal/research/IMKAPINotes.md`](IMKAPINotes.md), gồm tham số nil, TSMDocumentAccess, cặp surrogate, kết nối `IMKServer` và sandbox. Người góp mã đọc tài liệu này trước khi vá một lỗi tương thích để biết Apple đã có API cho lỗi đó chưa.

Cách ghi nguồn cho từng khẳng định:

- **[Apple]**: header trong SDK `MacOSX27.2.sdk` của Xcode 27.2 (`IMKInputController.h`, `IMKServer.h`, `IMKInputSession.h`, `NSTextInputClient.h`, `NSTextInputContext.h`, `AERegistry.h`) hoặc trang tài liệu của Apple.
- **[WebKit]**, **[Chromium]**, **[VS Code]**: nguồn là mã nhánh main đọc ngày 18/11/2026, có ghi file và tên hàm. Mã này chưa đối chiếu với đúng các bản đã đo là Safari 27.2, Chrome 157 và Cursor 3.30.14.
- **[Đo offline]**: phép đo chạy trên máy M1 Pro, macOS 27.2.1, không mở cửa sổ và không chạm app nào (mục 3.1).
- **[Suy luận]**: ý do tài liệu này rút ra, cần kiểm chứng.

## Hiện trạng (20/12/2026)

**Kết luận chung:** IMK công khai không có API nào sửa thẳng các lỗi đang mở. Mọi lời gọi tới app vẫn chỉ là các lời gọi Lynk Key đã dùng (`selectedRange`, đọc chữ, `insertText`, `setMarkedText`). Các API còn lại là hình học (khung chữ, chỉ số theo điểm), thông tin phiên (bundle ID, độ dài tài liệu) hoặc luồng soạn chữ dựng sẵn mà Lynk Key không cần. Phần có giá trị nằm ở mã của app. Mã WebKit và VS Code cho thấy nguyên nhân hoặc tín hiệu mà Lynk Key chưa dùng.

Các việc còn mở, xếp theo triển vọng:

1. **Cursor trả vị trí theo từ:** mã VS Code cho một giải thích khớp quan sát. Ô nhập dạng `textarea` của VS Code trên macOS chỉ chứa **từ ngay trước con trỏ** khi trình soạn thảo tin là không có trình đọc màn hình. Ở chế độ hỗ trợ trình đọc màn hình, ô đó chứa một trang chữ. Ô dùng EditContext thì chứa các dòng có con trỏ. Bước đo đầu tiên là đọc hai cài đặt `editor.editContext` và `editor.accessibilitySupport` của Cursor, rồi chạy ô `edit` 5 ms một lượt với `editor.accessibilitySupport` đặt "on" và một lượt đặt "off". Chi tiết ở mục 4.6.
2. **Google Docs:** không có API công khai nào cho bộ gõ thấy hay sửa quá cửa sổ một ký tự. Ở docs.google.com, WebKit có một đường riêng báo cho bộ gõ rằng "trang này cần chữ đánh dấu". `IMKTextInput` không có lời gọi đó, nên bộ gõ bên thứ ba không dùng được đường này. Chi tiết ở mục 4.3.
3. **Chữ đánh dấu không gạch chân:** cách này không làm được ở Chromium (đọc mã) nhưng làm được ở WebKit bằng thuộc tính màu chữ (đọc mã). Chữ không gạch chân vẫn là chữ đánh dấu với mọi hệ quả của nó, nên đây không phải hướng sửa. Chi tiết ở mục 3.

Các việc đã giải quyết mà không cần API mới:

- **Safari thay sai khi trang chưa nhận kịp phím:** Lynk Key tự chèn mọi ký tự engine để nguyên (N3 (Ít lời gọi vào ứng dụng đích), 22/11/2026), vì IMK không có cách nào khác giữ thứ tự với các phím đang chờ trong hàng của WebKit. Chi tiết ở mục 4.1.
- **⌫ rồi phím dấu ở Safari khi trang bận:** Lynk Key chờ ⌫ áp xong rồi mới xử lý phím kế (ngoại lệ của N3), còn ⌫ vẫn đi thẳng ở mọi app (D32 (Backspace)). Chi tiết ở mục 4.2.
- **WebStorm reset sau mỗi phím:** lỗi này không xảy ra khi Lynk Key tự chèn ký tự (N3). Lượt đo ngày 01/12/2026 không có reset nào trong lúc gõ và không có lời gọi `commitComposition` nào ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.9). Chi tiết ở mục 4.4.
- **App không gửi `activateServer` sau khi cài lại bộ gõ:** phím đầu tiên của một controller chưa từng kích hoạt tự chạy phần việc kích hoạt với client của chính phím đó. Cách này đã đo trên Safari ngày 01/12/2026. Chi tiết ở mục 4.5.
- **Phím gõ lúc bộ gõ mới đang khởi động:** tiến trình bộ gõ mới cần khoảng một giây để khởi động. Phím gõ trong khoảng đó đi thẳng vào app ở dạng thô. App chủ chạy bản mới ngay sau khi bản cũ thoát, nên bản mới sẵn sàng trước khi người dùng gõ. Lượt đo ngày 01/12/2026 trên Safari cho thấy phím gõ 0,5 giây sau khi cài tới Lynk Key. Chi tiết ở mục 4.5.

Mục 5 ghi một điều mới so với tài liệu khác: Telex của Apple không luôn dùng chữ đánh dấu. Theo commit message của WebKit, Telex đơn giản của Apple gõ bằng `insertText` có vùng thay (thay tại chỗ), kiểm lại bằng `selectedRange` và tự chuyển sang chữ đánh dấu khi app không áp đúng. Ảnh chụp ngày 21/12/2026 ở 19 app cho thấy Telex thường của Apple thay tại chỗ, không gạch chân ở các app của Apple và ở Sublime Text, Zed, Telegram, còn gạch chân ở Chromium và Electron, Firefox, WebStorm, Ghostty và Warp. Nhóm theo bộ máy soạn chữ, không theo hãng làm app.

## 1. Lynk Key đang dùng gì

Danh sách dưới đây kiểm bằng grep trong mã của bộ gõ ở `Apps/LynkKeyInputMethod/Sources/` và `Packages/LynkKeyInputMethodCore/Sources/` (nhánh main, 22/11/2026).

- `LynkKeyInputController` ghi đè `recognizedEvents`, `handle(_:client:)`, `activateServer`, `deactivateServer`, `commitComposition`, `inputControllerWillClose`, `setValue(_:forTag:client:)` và `menu`. Controller này không ghi đè `init(server:delegate:client:)`.
- Mọi lời gọi vào client (`IMKTextInput`) trong lúc gõ đi qua `TimedClient` (`LynkKeyInputController.swift`). Đó là `selectedRange`, `attributedSubstring(from:)`, `insertText(_:replacementRange:)` và `setMarkedText(_:selectionRange:replacementRange:)`. `setMarkedText` chỉ dùng ở chế độ gạch chân, với chuỗi trơn và vùng thay `NSNotFound` (`MarkedComposer.showMarked`).
- Lynk Key gọi `bundleIdentifier()` một lần mỗi lần kích hoạt, trong `readClientApp`. Kích hoạt xảy ra khi có `activateServer` hoặc khi phím đầu tiên tới một controller chưa từng kích hoạt (mục 4.5).
- Lynk Key chỉ hỏi `selectedRange` ở chế độ thay tại chỗ, qua `InPlaceComposer.askSelection`. Lynk Key gọi hàm này ở bốn chỗ. `replace` gọi khi phím thay chữ trước con trỏ mà bước trước chưa hỏi vị trí. `addMarks` gọi cho lần đọc của D20. `checkLockedWord` gọi cho lần đọc của D11 ở từ đã hết hợp lệ. `prepareToTypeAtCaret` gọi cho phím chèn tại con trỏ trong hai trường hợp: ngoại lệ sau ⌫ chưa áp của N3 và ký tự đầu tiên sau phím tắt của D11 (ý "Sau phím tắt"). Chế độ gạch chân không bao giờ hỏi `selectedRange`. Ngoài `askSelection`, `probeField` hỏi thêm một lần ngay sau lần thay khi ô chưa phân loại xong (N3, D4 ý "Ô chọn rồi gõ"). Log hiệu năng của bản Debug không hỏi thêm lần nào.
- Lynk Key dùng `IMKInputController.client()` ở bốn chỗ, đều để chốt hoặc bỏ từ đang gõ ngoài một phím: `quitRequested` (app chủ yêu cầu thoát), `inputSourceDidChange` (đổi nguồn đầu vào mà IMK không báo), `apply` (đổi cài đặt) và `setTypingMethod` (chọn kiểu gõ trong menu).
- `main.swift` tạo `IMKServer(name:bundleIdentifier:)` một lần.

## 2. Bảng API

Cột "Giúp gì" ghi việc mở mà API có thể chạm tới. Lynk Key "—" nghĩa là API không giúp việc nào.

### 2.1 Phía bộ gõ: `IMKInputController` và các giao thức nó nhận

| API | Apple nói gì | Lynk Key | WebKit, Chromium | Giúp gì |
|---|---|---|---|---|
| `handle(_:client:)` | Hàm nhận mọi keyDown và sự kiện chuột dạng `NSEvent`, trả có nếu đã xử lý. Bộ gõ chọn một trong ba cách nhận phím. Hàm này là một cách [Apple] | có | — | cách nhận phím hiện tại |
| `inputText(_:key:modifiers:client:)`, `inputText(_:client:)` | Đây là hai cách nhận phím còn lại. Một cách nhận ký tự kèm mã phím, cách kia nhận chuỗi khi phím không ánh xạ ra lệnh [Apple] | không | — | — |
| `didCommand(by:client:)` | IMK gọi hàm này khi hệ thống ánh xạ phím ra một lệnh (`insertNewline:`, `deleteBackward:`…). Bộ gõ trả không để phím tới app. Hàm chỉ thuộc cách nhận phím theo ánh xạ phím [Apple] | không | Chromium vẫn gửi phím gốc cho trang sau lời gọi của bộ gõ, bất kể bộ gõ nhận phím theo cách nào (`keyEvent:` trong `render_widget_host_view_cocoa.mm`) [Chromium] | — (mục 4.2) |
| `recognizedEvents(_:)` | Mặc định bộ gõ chỉ nhận keyDown. Khi đó IMK tự gửi `commitComposition` lúc người dùng bấm chuột ngoài vùng đang soạn [Apple] | có, thêm chuột và `flagsChanged` (D11, ý "Sau phím tắt") | — | — |
| `activateServer(_:)`, `deactivateServer(_:)` | Hai hàm "kích hoạt" và "thôi kích hoạt" bộ gõ. Header không nói khi nào hệ thống gọi chúng [Apple] | có | — | app không gửi `activateServer` sau khi cài lại bộ gõ, mục 4.5 |
| `init(server:delegate:client:)` | IMKServer tạo một controller cho mỗi phiên nhập của client. Controller lưu client đó [Apple] | không ghi đè | — | mục 4.5 |
| `client()` | Hàm trả client của controller, luôn theo `IMKTextInput` [Apple] | có (`apply`) | — | mục 4.5 |
| `inputControllerWillClose()` | Hàm báo controller sắp đóng [Apple] | có | — | — |
| `commitComposition(_:)` | Client muốn kết thúc phiên soạn ngay. Bộ gõ thường gọi `insertText` rồi dọn bộ đệm [Apple] | có, reset (ở chế độ gạch chân thì chốt chữ đang hiện); ở chế độ thay tại chỗ, khi từ đang gõ sẽ được khôi phục, bộ gõ chờ 30 ms rồi kết thúc từ như ở dấu cách nếu con trỏ còn ngay sau từ hay chỉ cách từ bằng khoảng trắng (D4, ý "Khi app đòi chốt từ") | JBR gửi một lời báo bỏ chữ đang soạn sau mỗi `insertText` ([`docs/internal/research/JetBrainsInput.md`](JetBrainsInput.md) mục 1.2). Lời báo đó tới bộ gõ thành `commitComposition` hay không thì chưa có nguồn | WebStorm, mục 4.4 |
| `updateComposition()` | Hàm gọi `composedString(_:)` rồi gửi cho client bằng `setMarkedText`, kèm `selectionRange()` và `replacementRange()` [Apple] | không | — | — (đây là luồng soạn dựng sẵn, còn Lynk Key tự gọi `setMarkedText`) |
| `composedString(_:)`, `originalString(_:)` | Hai hàm trả chuỗi đang soạn và chuỗi gốc trước khi soạn [Apple] | không | — | — |
| `cancelComposition()` | Hàm thôi soạn và gửi `originalString` cho client bằng `insertText` [Apple] | không | — | — |
| `selectionRange()`, `replacementRange()` | Mặc định con trỏ ở cuối chữ đánh dấu, còn vùng thay là `NSNotFound` (chèn tại con trỏ). Bộ gõ ghi đè `replacementRange()` để đặt chữ đánh dấu ở chỗ khác con trỏ, ví dụ thay một từ bằng từ đồng nghĩa [Apple]. Giá trị mặc định đã đo ở mục 3.1 | không | — | — |
| `mark(forStyle:at:)` | Hàm trả bộ thuộc tính để đánh dấu một đoạn chữ đánh dấu, cho kiểu 3, 4, 5 (`kTSMHiliteSelectedRawText`, `kTSMHiliteConvertedText`, `kTSMHiliteSelectedConvertedText`) [Apple]. Giá trị đã đo ở mục 3.1 | không | mục 3 | — (mục 3) |
| `compositionAttributes(at:)` | Hàm trả thuộc tính thêm (phông, glyph) cho chữ đánh dấu, mặc định rỗng [Apple] | không | WebKit bỏ qua phông và glyph của chữ đánh dấu (`WebViewImpl::setMarkedText`) [WebKit] | — |
| `setValue(_:forTag:client:)`, `value(forTag:client:)`, `modes(_:)` | Hai hàm đầu đặt và đọc trạng thái của bộ gõ. `modes(_:)` trả danh sách mode [Apple] | `setValue` có | — | — |
| `menu()`, `doCommand(by:command:)`, `showPreferences(_:)` | Các hàm cho menu của bộ gõ và hành động trong menu [Apple] | `menu` có | — | — |
| `IMKMouseHandling` (`mouseDown(onCharacterIndex:…)`…) | Giao thức báo chuột tại một chỉ số ký tự trong chữ của client [Apple] | không | — | — |
| `candidates(_:)`, `hidePalettes()`, các hàm của cửa sổ ứng viên | Các hàm cho cửa sổ chọn chữ [Apple] | không | — | — |

### 2.2 Phía bộ gõ: `IMKServer`

| API | Apple nói gì | Lynk Key | Giúp gì |
|---|---|---|---|
| `init(name:bundleIdentifier:)` | Hàm đọc lớp controller từ Info.plist và đăng ký kết nối theo tên. Mỗi phiên của client có một controller. Controller chỉ nhận lời gọi của một phiên [Apple] | có | — |
| `lastKeyEventWasDeadKey()` | Hàm cho biết phím vừa rồi có phải phím chết không [Apple] | không | — |
| `paletteWillTerminate()` | Hàm này chỉ dành cho bộ gõ dạng bảng [Apple] | không | — |

Header không nói sau khi tiến trình cũ thoát, app có nối lại vào tiến trình bộ gõ mới và có gọi lại `activateServer` không. Cách kết nối qua endpoint XPC ghi ở [`docs/internal/research/IMKAPINotes.md`](IMKAPINotes.md) mục "Kết nối của IMKServer và sandbox".

### 2.3 Lời gọi vào client: `IMKTextInput`

Header ghi cho cả nhóm: `selectedRange`, `attributedSubstring(from:)` và `length` cần client hỗ trợ TSMDocumentAccess, nên bộ gõ phải chịu được nil và `NSNotFound` [Apple].

| API | Apple nói gì | Lynk Key | WebKit (Safari) | Chromium | Giúp gì |
|---|---|---|---|---|---|
| `insertText(_:replacementRange:)` | Hàm gửi chữ đã chốt. Vùng thay tính từ đầu tài liệu, còn `NSNotFound` nghĩa là chèn tại vùng chọn [Apple] | có | Lời gọi tới trang ngay, không qua hàng phím (`WebViewImpl::insertText` → `WebPage::insertTextAsync`). Chuỗi rỗng khi có vùng chọn thì xoá lùi một ký tự [WebKit]. Safari 27.2 lại bỏ qua chuỗi rỗng (đã đo, mục 4.2) | Khi có vùng thay, Chromium gửi chữ tới trang ngay. Khi không có vùng thay và đang xử lý phím, Chromium gom chữ lại rồi gửi sau `interpretKeyEvents` (`insertText:replacementRange:`) [Chromium] | Safari, mục 4.1 |
| `setMarkedText(_:selectionRange:replacementRange:)` | Chuỗi trơn có gạch chân mặc định. Vùng thay dùng được khi client hỗ trợ TSMDocumentAccess [Apple] | có (gạch chân) | Khi có vùng thay, trang chọn vùng rồi soạn. Chuỗi rỗng xoá vùng chọn (`WebPage::setCompositionAsync`, `Editor::setComposition`) [WebKit] | Vùng thay chuyển cho trang. Chuỗi rỗng huỷ phiên soạn [Chromium] | ⌫ ở Safari (mục 4.2), mục 3 |
| `selectedRange()` | Hàm trả vùng chọn, tính từ đầu tài liệu [Apple] | có | Lời gọi hỏi trang ngay. Trang trả vị trí của chính nó (`getSelectedRangeAsync`) [WebKit] | Chromium trả bản sao trong view, không hỏi trang (`selectedRange`) [Chromium] | — |
| `markedRange()` | Hàm trả vùng chữ đánh dấu trong tài liệu hoặc `NSNotFound` khi không có [Apple] | không | WebKit hỏi trang [WebKit] | Chromium trả bản sao [Chromium] | — |
| `attributedSubstring(from:)` | Hàm trả chữ kèm thuộc tính. Chuỗi trả về có thể dài hay ngắn hơn vùng xin [Apple] | có | WebKit hỏi trang ngay [WebKit] | Chromium cắt từ bản sao chữ quanh vùng chọn và trả nil ngoài vùng đó [Chromium] | — |
| `string(from:actualRange:)` | Hàm này như trên nhưng trả cả vùng thật của chuỗi trả về [Apple] | không | WebKit trả `actualRange` của trang | `actualRange` là phần giao giữa vùng xin và bản sao, nên lộ ra chỗ bắt đầu của bản sao (`attributedSubstringForProposedRange:actualRange:`) [Chromium] | chẩn đoán Cursor và Google Docs, mục 4.3, 4.6 |
| `length()` | Hàm trả độ dài tài liệu. Lời gọi có thể rất tốn, nên tránh gọi thường xuyên [Apple] | không | — | `NSTextInputClient` của Chromium không có lời gọi tương ứng. IMK trả gì thì chưa rõ | — |
| `firstRect(forCharacterRange:actualRange:)` | Hàm trả khung chữ đầu tiên của vùng, theo toạ độ màn hình [Apple] | không | WebKit hỏi trang [WebKit] | Chromium hỏi renderer **đồng bộ** (`SyncGetFirstRectForRange`), không dùng bản sao [Chromium]. Lượt đo ngày 02/12/2026 (máy M1 Pro, gọi qua IMK) cho kết quả sau. Chrome 158, VS Code 1.148 và Cursor 3.32.24 trả khung toàn số 0 cho vùng (0, 1) và cho ký tự trước con trỏ, ở cả 5 lẫn 30 ms. Safari 27.2 trả khung không hợp lệ (cao −1). Notes trả khung thật, dời theo con trỏ | — (mục 4.3) |
| `characterIndex(for:tracking:inMarkedRange:)` | Hàm đổi điểm trên màn hình ra chỉ số ký tự [Apple] | không | WebKit hỏi trang [WebKit] | Chromium hỏi renderer đồng bộ (`SyncGetCharacterIndexAtPoint`) [Chromium] | — |
| `attributes(forCharacterIndex:lineHeightRectangle:)` | Hàm trả phông, hướng chữ và khung dòng để đặt cửa sổ ứng viên [Apple] | không | — | — | — |
| `validAttributesForMarkedText()` | Hàm trả các thuộc tính client nhận cho chữ đánh dấu. Bộ gõ nên chỉ dùng các thuộc tính này [Apple] | không | gạch chân, màu gạch chân, đoạn soạn, phương án chữ, hoàn tác chèn, **màu nền và màu chữ** (`validAttributesForMarkedTextSingleton`) [WebKit] | gạch chân, màu gạch chân, đoạn soạn và vùng thay (`validAttributesForMarkedText`) [Chromium] | mục 3 |
| `bundleIdentifier()` | Hàm trả bundle ID của tiến trình chứa phiên nhập [Apple] | có, một lần mỗi lần kích hoạt | — | Chrome đôi khi trả nil ([`docs/internal/Architecture.md`](../Architecture.md) mục "Input mode, quy tắc theo app, cài đặt") | mục 4.5 |
| `uniqueClientIdentifierString()` | Theo header, hàm bọc quanh `globallyUniqueString` của `NSProcessInfo` [Apple] | không | — | — | — (không phân biệt được ô nhập) |
| `supportsProperty(_:)` | Hàm hỏi phiên có hỗ trợ một thuộc tính TSM không [Apple]. SDK 27.2 không còn khai các hằng thuộc tính tài liệu TSM. Grep header HIToolbox chỉ thấy hai hằng nguồn đầu vào | không | — | — | — |
| `overrideKeyboard(withKeyboardNamed:)`, `selectInputMode(_:)`, `supportsUnicode()`, `windowLevel()` | Các hàm về bố cục bàn phím, đổi mode, Unicode và mức cửa sổ [Apple] | không | — | — | — |

### 2.4 Phía app: `NSTextInputClient`, `NSTextInputContext`

Các lời gọi của 2.3 tới app thành lời gọi `NSTextInputClient` cùng tên. Điều Apple ghi mà 2.3 chưa có:

- `setMarkedText(_:selectedRange:replacementRange:)`: khi nhận chuỗi trơn, app phải vẽ chữ đánh dấu cho khác đi (`NSTextView` dùng `markedTextAttributes`) [Apple]. Header không nói app làm gì với chuỗi có thuộc tính. WebKit và Chromium dùng thuộc tính gạch chân của chuỗi (mục 3).
- `attributedSubstring(forProposedRange:actualRange:)`: hàm có thể trả nil. App có thể chỉnh vùng thật "theo ranh giới cụm chữ, tối ưu hiệu năng…" [Apple].
- `doCommand(by:)`: app chạy lệnh của phím (`deleteBackward:`…). Bộ gõ không gọi được lời này qua `IMKTextInput`.
- `attributedString()` (tuỳ chọn): hàm trả toàn bộ chữ của tài liệu, nếu app làm được việc đó rẻ [Apple]. `IMKTextInput` không có lời gọi tương ứng.
- `NSTextInputContext.discardMarkedText()`: app báo hệ thống bỏ phiên soạn [Apple]. WebKit gọi nó khi không cho bộ gõ vùng soạn tại chỗ (ô mật khẩu) [WebKit]. Header không nói lời báo này tới bộ gõ thành `commitComposition` hay một lời gọi khác, nên ý này còn là [Suy luận].
- `NSTextInputContext.invalidateCharacterCoordinates()`, `textInputClientDidUpdateSelection()` (macOS 15.4): app báo vị trí, vùng chọn hay chữ đã đổi [Apple]. IMK công khai không có lời gọi nào báo các tin này cho bộ gõ. Theo header, `textInputClientDidUpdateSelection` dành cho Writing Tools.
- `NSTextInputContext.activate()`/`deactivate()`: hai hàm kích hoạt và thôi kích hoạt ngữ cảnh nhập [Apple]. Hai hàm này có lẽ ứng với `activateServer` và `deactivateServer` của bộ gõ [Suy luận].

## 3. Chữ đánh dấu không gạch chân

Mục này trả lời hai câu hỏi. Bộ gõ có thể gửi chữ đánh dấu mà app không vẽ gạch chân không? Nếu được thì cách đó có thay được tại chỗ ở các app sai không?

### 3.1 IMK trả thuộc tính gì

Phép đo [Đo offline] ngày 18/11/2026 dùng một chương trình dòng lệnh không cửa sổ, không nối với app nào. Chương trình tạo `IMKInputController(server: nil, delegate: nil, client: nil)` rồi in `mark(forStyle:at:)` cho kiểu 1–9 và hai giá trị mặc định. Kết quả như sau:

- Kiểu 3, 4, 5 cho đoạn soạn (`NSMarkedClauseSegment`) bằng số kiểu, kèm thuộc tính gạch chân (giá trị 3, 1, 2) và màu gạch chân (xám đậm, đen).
- Kiểu 1, 2, 6, 7, 8 và 9 chỉ có đoạn soạn, **không có thuộc tính gạch chân**. Kiểu 9 là `kTSMHiliteNoHilite`, "đoạn chữ không tô".
- `selectionRange()` mặc định là (0, 0), còn `replacementRange()` mặc định là (`NSNotFound`, `NSNotFound`).

Vậy IMK tạo được chuỗi chữ đánh dấu không mang gạch chân. Cách vẽ chuỗi đó thì do app quyết định.

### 3.2 App vẽ gì

| Chuỗi gửi cho `setMarkedText` | WebKit (Safari) [WebKit] | Chromium [Chromium] |
|---|---|---|
| Chuỗi trơn (Lynk Key hiện nay) | gạch chân mảnh màu chữ | gạch chân mảnh đen |
| Có thuộc tính gạch chân, mọi giá trị (kể cả 0) | WebKit gạch chân nhưng bỏ đoạn có màu gạch chân trong suốt | Chromium gạch chân mảnh hoặc dày. Màu gạch chân trong suốt thì vẽ bằng màu chữ (`StyleableMarker::UseTextColor`), nên gạch chân vẫn hiện |
| Không có thuộc tính gạch chân, không màu nền, không màu chữ (ví dụ chỉ có đoạn soạn, như kiểu 9 ở 3.1) | WebKit không gạch chân nhưng **tô nền vàng nhạt** mặc định cho cả vùng soạn (`TextBoxPainter::paintBackgroundFill`, `CompositionHighlight::defaultCompositionFillColor`) | Blink thêm gạch chân mảnh và màu nền mặc định (`InputMethodController`, nhánh không có đoạn nào) |
| Chỉ có màu chữ (ví dụ màu chữ thường của hệ thống) | WebKit đi đường "tô sáng". Đường này không gạch chân, không tô nền và vẽ chữ bằng màu đã cho (`shouldUseHighlightsForMarkedText`, `compositionHighlights`) | Màu chữ không nằm trong `validAttributesForMarkedText`. Chuỗi không có đoạn gạch chân nên Chromium vẽ như dòng trên |

- Ở AppKit (`NSTextView`), header chỉ nói chuỗi trơn dùng `markedTextAttributes`. Chuỗi có thuộc tính có lẽ vẽ theo thuộc tính đó, nên không gạch chân. Ý này là [Suy luận], chưa đo.
- Trang tự vẽ (Google Docs) vẽ theo cách của nó. Bản thử ngày 26/11/2026 cho thấy Google Docs gạch chân chữ đang soạn với cả năm bộ thuộc tính đã thử, trên cả Chrome và Safari ([`docs/internal/research/WebEditorInput.md`](WebEditorInput.md) mục 10.7).

### 3.3 Kết luận

- Không có cách nào giấu gạch chân ở Chromium (Chrome, Edge, VS Code, Cursor, mọi app Electron). Kết luận này khớp với điều [`docs/internal/research/WebEditorInput.md`](WebEditorInput.md) mục 8 đã ghi. Mục này thêm hai chi tiết. Màu gạch chân trong suốt cũng không giấu được gạch chân. Chromium cũng không nhận thuộc tính màu chữ.
- Ở WebKit, chuỗi chỉ mang màu chữ có thể giấu được gạch chân. Kết luận này mới dựa trên đọc mã, chưa đo. Bản thử ngày 26/11/2026 không thử bộ thuộc tính này mà thử `NSColor.clear` cho màu gạch chân và cho nền. Trang thử của Safari vẫn gạch chân với cả hai, trái với đọc mã ([`docs/internal/research/WebEditorInput.md`](WebEditorInput.md) mục 10.7).
- Google Docs không giấu được gạch chân bằng thuộc tính nào, vì trang tự vẽ chữ đang soạn (cùng mục).
- Chữ không gạch chân vẫn là chữ đánh dấu. Trang vẫn nhận sự kiện soạn chữ (`compositionstart`, `compositionupdate`…). D20 (Thêm dấu cho từ đã gõ) không chạy. Ghostty nuốt phím Return gõ ngay sau từ đang soạn (D43 (Ô bỏ qua vùng thay chữ)). Đổi màu không đổi các điều đó.
- **Đối chiếu:** dùng chữ đánh dấu, có hay không gạch chân, làm cách gõ mặc định ở bất kỳ app nào là đổi D13 (Gạch chân là đường lui cuối cùng) và D5 (Quy tắc theo ứng dụng). Theo D13, thay tại chỗ là cách gõ và gạch chân chỉ do người dùng bật. `docs/Decisions.md` đã loại hướng tự gạch chân ở ô giấu chữ (mục "Đã cân nhắc và loại bỏ").

## 4. Từng việc mở

### 4.1 Safari thay sai khi trang chưa nhận kịp phím

Nguyên nhân và hướng đã chọn nằm ở [`docs/internal/research/LateAnswerFixes.md`](LateAnswerFixes.md) mục 5 và [`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.1. Safari đưa mọi sự kiện phím vào hàng của WebKit. Chỉ phím bộ gõ trả `false` mới mang chữ tới trang. Còn lời gọi của bộ gõ thì tới trang ngay. Lynk Key tự chèn mọi ký tự engine để nguyên bằng `insertText`, ở mọi app (N3, 22/11/2026).

**API nào có thể giúp:**

- Không API nào của `IMKTextInput` cho bộ gõ biết còn bao nhiêu phím đang chờ hay xin app áp hết trước khi trả lời [Apple].
- Mọi lời gọi của bộ gõ (`insertText`, `setMarkedText`, `selectedRange`, đọc chữ) đi cùng một đường tới trang theo đúng thứ tự gọi (`WebViewImpl::insertText`, `selectedRangeWithCompletionHandler`, `attributedSubstringForProposedRange` → `WebPageProxy` → trang) [WebKit]. Vì vậy cách duy nhất giữ thứ tự là để bộ gõ gửi mọi thao tác chữ. Đó chính là hướng bộ gõ tự chèn đã chọn (N3). Không có API nào rẻ hơn thay được hướng này.
- Trả "đã xử lý" cho phím mà không gửi chữ thì không giúp được, vì chữ của phím đó mất.

**Điều có thể đổi trong Safari sau này** [WebKit, lịch sử commit]:

- Cờ `InputMethodUsesCorrectKeyEventOrder` gom các lời gọi `insertText` và `setMarkedText` của bộ gõ trong lúc xử lý một phím vào hàng cùng phím đó. WebKit gửi chúng tới trang kèm phím và giữ đúng thứ tự (`WebViewImpl::interpretKeyEvent`, `insertText`, `setMarkedText`). Khi cờ bật thì:
  - `selectedRange` và đọc chữ trong lúc xử lý phím trả vị trí và chữ **đã cộng** các `insertText` đang gom, kể cả `insertText` có vùng thay (`selectedRangeWithCompletionHandler`, `attributedSubstringForProposedRange`).
  - Trang nhận phím mà bộ gõ chỉ gửi `insertText` (không chữ đánh dấu) như phím thường. Sự kiện `keydown` mang mã phím thật và có `keypress` đi kèm.
- Cờ bật mặc định ngày 08/04/2026 (310826@main) và gây nhiều lỗi với bộ gõ, trong đó có Telex đơn giản của Apple và tiếng Hàn trong Mail. Cờ tắt lại ngày 15/06/2026 (315228@main, "gây quá nhiều lỗi"). Nhánh main hiện để cờ ở `status: unstable`, mặc định tắt. Hàng phím mà Lynk Key đã đo ở Safari 27.2 khớp với cờ tắt.
- Nếu Safari bật lại cờ này thì cách Lynk Key tự chèn vẫn đúng thứ tự. Mọi thao tác vẫn là lời gọi của bộ gõ và đi cùng một hàng [Suy luận]. Khi đó cần kiểm lại một điều: `selectedRange` trong lúc xử lý phím trả vị trí đã cộng chữ vừa gửi, khác Safari hiện nay.

**Đo:** hiện chưa cần đo thêm. Mỗi khi có bản Safari lớn thì chạy lại các ô Safari đã có (ma trận ở `docs/internal/Compatibility.md`).

### 4.2 ⌫ ở Safari và Chromium

**Chromium**: app gửi phím gốc cho trang sau lời gọi của bộ gõ, trừ khi có chữ đánh dấu hay chữ chờ chèn dài hơn một ký tự (`keyEvent:`) [Chromium]. Không API nào của IMK đổi được điều này:

- Nhận ⌫ qua `didCommand(by:client:)` (`deleteBackward:`) thay vì `handle` thì không đổi gì phía Chromium, vì Chromium không xét bộ gõ nhận phím bằng cách nào.
- Mẹo duy nhất theo mã là làm cho phím đó có chữ đánh dấu, tức thêm một `setMarkedText` trong cùng phím. Mẹo này trái N3 (Ít lời gọi vào ứng dụng đích, mỗi phím tối đa một `insertText`) và vẫn là chữ đánh dấu, nên tài liệu này không đề xuất nó.
- Lynk Key không thay chữ khi ⌫ (D32 (Backspace)), nên ở Chromium ⌫ chỉ chạy lệnh xoá của chính app, như ở mọi app khác.

**Safari:** ⌫ vẫn đi thẳng như D32. Lỗi "⌫ rồi phím dấu khi trang bận" đã sửa bằng cách chờ ⌫ áp xong rồi mới xử lý phím kế. Cách này là ngoại lệ của N3, hạn 20 ms ([`docs/internal/research/LateAnswerFixes.md`](LateAnswerFixes.md) mục 5.4). Lynk Key đã loại hướng tự xoá ⌫ ở Safari. Safari 27.2 bỏ qua `insertText` với chuỗi rỗng (đã đo trên bản thử), nên theo hướng đó Lynk Key thay hai ký tự bằng ký tự đầu.

- Theo mã main, `insertText` rỗng có vùng thay lẽ ra xoá được, vì trang chọn vùng thay rồi xoá lùi khi chuỗi rỗng và vùng chọn khác rỗng (`WebPage::insertTextAsync`) [WebKit]. Vậy chuỗi rỗng bị bỏ ở chỗ khác. Chỗ đó có thể là phía IMK trong tiến trình app hay AppKit. Cũng có thể Safari 27.2 khác main. Chưa rõ khả năng nào đúng [Suy luận].
- `setMarkedText("", selectionRange: (0, 0), replacementRange: vùng cần xoá)`: với lời gọi này, trang chọn vùng thay rồi `Editor::setComposition` với chuỗi rỗng xoá vùng chọn (`WebPage::setCompositionAsync`, `Editor::setComposition`) [WebKit]. Chế độ gạch chân của Lynk Key dùng chuỗi rỗng này để xoá chữ đánh dấu, nên biết chuỗi rỗng qua `setMarkedText` tới được app. Theo mã, lời gọi này có một hệ quả phụ: trang nhận một sự kiện `compositionend` không có `compositionstart` đi trước [WebKit].
- **Đo rẻ nhất:** phép đo rẻ nhất là một ô Safari với chuỗi `không⌫g` và `Hoc ⌫j` trên bản Debug, trong đó ⌫ xoá bằng `setMarkedText` rỗng có vùng thay. Phép đo này chỉ đáng làm nếu sau này Lynk Key tự xoá ⌫ ở Safari, vì cách chờ ⌫ hiện dùng đã đúng ở các ô đã đo.
- **Đối chiếu:** cách này vẫn giữ một lời gọi mỗi phím (N3). Cách này chỉ có nghĩa nếu sau này Lynk Key tự xoá ⌫ ở Safari. Hiện ⌫ vẫn đi thẳng.

### 4.3 Google Docs luôn trả vị trí (1, 0)

Các đường đã xét và đã đo nằm ở [`docs/internal/research/WebEditorInput.md`](WebEditorInput.md) mục 10.5 và 10.6, tóm lại như sau. Gửi vùng thay lớn hơn cửa sổ thì hỏng. Trước con trỏ chỉ đọc được một ký tự. Sửa nhiều bước sau khi xử lý phím làm hỏng ô nhập. Safari cũng trả (1, 0). Chữ đánh dấu có vùng thay cũng bị kẹp trong chữ của trang. Mục này chỉ thêm điều mới:

- **WebKit có đường riêng cho docs.google.com** [WebKit]: bảng quirk (`QuirkTable.json`) gắn cho `*://docs.google.com/*` hai hành vi, `InputMethodMustUseCompositionEvents` và `InputMethodUsesCorrectKeyEventOrder`.
  - Hành vi thứ nhất tới bộ gõ qua lời gọi bất đồng bộ `isMarkedTextRequiredForComposition` (`WebViewImpl::isMarkedTextRequiredForCompositionWithCompletionHandler`, `WKWebViewMac.mm`). Qua lời gọi này, trang báo "phải dùng chữ đánh dấu". Lời gọi này thuộc giao thức bất đồng bộ riêng của AppKit, **không có trong `IMKTextInput`** [Apple, header], nên bộ gõ bên thứ ba không hỏi được. Commit 315032@main nói tới "AppKit SPI để tắt nhập không chế độ" (modeless input), tức đường riêng của Apple.
  - Hành vi thứ hai đang tắt cứng (`Quirks::inputMethodUsesCorrectKeyEventOrder` trả không).
  - Vì vậy bộ gõ của Apple có đường để biết Google Docs cần chữ đánh dấu, còn Lynk Key thì không. Số đo cho thấy Telex của Apple gõ đúng ở Google Docs khớp với điều đó (mục 5).
- **Tín hiệu công khai để nhận ra cửa sổ một ký tự** [Lynk Key đo, 22/11/2026]: `length()` trả 0 ở cả Chrome và Safari. Đọc vùng vượt quá chữ có sẵn thì trả nil, không trả vùng giao. Ở Chrome, đọc từ vị trí 1 còn ra chữ dù sau con trỏ không có gì. Tín hiệu ổn định nhất là vị trí vẫn `(1, 0)` sau khi Lynk Key đã chèn vài ký tự ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.10). Đây chỉ là cách nhận ra, không phải cách sửa. Sau khi nhận ra, điều Lynk Key làm được là chuyển sang chữ đánh dấu, tức tự bật gạch chân. Cách đó **trái D13 và D5**.
- **Hình học** (`firstRect`, `characterIndex`): Chromium hỏi renderer đồng bộ nhưng chỉ cho khung và chỉ số trong chữ EditContext của trang, không cho chữ. [`docs/internal/research/WebEditorInput.md`](WebEditorInput.md) mục 10.2 đã ghi điều này. Hình học không giúp thay quá một ký tự.
- **Đo:** phép đo `actualRange` và `length()` đã chạy ngày 22/11/2026 (tín hiệu ở ý trên). Không còn phép đo nào cho thay tại chỗ. Tài liệu này không đo các tuỳ chọn hỗ trợ tiếp cận của Google Docs, vì chúng chỉ là cách vòng người dùng phải tự bật ([`docs/internal/research/WebEditorInput.md`](WebEditorInput.md) mục 10.6 B).

### 4.4 WebStorm reset sau mỗi phím

Khi Lynk Key tự chèn ký tự (N3), WebStorm không reset trong lúc gõ. Lượt đo ngày 01/12/2026 không có reset nào ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.9). Chỉ ⌫, Return, Tab, Esc, mũi tên và phím có ⌘, ⌃, ⌥ đi thẳng. Bản Debug ghi `commitComposition` và `deactivateServer` vào log. Lượt đo đó ở ô `webstorm` không có dòng `commitComposition` nào. IMK không cho bộ gõ biết vì sao `commitComposition` tới (bấm chuột, đổi ô hay lời báo của JBR) [Apple]. Nếu reset quay lại thì chẩn đoán bắt đầu từ [`JetBrainsInput.md`](JetBrainsInput.md) mục 4.2.

### 4.5 App không gửi `activateServer` sau khi cài lại bộ gõ

Sau khi cài lại bộ gõ, app đang có ô nhập vẫn gửi phím tới tiến trình bộ gõ mới nhưng không gửi `activateServer`. Hiện tượng này gặp ngày 17/11/2026, 2/2 lần ngay sau `scripts/dev/install-app.sh`, ở Safari và Chrome.

**Cơ chế trong mã Lynk Key** (đọc `LynkKeyInputController`):

- Phần việc kích hoạt nằm trong `LynkKeyInputController.activate`. Hàm này đọc bundle ID của app (`clientApp`), áp quy tắc gạch chân theo app (D5), đọc lại cài đặt và đăng ký bộ nghe cài đặt, bộ nghe nguồn đầu vào và bộ nghe yêu cầu thoát.
- Nếu chỉ `activateServer` gọi `activate` thì controller nhận phím mà không có `activateServer` sẽ không biết app (`app=?`), không áp quy tắc gạch chân, không nghe đổi cài đặt và không nghe yêu cầu thoát. Kiểu gõ và D20 vẫn đúng, vì controller đọc cài đặt lúc IMK tạo nó.

**Lynk Key làm gì:**

- Phím đầu tiên của một controller chưa từng kích hoạt chạy `activate` với client của chính phím đó, rồi mới xử lý phím (`ClientActivation.keyNeedsActivation`). Quy tắc gạch chân của app áp từ chính phím này. Log Debug ghi `activate-first-key` thay cho `activate`.
- Mỗi lần `activateServer` vẫn là một lần kích hoạt đầy đủ, kể cả khi phím đầu đã kích hoạt controller trước đó. Bộ gõ reset từ đang gõ (D4) và đọc lại bundle ID một lần. Các bộ nghe đã đăng ký thì không đăng ký lại.
- `deactivateServer` không xoá trạng thái kích hoạt. Phím đến sau `deactivateServer` không kích hoạt lại, còn `activateServer` kế tiếp kích hoạt như mọi lần.
- Bộ gõ đọc bundle ID ở phím đầu, không ở `init(server:delegate:client:)`. Header nói controller lưu client lúc IMK tạo nó và `client()` trả client đó [Apple], nhưng không nói từ lúc nào client trả lời được `bundleIdentifier()`. Lúc phím tới thì client vừa gửi chính phím đó [Suy luận].
- `ClientActivationTests` kiểm phần quyết định với client giả: phím đến trước mọi lần kích hoạt thì cần kích hoạt, quy tắc gạch chân áp từ phím đó, các phím sau không đọc lại bundle ID, còn `activateServer` đến sau đọc đúng một lần.

**Đối chiếu:** mỗi lần kích hoạt có một lời gọi `bundleIdentifier()`, không theo phím. N3 giới hạn lời gọi khi gõ (`insertText`, `selectedRange`, đọc chữ), còn lời gọi này chỉ chạy một lần mỗi lần kích hoạt như ở `activateServer`. Cách này không trái quyết định nào.

**Đo trên app thật** (01/12/2026, máy M1 Pro, macOS 27.2.1, Safari 27.2, bản Debug). Safari ở trước, với một ô `textarea` có focus. Sau khi cài lại bộ gõ, System Events gửi phím mà không đổi focus. Ở phím đầu mà Lynk Key nhận, log ghi `activate-first-key` với `app=com.apple.Safari` (3/3 lượt), tức client trả bundle ID ngay ở phím đầu. Không có bước kích hoạt ở phím đầu thì log ghi `app=?` và không có lần kích hoạt nào (3/3 lượt). Chrome không đo riêng, vì đường sửa không phụ thuộc app và cách đọc bundle ID giống lần kích hoạt thường. Chạy `scripts/selftest/typing/run.sh` ngay sau khi cài thì lỗi không hiện, vì script đưa app ra trước nên app gửi `activateServer`.

**Phím gõ lúc tiến trình bộ gõ mới đang khởi động** (01/12/2026, Safari 27.2, có video của lượt tái hiện). Cài lại một bản khác làm tiến trình cũ dừng. Nếu app chủ không tự chạy bản mới thì tiến trình mới chỉ chạy khi có phím tới và sẵn sàng sau khoảng một giây. Các phím gõ trong khoảng đó đi thẳng vào app ở dạng thô. Log của Lynk Key không có dòng nào cho chúng. Vì vậy chuỗi " vieetj " gõ 2 giây sau khi cài ra "vieetj".

Khi chữ đứng trước là tiếng Việt, tính năng tự sửa chính tả của macOS sửa chữ thô đó thành "viết" ngay ở dấu cách và đánh dấu từ vừa sửa bằng gạch chân màu xanh (giới hạn tự sửa chính tả ở D4). Ở ô trống hay đầu một dòng mới, chữ giữ nguyên "vieetj". Lần gõ thứ hai, 3 giây sau, luôn ra "việt". Cài lại đúng bản đang chạy thì tiến trình không dừng nên không có phím nào bị bỏ qua. Kích hoạt ở phím đầu không đổi điều này.

**Lynk Key làm gì:** khi tiến trình bộ gõ cũ đang chạy lúc thay, app chủ chạy bản mới ngay sau khi bản cũ thoát, trước khi người dùng gõ (D37 (Cài bộ gõ), `SystemInputMethodInstaller.startReplacement`). Cách app chạy bộ gõ nằm ở [`docs/internal/Architecture.md`](../Architecture.md) mục "Khởi chạy bộ gõ". Lượt đo dưới đây chạy bộ gõ bằng `NSWorkspace.openApplication`. Cách `/usr/bin/open` mà app dùng cho cùng độ trễ khởi động ([`InputMethodInstall.md`](InputMethodInstall.md) mục 6). Mọi lần thay đều đi đường này. `reconcile` chạy lúc mở app sau khi cập nhật qua Sparkle hay sau `scripts/dev/install-app.sh`, còn `install()` chạy khi bấm nút "Cài lại".

**Đo trên app thật** (01/12/2026, máy M1 Pro, macOS 27.2.1, Safari 27.2, bản Debug, có video). Safari ở trước, với một ô `textarea` có focus và bộ gõ cũ đang chạy. Phép đo cài bằng `scripts/dev/install-app.sh --no-build --debug` trong 3 lượt. Mỗi lượt gõ " vieetj " 0,5 giây sau khi cài xong. Dòng reconcile ghi `launch=started`. Tiến trình mới chạy 0,07–0,12 giây sau đó, trước khi cài xong. Lynk Key nhận mọi phím của lần gõ đầu (`activate-first-key` cùng các dòng phím trong log), nên từ ra "việt" mà không có gạch chân tự sửa của macOS (3/3 lượt). Ở bản `fe755cf`, nơi app chủ không tự chạy bản mới (cùng lượt đo), tiến trình mới chỉ chạy 0,7–1,5 giây sau khi cài xong, tức sau phím đầu. Khi đó lần gõ đầu đi thẳng vào app ở dạng thô (3/3 lượt).

### 4.6 Cursor trả vị trí theo từ

Trình soạn thảo Cursor 3.30.14 có lúc tính vị trí từ đầu văn bản, có lúc từ đầu từ ([`docs/internal/research/LateAnswerFixes.md`](LateAnswerFixes.md) mục 2). Phép đo ngày 17/11/2026 trên máy M1 cho thấy các lượt buổi sáng tính từ đầu văn bản, còn 7/7 lượt buổi chiều tính từ đầu từ.

**Mã VS Code giải thích được hiện tượng này** [VS Code]. Cursor là bản tách từ VS Code, nhưng tài liệu này chưa đối chiếu mã của Cursor. VS Code có hai cách nhận chữ từ bộ gõ, chọn bằng cài đặt `editor.editContext`:

- **EditContext** (`NativeEditContext._getNewEditContextState`): chữ đưa cho trình duyệt là các dòng có vùng chọn, từ cột 1. Vị trí tính từ đầu dòng. Ở tài liệu một dòng (như ô đo), đầu dòng là đầu văn bản.
- **Ô `textarea` ẩn** (`TextAreaEditContext`, hàm `getScreenReaderContent`):
  - Trên macOS, khi trình soạn thảo coi là không có trình đọc màn hình (`AccessibilitySupport.Disabled`) và không có vùng chọn, ô chỉ chứa **từ ngay trước con trỏ** (`_getWordBeforePosition`). Khi không có từ, ô chứa một ký tự trước con trỏ. Theo chú thích trong mã, cách này để giữ phím chọn dấu và gợi ý của Bàn phím trợ năng.
  - Trong các trường hợp còn lại (chưa biết hoặc có trình đọc màn hình), ô chứa một trang chữ quanh con trỏ (`SimplePagedScreenReaderStrategy`).
- Chromium trả `selectedRange` và chữ từ bản sao của chính phần tử đó (mục 2.3), nên ở cách thứ hai, khi coi là không có trình đọc màn hình, vị trí tính từ đầu từ. Cơ chế này khớp cả hai quan sát của Lynk Key. Thứ nhất, vị trí về 0 sau mỗi dấu cách. Thứ hai, lần đọc chỉ thấy phần cuối, như "co" ở chỗ đã gõ "ừ co" ([`docs/internal/Architecture.md`](../Architecture.md) mục "App trả lời chậm").
- Khi cài đặt `editor.accessibilitySupport` là "auto", trạng thái trình đọc màn hình đổi theo tin hệ thống báo có công cụ trợ năng đang dùng hay không. Script gõ thử dùng System Events, một client Accessibility, nên có thể làm đổi trạng thái này giữa các lượt [Suy luận]. Chưa rõ vì sao buổi sáng và buổi chiều khác nhau.

**API IMK nào giúp:** không có lời gọi nào cho bộ gõ biết gốc toạ độ của app. `string(from:actualRange:)` cho thấy chỗ bắt đầu của bản sao (mục 2.3) nhưng bản sao ở đây bắt đầu đúng ở đầu từ, nên bộ gõ không phân biệt được ô này với một tài liệu chỉ có một từ. Lynk Key xử lý ô kiểu này theo [`MonacoInput.md`](MonacoInput.md) mục 6 (ô chỉ giữ từ trước con trỏ).

**Đo rẻ nhất:**

1. Đọc cài đặt của Cursor (`editor.editContext`, `editor.accessibilitySupport`) trên máy đo. Không cần chạy gì.
2. Chạy một lượt app thật ở ô `edit` 5 ms trong trình soạn thảo Cursor với hai cấu hình, `editor.accessibilitySupport` "off" và "on", giữ `editor.editContext` như đang dùng. Theo mã, nếu Cursor dùng ô `textarea` thì "off" cho vị trí theo từ (sai như đã đo), còn "on" cho vị trí theo trang (đúng). Nếu Cursor dùng EditContext thì hai cấu hình cho kết quả như nhau và giả thuyết sai.
3. Nếu dự đoán đúng thì lỗi là một chế độ của app. Đổi cài đặt của Cursor là việc của người dùng. N4 (Không tự đổi cài đặt hệ thống) chỉ nói cài đặt hệ thống, nhưng Lynk Key cũng không đổi cài đặt của app khác. Có hướng dẫn hay sửa trong Lynk Key hay không là quyết định của người dùng.

## 5. Điều mới so với tài liệu khác

- **Telex của Apple có chế độ thay tại chỗ.** Commit 313286@main của WebKit (14/05/2026) viết rằng Telex đơn giản của Apple và bàn phím tiếng Hàn 2-Set là bộ gõ "không chế độ" (modeless). Hai bộ gõ này gõ bằng `insertText` có vùng thay (ví dụ thay "v" bằng "vi"). Trong lúc xử lý phím, chúng hỏi `selectedRange` để kiểm chữ đã vào chưa. Nếu thấy chưa thì chúng chuyển sang chữ đánh dấu tới hết phiên. Commit 315032@main nói AppKit có đường riêng để tắt chế độ này, dùng cho Google Docs.
  - Commit nói về Telex **đơn giản**. Telex thường của Apple (`…VietnameseTelex`, bộ gõ đối chứng của Lynk Key) cũng chọn cách gõ theo app, như ảnh chụp dưới đây cho thấy.
  - **Đo trên Telex thường.** Đo ngày 21/12/2026 trên máy M1 Pro, macOS 27.2.1, bằng `scripts/selftest/typing/run.sh --source com.apple.inputmethod.VietnameseIM.VietnameseTelex --shot --delay 120 --keys "Tieengs Vieetj"`. Ảnh chụp cửa sổ ngay sau phím cuối, khi "Việt" chưa chốt. Mỗi app gõ 1 lượt, riêng Safari 2 lượt. Nhóm app không theo hãng làm app mà theo bộ máy soạn chữ:
    - **Thay tại chỗ, không gạch chân:** app áp đúng vùng thay của `insertText` (suy luận từ cách WebKit tả). Đó là Safari 27.2, Notes 4.13, TextEdit 1.21, Terminal 2.15, Mail 16.0, Xcode 27.3 và Pages 16.0 (Pages Creator Studio; bản cũ 14.5 cũng vậy) của Apple, cùng Sublime Text build 4215, Zed 1.33.0 và Telegram 13.3.0. Chữ đọc lại đúng "Tiếng Việt" ở mọi app trong nhóm.
    - **Chữ đánh dấu, có gạch chân:** Chrome 159, Edge 159, ô TipTap trong Chrome (cùng loại ô soạn tin của app Claude), VS Code 1.151 (Chromium), Firefox 162 (Gecko), WebStorm 2026.3.2 (JVM), Ghostty 1.4.0, Warp 0.2026.12.16, Notion 7.48 và Antigravity 2.42 (Electron). Ở Warp, chữ ra đúng "Tiếng Việt" theo ảnh chụp. Ở Chrome, Edge, Firefox, Warp và Antigravity, ⌘A sau đó không chạy nên không đọc lại được chữ ([`ChromeShortcutOrder.md`](ChromeShortcutOrder.md) mục 1.5); ảnh chụp là bằng chứng.
    - Ở Edge, VS Code, Notion và Antigravity, từ đầu ra sai "Têngs" (đọc lại ở VS Code và Notion, ảnh chụp ở Edge và Antigravity), còn từ sau có gạch chân. Kiểu sai này khớp cách WebKit tả, tức thay tại chỗ hỏng ở từ đầu rồi chuyển sang chữ đánh dấu (suy luận, mỗi app một lượt). Ở Chrome và ô TipTap trong Chrome, chữ ra đúng.
    - Không có kết quả: Word 16 (bản chưa có giấy phép chỉ cho đọc).
  - Chữ gạch chân là chữ app đã nhận: nó nằm trong ô, và trang web nhận sự kiện soạn chữ (mục 3.3). "Chưa chốt" nghĩa là app biết chữ đang soạn và bộ gõ còn thay được cả đoạn, nên phím tắt như ⌘A có thể bị bỏ và từ đã chốt không sửa lại được (không có D20).
  - Về D13, cách của Apple là thay tại chỗ rồi tự lùi về chữ đánh dấu khi app không áp đúng, tức tự bật gạch chân. D13 chọn để người dùng tự bật gạch chân theo app.

## Nguồn

Apple:

- Header SDK `MacOSX27.2.sdk` (Xcode 27.2, build 27B52): `InputMethodKit.framework/Headers/IMKInputController.h`, `IMKServer.h`; `Carbon.framework/Frameworks/HIToolbox.framework/Headers/IMKInputSession.h`; `AppKit.framework/Headers/NSTextInputClient.h`, `NSTextInputContext.h`, `NSAttributedString.h`; `CoreServices.framework/Frameworks/AE.framework/Headers/AERegistry.h`.
- IMKInputController: https://developer.apple.com/documentation/inputmethodkit/imkinputcontroller
- mark(forStyle:at:): https://developer.apple.com/documentation/inputmethodkit/imkinputcontroller/mark(forstyle:at:)
- updateComposition(): https://developer.apple.com/documentation/inputmethodkit/imkinputcontroller/updatecomposition()
- cancelComposition(): https://developer.apple.com/documentation/inputmethodkit/imkinputcontroller/cancelcomposition()
- init(server:delegate:client:): https://developer.apple.com/documentation/inputmethodkit/imkinputcontroller/init(server:delegate:client:)
- client(): https://developer.apple.com/documentation/inputmethodkit/imkinputcontroller/client()
- IMKServerInput: https://developer.apple.com/documentation/inputmethodkit/imkserverinput
- commitComposition(_:): https://developer.apple.com/documentation/objectivec/nsobject-swift.class/commitcomposition(_:)
- didCommand(by:client:): https://developer.apple.com/documentation/objectivec/nsobject-swift.class/didcommand(by:client:)
- composedString(_:): https://developer.apple.com/documentation/objectivec/nsobject-swift.class/composedstring(_:)
- IMKStateSetting: https://developer.apple.com/documentation/inputmethodkit/imkstatesetting
- IMKServer: https://developer.apple.com/documentation/inputmethodkit/imkserver
- NSTextInputClient: https://developer.apple.com/documentation/appkit/nstextinputclient
- NSTextInputContext.discardMarkedText(): https://developer.apple.com/documentation/appkit/nstextinputcontext/discardmarkedtext()
- NSTextInputContext.invalidateCharacterCoordinates(): https://developer.apple.com/documentation/appkit/nstextinputcontext/invalidatecharactercoordinates()

WebKit (nhánh main, đọc 18/11/2026):

- https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/mac/WebViewImpl.mm
- https://github.com/WebKit/WebKit/blob/main/Source/WebKit/WebProcess/WebPage/Cocoa/WebPageCocoa.mm
- https://github.com/WebKit/WebKit/blob/main/Source/WebKit/WebProcess/WebPage/mac/WebPageMac.mm
- https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/API/mac/WKWebViewMac.mm
- https://github.com/WebKit/WebKit/blob/main/Source/WebCore/editing/Editor.cpp
- https://github.com/WebKit/WebKit/blob/main/Source/WebCore/rendering/paint/TextBoxPainter.cpp
- https://github.com/WebKit/WebKit/blob/main/Source/WebCore/editing/CompositionHighlight.h
- https://github.com/WebKit/WebKit/blob/main/Source/WebCore/page/QuirkTable.json
- https://github.com/WebKit/WebKit/blob/main/Source/WebCore/page/Quirks.cpp
- https://github.com/WebKit/WebKit/blob/main/Source/WTF/Scripts/Preferences/UnifiedWebPreferences.yaml
- Bật cờ giữ thứ tự mặc định: https://commits.webkit.org/310826@main
- Telex đơn giản và tiếng Hàn trong Mail: https://commits.webkit.org/313286@main
- Telex đơn giản và tiếng Hàn trong Google Docs: https://commits.webkit.org/315032@main
- Tắt cờ giữ thứ tự: https://commits.webkit.org/315228@main

Chromium (nhánh main, đọc 18/11/2026):

- https://chromium.googlesource.com/chromium/src/+/main/content/app_shim_remote_cocoa/render_widget_host_view_cocoa.mm
- https://chromium.googlesource.com/chromium/src/+/main/third_party/blink/renderer/core/editing/ime/input_method_controller.cc
- https://chromium.googlesource.com/chromium/src/+/main/third_party/blink/renderer/core/editing/markers/styleable_marker.cc
- https://chromium.googlesource.com/chromium/src/+/main/third_party/blink/renderer/core/paint/styleable_marker_painter.cc

VS Code (nhánh main, đọc 18/11/2026):

- https://github.com/microsoft/vscode/blob/main/src/vs/editor/browser/controller/editContext/textArea/textAreaEditContext.ts
- https://github.com/microsoft/vscode/blob/main/src/vs/editor/browser/controller/editContext/native/nativeEditContext.ts

Phép đo offline ở mục 3.1 dùng một chương trình Swift một file. Chương trình tạo `IMKInputController(server: nil, delegate: nil, client: nil)` rồi in `mark(forStyle:at:)` với kiểu 1–9 cùng `selectionRange()` và `replacementRange()`. Chương trình biên dịch bằng `xcrun swiftc` và chạy trong terminal. Mã không nằm trong repo. Người cần có thể dựng lại theo mô tả này.
