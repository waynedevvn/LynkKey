# Monaco đưa chữ cho bộ gõ thế nào: VS Code và Cursor

Tài liệu này ghi cơ chế gốc của kịch bản B ở [`LateAnswerFixes.md`](LateAnswerFixes.md). Trình soạn thảo của Cursor trả `selectedRange` tính từ đầu từ hay từ đầu văn bản tuỳ chế độ hỗ trợ trình đọc màn hình của Monaco, còn VS Code không phụ thuộc chế độ đó. Mục 6 tả cách Lynk Key xử lý ô chỉ giữ từ trước con trỏ và các ca còn hỏng. Số đo nằm ở [`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.3 và 5.4. Người góp mã đọc tài liệu này khi sửa cách Lynk Key gõ trong VS Code và Cursor.

Mỗi khẳng định ghi nguồn theo bốn nhãn. "Đọc mã" là điều đọc thấy trong mã nguồn, tả bằng lời của tài liệu này mà không chép mã (D10 (Engine tự viết)). "Đọc gói app" là điều đọc thấy trong file JavaScript đã đóng gói của app cài trên máy, không chạy app. "Tác giả ghi" là điều tài liệu, ghi chú phát hành hay trả lời trên diễn đàn nói, chưa ai kiểm lại. "Suy luận, cần kiểm chứng" là ý do tài liệu này rút ra.

## Hiện trạng (20/12/2026)

- **Cursor nhận chữ qua ô `<textarea>` ẩn, còn VS Code nhận qua EditContext.** Cursor 3.31.15 và VS Code 1.147.0 chạy cùng Electron 43.8.9 và Chromium 150.0.7871.250 (đọc gói app). Phần khác nhau chỉ nằm ở Monaco. Trong gói của Cursor, tuỳ chọn `editor.experimentalEditContextEnabled` mặc định tắt ở bản `stable`, như VS Code trước 1.101. Gói Cursor 3.32.24 vẫn vậy. VS Code bật EditContext mặc định từ 1.101 (mục 1).
- **Ô textarea chứa gì tuỳ chế độ hỗ trợ trình đọc màn hình của Monaco** (mục 2). Ở chế độ tắt trên macOS, ô chỉ chứa từ ngay trước con trỏ. Nếu không có từ, ô chứa một ký tự trước con trỏ. Monaco viết lại ô ngay mỗi khi con trỏ đổi. Ở chế độ bật, ô chứa cả một trang dòng, nên vị trí tính từ đầu văn bản. Ở giá trị mặc định `auto`, chế độ bật hay tắt tuỳ Electron có thấy công nghệ hỗ trợ (assistive technology) hay không.
- **Chromium trả lời bộ gõ theo toạ độ của ô textarea** (mục 3). Vì vậy ở chế độ tắt, `selectedRange` và vùng thay tính từ đầu từ. Câu trả lời lấy từ bản sao bất đồng bộ đã tả ở [`WebEditorInput.md`](WebEditorInput.md) mục 8 và 10.2. Blink áp vùng thay theo nội dung ô lúc nó xử lý lời gọi. Blink bỏ vùng bắt đầu sau cuối ô và cắt vùng chỉ có phần cuối vượt ô.
- **Kiểu vị trí của trình soạn thảo Cursor đi theo cài đặt `editor.accessibilitySupport`** (mục 4, 5). Khi cài đặt là `off`, vị trí tính từ đầu từ. Khi cài đặt là `on` hay là `off` kèm EditContext, vị trí tính từ đầu văn bản (đo 23/11/2026). Chế độ đặt khi mở cửa sổ và chỉ đổi khi Electron báo trạng thái trợ năng đổi (mục 2). Cơ chế này giải thích ba câu trả lời ở "j" của "Hoc␣⌫j" và các từ sai qua ranh giới từ khi Lynk Key chưa nhận ra loại ô (mục 4). Ở cài đặt `auto`, chưa rõ điều gì làm Electron bật chế độ đó trên máy đo. Script gõ thử hỏi Cursor qua System Events, nhưng theo mã Electron, chỉ hỏi như vậy thì chưa đủ để bật.
- **Cách Lynk Key xử lý** (mục 6): Lynk Key nhận ra ô chỉ giữ từ trước con trỏ qua câu trả lời mà lần đọc vốn có của D11 (Kiểm tra ngữ cảnh) và D20 (Thêm dấu cho từ đã gõ) đã lấy. Ở ô đó, Lynk Key tính vùng thay trong chữ ô giữ lúc trang áp lời gọi, từ chữ chính nó đã gõ. Câu trả lời của app chỉ dùng để kiểm. Luật nằm ở N3 (Ít lời gọi vào ứng dụng đích) và D11. Ở câu `edit` chế độ tắt, Cursor 3.32.10 đúng 10/10 ở 5 ms (01/12/2026). Lượt đo gửi phím qua System Events, nên nhịp thật khoảng 23 ms. Ở chế độ bật, khi dùng EditContext và ở các app khác đã đo, log không đổi hệ (mục 6.11).
- **Ca còn hỏng** (mục 6.7): thế hoà ở đầu văn bản làm một từ thiếu dấu (2 lần trong 49 lượt `edit` 5 ms trên Cursor 3.31.15). Khi phím dồn bằng CGEvent ở 5 ms ngay từ đầu văn bản trống, Lynk Key không nhận ra loại ô trong cả câu (Cursor 3.32.24). Ca này không có ở nhịp gõ thật. Ca "đeeuf" chưa rõ cơ chế và chưa tái hiện sau 10 lượt trên Cursor 3.32.10. Khi câu trả lời là vùng thay còn chọn, Lynk Key đọc nó như vị trí trước lần thay đó (mục 6.7).

## 1. Hai đường nhập của Monaco và bản Cursor dùng

**Hai đường** (đọc mã, VS Code `main` commit `a902b1c8`, 23/11/2026; `src/vs/editor/browser/view.ts`, hàm `_instantiateEditContext`):
- `NativeEditContext` dùng API EditContext của trình duyệt. Monaco đặt vào EditContext chữ của các dòng chứa vùng chọn, từ đầu dòng đầu tới cuối dòng cuối. Vùng chọn tính từ đầu dòng (`_getNewEditContextState`). Monaco cập nhật chữ và vùng chọn khi con trỏ đổi và khi nội dung các dòng đó đổi. Cách làm này không phụ thuộc chế độ hỗ trợ trình đọc màn hình. Phần cho trình đọc màn hình nằm ở một nút DOM riêng (`ScreenReaderSupport`).
- `TextAreaEditContext` dùng một ô `<textarea>` ẩn. Nội dung ô tả ở mục 2.
- Monaco chọn đường EditContext khi trình duyệt có EditContext và tuỳ chọn tương ứng bật (`EffectiveEditContextEnabled`). Khi chế độ hỗ trợ trình đọc màn hình đổi, Monaco dựng lại đối tượng nhập theo cùng đường.

**VS Code:**
- Ghi chú phát hành 1.101 (05/2025) viết rằng `editor.editContext` bật mặc định ở bản Stable và ô nhập của trình soạn thảo từ nay chạy bằng API EditContext (tác giả ghi).
- Ở tag 1.99.3, tuỳ chọn tên là `experimentalEditContextEnabled` và mặc định bật mọi nơi trừ bản `stable` (đọc mã, `editorOptions.ts`). Từ 1.105.1, tuỳ chọn tên là `editContext` và mặc định bật. `migrateOptions.ts` chuyển tên cũ sang tên mới.
- Gói của VS Code 1.147.0 cài trên máy (commit `8a14f0cc`) đăng ký `editContext` mặc định bật (đọc gói app).

**Cursor 3.31.15** (gói cài trên máy, commit `3eb8c133`, ngày đóng gói 20/11/2026; đọc gói app):
- `product.json` ghi `vscodeVersion` 1.128.0 và `quality` `stable`.
- Monaco trong gói chỉ có tuỳ chọn `experimentalEditContextEnabled`, mặc định bật khi `quality` khác `stable`. Vậy ở bản phát hành, Cursor dùng ô textarea, trừ khi người dùng hay một cấu hình từ xa bật tuỳ chọn đó.
- Hàm chọn nội dung ô textarea trong gói giống hệt mã VS Code ở mục 2, kể cả nhánh macOS chỉ đặt từ trước con trỏ.
- Như vậy, phần trình soạn thảo của Cursor 3.31.15 thuộc dòng mã trước 1.101, dù số phiên bản API ghi 1.128.0. Nhân viên Cursor viết trên diễn đàn rằng phiên bản API khai báo "không phải lúc nào cũng khớp một-một" với phần lõi trình soạn thảo, vốn có thể nằm trên một nền cũ hơn (tác giả ghi, 05/06/2026). Trong một báo lỗi bộ gõ tiếng Nhật ở Cursor 3.15.19 (08/2026), nhân viên Cursor khuyên bật `editor.experimentalEditContextEnabled` để vá. Lời khuyên đó chỉ có nghĩa khi tuỳ chọn này mặc định tắt (tác giả ghi).

**Cursor 3.32.24** (gói cài trên máy, commit `35373c21`, ngày đóng gói 30/11/2026; đọc gói app, 02/12/2026):
- `product.json` ghi `vscodeVersion` 1.147.0 và `quality` `stable`. App vẫn chạy Electron 43.8.9.
- `editor.experimentalEditContextEnabled` vẫn mặc định tắt ở bản `stable`.

## 2. Ô textarea chứa gì và khi nào được viết lại

Mục này đọc mã VS Code `main` `a902b1c8`, `textAreaEditContext.ts` (hàm `getScreenReaderContent` trong phần khởi tạo, `_getWordBeforePosition`, `_getCharacterBeforePosition`, `onCursorStateChanged`) và `textAreaEditContextInput.ts` (`writeNativeTextAreaContent`, xử lý sự kiện `input`). Tag 1.99.3 có cùng logic. Gói Cursor 3.31.15 cũng vậy (đọc gói app).

**Chế độ hỗ trợ trình đọc màn hình có ba giá trị.** Cài đặt `editor.accessibilitySupport` nhận `auto`, `on` hoặc `off`. Giá trị `on` là bật, `off` là tắt. Với `auto`, Monaco lấy giá trị từ môi trường. Trong app Electron, môi trường luôn là bật hoặc tắt, không có "chưa biết" (mục "Electron" bên dưới).

**Nội dung ô theo chế độ:**

| Chế độ | Nội dung ô khi không có vùng chọn (macOS) | Vị trí con trỏ trong ô |
|---|---|---|
| tắt | Từ ngay trước con trỏ trên dòng hiện tại. Nếu không có từ thì là một ký tự ngay trước con trỏ. Nếu con trỏ ở đầu dòng thì ô rỗng. | Cuối ô, tức số đơn vị UTF-16 của từ đó |
| bật | Một "trang" dòng chứa con trỏ: từ đầu trang tới con trỏ, rồi phần sau con trỏ tới cuối trang. Trang dài 500 dòng khi bật (mặc định của `editor.accessibilityPageSize`). | Số đơn vị từ đầu trang. Với tài liệu dưới 500 dòng, đó là vị trí tính từ đầu văn bản. |
| chưa biết (chỉ ngoài Electron) | Như chế độ bật, nhưng phần trước và sau con trỏ bị cắt còn 500 ký tự | Tính từ chỗ bắt đầu phần đã cắt |

- Từ trước con trỏ dừng ở ký tự đầu tiên không thuộc loại chữ của từ, theo `editor.wordSeparators`. Giá trị mặc định là các dấu ``` `~!@#$%^&*()-=+[{]}\|;:'",.<>/? ```, cộng dấu cách và Tab (`wordHelper.ts`, `wordCharacterClassifier.ts`). Chữ có dấu tiếng Việt, chữ số và `_` thuộc từ. Hàm dừng khi đã lùi quá 50 ký tự.
- Ghi chú trong mã nêu lý do. Trên macOS, Monaco đặt ký tự trước con trỏ để giữ phím cho bảng chọn dấu (bấm giữ phím) và đặt từ trước con trỏ để Bàn phím trợ năng (Accessibility Keyboard) gợi ý được.
- Khi có vùng chọn dưới 500 ký tự, ô chứa đúng vùng chọn đó.
- Ví dụ ở chế độ tắt: sau "chiều nay. Hoc", ô là "Hoc", con trỏ ở 3. Sau dấu cách, từ trước con trỏ rỗng nên ô là " ", con trỏ ở 1. Sau "nay.", ô là ".", vì dấu chấm là dấu ngăn từ.

**Khi nào Monaco viết lại ô:**
- Monaco viết lại ô đồng bộ mỗi khi con trỏ của trình soạn thảo đổi (`onCursorStateChanged`). Ghi chú trong mã nói phải đồng bộ để bấm giữ phím trên macOS không hỏng (vscode issue #165821). Mỗi chữ gõ đều dời con trỏ, nên sau mỗi chữ ô lại chứa từ trước con trỏ mới.
- Monaco cũng viết lại ô khi ô nhận focus, khi chế độ hỗ trợ trình đọc màn hình đổi và ở mỗi lần vẽ khung hình. Lần viết lại khi vẽ chỉ chạy khi chế độ bật (vscode issue #192278).
- Khi đang soạn chữ đánh dấu (composition), Monaco không viết lại ô.
- Khi ô đổi vì bàn phím hay bộ gõ (sự kiện `input`), Monaco so nội dung và vùng chọn mới với trạng thái nó ghi lần trước (`TextAreaState.deduceInput`). Từ đó Monaco suy ra số ký tự bị thay trước con trỏ cùng chữ mới, rồi áp vào mô hình văn bản. Monaco không đọc vị trí tuyệt đối nào từ ô.

**Electron và chế độ `auto`.** Các ý dưới đây đọc từ mã VS Code `main` `a902b1c8` và Electron v40.10.3, đối chiếu v43.8.9 với phần trợ năng không đổi. Gói Cursor 3.31.15 có cùng hai đường dưới đây.
- Khi mở cửa sổ, VS Code đọc `app.accessibilitySupportEnabled` của Electron (`windowsMainService.ts`). Lớp `NativeAccessibilityService` đặt chế độ bật nếu giá trị đó đúng, nếu không thì đặt tắt.
- Sau đó, mỗi sự kiện `accessibility-support-changed` của Electron đổi chế độ cho mọi cửa sổ (`app.ts`, `window.ts`).
- Ở Electron (`electron_api_app.cc`), `accessibilitySupportEnabled` chỉ đúng khi chế độ trợ năng của Chromium đầy đủ (`kAXModeComplete`).
- Trên macOS, theo `electron_application.mm`, chế độ đầy đủ bật trong ba trường hợp. VoiceOver đang chạy. Một app đặt thuộc tính `AXEnhancedUserInterface`, sau 2 giây không đổi nữa. Một app đặt `AXManualAccessibility`. Sự kiện `accessibility-support-changed` chỉ phát khi có app đặt một trong hai thuộc tính đó. Chú thích trong mã nói từ macOS Sonoma đôi khi thấy `AXEnhancedUserInterface` bật rồi tắt rất nhanh mà không rõ nguồn.
- Một app chỉ hỏi vai trò (`accessibilityRole`) của app Electron qua API trợ năng chỉ bật chế độ cơ bản (`kAXModeBasic` hoặc `kNativeAPIs`), không bật chế độ đầy đủ. Script gõ thử hỏi Cursor qua System Events (cửa sổ đang focus, phần tử đang focus), nên theo mã thì riêng script không làm Monaco sang chế độ bật. Chromium có tự nâng mức trợ năng khi bị hỏi sâu vào nội dung trang hay không thì chưa đọc (suy luận, cần kiểm chứng).
- Khi chế độ bật mà cài đặt là `auto`, thanh trạng thái hiện mục "Screen Reader Optimized" và app hỏi một lần "Screen reader usage detected…" (`accessibilityStatus.ts`). Gói Cursor có cả hai chuỗi này (đọc gói app). Khi người dùng trả lời câu hỏi đó, app ghi `editor.accessibilitySupport` thành `on` hoặc `off` vĩnh viễn.

## 3. Chromium trả lời bộ gõ thế nào với ô textarea

Phần chung đã tả ở [`WebEditorInput.md`](WebEditorInput.md) mục 8 và 10.2. `selectedRange` và `attributedSubstring(forProposedRange:actualRange:)` trả từ bản sao trong tiến trình trình duyệt. Bản sao cập nhật bất đồng bộ khi trang báo vùng chọn đổi. `insertText` không có vùng thay thì sửa tạm bản sao. Phần dưới chỉ ghi điều riêng cho ô textarea, đọc từ mã Chromium tag 150.0.7871.250. Các hàm dưới đây không đổi so với tag 144.0.7559.236.

- **Toạ độ là của ô textarea.** `RenderFrameImpl::SyncSelectionIfRequired` lấy vùng chọn từ `InputMethodController::GetSelectionOffsets`. Hàm này tính vùng chọn trong phần tử soạn thảo gốc đang focus. Với ô textarea, phần tử đó là ô. Chữ gửi lên là giá trị của ô, tối đa 100 ký tự mỗi bên vùng chọn. Ở chế độ tắt, ô ngắn hơn 100 ký tự nên bản sao chứa trọn ô.
- **Vùng thay cũng tính trong ô, lúc trang xử lý lời gọi.** `insertText` có vùng thay đi tới `WebInputMethodControllerImpl::CommitText`, rồi `InputMethodController::ReplaceTextAndKeepSelection`. Hàm này dựng vùng trong phần tử soạn thảo gốc (`EphemeralRangeForOffsets`, `PlainTextRange::CreateRangeFor`), chèn chữ, rồi đặt lại vùng chọn cũ dời theo độ dài chữ mới.
  - Nếu điểm đầu vượt quá cuối ô, vùng rỗng và hàm trả về mà không chèn gì. Lời gọi bị bỏ trọn.
  - Nếu điểm đầu bằng cuối ô, vùng là điểm cuối ô và hàm chèn chữ ở đó.
  - Nếu chỉ điểm cuối vượt ô, vùng bị cắt tới cuối ô.
  - Con trỏ đứng sau vùng vừa thay thì vẫn ở sau chữ theo sau vùng đó.
- **Đối chiếu log.** Log trình soạn thảo Cursor 3.29.15 (10/11/2026) cho thấy bốn điều. Thứ nhất, vùng bắt đầu sau cuối chữ app giữ bị bỏ. Thứ hai, vùng bắt đầu đúng ở cuối chèn tại đó. Thứ ba, trang áp vùng theo toạ độ nó có lúc xử lý. Thứ tư, con trỏ ở lại sau chữ theo sau vùng thay. Bốn điều này khớp từng nhánh của mã Blink ở trên, tức đường textarea, không phải đường EditContext.
- **Theo Apple, đây không phải lỗi giao thức.** Tài liệu `selectedRange()` của `NSTextInputClient` nói vùng trả về tính từ đầu kho chữ (text storage) của đối tượng nhận, từ 0 tới độ dài tài liệu. Tài liệu `insertText(_:replacementRange:)` nói vùng thay là vùng trong kho chữ của đối tượng nhận. Với Chromium, đối tượng nhận là phần tử đang focus, tức ô textarea. Monaco đổi nội dung ô ở mỗi chữ, nên "tài liệu" mà bộ gõ thấy chỉ là một từ.

## 4. Câu trả lời ở "j" của "chiều nay. Hoc␣⌫j" và qua ranh giới từ

Mục này tả điều trình soạn thảo Cursor trả cho bộ gõ ở chế độ tắt khi phím dồn, theo mục 2 và 3. Log trình soạn thảo Cursor 3.31.15 có ba câu trả lời ở "j": 3 với chữ đọc được "Hoc", còn 4 và 1 với chữ không khớp chữ đã gõ. Log đó ghi ngày 23/11/2026 với câu `edit` 10 ms, trên bản Lynk Key chưa có hệ ô giữ của mục 6. Trình tự dưới đây giải thích cả ba. Lượt đo đó chạy trên máy M1 Pro, macOS 27.2.1.

**Ở chế độ tắt** (đường textarea, theo mục 2 và 3; trình tự trong trang là đọc mã, thời điểm bản sao nhận cập nhật là suy luận):
1. Sau "c", ô là "Hoc" với con trỏ ở 3. Trang báo trạng thái này lên bản sao.
2. Lynk Key chèn dấu cách (`insertText` không có vùng thay). Bản sao lập tức thành "Hoc␣" với con trỏ ở 4 (sửa tạm). Trong trang, Blink chèn dấu cách vào ô. Monaco áp dấu cách vào mô hình và con trỏ dời. Monaco viết lại ô thành " " với con trỏ ở 1, rồi trang báo lên.
3. ⌫ đi thẳng. Trong trang, Blink xoá dấu cách trong ô. Monaco suy ra một ký tự bị xoá và con trỏ lùi. Monaco viết lại ô thành "Hoc" với con trỏ ở 3, rồi trang báo lên.
4. Ở "j", Lynk Key đọc bản sao. Tuỳ bản sao đã nhận tới bước nào, có ba câu trả lời:
   - Chưa nhận báo nào sau bước 1: 4 với "Hoc␣". Câu trả lời này cũng có nếu trang chậm hơn nữa, vì Chromium sửa tạm mọi chữ Lynk Key chèn vào bản sao.
   - Đã nhận báo của bước 2, chưa nhận bước 3: 1 với " ".
   - Đã nhận bước 3: 3 với "Hoc".
5. Lời thay của "j" tới trang sau ⌫, vì trang xử lý theo thứ tự gửi. Lúc đó ô là "Hoc", nên vùng đúng là (1, 2) trong ô, dù bản sao đã trả gì.

**Ở chế độ bật**, ô chứa cả trang, nên vị trí ở "j" tính từ đầu văn bản (14 trở lên). Bản sao chậm theo đúng dạng bộ đệm Chromium mà phép chứng minh app chậm của D11 đã xử lý. **Ở đường EditContext** (VS Code 1.147), chữ là cả dòng hiện tại và vị trí tính từ đầu dòng. Với câu thử một dòng thì đó cũng là đầu văn bản. Chế độ hỗ trợ trình đọc màn hình không đổi gì ở đường này.

**Câu trả lời cũ qua ranh giới từ** (chế độ tắt, ở hệ toạ độ văn bản, tức trước khi Lynk Key nhận ra loại ô ở mục 6.4; suy luận, cần kiểm chứng từng từ). Ở phím thay chữ đầu tiên của một từ mới, bản sao có thể còn chứa từ trước, chỉ chứa " " hoặc chứa từ trước cộng các chữ Lynk Key vừa chèn. Vị trí đó tính theo một ô đã không còn. Lynk Key dựng vùng thay từ vị trí đó hoặc từ vị trí nó theo dõi theo toạ độ tài liệu. Khi lời gọi tới trang, ô chỉ chứa từ mới, nên có ba khả năng. Nếu vùng bắt đầu sau cuối ô thì trang bỏ lời gọi, nên từ thiếu dấu ("meting", "nguoiwf", "trươcs"). Nếu vùng rơi vào chỗ khác trong ô thì chữ bị chèn hay thay lệch, sinh chữ lặp ("keế", "moột", "dđược", "àyay"). Nếu vùng trùng đúng chỗ thì chữ đúng. Câu trả lời ở chế độ này không quá độ dài một từ cộng vài chữ sửa tạm. Giới hạn này khớp với quan sát rằng `selectedRange` không quá 6 trong cả câu dài.

**Điều chưa rõ là cái gì bật chế độ hỗ trợ trình đọc màn hình.** Chế độ đặt khi mở cửa sổ và chỉ đổi khi Electron báo trạng thái trợ năng đổi (mục 2, ý "Electron và chế độ `auto`"). Cùng bản Cursor 3.30.14, các lượt buổi sáng 17/11/2026 tính từ đầu văn bản, còn các lượt buổi chiều tính từ đầu từ. Ngày 23/11/2026, Cursor 3.31.15 tính từ đầu văn bản ở 1/10 lượt (lượt đầu của vòng thứ hai), còn các lượt kia tính từ đầu từ. Cả hai quan sát này khớp với trường hợp trạng thái trợ năng của Electron khác nhau lúc mở từng cửa sổ thử. Điều gì bật trạng thái đó trên máy đo thì chưa rõ. Các ứng viên gồm VoiceOver, một app đặt `AXManualAccessibility` và app quản lý cửa sổ hay app tiện ích đặt `AXEnhancedUserInterface` (suy luận, cần kiểm chứng).

Bản sao bất đồng bộ của Chromium một mình không sinh ra kiểu vị trí tính từ đầu từ. VS Code dùng cùng Chromium 150 mà không bao giờ tính từ đầu từ. Bản sao cũng giữ vị trí tuyệt đối trong phần tử. Khung agent và ô nhập Agents của Cursor không phải trình soạn thảo Monaco (suy luận, cần kiểm chứng), nên cơ chế ở tài liệu này không nói gì về hai ô đó.

## 5. Kiểu vị trí theo cài đặt

Kiểu vị trí đi theo đường nhập và chế độ hỗ trợ trình đọc màn hình của Monaco, không theo Lynk Key. Phép đo ngày 23/11/2026 trên Cursor 3.31.15 (máy M1 Pro, câu `edit` 10 ms, bản Debug của `a8015af`, hai lượt mỗi cài đặt). `selectedRange` lớn nhất là 6 ở cài đặt đầu và 219 ở hai cài đặt sau. Ba kết quả như sau:
- `"editor.accessibilitySupport": "off"` cho vị trí tính từ đầu từ.
- `"on"` cho vị trí tính từ đầu văn bản.
- `"off"` kèm `"editor.experimentalEditContextEnabled": true` cho vị trí tính từ đầu dòng, trùng đầu văn bản ở câu thử một dòng.

Ở cài đặt `auto`, kiểu vị trí đi theo trạng thái trợ năng của Electron lúc mở cửa sổ (mục 2). Điều gì bật trạng thái đó trên máy đo thì chưa rõ (mục 4). Ngày 02/12/2026, ở cài đặt `auto`, trình soạn thảo Cursor 3.32.24 trên máy M1 Pro là ô chỉ giữ từ trước con trỏ. Bằng chứng là Lynk Key nhận ra loại ô ngay từ đầu ở 10–30 ms ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.4).

## 6. Ô chỉ giữ từ trước con trỏ: cách Lynk Key xử lý

Mục này tả cách Lynk Key xử lý ô chỉ giữ từ trước con trỏ (`HeldText`, `CursorTracker.Coordinates.heldText`). Cấu trúc nằm ở [`docs/internal/Architecture.md`](../Architecture.md), ý "Ô chỉ giữ từ trước con trỏ". Luật nằm ở [`docs/Decisions.md`](../../Decisions.md) N3 và D11. Bằng chứng là phép đo trên app thật (mục 6.11). Test đơn vị chỉ kiểm logic của chính Lynk Key, không dựng mô hình ô textarea hay bộ đệm của Chromium.

### 6.1 Ý chính

Ở đường textarea chế độ tắt, vùng thay đúng là vùng trong chữ mà ô giữ **lúc trang áp lời gọi**. Trang áp mọi lời gọi theo thứ tự Lynk Key gửi (mục 3). Vì vậy lúc đó ô chứa đúng từ trước con trỏ sau mọi thao tác Lynk Key đã gửi. Lynk Key tự tính được từ đó từ chữ nó đã gõ, theo luật của mục 2. Câu trả lời của app không bao giờ cho vùng thay. Lynk Key chỉ dùng câu trả lời đó để kiểm và để nhận ra kiểu ô.

`CursorTracker` có hai hệ toạ độ: hệ toạ độ văn bản và hệ "ô chỉ giữ từ trước con trỏ", gọi tắt là hệ ô giữ hay hệ mới. Ở hệ mới, mọi vị trí Lynk Key theo dõi (`followed.caret`, `predictedCaret`) là độ dài chữ ô giữ, gọi là L. Mọi phần còn lại của composer (D4, D20, D26, D30, D32, D33) không phân biệt hai hệ, vì chúng chỉ cần "k đơn vị cuối trước con trỏ" và vị trí con trỏ.

### 6.2 Chữ ô giữ, tính từ chữ Lynk Key biết

Đây là một hàm thuần của trạng thái Lynk Key. Đầu vào là chữ Lynk Key biết ngay trước con trỏ (chữ nó đã gõ, `typedBeforeCaret`, cộng chữ đọc được lúc neo) và điều Lynk Key biết về phần đứng trước chữ đó. Phần đứng trước có thể chưa biết, có thể là một ranh giới (ký tự không thuộc từ hoặc đầu dòng) và cũng có thể là đúng n đơn vị thuộc từ rồi tới một ranh giới.

- Đơn vị thuộc từ là đơn vị UTF-16 không phải dấu cách, Tab, xuống dòng hay một dấu trong giá trị mặc định của `editor.wordSeparators` (mục 2). Chữ có dấu tiếng Việt, chữ số, dấu kết hợp, `_` và các dấu ngoài ASCII như “ ” … – đều thuộc từ.
- Lynk Key đếm các đơn vị thuộc từ ở cuối chữ nó biết. Gặp ranh giới thì dừng. Tới đầu chữ nó biết thì Lynk Key cộng phần đứng trước nếu biết. Nếu không biết phần đó thì L chưa biết, trừ khi đã đếm đủ 51.
- Nếu đếm được ít nhất một đơn vị thì L là số đó, tối đa 51. Chữ ô giữ là chừng ấy đơn vị cuối.
- Nếu không có đơn vị nào thì ô giữ một ký tự trước con trỏ, L là 1 (trừ khi ký tự đó là nửa đầu cặp thay thế). Ở đầu dòng, L là 0. Nếu Lynk Key không biết ký tự trước con trỏ thì L chưa biết.

Lynk Key ghi kèm mỗi thao tác trong `followed.edits` cặp (L, chữ ô giữ) sau thao tác đó, ở cả hệ toạ độ văn bản. Nhờ vậy, khi nhận ra kiểu ô (mục 6.4) và khi kiểm câu trả lời cũ (mục 6.5), Lynk Key không cần đọc thêm.

### 6.3 Vùng thay cho từng thao tác

Mọi lần thay của Lynk Key thay k đơn vị cuối ngay trước con trỏ. Các đơn vị đó là chữ cái của từ trong engine. Chữ cái luôn thuộc từ theo luật của Monaco, nên chúng nằm trong chữ ô giữ. Vùng thay ở hệ mới luôn là **(L − k, k)**, với L tính sau mọi thao tác Lynk Key đã gửi trước lời gọi này. Vùng này kết thúc ở cuối ô, nên bất biến "vùng thay kết thúc ở vị trí Lynk Key theo dõi" của D11 vẫn đúng, tính theo hệ mới.

| Thao tác | k và chữ chèn | L sau thao tác |
|---|---|---|
| Dấu thanh, biến đổi trong từ (D28) | k chữ cuối, chữ mới | L − k + độ dài chữ mới |
| Gõ đúp xoá dấu (D26) | như trên | như trên |
| Lần gieo của D20 sau ⌫ ("Hoc␣⌫j") | k ≤ độ dài từ gieo; L là 3 sau khi ⌫ xoá dấu cách Lynk Key biết, vùng (1, 2) | như trên |
| Khôi phục khi kết thúc từ (D4) và khôi phục ngay (D33) | k chữ của từ, chữ chèn là phím gốc cộng ký tự kết thúc từ | tính lại từ chữ chèn: ký tự kết thúc là ranh giới thì L là 1, nếu không thì cộng dồn |
| Ký tự Lynk Key tự chèn (N3) | không có vùng | thuộc từ thì cộng 1 (tối đa 51), không thuộc từ thì là 1 |
| ⌫ đi thẳng | không có vùng | xoá chữ Lynk Key biết thì tính lại theo mục 6.2, không biết thì L chưa biết |
| Reset (click, mũi tên, phím tắt, Return, Tab, đổi nguồn) | không có vùng | chưa biết, lần đọc kế tiếp (D20) neo lại |

Khi L chưa biết hoặc k > L, Lynk Key không gửi lần thay theo hệ mới mà xử lý như lệch vị trí của D11.

Khi neo lại từ một lần đọc, nếu câu trả lời a ≤ 16 và chữ đọc được dài đúng a thì chữ đó là toàn bộ chữ ô giữ. Khi đó trước chữ đó là ranh giới hoặc chính chữ đó là ký tự đơn ở mục 6.2. Nếu a lớn hơn 16 thì chữ đọc được là 16 đơn vị cuối. Trước chúng có đúng a − 16 đơn vị thuộc từ.

### 6.4 Nhận ra ô chỉ giữ từ trước con trỏ và khi nào đổi lại

Mỗi client bắt đầu ở hệ toạ độ văn bản, như mọi app khác. Hệ toạ độ gắn với client. Click hay reset không đổi hệ toạ độ, vì chế độ của Monaco chốt theo cửa sổ (mục 2). Mở lại cửa sổ là một client mới.

**Sang hệ mới.** Lynk Key chỉ xét ở lần đọc vốn có của D11 (câu trả lời khác vị trí Lynk Key theo dõi) và của D20, sau khi phép chứng minh app chậm của hệ văn bản không qua. Câu trả lời a với chữ đọc được R phải đạt đủ bốn điều kiện:
1. a ≤ 16 và R dài đúng a, tức Lynk Key thấy toàn bộ chữ app giữ, từ vị trí 0.
2. (a, R) trùng chữ ô giữ của một trạng thái trong `followed.edits`, ở dạng (a) hoặc dạng (b) của mục 6.5, trong giới hạn chậm của D11.
3. Lynk Key biết trọn chữ ô giữ của trạng thái đó. Nếu a = 1 thì phải đạt thêm ba điều. R phải là một chữ cái. Trạng thái khớp phải thuộc từ đang gõ và chậm ít nhất một thao tác. R không trùng chữ ô giữ hiện tại.
4. (a, R) không trùng trạng thái nào của chữ Lynk Key theo dõi theo hệ văn bản mà cũng trùng chữ Lynk Key đã gõ, ở cả hai dạng và không giới hạn số thao tác (`CursorTracker.fitsDocumentState`). Nếu không đòi trùng chữ Lynk Key đã gõ, "Hoc" ở vị trí 3 khớp về hình học với trạng thái sau "chi" của "chiều nay. Hoc".

Đạt thì Lynk Key sang hệ mới ngay ở phím đó và thay ở (L − k, k). Lần xét này không thêm lời gọi nào.

Ở Cursor, phím đầu có lần đọc của D20 neo vị trí theo câu trả lời. Vì vậy ở từ đầu tiên hai hệ cho cùng vùng thay. Lần thay đầu của từ thứ hai trở đi có câu trả lời khác vị trí theo dõi, nên Lynk Key nhận ra kiểu ô ở đó, trước khi hai hệ cho vùng khác nhau. Khi phím dồn, câu trả lời đó thường là chữ ô giữ một đơn vị. Đó có thể là dấu cách cộng chữ cái Lynk Key vừa chèn (2 với "␣o" ở "moj") hoặc chữ cái đầu của từ (1 với "m"). Cả hai đạt điều kiện 3, nên Lynk Key nhận ra kiểu ô ngay ở phím đó. Ngoại lệ là loạt phím dồn ngay từ đầu văn bản trống. Ở loạt phím đó, phép chứng minh app chậm của hệ văn bản qua ở mọi phím, nên bước xét này không chạy (mục 6.7).

**Về hệ văn bản.** Ở hệ mới, khi câu trả lời khác L, Lynk Key đọc một lần (như D11 ở hệ văn bản). Lynk Key về hệ văn bản khi câu trả lời không khớp trạng thái nào của mục 6.5 và cho thấy chữ ngoài từ trước con trỏ, theo một trong hai cách:
- a lớn hơn 52, tức lớn hơn độ dài lớn nhất ô có thể có (51 cộng một ký tự chèn theo dạng (b)).
- R có một ranh giới với đơn vị thuộc từ ở cả hai phía, đồng thời phần cuối R trùng chữ Lynk Key đã gõ qua ranh giới đó.

Khi về hệ văn bản, Lynk Key xử lý câu trả lời như mọi câu trả lời khác vị trí ở hệ văn bản (D11). Ở đầu từ thì Lynk Key tin nó, còn ở giữa từ thì Lynk Key dựng lại hoặc reset. Trường hợp này xảy ra khi chế độ hỗ trợ trình đọc màn hình bật giữa phiên hoặc khi người dùng bật EditContext rồi mở lại trình soạn thảo. Cái giá lớn nhất là một từ không có dấu ở phím đổi.

### 6.5 Lynk Key dùng câu trả lời `selectedRange` vào việc gì

Ở hệ mới, câu trả lời chỉ dùng để kiểm, không dùng để tính vùng.
- Câu trả lời bằng L nghĩa là app đúng giờ, nên Lynk Key không đọc.
- Khi câu trả lời khác L, Lynk Key đọc một lần. Nếu (a, R) khớp chữ ô giữ của một trạng thái sau một trong các thao tác gần nhất thì Lynk Key coi là app chậm và thay ở (L − k, k). Có hai dạng khớp. Dạng (a) là đúng trạng thái đó. Dạng (b) là trạng thái đó cộng ký tự Lynk Key chèn tại con trỏ mới nhất sau nó (bộ đệm Chromium, mục 3). Giới hạn số thao tác như D11. Mọi thao tác xoá ở giữa phải biết chữ bị xoá.
- Khi R kết thúc bằng toàn bộ chữ Lynk Key đã gõ của từ đang gõ nhưng phần đứng trước khác dự đoán, câu trả lời là trạng thái hiện tại với ranh giới từ khác luật mặc định (mục 6.7). Lynk Key neo lại L bằng a và phần đứng trước theo R, rồi thay ở (L − k, k).
- Khi câu trả lời không khớp và không cho thấy hệ văn bản, ở giữa từ Lynk Key coi đó là lệch (D11, ý "Dựng lại khi lệch"). Theo ý đó, Lynk Key dựng lại khi phím trước cách đủ 50 ms hoặc khi câu trả lời có mọi ký tự Lynk Key chèn từ lần app trả lời trước. Nếu không thì phím vào như phím đầu của một từ mới. Ở đầu từ, khi phím trước cách đủ 50 ms, Lynk Key neo lại theo mục 6.3. Khi phím dồn, Lynk Key giữ L, vì giữa hai phím dồn người dùng không kịp bấm chuột hay dùng phím tắt.

Lynk Key xử lý ba câu trả lời đo được ở "j" của "Hoc␣⌫j" như vậy. Câu trả lời 3 với "Hoc" là đúng giờ. Câu trả lời 4 với "Hoc␣" là dạng (b) của trạng thái sau "c". Câu trả lời 1 với "␣" là dạng (a) của trạng thái sau dấu cách. Cả ba cho vùng (1, 2). Lần gieo của D20 dùng chữ dựng lại từ trạng thái đó và các thao tác sau nó, như phép chứng minh app chậm ở hệ văn bản.

Khi chờ ⌫ chưa áp (N3), vị trí "trước khi ⌫ áp" là L của trạng thái ngay trước ⌫, tính theo hệ đang dùng. Ví dụ, sau "Hoc␣⌫" vị trí đó là 1, không phải 3 + 1. Luật chờ áp ở cả hệ mới, vì Monaco cũng chạy trong Safari (vscode.dev, github.dev), nơi ⌫ phải chờ trong hàng phím của WebKit.

### 6.6 Số lời gọi mỗi phím (N3)

| Phím ở hệ mới | `selectedRange` | Đọc chữ | `insertText` |
|---|---|---|---|
| Có thay chữ, câu trả lời bằng L | 1 | 0 | 1 |
| Có thay chữ, câu trả lời khác L | 1 | 1 | 1 hoặc 0 |
| Lần đọc của D20, phép kiểm từ đã hết hợp lệ | như bảng ở `docs/internal/Architecture.md`, mục "Vị trí thay chữ" | | |
| Ký tự Lynk Key tự chèn, phím đi thẳng | 0 (trừ chờ ⌫) | 0 | 1 hoặc 0 |

Ở Cursor chế độ tắt, hệ văn bản phải đọc một lần ở lần thay đầu của mỗi từ, vì câu trả lời luôn khác vị trí theo dõi. Ở hệ mới, Lynk Key chỉ đọc khi app chậm. Bước nhận ra kiểu ô dùng lần đọc vốn có, nên không thêm lời gọi.

### 6.7 Ca hỏng và giới hạn

| Ca | Hệ quả | Giới hạn |
|---|---|---|
| `editor.wordSeparators` của người dùng hay của ngôn ngữ tệp khác giá trị mặc định | L sai khi ký tự ngay trước từ thuộc loại khác | Câu trả lời đúng giờ khác L nên Lynk Key đọc lại và neo lại L (mục 6.5, ý thứ ba). Khi phím dồn và câu trả lời cũ thì không ý nào khớp, nên từ đó có thể không có dấu. Chỉ các từ đứng sát ký tự thuộc loại khác bị ảnh hưởng. |
| Click, chọn chữ, mũi tên | reset, L chưa biết | Lần đọc của D20 ở phím đầu neo lại L. Nếu D20 tắt thì Lynk Key tin câu trả lời ở lần thay đầu, như hệ văn bản. |
| Monaco tự sửa chữ: chọn gợi ý bằng ký tự xác nhận (`.` `(`), tự đóng ngoặc, định dạng khi gõ | chữ trước con trỏ khác chữ Lynk Key biết | Tự đóng ngoặc chỉ thêm chữ sau con trỏ, nằm ngoài ô, nên không đổi L. Các trường hợp còn lại xảy ra ở ranh giới từ. Câu trả lời đúng giờ ở lần thay sau khác L, nên Lynk Key đọc rồi neo lại (đầu từ) hoặc reset (giữa từ). Đây cũng là giới hạn của hệ văn bản. |
| Nhiều con trỏ | Monaco áp cùng một lần thay cho mọi con trỏ, theo con trỏ chính | Đây là cách Monaco làm với mọi bộ gõ. Lynk Key chỉ theo con trỏ chính. |
| Từ dài hơn 51 đơn vị (tên biến dài) | ô chỉ giữ 51 đơn vị cuối | k ≤ 13 nên vùng (51 − k, k) vẫn đúng. |
| Vùng chọn khác rỗng | ô chứa vùng chọn | Mọi cách chọn chữ đều reset Lynk Key trước đó. Ở hệ mới, Lynk Key coi vùng chọn là lệch, không áp ý "Gợi ý tự hoàn thành". |
| Câu trả lời ở lần thay đầu sau ranh giới từ là một trạng thái của từ đầu tiên trong văn bản, nơi chữ ô giữ trùng cả văn bản | Hai hệ giải thích câu trả lời như nhau. Lynk Key theo hệ văn bản (điều kiện 4), nên vùng thay sai và từ đó thiếu dấu ("mot") | Đo được 2 lần trong 49 lượt `edit` 5 ms trên Cursor 3.31.15. Nếu chọn hệ mới ở ca này thì Chrome khi trang kẹt sau từ đầu sẽ bị sửa sai từ đầu. |
| Câu trả lời là chính vùng thay Lynk Key vừa gửi, có độ dài khác 0 (`(2, 2)` sau lần thay "ươc") | Lynk Key đọc câu trả lời ấy như vị trí con trỏ trước thao tác đó (`CursorTracker.caretBeforeReplacing`), rồi chứng minh app chậm như mọi câu trả lời khác. Cách đọc này áp cho cả hai hệ vị trí. Bản Debug ghi `mid_replace=1` ở phím đó. Nếu coi câu trả lời này là lệch thì chữ cái sau đó không thêm dấu ("trươcs"; 1 lần trên Cursor 3.31.15 ở 5 ms). | Ca này chưa tái hiện sau 10 lượt `edit` 5 ms trên Cursor 3.32.10. Blink áp một vùng thay bằng ba bước: chọn vùng, chèn chữ, đặt lại con trỏ (`InputMethodController::ReplaceTextAndKeepSelection`, Chromium 150.0.7871.250). Mỗi bước đổi vùng chọn và báo lên trình duyệt ngay (`FrameSelection::SetSelectionDeprecated` → `Editor::SyncSelection` → `RenderFrameImpl::SyncSelectionIfRequired`, vì đang xử lý lời gọi của bộ gõ). Câu hỏi rơi giữa hai bước đầu nhận chính vùng thay, còn chữ là chữ trước thao tác đó. |
| Lynk Key đã ở hệ mới, phím dồn | 1 lần ra "đeeuf" thay vì "đều" (câu trả lời 1, chữ đọc được không khớp trạng thái nào) | Gặp 1 lần trong 10 lượt `edit` 5 ms trên Cursor 3.31.15. Cơ chế chưa rõ, vì log thường không ghi chữ đọc được (D8). Ngày 01/12/2026, 10 lượt `edit` 5 ms trên Cursor 3.32.10 kèm một dòng log tạm ghi chữ đọc được không gặp lại ca này. Cách đọc vùng thay còn chọn không giải thích ca này, vì Lynk Key chỉ đọc chữ ở câu trả lời không có vùng chọn, nên câu trả lời 1 ở đây không phải một vùng thay. |
| Phím dồn bằng CGEvent ở 5 ms ngay từ đầu văn bản trống (Cursor 3.32.24, cài đặt `auto`) | Bộ đệm của Chromium đứng ở trạng thái của từ đầu tiên suốt loạt phím (`sel=1`). Câu trả lời đó vừa khớp một ô chỉ giữ từ trước con trỏ, vừa khớp một app tính từ đầu văn bản đang chậm, nên phép chứng minh app chậm theo hệ văn bản qua (kind `late`, `late_same`) và bước nhận ra loại ô không chạy (mọi dòng `held=0`). Monaco bỏ các vùng thay rơi ra ngoài chữ ô đang giữ, nên chữ ra hầu hết thiếu dấu (13–32 từ mỗi lượt). | Ca này cần 200 phím mỗi giây đều đặn từ đầu một văn bản trống. Ở 10–30 ms, Lynk Key nhận ra loại ô ngay từ đầu. Người gõ thật không tạo ra nhịp đó, nên ca này không ghi là giới hạn của Lynk Key ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.4). Lượt đo ngày 02/12/2026 trên máy M1 Pro, bản Debug, sai 4/4 lượt ở 5 ms (13–32 từ mỗi lượt) và đúng 1/1 ở mỗi nhịp 20 và 30 ms. Chữ đọc được không có trong log (D8). Ý cho rằng chữ đó là "S" của từ đầu tiên là suy luận từ cơ chế bộ đệm. |

### 6.8 Vì sao app tính từ đầu văn bản không bị nhận nhầm

Lynk Key chỉ xét đổi hệ khi câu trả lời khác vị trí Lynk Key theo dõi. Vì vậy Lynk Key không bao giờ xét app trả lời đúng giờ (AppKit, Notes, Safari, mọi app khi rảnh). Khi câu trả lời khác vị trí, các trường hợp như sau:

- **App tính từ đầu văn bản, trả lời chậm** (Chrome, Edge khi trang bận hay phím dồn; VS Code; Firefox): điều kiện 1 và 2 cùng đạt chỉ khi cả văn bản trước con trỏ cũ đúng bằng chữ ô giữ ở một trạng thái nào đó. Chữ đó do chính Lynk Key gõ ở đầu văn bản, nên trạng thái đó có trong `followed.edits` và điều kiện 4 loại nó. Ca "Hoc nay. Hoc" (test `HeldTextTests.detection`) rơi vào đúng trường hợp này. Lịch sử dài 256 thao tác. Chrome trang bận đã đo chậm tối đa 12 thao tác, còn Chrome và VS Code khi phím gửi cách nhau 1–2 ms chậm hơn 256 thao tác ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.2, 5.3). Khi đó điều kiện 4 không còn trạng thái đầu văn bản để so. Tuy vậy, trong loạt phím dồn, câu trả lời trùng câu trả lời vừa chứng minh chậm và cùng chữ thì không qua phép nhận ra loại ô (`CursorTracker.isStillProvedLate`).
- **VS Code 1.147 (EditContext):** vị trí tính từ đầu dòng. Sau Return, Lynk Key reset và neo lại ở lần đọc của D20, nên lịch sử cũng tính từ đầu dòng và điều kiện 4 vẫn áp.
- **Google Docs:** app luôn trả 1 với ký tự ngay trước con trỏ (`docs/internal/Compatibility.md` mục 5.10). Điều kiện 3 loại ký tự đó khi nó là chữ ô giữ hiện tại, là dấu cách hay chỉ khớp một từ trước ranh giới. Google Docs chỉ bị nhận nhầm khi chữ cái cuối của từ trùng chữ cái đầu của chính từ đó ("non"). Luật này chưa đo trên Google Docs.
- **Word trên web, TipTap, Notes, Telegram:** các app này tính vị trí từ đầu văn bản và đã đo là đúng giờ hoặc chậm theo dạng bộ đệm. Lý do không nhận nhầm giống ý đầu.
- **Ô bỏ qua vùng thay (D43):** nếu Lynk Key nhận nhầm thì ô vẫn bỏ qua vùng thay như ở hệ văn bản, nên kết quả không tệ hơn.
- **Nhận nhầm còn lại:** ca này xảy ra khi con trỏ của một app tính từ đầu văn bản dời sang chỗ mà cả phần trước nó đúng bằng một từ Lynk Key vừa gõ, trong khi IMK không báo việc dời đó (ví dụ click vào thanh địa chỉ Chrome). Khi đó, nếu trạng thái khớp là trạng thái hiện tại thì vùng thay của hai hệ trùng nhau. Ở từ sau, câu trả lời cho thấy chữ ngoài từ, nên Lynk Key về hệ văn bản (mục 6.4).

