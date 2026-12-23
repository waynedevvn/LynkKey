# Gõ trong terminal (Ghostty, xterm.js) và sửa chữ ở chế độ gạch chân

Tài liệu này giải thích vì sao thay tại chỗ hỏng trong terminal dựng bằng xterm.js, ghi các hướng để terminal đó gõ đúng và giải thích vì sao chế độ gạch chân không sửa được dấu cho từ đã gõ. Mọi điều về Ghostty nằm ở [`GhosttyInput.md`](GhosttyInput.md). Mục 1 ở đây chỉ tóm tắt. Cơ chế có từ đọc mã nguồn, còn kết quả có từ lượt gõ thử đối chứng với Telex của Apple. Quyết định rút ra là D43 (Ô bỏ qua vùng thay chữ). Tài liệu này không chép lại quyết định đó. Người góp mã đọc tài liệu này khi sửa phần gõ trong terminal hoặc chế độ gạch chân.

## Hiện trạng (20/12/2026)

- **Thay tại chỗ sai trong xterm.js.** Lượt đo ngày 03/12/2026 ở trang thử và ở terminal của VS Code 1.149.0 cho thấy điều đó (mục 2). Gốc nằm ở xterm.js: textarea không giữ chữ đã gửi xuống shell. xterm.js cũng không có đường nào biến một lần thay thành ký tự xoá. xterm.js nhánh master và bản 6.1 beta trong VS Code vẫn như vậy.
- **Các hướng để thay tại chỗ đúng** nằm ở mục 2.1. Hướng nào tự nhận ra ô xterm.js trong Lynk Key cũng chạm một quyết định đã chốt, vì IMK không báo loại phần tử đang focus. Báo lỗi hay góp bản sửa cho xterm.js sửa ở gốc và không chạm quyết định nào. Chưa hướng nào làm đổi D43.
- **Lynk Key không xử lý riêng terminal bỏ qua vùng thay (D43).** Ở Ghostty và terminal dựng bằng xterm.js, Lynk Key thay tại chỗ như mọi ô, nên chữ ra sai. Cách gõ đúng là gạch chân, do người dùng tự bật theo app. Ghostty mang nhãn "Đề xuất" (D13). Lynk Key không chọn cách gửi ký tự xoá (ý dưới). Mã và mô hình của bản thử (`RangeIgnoreDetector`, `WebHost`, `FakeXtermPage`, `SharedViewTests`) nằm ở commit d916a0d.
- **Gạch chân đúng ở cả hai loại terminal**, tức Ghostty ([`GhosttyInput.md`](GhosttyInput.md) mục 2) và terminal tích hợp của VS Code. Ở VS Code, gạch chân đúng cả trong trình soạn thảo cùng cửa sổ khi chuyển ô (mục 2, cuối phần đo trên VS Code). Telex của Apple, cũng là gạch chân, đúng ở cả hai.
- **Vì sao không gửi ký tự xoá.** Ở Ghostty, cách này chỉ đúng từ từ thứ hai, thứ ba sau mỗi lần chuyển vào app. Lệnh thật thường ngắn, nên trong shell thật dùng hằng ngày cách này gần như luôn sai. Đo ngày 12/11/2026, Ghostty 1.4.0, zsh có oh-my-zsh, Lynk Key Release `89543e5`, 120 ms: hai từ đầu sau khi chuyển vào app sai, các từ sau đúng. Ở xterm.js, cách này không bật được vì ký tự xoá lọt vào trình soạn thảo cùng view. Trên mô hình chuyển ô (`SharedViewTests`, commit d916a0d), ô soạn thảo cùng cửa sổ nhận DEL ở mọi phím thay chữ sau khi Lynk Key đã nhận ra terminal. Toàn bộ bản thử tốn khoảng 2 600 dòng mã và test.
- **Gạch chân không sửa được dấu cho từ đã chốt** (⌫ về từ cũ, ← vào giữa từ), giống Telex của Apple. Bật gạch chân cho app mà terminal chỉ là một ô (VS Code, Cursor, app Claude) thì mọi ô của app đó mất D20 (mục 3). Vì vậy các app này không mang nhãn vì terminal.
- **Terminal trong app Claude chưa đo.** Không đo tự động được vì app Claude là nơi chạy công cụ điều khiển phiên đo. Bản xterm.js của terminal trong bản 18.19841.1 (đọc 03/12/2026) chưa xác định (mục 2.1). Bundle Claude.app 5.1231.2 (đọc 12/11/2026) cho thấy terminal dùng xterm.js 5.x trong Electron 45.2.1 (Chromium 156) với cùng logic nhập liệu như mục 2. Bản 5.11492.5 dùng cùng Electron và Chromium.

