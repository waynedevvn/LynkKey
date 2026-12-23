# Gõ trong WebStorm (JetBrains Runtime): terminal và trình soạn thảo

Trang này tả đường chữ của bộ gõ đi từ macOS tới terminal và trình soạn thảo của WebStorm, rồi cho biết Lynk Key (thay tại chỗ bằng `insertText(_:replacementRange:)`) ra chữ gì ở đó. Mục 1–3 tả cơ chế đọc từ mã nguồn. Mục 4 ghi kết quả đo. Điều chưa đo được ghi rõ "chỉ từ mã nguồn". Người góp mã đọc khi sửa hoặc đo việc gõ trong WebStorm và các IDE JetBrains.

Phiên bản đã đọc:

- WebStorm 2026.3, build WS-263.7307.202, trong `~/Applications`.
- JetBrains Runtime đi kèm là JBR-25.0.4.1+1-b635.79. File `release` của nó ghi commit nguồn `787be56cf077`, trùng tag `jb25.0.4.1-b635.79`.
- intellij-community nhánh `263.7307`, commit `26051d5` (16/11/2026). Không có tag riêng cho WebStorm 263.7307.202. Các file đọc ở đây không đổi từ tag `idea/263.7307.200` tới commit đó.
- JediTerm 3.76 (bản WebStorm khai báo cho terminal cổ điển), commit `1b354a6`.

Đường dẫn trong bài là tên lớp và hàm. Liên kết cố định theo commit nằm ở mục 7.

## Hiện trạng (20/12/2026)

Lynk Key tự chèn mọi ký tự engine để nguyên (N3). Chỉ các phím mà N3 liệt kê đi thẳng tới app, như ⌫, Return, Tab, Esc, mũi tên và phím có ⌘, ⌃, ⌥. Số đo ngày 17/11/2026 lấy khi ký tự engine để nguyên cũng đi thẳng và AppKit tự chèn chúng. Chữ "phím đi thẳng" ở các số đo đó gồm cả các ký tự này.

Đã đo (mục 4):