### 6.9 Luật của hệ văn bản giữ vì Cursor

Hệ ô giữ phủ cả ba câu trả lời ở "j", gồm câu trả lời 1. Câu trả lời khớp một trạng thái cũ của hệ văn bản thì không hiểu là tính từ đầu từ (điều kiện 4 của mục 6.4).

Các luật của phép chứng minh app chậm mà lý do ghi là "app tính theo từ" vẫn cần. Các luật đó là hai đơn vị so ở `typedHere` và `agrees`, cùng luật đơn vị thiếu đứng sau đơn vị đã so ở `withMissingUnits`. Trước khi Lynk Key nhận ra kiểu ô, Cursor đi đường của hệ văn bản. Các luật đó giữ cho câu trả lời đúng giờ của Cursor không bị coi là chậm. Nếu phép đo cho thấy Lynk Key luôn nhận ra kiểu ô trước lần thay thứ hai của phiên, ba luật đó cần xem lại.

### 6.10 Test đơn vị

Các test dưới đây (`HeldTextTests`, `HeldTextComposerTests`) là hàm thuần của trạng thái Lynk Key hoặc dùng đồ giả chỉ ghi lời gọi và trả câu trả lời đã viết sẵn lấy từ log app thật. Không test nào dựng ô textarea hay bộ đệm Chromium.