## 1. Ghostty

Ghostty bỏ qua vùng thay, luôn báo con trỏ ở vị trí 0 và không trả lại chữ đã gõ. Vì vậy thay tại chỗ sai từ phím đầu, còn gạch chân đúng, trừ lỗi Ghostty nuốt Return ngay sau từ đang gạch chân. Cơ chế, số đo, cách gửi ký tự xoá không chọn, bản sửa phía Ghostty và các hướng đã xét nằm ở [`GhosttyInput.md`](GhosttyInput.md).

## 2. Terminal dựng bằng xterm.js (trang thử và app Claude)

Cơ chế dưới đây đọc từ mã Chromium nhánh main ngày 12/11/2026 và xterm.js 5.5.0, bản mà trang thử nạp.

- **Chromium** (`RenderWidgetHostViewCocoa`):
  - `insertText` có vùng thay gửi ngay `ImeCommitText(text, range)` cho trang. `insertText` không vùng thay trong lúc xử lý phím chỉ gom lại (`_textToBeInserted`).
  - Sau `interpretKeyEvents`, nếu gom được hơn một đơn vị thì trang nhận keydown mã 229 (`VKEY_PROCESSKEY`) rồi `ImeCommitText` của phần đã gom. Nếu gom được một đơn vị hoặc không gom được gì, trang nhận keydown thật của phím, rồi keypress mang đơn vị đó. Phím mà bộ gõ để đi (Delete, Return) còn sinh lệnh soạn thảo: sau phần chữ, trang nhận thêm keydown thật của phím.
  - `selectedRange` và `attributedSubstring` trả lời từ bộ đệm (`_textSelectionRange`, `_availableText`). Trang chỉ cập nhật bộ đệm này khi chữ hay vùng chọn của trang đổi. Sau mỗi `insertText` không vùng thay, Chromium tự đặt con trỏ trong bộ đệm ở `_markedRange.location` cộng độ dài chữ (cắt về `int`) và chèn chữ vào bộ đệm ở `_markedRange.location`. `_markedRange` chỉ đổi khi có marked text, nên câu trả lời phụ thuộc lịch sử của view. Đây là một nguồn gây dao động 0–2 đo được ở trang thử. Con số của từng lần chưa dựng lại được (bên dưới).
- **Blink:**
  - Chữ có vùng thay đi qua `ReplaceTextAndKeepSelection`. Hàm này chọn vùng, chèn chữ rồi đặt lại con trỏ cũ. Nếu con trỏ cũ đứng trước cuối vùng thì nó giữ nguyên chỗ, nên chữ vừa thay nằm **sau** con trỏ. Nếu vùng bắt đầu sau hết chữ thì Blink bỏ lần thay (textarea rỗng có một `<br>` giữ chỗ).
  - Chữ không có vùng thay đi qua `InsertTextAndMoveCaret`. Hàm này chèn chữ ở con trỏ rồi đưa con trỏ ra sau chữ.
  - Mỗi lần chèn phát sự kiện `input` (`composed` luôn đúng). Keydown bị chặn mặc định thì keypress của nó bị bỏ. Khi keypress không bị chặn, chữ của nó vào textarea ở con trỏ.