- **Ở trình soạn thảo, Lynk Key thay tại chỗ gõ đúng, kể cả khôi phục từ nước ngoài (D4 (Từ nước ngoài)).** Ngày 01/12/2026, trình soạn thảo của WebStorm 2026.3 (WS-263.7307.348) ra đúng "windows car tôi yêu tiếng Việt, Sunrise" ở 80 ms (2/2) và 30 ms (1/1). Trong lúc gõ không có reset nào và không có lời gọi `commitComposition` nào. Bộ hồi quy ngày 20/12/2026 đúng mọi ca ở WebStorm 2026.3.2 ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.9). Chi tiết nằm ở mục 4.4.
- **Ở trình soạn thảo, Lynk Key không khôi phục từ nước ngoài khi gặp Return hay Tab, vì Return hay Tab ngay sau một từ khôi phục làm mất từ đó (12/12/2026).** Khôi phục như ở ô khác thì "Sunrise↩carr " ra "S↩car " (3/3, Telex đơn giản) và "Sunrise⇥carr " ra "    Scarr " (3/3, Telex). Ở ca này, Tab thụt lề dòng và giữ vùng chọn, rồi chữ gõ tiếp đè lên vùng đó. Kết quả khớp mục 3.3. Lynk Key nhận ra ô này bằng lần hỏi `selectedRange` ngay sau lần thay đầu tiên (D4 (Từ nước ngoài), ý "Ô chọn rồi gõ"). Ở mọi lượt, câu trả lời là vùng vừa thay. Với cách này, hai câu trên ra "Sủnise↩car ", "Sủnise", Tab, "car " ở cả Telex và Telex đơn giản (3/3 mỗi câu, mỗi chế độ). Khi lần thay đầu tiên từ lúc kích hoạt chính là lần khôi phục thì từ vẫn mất. Ca này gặp ở Telex, vì Telex đổi "w" đầu từ thành "ư". Ví dụ "windows↩carr " ra "↩car " (3/3). Lynk Key dò loại ô sớm hơn cho ca này (N3 (Ít lời gọi vào ứng dụng đích), ý "Ngoại lệ dò loại ô"), nhưng cách đó chưa đo trên WebStorm. Số đo nằm ở [`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.9.
- **JBR làm vùng thay bằng hai bước, chọn vùng rồi gõ chữ mới** (mục 1.2). Lượt đo 17/11 thấy đúng hai bước này trong trình soạn thảo. Log chẩn đoán hỏi `selectedRange` ngay sau `insertText`, trước khi JBR gửi chữ. Câu trả lời là đúng vùng thay dưới dạng vùng chọn (`after` = `rep`). Chữ cuối cùng đúng chỗ (mục 4.1).
- **Trạng thái giữa hai bước đôi khi lên màn hình (12/12/2026).** Khi gõ nhanh, WebStorm đôi khi vẽ vùng thay đang chọn trong một khung hình hiển thị, trước khi chữ mới tới. Người gõ thấy một vệt xanh của vùng chọn trên đúng các ký tự sắp thay, còn chữ cuối cùng vẫn đúng. Số đo nằm ở [`docs/internal/Compatibility.md`](../Compatibility.md) mục 6.10. Lời gọi chọn vùng và các sự kiện gõ chữ là các việc riêng trên EDT (mục 1.2). Ý cho rằng lần vẽ lại chen vào giữa chúng là suy luận, chưa đo thứ tự trên EDT. Lynk Key không xử lý riêng ca này. Muốn hết vệt thì JBR phải chọn và gõ trong cùng một việc.
- **Ở terminal (Reworked), Lynk Key thay tại chỗ ra "ưindows caảr toôi yeêu tieêngs Vieêtj, Sunủnise"** (17/11, một lượt). Byte xuống pty là đúng chuỗi đó, không có DEL. Đây là ô bỏ qua vùng thay chữ như D43 (Ô bỏ qua vùng thay chữ), khớp cơ chế ở mục 2.2.
- **Gạch chân của Lynk Key đúng ở cả hai ô** (17/11, một lượt mỗi ô). Telex của Apple ra chữ tiếng Việt đúng ở cả hai ô. Bộ gõ này không khôi phục từ nước ngoài, nên cũng ra "ưindows", "Sủnise".
- **Return gõ khi Lynk Key đang bật tới được terminal (17/11).** Sau ⌘V, phím Return của script chạy được ô ghi byte. Lynk Key để phím này đi (dòng `pass` trong log terminal). Vậy nhánh "giữ phím" của JBR không nuốt Return với Lynk Key (mục 1.5, 1.6).
- **Terminal đang dùng là Reworked, chạy trình giả lập Ghostty VT** (mục 2.1). Script đo đọc cùng kết luận từ cài đặt, nhưng chưa xem trên màn hình.
- **Nếu ký tự engine để nguyên đi thẳng cho AppKit tự chèn thì trình soạn thảo mất khôi phục D4** (17/11). Lynk Key bị reset sau mỗi phím như vậy, nên không khôi phục được từ tiếng Anh. Giả thuyết duy nhất khớp mọi quan sát là H1': lời gọi `markedTextAbandoned:` mà JBR làm ở cuối mỗi `insertText` tới Lynk Key thành `commitComposition`, chỉ với chữ AppKit tự chèn. Lượt đo 01/12 khớp dự đoán của H1' nhưng không cho thấy lời gọi đó trực tiếp. Chi tiết nằm ở mục 4.2 và 4.4.

Chỉ từ mã nguồn, chưa đo:

- **Ở terminal Classic (JediTerm), nếu người dùng chọn lại engine này, `selectedRange` luôn là {0, 0}.** Lynk Key không đọc được chữ và vùng thay bị bỏ qua. Ô này cùng kiểu với Ghostty đã đo (D43). Chi tiết nằm ở mục 2.3.
- **Return ngay sau từ đang gạch chân không bị nuốt** (khác Ghostty), vì JBR xếp sự kiện Return sau sự kiện chốt chữ. Chuỗi đã đo không có Return (mục 2.2).

## 1. JBR: từ `NSTextInputClient` tới sự kiện Java

`AWTView` (Objective-C) là `NSView` của mọi cửa sổ Java và cài `NSTextInputClient`. JBR chuyển mỗi lời gọi của bộ gõ qua JNI sang `sun.lwawt.macosx.CInputMethod` (Java). `CInputMethod` hỏi `InputMethodRequests` của component Java đang có focus, qua `sun.awt.im.InputMethodContext`.

### 1.1 Một phím đi qua `keyDown:` thế nào

- `AWTView.keyDown:` bật cờ "đang xử lý phím", rồi gọi `interpretKeyEvents:` để hệ thống đưa phím cho bộ gõ. AppKit áp lời gọi của bộ gõ trong lúc `handle` chạy, trước khi phím tới ứng dụng, nên `selectedRange`, `insertText`… của Lynk Key tới ngay trong bước này.
- Sau đó, nếu không có marked text và cờ "cần sự kiện phím" đang bật, JBR tạo sự kiện phím Java (`deliverJavaKeyEventHelper` → `CPlatformResponder.handleKeyEvent`): một KEY_PRESSED mang mã phím thật, rồi một KEY_TYPED cho **mỗi ký tự** của chuỗi mà `insertText` vừa đưa (`actualCharacters`). Không có chuỗi nào thì KEY_TYPED mang ký tự gốc của phím.
- Có marked text sau `interpretKeyEvents` thì JBR không tạo sự kiện phím Java nào.
- `doCommandBySelector` với `insertNewline:`, `insertTab:`, `deleteBackward:` bật lại cờ "cần sự kiện phím". Phím bộ gõ để đi vẫn tới Java như phím thường.
- Mọi sự kiện Java vào cùng một hàng đợi (`EventQueue`, trong IntelliJ là `IdeEventQueue`). Luồng sự kiện (EDT) xử lý chúng theo thứ tự vào hàng.

Từ mã suy ra hệ quả sau. Nếu bộ gõ nuốt phím mà không gọi `insertText` hay `setMarkedText` thì JBR vẫn gõ ký tự gốc của phím. Với Lynk Key, chỉ nhánh "Từ hệ thống vừa sửa" của D20 nuốt phím như vậy. Nhánh này chỉ chạy sau lần tự sửa chính tả của macOS, mà ô Java không có tự sửa chính tả. Vì vậy trên thực tế không gặp ca này.

### 1.2 `insertText(_:replacementRange:)`

Theo `AWTView.insertText:replacementRange:`:

1. Khi vùng thay có độ dài lớn hơn 0, JBR gọi `CInputMethod.selectRange(vị trí, độ dài)`. Hàm này **không chọn ngay** mà đặt một việc vào cuối hàng đợi EDT (`LWCToolkit.invokeLater`). Việc đó làm như sau.
   - Nếu component là `JTextComponent` hoặc `TextComponent` của AWT, việc đó gọi `select(đầu, cuối)`.
   - Với component khác, việc đó chuyển cho bộ nghe chung `TextInput` của JBR (JBR-7133). Trong IntelliJ, bộ nghe này (`IdeEventQueue.addTextInputListener`) chỉ chọn chữ trong ô tìm nhanh của danh sách và cây (`SpeedSearchSupply`); component khác thì không có gì xảy ra.
2. JBR chọn đường gửi chữ. Khi có marked text hoặc lời gọi tới ngoài lúc xử lý phím, chữ đi đường "bộ gõ phức tạp". `CInputMethod.insertText` tạo một `InputMethodEvent` với toàn bộ chuỗi là chữ đã chốt và tắt tạo sự kiện phím cho phím này. Trong trường hợp còn lại, tức không có marked text và đang trong `keyDown:`, JBR giữ chuỗi làm `actualCharacters`. `keyDown:` biến nó thành các KEY_TYPED (mục 1.1).
3. Cuối cùng JBR gọi `abandonInput:`. Hàm này gửi `markedTextAbandoned:` tới `[NSInputManager currentInputManager]`, rồi chốt marked text còn lại phía Java (không còn gì sau bước 2).

Vậy JBR **có làm theo vùng thay**, nhưng dưới dạng "đổi vùng chọn của component, rồi gõ chữ mới". Có hai điều kiện:

- Component phải biết chọn theo vị trí bộ gõ đưa, tức `select` của `JTextComponent`.
- Phần gõ chữ phải thay vùng chọn. Với KEY_TYPED, điều này tuỳ component xử lý phím có vùng chọn thế nào.

Với lời gọi của Lynk Key trong lúc xử lý phím, thứ tự trên EDT là chọn vùng, rồi KEY_PRESSED của phím, rồi các KEY_TYPED của chữ thay. Lệnh chọn vào hàng trong `interpretKeyEvents`. Sự kiện phím vào hàng sau khi `interpretKeyEvents` xong.

Về lịch sử, JBR-7119 (5/2024) thêm bước chọn vùng, vì khi chọn chữ Hán để thay chữ Hangul/Kana, chữ mới không thay mà thêm vào sau ([JBR-7119](https://youtrack.jetbrains.com/issue/JBR-7119)). JBR-7133 thêm bộ nghe `TextInput` cho component không phải `JTextComponent`, vì Fleet không dùng được bản sửa của JBR-7119 ([JBR-7133](https://youtrack.jetbrains.com/issue/JBR-7133)). Trước đó, JBR bỏ hẳn vùng thay. Đường "chuỗi một ký tự trong lúc xử lý phím" có từ JDK-8195675, sửa lỗi bộ gõ tự viết đưa một ký tự mà bị bỏ qua.

Apple quy định vùng thay đo từ đầu kho chữ của view ([`insertText(_:replacementRange:)`](https://developer.apple.com/documentation/appkit/nstextinputclient/inserttext(_:replacementrange:))). JBR chuyển nguyên vị trí và độ dài sang `select`, nên ý nghĩa của chúng tuỳ `InputMethodRequests` của từng component (mục 2, 3).

### 1.3 `setMarkedText`

- Khi có vùng thay, JBR cũng hẹn chọn vùng như trên.
- `CInputMethod.startIMUpdate` lưu chuỗi đang soạn. Đây là thứ `hasMarkedText` dựa vào. Trạng thái này đặt ngay trên luồng AppKit.
- `dispatchText` gửi một `InputMethodEvent` với toàn bộ chuỗi là chữ đang soạn (0 ký tự đã chốt).
- Chuỗi rỗng xoá marked text và tắt sự kiện phím cho phím đó.

### 1.4 Các câu hỏi của bộ gõ trả gì

Mọi câu hỏi chạy trên EDT bằng `LWCToolkit.invokeAndWait`. Câu hỏi nằm ở **cuối** hàng đợi. Luồng AppKit quay vòng chờ, nên câu trả lời đến sau khi EDT đã xử lý mọi sự kiện vào hàng trước nó, kể cả các phím trước. Hai trường hợp không có câu trả lời:

- Khi EDT đang chờ ngược luồng AppKit (`isBlockingEventDispatchThread`), JBR bỏ câu hỏi.
- Không có component nào có focus hoặc không có `InputMethodContext`.

Khi đó, giá trị trả về là giá trị mặc định ghi ở cột cuối.

| Lời gọi | Phía Java | Trả gì | Không có câu trả lời |
|---|---|---|---|
| `selectedRange` | `CInputMethod.selectedRange`: `getSelectedText`; không có vùng chọn thì `getInsertPositionOffset` | Không vùng chọn: {vị trí chèn, 0}. Có vùng chọn: `JTextComponent` lấy đầu vùng từ `getSelectionStart`, component khác thì đoán từ vị trí chèn trừ độ dài | {0, 0}, **không phải** {NSNotFound, 0} như Apple quy định ([`selectedRange()`](https://developer.apple.com/documentation/appkit/nstextinputclient/selectedrange())) |
| `markedRange` | `CInputMethod.markedRange` | Không marked text: {NSNotFound, 0}. Có: {vị trí chèn, độ dài chuỗi đang soạn} | {NSNotFound, 0} |
| `attributedSubstringForProposedRange` | `CInputMethod.attributedSubstringFromRange`: `getCommittedText` (có marked text thì ghép phần đang soạn), cắt độ dài nếu vượt độ dài chữ đã chốt | Chuỗi không thuộc tính. JBR không điền `actualRange`. | nil, kể cả khi `getCommittedText` của component trả null. Khi đó JBR bắt lỗi của lần hỏi và in ra stderr. |
| `firstRectForCharacterRange` | `getTextLocation`: chỉ dùng vị trí đầu, tính từ vị trí chèn | Hình chữ nhật tại vị trí chèn; độ dài vùng và `actualRange` bị bỏ | hình rỗng |
| `characterIndexForPoint` | `getLocationOffset` | Chỉ trúng chữ đang soạn mới trả chỉ số trong đó; trượt thì trả vị trí chèn | NSNotFound khi không có bộ gõ Java |

Lynk Key chỉ dùng hàng đầu và hàng thứ ba (D11, D20).

### 1.5 Bản vá JBR khác có liên quan

- **JBR-6704:** sau tổ hợp ⌃ làm đổi cửa sổ, JBR bỏ lời gọi `insertText` một ký tự trùng ký tự của tổ hợp nếu lời gọi tới ngoài lúc xử lý phím. Bản vá này không ảnh hưởng chữ tiếng Việt.
- **JBR-1144** là gốc của `abandonInput:` trong `insertText`. Bản vá này sửa lỗi bảng chọn dấu khi giữ phím.
- **Giữ phím để chọn dấu** (JBR-7426, JBR-7449, JBR-7529): `keyDown:` coi một phím là "giữ phím" khi `[event willBeHandledByComplexInputMethod]` trả có. Với phím như vậy, sau `interpretKeyEvents` JBR nuốt Return, Esc, mũi tên, Page Up/Down, Home và End.
- **JBR-6297:** `mouseDown:` không hỏi bộ gõ có muốn nhận chuột không. Bấm chuột không tới Lynk Key. Lynk Key nhận ra con trỏ đã đi chỗ khác qua `selectedRange` (D11).

### 1.6 Điểm chưa rõ (suy luận, cần kiểm chứng)

- **`markedTextAbandoned:` sau mỗi `insertText`.** Apple bỏ `NSInputManager` từ macOS 10.6 ([tài liệu Apple](https://developer.apple.com/documentation/appkit/nsinputmanager)). Lượt đo 17/11 cho thấy Lynk Key bị reset sau mỗi phím đi thẳng, không sau phím Lynk Key tự gửi chữ. Lời gọi này là ứng viên duy nhất khớp mọi quan sát. Cách lời gọi này tới Lynk Key chưa có nguồn (mục 4.2).
- **`willBeHandledByComplexInputMethod`** không có trong header của SDK. Nếu hàm này trả "có" với Lynk Key thì Return, Esc và mũi tên không tới IDE. Ở lượt đo 17/11, Return gõ khi Lynk Key bật tới được terminal, nên với Return giá trị là "không". Esc và mũi tên chưa đo.
- **Lời gọi tới sau `keyDown:`.** Nếu `insertText` của Lynk Key tới sau khi `keyDown:` đã trả, JBR đã gõ ký tự gốc của phím (mục 1.1) rồi mới nhận chữ thay qua `InputMethodEvent`. Kết quả là phím gốc cộng chữ thay. Theo mô tả ở [`docs/internal/Architecture.md`](../Architecture.md), AppKit không giao như vậy. Chưa thấy ca này ở ứng dụng nào.

## 2. Terminal

### 2.1 Engine nào đang chạy

- `TerminalEngine` có ba giá trị: `REWORKED`, `CLASSIC`, `NEW_TERMINAL`. Giá trị mặc định trong `TerminalOptionsProvider` là `REWORKED`. `ClassicTerminalMigration` (chạy một lần ở 2026.3) chuyển người dùng Classic sang Reworked khi bật giao diện mới. `ExperimentalTerminalMigration` (2026.1) chuyển `NEW_TERMINAL` sang Reworked.
- Thư mục cài đặt `~/Library/Application Support/JetBrains/WebStorm2026.3` (chỉ đọc):
  - `options/terminal.xml` không có `terminalEngine`, tức dùng mặc định.
  - `options/other.xml` ghi cả hai lần chuyển engine đã chạy.
  - Các khoá registry người dùng đã đổi gồm `ide.experimental.ui = true` và `terminal.new.ui = true`. Khoá sau hiện không làm gì. Theo `terminal.xml` của plugin, khoá này chỉ dùng cho lần chuyển cài đặt cũ.
- Trong Reworked, trình giả lập (phân tích chuỗi điều khiển) là Ghostty VT khi `terminal.use.ghostty.emulator` bật. Khoá này mặc định bật trong `META-INF/terminal.xml` của plugin đi kèm, dù comment của `TerminalEmulatorType` còn nói mặc định là JediTerm. `idea.log` ngày 16/11/2026 có dòng nạp `libghostty-vt` ngay sau lúc mở một shell. Trình giả lập chỉ đổi cách mã hoá phím thành byte; đường nhập liệu ở mục 2.2 không đổi.
- `~/Library/Application Support/JetBrains/WebStorm2026.3/plugins/terminal` là plugin Terminal 253.30387.92. `idea.log` ghi rằng IDE loại plugin này vì nó chỉ hợp với build tới 253.*. IDE nạp bản đi kèm 263.7307.202.

### 2.2 Reworked

- **Component có focus** là `EditorComponentImpl` của một trình soạn thảo IntelliJ chỉ đọc (viewer), tạo trong `TerminalViewImpl`. Tài liệu của nó là chữ trên màn hình cộng phần đã cuộn lên. Màn hình phụ (vim, less) có trình soạn thảo riêng, lắp cùng các tính năng (`installBufferEditorFeatures`).
- **`InputMethodRequests`** là `TerminalOutputEditorInputMethodSupport.MyInputMethodRequests`, gắn vào trình soạn thảo qua `EditorImpl.setInputMethodSupport`.
  - `getInsertPositionOffset` trả vị trí con trỏ terminal, đổi ra vị trí trong tài liệu đầu ra. Vậy `selectedRange` là {vị trí con trỏ, 0}.
  - `getSelectedText` luôn trả null. Người dùng bôi đen chữ trong terminal cũng không làm `selectedRange` có độ dài.
  - `getCommittedText` trả chữ của tài liệu đầu ra. `attributedSubstring` trước con trỏ trả dấu nhắc và chữ đang gõ **như shell đã in lại**.
- **Chữ đã chốt và phím:**
  - `TerminalEventDispatcher` (bộ chặn trong `IdeEventQueue`, khi "Override IDE shortcuts" bật) hoặc `TerminalKeyListener` chuyển sự kiện phím cho `TerminalKeyEventsHandlerImpl`.
  - KEY_TYPED đi qua `TerminalEmulatorKeyEventEncoder` (Ghostty) thành byte UTF-8, gửi bằng `TerminalInput.sendString` qua một kênh tới pty (bất đồng bộ).
  - Sau mỗi phím đã gửi, bộ xử lý **xoá vùng chọn** của trình soạn thảo và đưa con trỏ trình soạn thảo về con trỏ terminal (`syncEditorCaretWithModel`).
  - Bộ xử lý bỏ qua KEY_PRESSED của phím chữ. Backspace, Return và phím có ⌃/⌥ mã hoá ngay ở KEY_PRESSED.
- **Chữ của `InputMethodEvent`** đi qua `handleInputMethodTextChanged`. Phần đã chốt gửi thẳng xuống pty bằng `sendString`. Phần đang soạn hiện bằng một inlay tại con trỏ, không gửi gì.
- **Vùng thay:** `select` của `EditorComponentImpl` (mục 3.1) đặt vùng chọn lên chữ đầu ra. KEY_TYPED sau đó gửi chữ mới xuống pty và xoá vùng chọn. Chữ cũ đã nằm trong bộ đệm dòng của shell từ trước. Không có gì gửi lệnh xoá. **Thay chữ đã gửi không có tác dụng nào**, ngoài vùng chọn nháy lên một lúc.
- **Vị trí trả về đi sau shell.** Đoán chữ trước (type-ahead) chỉ bật ở chế độ tách frontend/backend. `TerminalViewImpl.createOutputModelController` tắt nó khi IDE chạy một tiến trình. Vì vậy vị trí con trỏ chỉ đổi khi shell đã in lại chữ. Phím đi qua kênh xuống pty, shell in lại, trình giả lập xử lý, rồi mô hình đầu ra cập nhật trên EDT. Ở nhịp chậm, `selectedRange` gần như luôn đã có phím trước. Ở nhịp nhanh thì có thể chưa.
- **Nuốt KEY_TYPED:** sau một KEY_PRESSED đã xử lý (Backspace, Return…), `TerminalKeyEventsHandlerImpl` bỏ **mọi** KEY_TYPED cho tới KEY_PRESSED kế. Chữ JBR gắn vào các phím đó (mục 1.1) không bao giờ tới pty. `TerminalEventDispatcher` còn bỏ KEY_TYPED đầu tiên sau khi terminal nhận focus, nếu chưa có KEY_PRESSED nào trước nó.

### 2.3 Classic (JediTerm)

- **Component có focus** là `JBTerminalPanel`, lớp con của `TerminalPanel` (JediTerm). Lớp này là `JComponent`, không phải `JTextComponent`.
- **`InputMethodRequests`** (`TerminalPanel.MyInputMethodRequests`):
  - `getInsertPositionOffset` luôn trả 0 và `getSelectedText` trả null, nên `selectedRange` luôn là {0, 0}.
  - `getCommittedText` trả null, nên `attributedSubstring` trả nil.
  - `getTextLocation` trả ô của con trỏ.
- **Chữ:** `processInputMethodEvent` gửi phần đã chốt xuống pty (`sendString`). Phần đang soạn chỉ vẽ đè tại con trỏ. KEY_TYPED đi qua `TerminalKeyEventProcessor`. Khi đang có chữ soạn dở, bộ xử lý phím không gửi gì.
- **Vùng thay:** `select` không áp dụng. Bộ nghe `TextInput` của IntelliJ không xử lý component này. Vùng thay bị bỏ hẳn. Với bộ gõ, ô này giống ứng dụng Ghostty: vị trí là 0 và không có chữ để đọc.

### 2.4 Thay chữ đã gửi có tác dụng gì không

Thay chữ đã gửi không có tác dụng ở cả hai engine. Byte đã ghi xuống pty thuộc về chương trình đang chạy (shell). Thứ duy nhất sửa được chúng là byte xoá (DEL), mà Lynk Key không gửi (D43). Chỉ phần chữ chưa chốt (marked text) là chưa tới pty.

## 3. Trình soạn thảo

### 3.1 Cơ chế

- **Component có focus** là `EditorComponentImpl`, lớp con của `JTextComponent` (để có trợ năng). Lớp này ghi đè `select(đầu, cuối)` cho đúng trường hợp này. Comment nói JDK gọi hàm này khi bộ gõ muốn thay chữ đã chốt.
  - Hàm đặt vùng chọn cùng độ lệch so với mọi con trỏ, nếu chữ ở mọi con trỏ giống nhau.
  - Nếu không, hàm đặt một vùng chọn theo vị trí tuyệt đối.
  - Hàm lấy chữ theo vùng trước khi chọn. Khi vùng vượt độ dài tài liệu, hàm ném lỗi trong việc đã đặt trên EDT. IDE ghi lỗi đó là lỗi nội bộ (suy luận).
- **`InputMethodRequests`** là `EditorImpl.MyInputMethodHandler`, bọc trong `EditorInputMethodHandleSwingThreadWrapper`. Nếu `IdeEventQueue.isInputMethodEnabled` tắt thì không có `InputMethodRequests`. Trên macOS, cờ này chỉ tắt khi có mã gọi `disableInputMethods`.
  - `getInsertPositionOffset` trả vị trí con trỏ chính trong tài liệu, trừ phần đang soạn.
  - `getSelectedText` trả chữ đang chọn. Có vùng chọn thì JBR lấy đầu vùng từ con trỏ Swing của trợ năng (`EditorAccessibilityCaret`), tức đầu vùng chọn thật.
  - `getCommittedText` trả chữ tài liệu, bỏ phần đang soạn.
  - `getTextLocation` luôn trả vị trí ở con trỏ chính.
  - Vị trí tính bằng đơn vị UTF-16 từ đầu tài liệu, như Apple quy định.
- **KEY_TYPED:** bộ nghe phím của `EditorImpl` gọi `processKeyTyped`, đi qua `TypedAction`. Gõ khi đang có vùng chọn thì thay vùng chọn, nên cặp "chọn rồi gõ" của JBR ra đúng thay tại chỗ.
- **`InputMethodEvent`** đi qua `EditorInputMethodListener` tới `replaceInputMethodText`.
  - Hàm xoá chữ đang soạn cũ.
  - Hàm gõ phần đã chốt từng ký tự bằng `processKeyTyped0`.
  - Hàm chèn phần đang soạn vào tài liệu như một vùng đánh dấu, không vào lịch sử hoàn tác. Inlay là cách khác, nằm sau khoá registry `editor.input.method.inlay`, mặc định tắt.
- **Action trên KEY_PRESSED:** `IdeKeyEventDispatcher` chạy action theo phím tắt (Backspace, Enter, Tab…) ngay ở KEY_PRESSED. Khi một action đã chạy, nó **bỏ mọi KEY_TYPED** cho tới sự kiện kế không phải KEY_TYPED (`isPressedWasProcessed`, `inProcessedState`).
- **Vá giữ phím chọn dấu** nằm sau khoá `ide.mac.pressAndHold.workaround`, mặc định bật.
  - `getSelectedText` bật cờ "chọn ký tự trước" nếu người gõ đang giữ một phím chữ A–Z (đã KEY_PRESSED, chưa KEY_RELEASED).
  - `InputMethodEvent` kế tiếp có chữ chốt sẽ chọn ký tự trước con trỏ rồi gõ đè lên.
  - Mọi KEY_TYPED xoá cờ.
  - Với Lynk Key thay tại chỗ, chữ đi bằng KEY_TYPED nên cờ bị xoá trước khi gây hại. Với gạch chân, Lynk Key không hỏi `selectedRange`.
  - Cờ chỉ gây hại khi `insertText` tới ngoài lúc xử lý phím, mà một câu hỏi `selectedRange` trước đó rơi vào lúc người gõ đè phím (suy luận).

### 3.2 Thay tại chỗ: phím chữ cái và phím dấu

Với `toois`, mỗi lần thay là một chuỗi "chọn" → KEY_PRESSED (không action) → KEY_TYPED:

- Ở "o" thứ hai, JBR chọn "o" rồi gõ "ô".
- Ở "s", JBR chọn "ôi", gõ "ố" rồi "i".

`selectedRange` đến sau mọi phím trước trên EDT (mục 1.4), nên luôn khớp vị trí Lynk Key theo dõi. Nhánh "App trả lời chậm" của D11 không bao giờ cần tới. D20 đọc được chữ thật. Số đo khớp điều này. Mọi lần thay trong lượt 17/11 ra đúng chỗ. `selectedRange` tốn 0,4–3,8 ms, mỗi lần đọc chữ tốn 0,6–1,6 ms (mục 4.1). Bấm chuột không tới Lynk Key (JBR-6297), nhưng `selectedRange` lệch sau cú bấm cho Lynk Key biết (D11, "Dựng lại khi lệch").

Các ngoại lệ có thể xảy ra:

- Khi focus đang chuyển, IntelliJ có thể giữ lại sự kiện phím (type-ahead của `IdeEventQueue`) trong khi câu hỏi vẫn chạy. Câu trả lời khi đó có thể cũ (suy luận, chưa đọc kỹ).
- Mỗi `selectedRange` tốn một vòng chờ EDT. Khi EDT bận, phím chờ theo. Số đo thời gian mỗi phím sẽ cho thấy điều này.

### 3.3 Phím vừa thay chữ vừa để đi

Lynk Key có một đường gọi `insertText` rồi trả phím cho ứng dụng. Đường đó là Return hay Tab sau một từ cần khôi phục (D4; `InPlaceComposer`, nhánh `endWord`). ⌫ luôn đi thẳng mà không thay chữ (D32). Trong JBR, các bước trên EDT như sau.

1. JBR chọn vùng thay.
2. KEY_PRESSED của Return hay Tab tới. `IdeKeyEventDispatcher` chạy action trên vùng vừa chọn:
   - Enter (`EnterAction.insertNewLineAtCaret`) xoá vùng chọn rồi xuống dòng.
   - Tab có vùng chọn thì thụt lề các dòng đang chọn (suy luận, chưa đọc `TabAction`).
3. Các KEY_TYPED mang chữ thay bị bỏ, vì action đã chạy (mục 3.1).

Hệ quả dưới đây đã đo ngày 12/12/2026. Số đo nằm ở mục "Hiện trạng".

- Khi người gõ gõ Return ngay sau một từ mà Lynk Key khôi phục ở cuối từ, từ đang hiện bị xoá, con trỏ xuống dòng và chữ khôi phục bị bỏ. Từ biến mất. Tab cũng làm mất từ như vậy.
- Cùng từ đó kết thúc bằng dấu cách thì đúng, vì Lynk Key nuốt dấu cách và đưa từ khôi phục kèm dấu cách trong một `insertText`.

Vì vậy, ở ô kiểu này, Return và Tab không khôi phục từ (D4, ý "Ô chọn rồi gõ"; `FieldReplacement`).

Terminal Reworked có hiện tượng gần giống: chữ gắn vào ⌫/Return bị bỏ (mục 2.2). Ở đó chữ đã sai từ trước.

## 4. Kết quả đo

### 4.1 Lượt đo 17/11/2026

Điều kiện:

- Máy M1 Pro, macOS 27.2, WebStorm 2026.3 (WS-263.7307.202).
- Terminal là Reworked theo mặc định (`webstormterm.engine`). Trình soạn thảo mở tệp `.txt` trống của một dự án tạm.
- Lynk Key chạy bản Debug của commit 2990a91. Script dùng ô `webstorm` và `webstormterm`.
- Nhịp gõ là 80 ± 30 ms mỗi phím, nghỉ 250 ms sau mỗi từ. Mỗi ô chạy một lượt.

Lệnh đo là `scripts/selftest/typing/run.sh --delay 80 --jitter 30 --word-pause 250 --out DIR --shot --apps webstorm,webstormterm`. Thêm `--underline` cho gạch chân, `--source com.apple.inputmethod.VietnameseIM.VietnameseTelex` cho Telex của Apple. Chạy lại lệnh trên với `--out` để có log theo phím.

Chuỗi phím là `windows carr tooi yeeu tieengs Vieetj, Sunrise `, đáp án là "windows car tôi yêu tiếng Việt, Sunrise ".

| Ô | Lynk Key thay tại chỗ | Lynk Key gạch chân (D13) | Telex của Apple |
|---|---|---|---|
| Trình soạn thảo | đúng (01/12/2026, mục 4.4). Khi ký tự engine để nguyên đi thẳng thì mất khôi phục D4 (mục 4.2). | đúng | "ưindows car tôi yêu tiếng Việt, Sủnise " |
| Terminal Reworked | "ưindows caảr toôi yeêu tieêngs Vieêtj, Sunủnise " | đúng | "ưindows car tôi yêu tiếng Việt, Sủnise " |

- Telex của Apple không khôi phục từ nước ngoài, nên "ưindows", "Sủnise" là cách gõ của nó, không phải lỗi của ô.
- Ở terminal với Lynk Key thay tại chỗ, byte xuống pty (`webstormterm.raw`) đúng chuỗi trên, không có DEL. Terminal nối chữ thay sau chữ cũ, đúng cơ chế mục 2.2. Log chẩn đoán cho thấy ở chữ "r" thứ hai của `carr`, vị trí app trả (510) đi trước vị trí Lynk Key theo dõi (509) một ký tự, nên Lynk Key đọc lại và để phím đi thẳng (`resync_pass`). Cách Lynk Key ra chữ đó theo từng phím nằm ở mục 4.3.
- Ở terminal với gạch chân, mỗi từ cùng dấu cách xuống pty một lần, như dự đoán.

### 4.2 Chẩn đoán trình soạn thảo: vì sao mất khôi phục D4

Mục này là điểm bắt đầu nếu reset sau mỗi phím quay lại. Khi Lynk Key tự chèn ký tự (N3), lỗi không xảy ra (mục 4.4). Ngày 17/11/2026, khi ký tự engine để nguyên đi thẳng, Lynk Key thay tại chỗ trong trình soạn thảo ra "ưindows car tôi yêu tiếng Việt, Sủnise ". Log theo phím cho thấy chắc chắn rằng Lynk Key bị reset sau mỗi phím đi thẳng và không bị reset sau phím Lynk Key tự gửi chữ. Phím kế tiếp vì vậy đi đường đọc của D20. D20 dựng lại được từ tiếng Việt từ chữ đang hiện, nên chữ tiếng Việt vẫn đúng. Nhưng mỗi lần dựng lại dời mốc khôi phục D4 tới chữ đang hiện, nên phím gốc của từ nước ngoài bị mất.

Trong năm giả thuyết đã xét (H1, H1', H2, H3, H4), chỉ H1' khớp mọi dòng log: lời gọi `markedTextAbandoned:` mà JBR làm ở cuối mỗi `insertText` (mục 1.2) tới Lynk Key thành `commitComposition`, chỉ khi lời gọi đến lúc Lynk Key không còn trong `handle`, tức với chữ AppKit tự chèn cho phím đi thẳng. Phần quyết định của H1' chưa có nguồn.

### 4.3 Cách Lynk Key ra chữ ở terminal Reworked

Mục này theo lượt đo 17/11, khi ký tự engine để nguyên đi thẳng. Terminal Reworked chưa đo lại khi Lynk Key tự chèn ký tự (N3). Xét chuỗi `toois vieetj dd ` (đáp án "tối việt đ "), phím cách nhau 120 ms và shell kịp in lại mỗi phím. Khi đó cơ chế ở mục 2.2 cho Lynk Key thay tại chỗ ra "toôis vieêtj dđ " theo các bước sau.

1. Ở `t`, lần đọc của D20 thấy dấu nhắc và không có từ. Lynk Key biết vị trí. Ở `oo`, lần thay đầu khớp vị trí nên Lynk Key thay "o" bằng "ô", nhưng terminal nối "ô" sau chữ cũ thành "toô". Từ đây vị trí thật đi trước vị trí Lynk Key theo dõi một ký tự.
2. `i` đi thẳng. `s` cần thay "ôi" thì gặp `selectedRange` lệch, nên Lynk Key đọc lại từ trước con trỏ là "toôi" (D11, "Dựng lại khi lệch"). Chữ đó không phải tiếng Việt, nên `s` đi thẳng.
3. `vieetj` và `dd` đi cùng đường, ra "vieêtj" và "dđ".

Byte xuống pty theo cơ chế này là t o ô i s ␠ v i e ê t j ␠ d đ ␠, mỗi phím một lần ghi, không có byte DEL. Lượt đo 17/11 khớp các điều đo được. Ở terminal, chữ thay nối sau chữ cũ và không có byte DEL. Gạch chân đúng ở cả hai ô (mục 4.1). Các dự đoán chưa đo về Return và terminal Classic nằm ở mục "Hiện trạng" (ý "Chỉ từ mã nguồn, chưa đo") và ở mục 2.2, 2.3.

### 4.4 Lượt đo 01/12/2026, Lynk Key tự chèn ký tự

Lượt đo ngày 01/12/2026 (máy M1 Pro, macOS 27.2.1, WebStorm 2026.3 bản WS-263.7307.348) dùng bản Debug của Lynk Key có ghi `commitComposition` và `deactivateServer`, cùng chuỗi của mục 4.1, ở 80 ± 30 ms và 30 ms. Mọi phím của chuỗi này do Lynk Key tự chèn hoặc thay (N3). H1' dự đoán không có reset và khôi phục D4 đúng. Log ngày 17/11 đã loại H1, H2, H3 và H4. Kết quả khớp H1'. Chuỗi đúng 3/3, chỉ phím đầu có lần đọc của D20 và log không có dòng `name=commit-composition` nào ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.9). Lynk Key không bỏ lời gọi đến trong lúc đang xử lý phím mà chạy nó ngay sau phím đó (D18, `KeyReentry`, đã có ở bản đo 17/11). Vì vậy, nếu H1' đúng thì lời gọi sinh ra từ `insertText` của chính Lynk Key không tới Lynk Key. Phần này chưa có nguồn và không ảnh hưởng tới chữ.

## 5. Ca còn đáng đo

Hiện không có ca nào chờ đo. Hai điều chỉ suy từ mã nguồn ở mục "Hiện trạng" chưa có ca đo. Ca mới thêm vào mục này phải kèm điều nó quyết định. Đáp án của ca theo luật, không theo dự đoán.

## 6. Đo tự động: những điều phải xử lý

Script đo là `scripts/selftest/typing/run.sh` (ô `webstorm`, `webstormterm`). Các điểm dưới đây lấy từ mã nguồn ở trên.

- **Focus và cửa sổ:**
  - Terminal chỉ có trong cửa sổ dự án. Chế độ LightEdit (mở một tệp không có dự án) không có terminal.
  - Dự án lạ hiện hộp thoại tin cậy, trừ khi IDE tự đánh dấu tin cậy như `--temp-project`.
  - ⌥F12 mở cửa sổ công cụ Terminal và đưa focus vào đó. KEY_TYPED đầu tiên sau khi terminal nhận focus mà không có KEY_PRESSED trước sẽ bị bỏ (mục 2.2). Phím thật luôn có KEY_PRESSED, nên điều này chỉ ảnh hưởng chữ dán hay chữ gửi bằng đường khác.
- **Đọc chữ trình soạn thảo:** sao chép qua bảng nhớ tạm (⌘A ⌘C) cho kết quả đúng hơn đọc tệp trên đĩa. Khi lưu, IntelliJ mặc định xoá khoảng trắng cuối dòng ở dòng đã sửa, nên dấu cách cuối của đáp án có thể mất.
- **Ô trong trình soạn thảo:** dùng tệp `.txt`. Ở tệp mã, bảng gợi ý (lookup) và các bộ xử lý gõ của ngôn ngữ chen vào KEY_TYPED và Enter. Phần này chưa đọc kỹ.
- **Gợi ý lệnh ở dấu nhắc của terminal:** `commandCompletionShowingMode` = `ALWAYS` trong `terminal.xml`. Ở dấu nhắc shell, bảng gợi ý lệnh có thể bắt Return hay Tab. Gõ trong một chương trình đang chạy (như ô `vared` của script) thì trạng thái shell không phải "đang gõ lệnh", nên không có bảng gợi ý (suy luận, theo `TerminalOutputStatus`).
- **Nhịp gõ:** kết quả thay tại chỗ ở terminal Reworked phụ thuộc shell in lại chữ nhanh hay chậm so với nhịp gõ (mục 2.2). Ghi nhịp và cấu hình shell cạnh kết quả. Một nhịp chậm và một nhịp nhanh là đủ để thấy.
- **Log nên đọc sau lượt chạy:**
  - Trong log bản Debug của Lynk Key, đọc kiểu của phím sau mỗi phím đi thẳng (mục 4.2), kiểu thay (`late`, `seed`…) và thời gian đọc (vòng chờ EDT).
  - Trong `idea.log`, đọc lỗi từ `EditorComponentImpl.select` (vùng vượt tài liệu) và dòng "invokeAndWait is discarded" (câu hỏi bị bỏ, `selectedRange` thành {0, 0}).
- **Ảnh chụp terminal:** sau mỗi lần thay tại chỗ, vùng chọn nháy trên chữ đầu ra. Đó là bước chọn của JBR, không phải chữ sai.
- **Return, Esc và mũi tên:** nếu các phím này không tới IDE khi Lynk Key bật thì đó là nhánh "giữ phím" của JBR (mục 1.5, 1.6). Return đã qua được ở lượt 17/11.

## 7. Nguồn

Mã nguồn, cố định theo commit:

- JBR `787be56` (tag `jb25.0.4.1-b635.79`):
  - [`AWTView.m`](https://github.com/JetBrains/JetBrainsRuntime/blob/787be56cf0774a46defa818051f686b7bb18b0d5/src/java.desktop/macosx/native/libawt_lwawt/awt/AWTView.m): `keyDown:`, `deliverJavaKeyEventHelper`, `insertText:replacementRange:`, `setMarkedText:selectedRange:replacementRange:`, `selectedRange`, `markedRange`, `attributedSubstringForProposedRange:actualRange:`, `firstRectForCharacterRange:actualRange:`, `characterIndexForPoint:`, `abandonInput:`, `doCommandBySelector:`.
  - [`CInputMethod.java`](https://github.com/JetBrains/JetBrainsRuntime/blob/787be56cf0774a46defa818051f686b7bb18b0d5/src/java.desktop/macosx/classes/sun/lwawt/macosx/CInputMethod.java): `insertText`, `selectRange`, `dispatchText`, `selectedRange`, `markedRange`, `attributedSubstringFromRange`, `firstRectForCharacterRange`, `characterIndexForPoint`.
  - [`CPlatformResponder.java`](https://github.com/JetBrains/JetBrainsRuntime/blob/787be56cf0774a46defa818051f686b7bb18b0d5/src/java.desktop/macosx/classes/sun/lwawt/macosx/CPlatformResponder.java): `handleKeyEvent`.
  - [`LWCToolkit.java`](https://github.com/JetBrains/JetBrainsRuntime/blob/787be56cf0774a46defa818051f686b7bb18b0d5/src/java.desktop/macosx/classes/sun/lwawt/macosx/LWCToolkit.java): `invokeAndWait`, `invokeLater`.
  - [`JBRTextInputMacOS.java`](https://github.com/JetBrains/JetBrainsRuntime/blob/787be56cf0774a46defa818051f686b7bb18b0d5/src/java.desktop/macosx/classes/sun/lwawt/macosx/JBRTextInputMacOS.java).
  - [`AWTEvent.m`](https://github.com/JetBrains/JetBrainsRuntime/blob/787be56cf0774a46defa818051f686b7bb18b0d5/src/java.desktop/macosx/native/libawt_lwawt/awt/AWTEvent.m): `NsCharToJavaChar`.
  - Commit [JBR-7119](https://github.com/JetBrains/JetBrainsRuntime/commit/89f92798d63cf907a755e10343792bdf5e1dd668) và [JBR-7133](https://github.com/JetBrains/JetBrainsRuntime/commit/b4715a6653e86746d3f05c239716800c5d5e3239).
- intellij-community `26051d5` (nhánh `263.7307`):
  - [`EditorComponentImpl.java`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/platform-impl/src/com/intellij/openapi/editor/impl/EditorComponentImpl.java): `select`, `processInputMethodEvent`, `getInputMethodRequests`.
  - [`EditorImpl.java`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/platform-impl/src/com/intellij/openapi/editor/impl/EditorImpl.java): `MyInputMethodHandler`, `EditorInputMethodListener`, bộ nghe phím trong hàm dựng.
  - [`EditorAccessibilityCaret.java`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/platform-impl/src/com/intellij/openapi/editor/impl/EditorAccessibilityCaret.java).
  - [`IdeEventQueue.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/platform-impl/src/com/intellij/ide/IdeEventQueue.kt): `addTextInputListener`, `isInputMethodEnabled`.
  - [`IdeKeyEventDispatcher.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/platform-impl/src/com/intellij/openapi/keymap/impl/IdeKeyEventDispatcher.kt): `isPressedWasProcessed`, `inProcessedState`.
  - [`EnterAction.java`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/platform-impl/src/com/intellij/openapi/editor/actions/EnterAction.java): `insertNewLineAtCaret`.
  - [`registry.properties`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/platform/util/resources/misc/registry.properties): `ide.mac.pressAndHold.workaround`, `editor.input.method.inlay`.
  - [`TerminalOutputEditorInputMethodSupport.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/src/org/jetbrains/plugins/terminal/block/output/TerminalOutputEditorInputMethodSupport.kt).
  - [`TerminalKeyEventsHandlerImpl.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/frontend/src/com/intellij/terminal/frontend/view/impl/TerminalKeyEventsHandlerImpl.kt).
  - [`TerminalEventDispatcher.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/frontend/src/com/intellij/terminal/frontend/view/impl/TerminalEventDispatcher.kt).
  - [`TerminalViewImpl.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/frontend/src/com/intellij/terminal/frontend/view/impl/TerminalViewImpl.kt): `installBufferEditorFeatures`, `createOutputModelController`.
  - [`TerminalEmulatorKeyEventEncoder.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/frontend/src/com/intellij/terminal/frontend/session/ghostty/TerminalEmulatorKeyEventEncoder.kt).
  - [`TerminalSessionStart.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/frontend/src/com/intellij/terminal/frontend/session/TerminalSessionStart.kt).
  - [`TerminalEmulatorType.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/src/org/jetbrains/plugins/terminal/TerminalEmulatorType.kt).
  - [`TerminalEngine.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/src/org/jetbrains/plugins/terminal/TerminalEngine.kt).
  - [`TerminalOptionsProvider.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/src/org/jetbrains/plugins/terminal/TerminalOptionsProvider.kt).
  - [`ClassicTerminalMigration.kt`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/src/org/jetbrains/plugins/terminal/ClassicTerminalMigration.kt).
  - [`terminal.xml`](https://github.com/JetBrains/intellij-community/blob/26051d5f54ea174bdc8a89622f0ea375777a2c6e/plugins/terminal/resources/META-INF/terminal.xml) (khoá registry).
- JediTerm `1b354a6` (3.76): [`TerminalPanel.java`](https://github.com/JetBrains/jediterm/blob/1b354a63f9845aee3474b0749af0a62e406f0076/ui/src/com/jediterm/terminal/ui/TerminalPanel.java): `processInputMethodEvent`, `MyInputMethodRequests`, `TerminalKeyHandler`.

Tài liệu Apple:

- [`NSTextInputClient.insertText(_:replacementRange:)`](https://developer.apple.com/documentation/appkit/nstextinputclient/inserttext(_:replacementrange:))
- [`NSTextInputClient.selectedRange()`](https://developer.apple.com/documentation/appkit/nstextinputclient/selectedrange()): {NSNotFound, 0} khi không có vùng chọn; vị trí tính từ đầu kho chữ.
- [`NSInputManager`](https://developer.apple.com/documentation/appkit/nsinputmanager): bỏ từ macOS 10.6.

Issue:

- [JBR-7119](https://youtrack.jetbrains.com/issue/JBR-7119), [JBR-7133](https://youtrack.jetbrains.com/issue/JBR-7133).
- YouTrack có các issue mở về bộ gõ tiếng Việt kiểu gửi Backspace (Unikey, EVKey) trong trình soạn thảo, ví dụ [IJPL-54498](https://youtrack.jetbrains.com/issue/IJPL-54498), [IJPL-54542](https://youtrack.jetbrains.com/issue/IJPL-54542). Cơ chế đó khác Lynk Key. Nội dung các issue này chưa đọc.

Dữ liệu trên máy, chỉ đọc ngày 17/11/2026:

- `~/Applications/WebStorm.app/Contents/Resources/product-info.json`;
- `jbr/Contents/Home/release`;
- `plugins/terminal/lib/terminal.jar` (`META-INF/plugin.xml`);
- `~/Library/Application Support/JetBrains/WebStorm2026.3/options/terminal.xml`, `other.xml`;
- `~/Library/Logs/JetBrains/WebStorm2026.3/idea.log`.