1. **Chữ ô giữ** (mục 6.2), từ chữ Lynk Key biết và phần đứng trước: "nay. Hoc" ra 3 "Hoc"; "nay. Hoc␣" ra 1 "␣"; "x.y" ra 1; "“Hoc" sau dấu cách ra 4; "foo_hoc" ra 7; 60 chữ cái ra 51; Tab ra 1; chữ rỗng ở đầu dòng ra 0; "Hoc" mà phần trước chưa biết ra chưa biết; neo a = 20 với 16 đơn vị đọc được thì cộng 4.
2. **L sau từng thao tác** (bảng mục 6.3): chèn "␣" sau "Hoc" ra 1; ⌫ xoá dấu cách đã biết ra 3 "Hoc"; ⌫ xoá chữ chưa biết ra chưa biết; khôi phục D4 có ký tự kết thúc "," ra 1; khôi phục kết thúc bằng "…" thì cộng dồn.
3. **Vùng thay:** dấu thanh trên "tie" + e ra (2, 1); gieo "Hoc" + j ra (1, 2); D4 "mẻt" + dấu cách ra (1, 2) với chữ "etr␣"; D26 "cả" + r ra (1, 1) với "ar"; từ 55 đơn vị + dấu thanh ra (51 − k, k); k > L thì không gửi.
4. **Câu trả lời ở hệ mới** (mục 6.5), với lịch sử của "chiều nay. Hoc␣⌫": (3, "Hoc") là đúng giờ; (4, "Hoc␣") là dạng (b) thiếu 2; (1, "␣") là dạng (a) thiếu 1; (2, "Ho") không khớp; trạng thái quá giới hạn thì không khớp.
5. **Sang hệ mới** (mục 6.4): lịch sử "chiều nay. Hoc␣⌫" theo hệ văn bản với vị trí 14, câu trả lời (3, "Hoc") thì sang; tài liệu mới "Hoc nay. Hoc␣⌫" với (3, "Hoc") thì không sang (điều kiện 4); (1, "h") kiểu Google Docs thì không sang; câu trả lời chậm của Chrome trong giới hạn thì phép chứng minh app chậm thắng; câu trả lời bằng vị trí theo dõi thì không xét. Với lịch sử "Sáng nay mo", (2, "␣o") là dạng (b) thiếu 2 và (1, "m") là dạng (a) thiếu 1, nên đều sang; (1, "o") trùng chữ ô giữ hiện tại ở "Sáng o o", (1, "o") của từ trước dấu cách ở "Sáng o mo" và (1, "␣") thì không sang.
6. **Về hệ văn bản:** ở hệ mới, (219, "…nay. Hoc") thì về; (53, …) thì về; (14, "ay. Hoc") khi chữ đó trùng chữ Lynk Key đã gõ thì về; (4, "Hoc␣"), (2, "␣H") và (2, "ab") thì không về.
7. **Chờ ⌫ ở hệ mới:** sau "Hoc␣⌫", vị trí chờ là 1.
8. **Câu trả lời là vùng thay còn chọn** (mục 6.7; `SelectedReplacementTests`): "truơ", rồi "c" thay (2, 2) bằng "ươc", rồi "s" nhận câu trả lời (2, 2) có vùng chọn trên "truơ". Ở cả hai hệ, Lynk Key coi đó là app thiếu một thao tác và gửi "ớc" ở (3, 2).
9. **Composer với đồ giả ghi lời gọi:** "chieeuf nayf. Hoc␣⌫j" trong tệp mới, câu trả lời viết sẵn ở các phím có hỏi (0 ở "c", rồi 4, 5 và 3 với "nay", là vị trí đúng giờ của trình soạn thảo Cursor chế độ tắt); ở "j" lần lượt 3 "Hoc", 4 "Hoc␣" và 1 "␣" như log Cursor 3.31.15. Lynk Key nhận ra kiểu ô ở "nayf" và cả ba câu trả lời cho vùng (1, 2). Cũng vậy cho D4, D26, D32 và cho câu trả lời 219 cho thấy văn bản. "Sasng nay moj" với câu trả lời 1 "a" ở "s" và, ở "j", 2 "␣o", 1 "m" hay 2 "mo" như log Cursor 3.31.15 khi phím dồn: Lynk Key sang hệ mới ở "j" và gửi (1, 1). Test kiểm vùng thay đã gửi và số lời gọi mỗi phím, không kiểm chữ của app.