- **xterm.js:**
  - `_keyDown` gửi ngay chữ thường, số, dấu câu (mã phím từ 48, một ký tự) rồi chặn mặc định, nên textarea gần như rỗng. Chữ hoa A–Z và phím cách không có `result.key` ở đây nên đi tiếp sang `_keyPress`. `_keyPress` gửi chữ mà không chặn mặc định (`cancelEvents` mặc định tắt), nên chữ đó cũng vào textarea.
  - `_inputEvent` chỉ gửi chữ tới trong khoảng giữa keyup và keydown kế tiếp (`!ev.composed || !this._keyDownSeen`). Chữ có vùng thay tới trước keydown của chính phím đó, nên tới được shell, rồi keydown thật gửi thêm phím gốc. Vì vậy cả phím gốc lẫn chữ thay đều tới shell.
  - Keydown 229 khi không soạn chữ đi qua `CompositionHelper._handleAnyTextareaChanges`. Hàm này nhớ giá trị textarea rồi, sau `setTimeout(0)`, so với giá trị mới. Giá trị dài ra thì xterm.js gửi `newValue.replace(oldValue, '')`. Phép trừ này chỉ đúng khi chữ mới chèn ở cuối (hoặc đầu) giá trị cũ. Chèn ở giữa thì giá trị cũ không còn là một đoạn liền của giá trị mới, nên xterm.js gửi **cả textarea**. Giá trị ngắn đi thì xterm.js gửi đúng một DEL, dù bao nhiêu ký tự bị bỏ. Giá trị giữ độ dài mà khác chữ thì xterm.js gửi cả giá trị mới.
  - xterm.js chỉ làm rỗng textarea khi có Return, ⌃C hay khi mất focus.

Thay tại chỗ sai ở trang thử (xterm.js 5.5.0 trong Chrome) và ở terminal tích hợp của VS Code: phím gốc và chữ thay đều tới shell. Mô hình trang thử của các cách gửi ký tự xoá (`FakeXtermPage`) nằm ở commit d916a0d.

Bảng dưới đo ngày 03/12/2026 trên máy M1 Pro, macOS 27.2.1, Lynk Key bản Release `495145b`, 120 ms, một lượt mỗi ô, bằng lệnh `scripts/research/terminal-underline/run.sh --cases t4-xt,t5-vsterm,t5-vsterm-apple`.

| Ô và phím | Chữ trên dòng lệnh |
|---|---|
| Trang thử, xterm.js 5.5.0, Chrome 158; `toois vieetj ddi hocj nhaf nguwowif hoaf⌫f windows ` | "toôoiís vieêetj dđdi hocọcj nhaàf nguưwoơwiờif hoaàòf windows " |
| Terminal tích hợp của VS Code 1.149.0, xterm.js `^6.1.0-beta.337`; `tooi dungf windows ddeer hoaf⌫f hats vowis banj ↩dduwowngf ddepj vui ver ` | "tooi dungùngf windows dđdeêer hoaàòf hatáts voơwiís banạnj ↩dduwowngf dđdepj vui veẻr " |
| Cùng ô VS Code, Telex của Apple (đối chứng) | "tôi dùng ưindows để hof hát với bạn ↩đường đẹp vui vẻ ": đúng tiếng Việt, chỉ khác Lynk Key ở từ tiếng Anh (D4) và ở ⌫ (D32) |

- Ở trang thử, mỗi lần thay gửi cho shell chữ thay rồi tới phím gốc, khớp với cơ chế ở trên. N3 (bộ gõ tự chèn ký tự) không đổi đường của phím thay chữ.
- Một số chữ thay tới shell không phải phần đúng của âm tiết: phím s của "toois" và "vowis" gửi "í" thay cho "ối" và "ới". Dữ liệu xterm.js gửi đi chính là chữ trong lời gọi `insertText`, nên Lynk Key đã gửi "í". Giả thuyết là Lynk Key đọc chữ của textarea ở lần kiểm lệch vị trí (D11), mà textarea không giữ chữ đã gõ, nên engine làm việc trên một từ sai. Chưa kiểm, vì bản Release không ghi log theo phím (D8).
- Ở VS Code, nhiều lần thay không tới shell: cả từ "tooi" và "dduwowngf" ra đúng như phím gõ, còn "ddeer" thiếu "ể". Có ba giả thuyết chưa phân biệt được. Một là Lynk Key không gửi lần thay vì từ engine thấy đã sai. Hai là Blink bỏ lần thay vì vùng thay bắt đầu sau hết chữ của textarea. Ba là xterm.js 6 bỏ sự kiện `input` của lần thay. Lượt đo bằng bản Debug, có log vị trí của từng lần thay, phân biệt được giả thuyết một với hai giả thuyết còn lại. Không hướng nào ở mục 2.1 phụ thuộc vào kết quả đó, nên lượt đo này chỉ cần khi viết báo lỗi hay bản sửa cho xterm.js.

D43 không đổi theo các số đo này, vì gạch chân là cách gõ đúng ở các ô đó. Các hướng để thay tại chỗ đúng trong xterm.js nằm ở mục 2.1.

### 2.1 Các hướng để thay tại chỗ đúng trong xterm.js (xét ngày 03/12/2026)

Gốc của lỗi nằm ở xterm.js. xterm.js coi textarea là đường dẫn chữ xuống shell chứ không phải một ô giữ chữ. Chữ đã gửi không nằm lại trong textarea. xterm.js cũng không có đường nào biến một lần thay thành ký tự xoá cho shell. Theo mã Chromium nhánh main (`1f0e25ec`), lần thay tới trang như một lần chèn thường. Sự kiện `beforeinput` và `input` mang inputType `insertText`, còn `getTargetRanges()` rỗng với textarea. Trang không nhận sự kiện soạn chữ nào. Trang vì thế chỉ biết chữ nào bị thay khi so giá trị của textarea trước và sau lần chèn. Sau lần thay, Chromium còn gửi keydown thật của chính phím đó (mục 2), nên xterm.js gửi thêm phím gốc.

xterm.js nhánh master (`196f7bca`, 27/11/2026) và bản 6.1.0-beta.337 trong VS Code 1.149.0 vẫn giữ nguyên các điểm trên so với 5.5.0. Mã không có trình nghe `beforeinput`, không xử lý `insertReplacementText` và không đọc `getTargetRanges()`. IMK cũng không cho bộ gõ biết phần tử đang focus là loại gì. Không phương thức nào của `IMKTextInput` báo loại phần tử. Chromium biết textarea hay contenteditable nhưng chỉ dùng điều đó cho ô mật khẩu (không trả input context), Touch Bar và kiểm chính tả của chính nó.

| Hướng | Quyết định bị chạm | Chi phí | Chỗ còn sai | Bằng chứng |
|---|---|---|---|---|
| 1. Giữ D43, người dùng tự bật gạch chân cho app | Không | Không có | Chưa bật thì terminal sai. Đã bật thì mọi ô khác của app (trình soạn thảo, ô chat) mất D20. | Gạch chân đúng ở terminal của VS Code, kể cả khi chuyển sang trình soạn thảo (mục 2). |
| 2. Lynk Key nhận ra ô xterm.js rồi gửi ký tự xoá | D43 và mục "Đã cân nhắc và loại bỏ" | Lớn, vì bản thử tốn khoảng 2 600 dòng mã và test | Trên mô hình chuyển ô (`SharedViewTests`), ký tự xoá lọt vào trình soạn thảo cùng view. Một, hai từ đầu sai trước khi Lynk Key nhận ra ô. | Đã đo và không chọn. Mã thử ở commit d916a0d. |
| 3. Lynk Key nhận ra ô xterm.js rồi tự gạch chân riêng ô đó | D13, D43 và mục "Đã cân nhắc và loại bỏ" (tự nhận ra ô rồi tự gạch chân ô đó) | Vừa, vì phải dựng lại khâu nhận ra ô | IMK không báo loại phần tử, nên Lynk Key chỉ nhận ra ô theo hành vi. Từ đầu sau mỗi lần vào terminal vẫn sai. Nhận nhầm một ô trống của trình soạn thảo thì ô đó mất D20 cho tới khi Lynk Key bỏ kết luận. | Suy từ mã, chưa đo. |
| 4. Xin quyền Trợ năng để biết phần tử đang focus là textarea của xterm.js | N4 (Lynk Key không xin quyền Trợ năng) | Lớn, vì phải thêm bước xin quyền và theo dõi focus | Chưa kiểm Chromium có đưa lớp CSS của phần tử qua API trợ năng hay không. | Chưa đọc mã. |
| 5. Góp bản sửa để xterm.js làm theo lần thay | Không | Lớn, ở dự án khác. Người bảo trì xterm.js phải nhận bản sửa. Mỗi app chỉ có bản sửa khi nâng xterm.js. | Như hướng 1 cho tới khi app nâng xterm.js. | Chưa ai đề xuất cách này với xterm.js (ý dưới). |
| 6. Báo lỗi cho xterm.js kèm số đo, không viết bản sửa | Không | Nhỏ | Như hướng 1 cho tới khi xterm.js sửa. | Các issue cùng triệu chứng còn mở và chưa có trả lời của người bảo trì (ý dưới). |

Hướng 2, 3 và 4 đều phải nhận ra ô xterm.js. Mỗi hướng chạm một quyết định đã chốt vì đúng khó khăn đó. Hướng 5 và 6 sửa ở gốc và không chạm quyết định nào. Chưa hướng nào làm đổi D43.