### 6.11 Phép đo trên app thật

Phép đo trên app thật là bằng chứng. Bản Debug ghi các trường log chỉ có số (D8 (Không telemetry)): `held=0|1` (hệ đang dùng), `held_len` (L), `held_match=now|a|b|anchor|none`, `held_lag` (số thao tác app thiếu), `held_switch=held|doc|-`, cùng các trường `typed_read_*` của lần đọc. Số đo và điều kiện nằm ở [`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.4 (Cursor) và mục của từng app.

- Ở chế độ tắt, câu `edit` đúng 10/10 ở 5 ms trên Cursor 3.32.10 (01/12/2026) và 3/3 ở 10 ms trên Cursor 3.31.15 (23/11/2026). Các lượt này gửi qua System Events, nên nhịp thật ở "5 ms" khoảng 23 ms.
- Khi phím gửi bằng CGEvent (02/12/2026, Cursor 3.32.24, cài đặt `auto`), Lynk Key nhận ra loại ô ngay từ đầu ở 10–30 ms. Câu `edit` đúng ở 30 và 20 ms và sai 1 từ ở 10 ms. Ở 5 ms, Lynk Key không nhận ra loại ô (mục 6.7).
- Ở chế độ bật, khi dùng EditContext và ở cài đặt `auto` của máy đo ngày 23/11/2026, log không đổi hệ. Chrome, Edge, Firefox, Safari, VS Code, Notes, Terminal và TipTap cũng không đổi hệ lần nào.
- Khi đổi chế độ giữa câu ở 100 ms (Cursor 3.31.15, 23/11/2026, hai lượt mỗi chiều), chữ sai nhiều nhất là một từ thiếu dấu ở lúc đổi, như mục 6.4 đã nêu.

### 6.12 Các hướng không chọn

- **A. Người dùng bật EditContext trong Cursor** (`editor.experimentalEditContextEnabled`). Cursor khi đó đi đường của VS Code 1.147, đã đo là đúng (mục 5). Lynk Key không tự sửa cài đặt của app khác. Hướng này chỉ là ghi chú trong `docs/internal/Compatibility.md`, không phải cách sửa của Lynk Key, vì người dùng giữ cài đặt mặc định vẫn gặp lỗi.
- **C. Gạch chân cho trình soạn thảo Cursor.** `setMarkedText` với vùng thay `NSNotFound` không cần toạ độ (suy luận, chưa đo trên Cursor 3.30.14 trở đi). Hướng này trái D13 (Gạch chân là đường lui cuối cùng), vì theo D13, sửa lỗi đi trước và gạch chân chỉ là đường lui. Ở chế độ gạch chân, D20 cũng không chạy.
- **D. Nhận ra ô chỉ giữ từ bằng khung chữ** (`firstRect(forCharacterRange:actualRange:)`). Ngày 02/12/2026, trên máy M1 Pro, Cursor 3.32.24, VS Code 1.148 và Chrome 158 (trang `textarea`) trả khung toàn số 0 cho mọi lần hỏi, còn Notes trả khung thật. Khung vì thế không phân biệt được ô chỉ giữ từ với app tính từ đầu văn bản khi bộ đệm của Chromium đứng yên.
- **Không có API giúp bỏ qua toạ độ.** Theo tài liệu Apple, cả `selectedRange()` và vùng thay của `insertText(_:replacementRange:)` đều tính trong kho chữ của đối tượng nhận. `NSTextInputClient` không có vùng thay tính tương đối với con trỏ. Giả phím ⌫ như OpenKey thì trái cách thay tại chỗ của Lynk Key (D1 (Nền tảng)).

## Nguồn

Mã nguồn (đọc 23/11/2026):
- VS Code, nhánh `main`, commit `a902b1c8a50d432e738bec7e31a233e82ce63db6`: https://github.com/microsoft/vscode/tree/a902b1c8a50d432e738bec7e31a233e82ce63db6/src/vs/editor/browser/controller/editContext ; `view.ts`, `editorOptions.ts`, `migrateOptions.ts`, `editorConfiguration.ts`, `screenReaderUtils.ts`, `wordHelper.ts`, `wordCharacterClassifier.ts`; `src/vs/workbench/services/accessibility/electron-browser/accessibilityService.ts`, `src/vs/workbench/electron-browser/window.ts`, `src/vs/code/electron-main/app.ts`, `src/vs/platform/windows/electron-main/windowsMainService.ts`, `src/vs/workbench/contrib/accessibility/browser/accessibilityStatus.ts`.
- VS Code tag 1.99.3 và 1.105.1, cùng các file trên: https://github.com/microsoft/vscode/tree/1.99.3 ; https://github.com/microsoft/vscode/tree/1.105.1
- Electron v43.8.9 (đối chiếu v40.10.3): https://github.com/electron/electron/blob/v43.8.9/shell/browser/mac/electron_application.mm ; https://github.com/electron/electron/blob/v43.8.9/shell/browser/api/electron_api_app.cc
- Chromium tag 150.0.7871.250 (đối chiếu 144.0.7559.236): https://chromium.googlesource.com/chromium/src/+/refs/tags/150.0.7871.250/content/renderer/render_frame_impl.cc ; https://chromium.googlesource.com/chromium/src/+/refs/tags/150.0.7871.250/third_party/blink/renderer/core/exported/web_input_method_controller_impl.cc ; https://chromium.googlesource.com/chromium/src/+/refs/tags/150.0.7871.250/third_party/blink/renderer/core/editing/ime/input_method_controller.cc ; https://chromium.googlesource.com/chromium/src/+/refs/tags/150.0.7871.250/third_party/blink/renderer/core/editing/plain_text_range.cc ; https://chromium.googlesource.com/chromium/src/+/refs/tags/144.0.7559.236/content/browser/accessibility/browser_accessibility_state_impl.cc

Gói app cài trên máy đo (đọc file, không chạy): Cursor 3.31.15 (`product.json`, `out/vs/workbench/workbench.desktop.main.js`, `out/nls.messages.json`, phiên bản Electron trong `Electron Framework.framework`); Cursor 3.32.24 (`product.json` và phiên bản Electron, đọc 02/12/2026); Visual Studio Code 1.147.0 (cùng các file).

Ghi chú phát hành và diễn đàn:
- VS Code 1.101, mục "Edit Context": https://code.visualstudio.com/updates/v1_101
- Diễn đàn Cursor, nền VS Code và phiên bản API: https://forum.cursor.com/t/how-often-is-the-underlying-vs-code-extension-api-updated-in-cursor/162486 ; https://forum.cursor.com/t/request-please-bump-the-underlying-vs-code-extension-api-electron-version-to-the-latest-upstream-release/166421
- Diễn đàn Cursor, bộ gõ tiếng Nhật và `editor.experimentalEditContextEnabled`: https://forum.cursor.com/t/japanese-ime-editor-text-appears-duplicated-when-the-line-wraps/168435 ; bộ gõ tiếng Trung: https://forum.cursor.com/t/chinese-ime-backspace-during-pinyin-composition-deletes-already-committed-text-in-files/169932

Apple:
- https://developer.apple.com/documentation/appkit/nstextinputclient/selectedrange()
- https://developer.apple.com/documentation/appkit/nstextinputclient/inserttext(_:replacementrange:)
- https://developer.apple.com/documentation/appkit/nstextinputclient/firstrect(forcharacterrange:actualrange:)