Bản sửa phía xterm.js (hướng 5) phải làm hai việc. Hai việc này suy từ mã, chưa thử:

- xterm.js giữ trong textarea phần chữ đã gửi xuống shell từ lần làm rỗng gần nhất (Return, ⌃C, mất focus). Khi đó vùng thay mà bộ gõ tính từ `selectedRange` có chữ để thay. Sau mỗi sự kiện `input`, xterm.js so giá trị mới với giá trị cũ theo phần đầu chung, gửi một DEL cho mỗi ký tự bị bỏ rồi gửi phần đuôi mới. Nhánh "giá trị ngắn đi" hiện nay chỉ gửi một DEL, nên nhánh đó cũng phải sửa.
- xterm.js không gửi phím gốc của phím mà bộ gõ đã xử lý. Lần thay tới trước keydown của cùng phím, lúc `_keyDownSeen` còn sai, nên xterm.js nhận ra được lần chèn đó và bỏ chữ của keydown liền sau.

Khi textarea giữ đúng chữ đã gửi, lần đọc của D11 và D20 thấy đúng chữ đó, nên theo mã Lynk Key không cần đổi gì. Kết luận này chưa thử.

Tình trạng phía xterm.js như sau:

- Issue cùng triệu chứng, tức chữ cũ không bị xoá khi chữ mới thay nó, đều còn mở. [#6078](https://github.com/xtermjs/xterm.js/issues/6078) nêu giữ phím để chọn chữ có dấu, đọc chính tả và tự sửa trên Android. Một người ngoài nhóm bảo trì đề xuất so phần đầu chung rồi gửi DEL, nhưng đề xuất đó chưa có trả lời. [#6289](https://github.com/xtermjs/xterm.js/issues/6289) là bàn phím Android thay chữ mà thiếu DEL. [#4385](https://github.com/xtermjs/xterm.js/issues/4385) là giữ phím trên macOS ra chữ lặp. VS Code dẫn về issue đó từ [microsoft/vscode#172536](https://github.com/microsoft/vscode/issues/172536). Cách macOS gửi chữ của bảng giữ phím chưa đọc, nên chưa biết #4385 có cùng gốc với lỗi của Lynk Key không.
- Cách duy nhất người bảo trì xterm.js đã nêu là giả lập sự kiện soạn chữ từ `insertText` và `insertReplacementText` cho tiếng Hàn trên WebKit ([PR #5704](https://github.com/xtermjs/xterm.js/pull/5704)). Cách này không xoá được chữ đã gửi xuống shell, nên không sửa được lỗi của Lynk Key.
- [PR #6243](https://github.com/xtermjs/xterm.js/pull/6243) sửa đọc chính tả bị đóng vì gây lỗi ở chế độ trình đọc màn hình và phím mũi tên trên iOS. Bản sửa giữ chữ trong textarea chạm đúng các phần đó.
- Không tìm thấy issue nào của xterm.js về bộ gõ tiếng Việt. [microsoft/vscode#334414](https://github.com/microsoft/vscode/issues/334414) báo Telex của Apple làm con trỏ nhảy trong terminal của VS Code. Issue này còn mở và chưa có trả lời.

Bảng dưới ghi bản xterm.js trong các app, theo nguồn công khai hoặc bản đã cài (03/12/2026).

| App | xterm.js |
|---|---|
| VS Code 1.149.0 | 6.1.0-beta.337 |
| Cursor 3.32.25 | 6.1.0-beta.304 (đọc từ bản đã cài) |
| Wave 0.14.5 | 6.0.0 |
| Tabby 1.0.238 | 5.5.0 |
| Hyper 3.4.1 | 4.19.0 |
| App Claude 18.19841.1 | Chưa xác định. Mã trong `app.asar` là bản 6.0.0 hoặc cũ hơn, còn terminal có thể nạp mã từ chỗ khác. |

Lượt đo gạch chân trong VS Code chạy ngày 12/11/2026 với bộ gõ Debug 2122e53, 120 ms, một lượt mỗi ô, bằng lệnh `scripts/research/terminal-underline/run.sh --cases 't6-*'`. Lượt đo ép gạch chân cho cả app, như khi người dùng bật theo D13. Kết quả như sau:

- Terminal tích hợp đúng cả hai dòng: "tôi dùng windows để hò hát với bạn ↩đường đẹp vui vẻ ". Byte gửi cho shell chỉ có chữ đã chốt và Return, không có phím gốc hay chữ lặp. Từ tiếng Anh (D4) và ⌫ giữa từ (D32) cũng đúng. Telex của Apple cùng ô khác ở hai chỗ này ("ưindows", "ho").
- Khi chuyển ô, terminal đúng, rồi trình soạn thảo cùng cửa sổ cũng đúng "hôm nay đường đẹp vui vẻ ". Trong trình soạn thảo, gạch chân mất D20 (mục 3). Chuỗi phím này không có ca D20, nên lượt đo không đo cái giá đó.
- Trong log, mọi phím có chữ đi đường đánh dấu chữ (63 phím đánh dấu, 13 lần chốt) và không có `range-ignored`. Gạch chân không dùng vùng thay nên không cần nhận ra ô.

## 3. Gạch chân khi sửa chữ

Bảng dưới ghi cách `MarkedComposer` xử lý từng thao tác ở chế độ gạch chân.

| Thao tác | Lynk Key làm gì | Người dùng thấy |
|---|---|---|
| ⌫ trong từ đang gạch chân | xoá theo D32 (Backspace) trong engine, gạch chân chữ ngắn hơn | "hoà" ⌫ → "ho", vẫn gạch chân |
| ⌫ khi không còn gạch chân | Phím đi thẳng và bộ đệm rỗng. D20 (Thêm dấu cho từ đã gõ) không chạy ở gạch chân (D20, mục Phạm vi). | phím dấu sau đó bắt đầu từ mới: "ba␣⌫j␣" → "baj " |
| Mũi tên, bấm chuột giữa từ | chốt chữ đang hiện, phím tới app | "tooi" ← `s` → "tôsi" |
| Đổi dấu, gõ lại dấu (D26 (Gõ đúp phím dấu)) | như thay tại chỗ | đúng |
| Khôi phục D4 (Từ nước ngoài) | Từ hiện dạng Telex dở khi đang gạch chân ("ưindows"), tới lúc chốt mới về "windows". | chữ gạch chân lạ rồi đổi |
| Return, Tab, Esc, ⌃C khi đang gạch chân | chốt từ, phím đi tiếp | Đúng ở phần lớn app. Ghostty nuốt phím ([`GhosttyInput.md`](GhosttyInput.md) mục 1). |

Bảng dưới đo ở Sublime Text với chuỗi `tooisf ba ⌫j tooi←s`, 120 ms. Chuỗi này lần lượt đổi dấu, ⌫ về từ đã chốt rồi thêm dấu, rồi ← vào giữa từ và thêm dấu.

| Bộ gõ, chế độ | Chữ ra |
|---|---|
| Lynk Key, thay tại chỗ | "tồi bạ tối" (đúng cả ba) |
| Lynk Key, gạch chân | "tồi baj tôsi" |
| Telex của Apple | "tồi baj tôsi" |

Sublime Text tự vẽ chữ nhưng trả đúng vị trí con trỏ và chữ trước con trỏ, nên D20 chạy khi thay tại chỗ.

## 4. Bộ gõ khác

- VieLotus là bộ gõ IMK, không dùng event tap. Mã đọc ở commit `0d87d6e` (26/11/2026). Cách VieLotus gõ ở các app khác nằm ở [`WebEditorInput.md`](WebEditorInput.md) mục 12.
  - VieLotus nhận ra terminal theo bundle id (Terminal.app, iTerm, Ghostty, kitty, WezTerm, Warp, Alacritty). Ở đó tuỳ chọn "Terminal Direct", mặc định bật, gửi phần chữ đổi bằng `insertText` không vùng thay ngay trong lúc xử lý phím, mở đầu bằng đủ số ký tự DEL (`\x7F`) để xoá phần cũ. Tắt tuỳ chọn thì terminal dùng chữ đánh dấu.
  - Đây là cách "ký tự xoá gửi trong phím" mà Lynk Key đã đo ở Ghostty: mọi lần thay có DEL đều mất (bản thử, 11/11/2026, zsh, 120 ms). Theo mã Ghostty ([`GhosttyInput.md`](GhosttyInput.md) mục 1), Ghostty bỏ chữ bắt đầu bằng ký tự điều khiển mà bộ gõ đưa trong lúc Ghostty xử lý phím. Vậy ở Ghostty, VieLotus với cài đặt mặc định mất mọi lần sửa chữ có DEL, tức gần như mọi lần thêm dấu (suy luận, cần kiểm chứng). Mã của các terminal khác chưa đọc.
  - Terminal dựng bằng xterm.js nằm trong app Electron (VS Code, Cursor, app Claude), nên VieLotus dùng chữ đánh dấu như ở mục 2. Khi ⌫ về một từ đã chốt mà ô không dời vị trí sau ⌫, VieLotus coi đó là ô terminal và gửi DEL cộng phần chữ mới bằng `insertText` không vùng thay. Trên mô hình chuyển ô của Lynk Key, DEL kiểu này lọt vào trình soạn thảo cùng view (mục "Hiện trạng"). VieLotus chỉ gửi DEL sau dấu hiệu trên, nên trình soạn thảo có nhận DEL hay không thì chưa rõ.
- VietTelex là bộ gõ IMK. README của VietTelex ghi phải cấp quyền Accessibility mới gõ được trong Terminal, iTerm, Chrome/Edge/Brave và nhắc "dấu Backspace của tap", tức Backspace giả qua event tap (https://github.com/ptrinh/viettelex).
- OpenKey dùng Backspace giả qua event tap ([`docs/internal/research/OpenKeyNotes.md`](OpenKeyNotes.md)). goxkey bắt buộc quyền Accessibility (https://github.com/huytd/goxkey). Cơ chế chi tiết của goxkey không có trong phần README đã đọc.
- Chương trình trong terminal cũng có lỗi riêng: Claude Code làm rơi chữ với bộ gõ Backspace giả (https://github.com/anthropics/claude-code/issues/22853).

## Giới hạn

- Mọi lượt đo chạy trên một máy, một lượt mỗi ô, phím gửi bằng script, 120 ms giữa hai phím. Trang thử dùng xterm.js 5.5.0.
- App Claude và Cursor chưa đo. Terminal tích hợp của VS Code đo một lượt ở mỗi lần đo (12/11 và 03/12/2026), còn phép chuyển ô ở VS Code đo một lượt (mục 2). Bản xterm.js trong app Claude chưa xác định (mục 2.1).
- Hướng 5 của mục 2.1 chỉ là suy từ mã xterm.js và Chromium, chưa dựng thử.
- Script gửi phím tuần tự: nhả phím trước rồi mới nhấn phím sau. Người gõ nhanh hay nhấn phím sau trước khi nhả phím trước. Khi đó `_keyDownSeen` của xterm.js còn đúng lúc chữ có vùng thay tới, nên theo mã `_inputEvent` bỏ chữ đó. Ca này chưa có mô hình và chưa đo.

## Phương pháp và bản mã đã đọc

- Chuỗi phím và đáp án nằm ở [`scripts/research/terminal-underline/run.sh`](../../../scripts/research/terminal-underline/run.sh). Script này gọi `scripts/selftest/typing/run.sh` cho từng ô. Đáp án là chữ đúng theo luật Telex, không phải chữ dự đoán.
- Đối chứng là Telex của Apple trong cùng ô. Byte gửi cho shell đọc ở Ghostty, còn dữ liệu xterm.js gửi đi đọc ở trang thử.
- Các bản mã đã đọc dưới đây là bản sao tạm ngoài repo. Lynk Key không chép mã nào từ chúng (D10 (Engine tự viết)).
  - Ghostty: [`GhosttyInput.md`](GhosttyInput.md) mục "Phương pháp và bản mã đã đọc".
  - Claude.app 4.23118.1 (`com.anthropic.claudefordesktop`): lần đọc chỉ grep và cắt byte trong `ion-dist.asar` của bundle, không giải nén.
  - Chromium: nhánh main, tải ngày 10/11/2026: content/app_shim_remote_cocoa/render_widget_host_view_cocoa.mm, third_party/blink/renderer/core/editing/ime/input_method_controller.cc, third_party/blink/renderer/core/exported/web_input_method_controller_impl.cc, third_party/blink/renderer/core/editing/commands/typing_command.cc, third_party/blink/renderer/core/editing/editing_utilities.cc. Tải thêm ngày 12/11/2026 (chẩn đoán chữ dồn): third_party/blink/renderer/core/editing/plain_text_range.cc, third_party/blink/renderer/core/html/forms/text_control_element.cc, third_party/blink/renderer/core/events/input_event.cc, third_party/blink/renderer/core/editing/editor.cc, content/renderer/render_frame_impl.cc, content/browser/renderer_host/render_widget_host_view_mac.mm. https://chromium.googlesource.com/chromium/src/
  - Đọc thêm ngày 03/12/2026 (mục 2.1): Chromium nhánh main `1f0e25ec`, gồm third_party/blink/renderer/core/exported/web_input_method_controller_impl.cc, core/editing/ime/input_method_controller.cc, core/editing/editing_utilities.cc, core/editing/commands/editing_commands_utilities.cc, core/events/input_event.cc và content/app_shim_remote_cocoa/render_widget_host_view_cocoa.mm. xterm.js nhánh master `196f7bca` (27/11/2026), so với tag 5.5.0. Header SDK `IMKInputSession.h` và `TextServices.h` của macOS. Bản xterm.js của từng app đọc từ `pnpm-lock.yaml`, `yarn.lock`, `package-lock.json` của bản phát hành, từ npm và từ bản đã cài.
  - xterm.js: master, bản 6.0.0 (src/browser/input/CompositionHelper.ts, src/browser/CoreBrowserTerminal.ts); tag 5.5.0, commit 9ba6c00a195c95fcf8292a2b9084d91450e5daae, bản trang thử nạp (src/browser/Terminal.ts, src/browser/input/CompositionHelper.ts, src/common/input/Keyboard.ts). https://github.com/xtermjs/xterm.js
- Tài liệu Apple:
  - `insertText(_:replacementRange:)`: https://developer.apple.com/documentation/appkit/nstextinputclient/inserttext(_:replacementrange:)
  - `selectedRange()`: "The range of selected text or {NSNotFound, 0} if there is no selection." https://developer.apple.com/documentation/appkit/nstextinputclient/selectedrange()
  - `attributedSubstring(forProposedRange:actualRange:)`: https://developer.apple.com/documentation/appkit/nstextinputclient/attributedsubstring(forproposedrange:actualrange:)
  - `interpretKeyEvents(_:)`: https://developer.apple.com/documentation/appkit/nsresponder/interpretkeyevents(_:)
  - `NSTextInputContext.handleEvent(_:)`: "mouse or key events". https://developer.apple.com/documentation/appkit/nstextinputcontext/handleevent(_:)

## Phụ lục: khả năng nhập liệu theo app

Cột Ghostty và cột xterm.js ghi theo mã nguồn, còn kết quả đo nằm ở [`GhosttyInput.md`](GhosttyInput.md) và mục 2. Cột Terminal của Apple ghi theo số đo của Lynk Key ([`docs/internal/Compatibility.md`](../Compatibility.md)).

| Khả năng | Ghostty 1.4.0 | xterm.js trong Chromium | Terminal của Apple |
|---|---|---|---|
| Thay theo `replacementRange` | không | Không. Blink thay trong textarea ẩn, còn xterm.js gửi shell chữ mới rồi thêm phím gốc. | có, khi phím cách nhau từ 20 ms |
| Vị trí con trỏ | luôn `{0,0}` khi không bôi đen | từ bộ đệm của Chromium (textarea ẩn và phần Chromium tự đặt sau mỗi `insertText`): 0–2 | có, là ảnh chụp cũ khi phím dồn |
| Đọc chữ trước con trỏ | chỉ chữ đang bôi đen | chữ trong textarea, thường rỗng | có (D20 chạy, trừ sau ⌫) |
| ⌫ tới bộ gõ | có (`keyDown` luôn gọi `interpretKeyEvents`) | có | không |
| Phím không tới bộ gõ | Phím tắt menu của Ghostty và bấm chuột (`mouseDown` không gọi `handleEvent`). Kết luận về Lynk Key là suy luận, cần kiểm chứng. | phím có ⌘ | ⌫ |
| Marked text | Có, vẽ đè tại con trỏ. `setMarkedText` bỏ qua vùng thay. Ghostty nuốt Return, Tab, Esc sau khi chốt. | Có, qua `compositionstart/update/end`. Return sau khi chốt gửi lại sau phần chữ. | Có. Ở 0 ms, app còn vẽ marked text cũ. |
