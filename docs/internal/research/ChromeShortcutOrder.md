# Phím tắt ⌘ ở Chrome chạy sau các phím gõ tiếp

Trang này ghi cơ chế chung của nhóm lỗi phím tắt có ⌘ ở Chrome và cách Lynk Key sửa. Người đọc là người góp mã khi sửa hay đo ⌘A, ⌘Z, ⌘⇧Z ở Chrome. Số đo nằm ở [`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.2 và đoạn "Phím tắt ⌘ rồi gõ tiếp" ở đầu mục 5.

## Hiện trạng (20/12/2026)

- Chrome chỉ gửi lệnh SelectAll, Undo hay Redo cho trang khi trang đã xử lý xong phím tắt và trả phím về, còn chữ bộ gõ chèn sau phím tắt đi tới trang ngay. Khi trang bận hay phím dồn, các chữ đó tới trang trước lệnh (mục 1).
- Bộ gõ thấy mỗi sự kiện phím bổ trợ hai lần ở Chrome: lần gốc khi bàn phím gửi và bản sao khi trang trả sự kiện về. Bản sao của lần nhả ⌘ sau phím tắt tới sau lúc Chrome đã gửi lệnh cho trang (mục 1.3). VS Code và Cursor cũng gửi bản sao; Safari, WebStorm, Terminal và TextEdit thì không.
- Lynk Key giữ chữ tới bản sao đó rồi chèn tại con trỏ (mục 4, D11 ý "Bản sao phím bổ trợ"). Khi trang bận 900:1000, phần đầu từ sau ⌘A không còn mất; từ còn sai do giới hạn chậm sau vị trí neo của D11 ý "Sau phím tắt", không do thứ tự. Khi trang rảnh, ba ca phím tắt đúng 12/12 ô, và lần hỏi thừa khi nhả ⌘ còn ở 1/12 ô. ⌘Z, ⌘⇧Z rồi gõ ở 10 ms chưa tái hiện sau 4 lượt. Cả hai lỗi còn lại chỉ gặp ở điều kiện dựng ra, là mức 3 của D13 ([`Compatibility.md`](../Compatibility.md) mục 5.2, 6.11 và đầu mục 5).
- Mã đọc là Chromium nhánh main ngày 20/12/2026 (commit `aa748682`, bản 162.0.8229.0). Bản đo là Chrome 159; chỗ khác nhau giữa hai bản chưa kiểm.

## 1. Cơ chế

### 1.1 Lệnh của phím tắt chỉ gửi khi trang trả phím về

Trên macOS, Blink không gán ⌘A, ⌘Z, ⌘⇧Z. Trình duyệt gửi phím cho trang ngay, không chờ trang trả lời phím trước (`InputRouterImpl::SendKeyboardEvent`). Khi trang trả phím về là chưa xử lý, `RenderWidgetHostImpl::OnKeyboardEventAck` đưa phím cho `UnhandledKeyboardEventHandler`, rồi `-[CommandDispatcher redispatchKeyEvent:]` gửi lại sự kiện gốc bằng `[NSApp sendEvent:]`. Mục menu chạy ngay trong lời gọi đó, và `-selectAll:` gửi SelectAll cho trang. Undo và Redo đi cùng đường.

### 1.2 Thứ tự trong trang

Chữ của bộ gõ (`ImeCommitText`), phím và lệnh SelectAll, Undo, Redo đi chung một đường ống mojo; interface của lệnh gắn vào đường ống của phím để giữ thứ tự (`input_handler.mojom`). Ở trang, cả ba vào cùng hàng `MainThreadEventQueue`, và phím không bao giờ bị gộp. Vì vậy trang áp chúng đúng theo thứ tự trình duyệt gửi. Lỗi nằm ở chỗ lệnh chỉ được gửi khi trang trả phím tắt về. `insertText(_:replacementRange:)` có vùng thay gọi `ImeCommitText` ngay, trước cả phím đang xử lý. Mọi chữ bộ gõ chèn trước lúc đó tới trang trước lệnh. Phím của bàn phím U.S. cũng vậy (suy luận, chưa đo).

### 1.3 Bản sao sự kiện ⌘ mà bộ gõ thấy

Chrome gửi cả sự kiện bổ trợ cho trang như một phím (`BaseView -flagsChanged:`). Khi trang trả sự kiện đó về, `CommandDispatcher` gửi lại nó, kể cả loại `NSEventTypeFlagsChanged`. Chrome không đưa sự kiện bổ trợ cho bộ gõ ở bước nào. Bản sao tới bộ gõ trong `-[NSApplication sendEvent:]` của AppKit, trước khi cửa sổ nhận sự kiện (suy luận, chưa kiểm). Trang trả phím theo thứ tự nhận. Lệnh SelectAll gửi trong lần trả phím A, còn bản sao ⌘ nhả gửi trong lần trả ⌘ nhả, sau đó. Khi bản sao ⌘ nhả tới bộ gõ, lệnh đã ở trong hàng của trang.

Đo ngày 20/12/2026, máy M3 Max, macOS 27.3, Chrome 159, bản Debug `3b5d408` với dòng log `modifiers` cho mỗi `flagsChanged`: `select-all` hai lượt lúc trang rảnh và ba lượt khi trang bận (`--busy 900:1000`), `undo-redo` hai lượt ở 10 ms và một lượt ở 80 ± 30 ms, `select-all` một lượt ở TextEdit. Ở Chrome, mọi thay đổi ⌘ và ⇧ tới bộ gõ hai lần, bản sao theo đúng thứ tự gốc. Lúc trang rảnh, bản sao tới sau lần gốc chừng 1 ms. Khi trang bận, các bản sao tới một lượt khi trang trả phím; ở ba lượt sai ("úc mừng" hai lượt, "húc mừng" một lượt), bản sao ⌘ nhả tới sau một, hai chữ đầu, và phím ngay sau bản sao gõ đè vùng chọn. Bản sao ⌘ nhấn tới khi bàn phím không giữ ⌘ (trạng thái HID), còn lần gốc tới khi bàn phím giữ ⌘. Ở 10 ms, trạng thái HID có lúc trễ sau sự kiện gốc một phím. TextEdit đưa mỗi thay đổi một lần. Ba ô `undo-redo` đều đúng ở lượt này.

### 1.4 Vùng chọn sau ⌘A, ⌘Z, ⌘⇧Z

`selectedRange` của Chrome trả từ bộ nhớ đệm của trình duyệt. Trang báo vùng chọn mới sau khi áp SelectAll (`UpdateState::kIsSelectingRange`). Undo và Redo chạy với `UpdateState::kNone`. Khi đó `WebLocalFrameImpl::DidChangeSelection` không báo gì, cho tới khi một sự kiện nhập sau đó đổi vùng chọn. Sau ⌘Z, ⌘⇧Z, câu trả lời của Chrome có thể cũ trong thời gian không giới hạn, chứ không chỉ trong lúc trang bận. Chrome chỉ tự đoán trước vị trí ở `insertText` không có vùng thay và ở `setMarkedText`.

### 1.5 Chữ đánh dấu làm Chrome bỏ ⌘A

Khi ô có chữ đánh dấu, Chrome không gửi phím thật mà gửi phím giả `0xE5` với `skip_if_unhandled`. Phím giả không được gửi lại, nên mục menu không chạy và ⌘A mất. Vì vậy Telex của Apple, bộ gõ dùng chữ đánh dấu, ra "Hôm nay trời đẹpChúc mừng" ở ca ⌘A khi trang bận. Ô đối chứng này không cho biết bộ gõ chèn chữ ngay thì ra gì.

## 2. Log khi Lynk Key không giữ chữ

Ở lượt sai trên bản Debug `a57eddd`, chưa có cách giữ chữ (`--busy 900:1000`), bản sao ⌘ nhả tới sau ba chữ "Chu". Phím "c" kế tiếp nhận vùng chọn `0,19`, tức "Hôm nay trời đẹpChu", nên SelectAll đã áp sau ba chữ đó. Phím "c" đi thẳng và gõ đè cả vùng chọn, nên chữ ra "cs mừng". Ở lượt đúng, vùng chọn ở phím đầu sau bản sao là `0,16`, tức SelectAll đã áp trước "C".

## 3. Cách sửa đã đo và bị loại

Bản thử ở nhánh `try/chrome-cmd-copy` tách bản sao theo trạng thái ⌘ trên bàn phím và không hỏi `selectedRange` ở đó. Ở phím đầu sau bản sao, khi vùng chọn kết thúc bằng cả từ đang gõ, nó chèn cả từ cùng phím bằng `insertText` với chính vùng chọn làm vùng thay. Ngày 20/12/2026 (máy M3 Max, Chrome 159, `--busy 900:1000`), bản thử đúng 1/6 lượt, còn bản Debug `a57eddd` đúng 0/3. Cả năm lượt sai của bản thử hỏng thêm từ sau. Sau lần chèn có vùng thay, câu trả lời kế tiếp của Chrome là `0,4` (vùng chữ vừa chèn còn chọn) hay `1,0`, và bước dựng lại từ theo chữ đọc được (D11) đã tin các câu trả lời đó.

Ba cách khác đã đo ở Chrome 10 ms và bị loại:

- Nhận một đơn vị đọc được trong loạt phím dồn sau ⌘Z, ⌘⇧Z vẫn sai `undo-redo` 6/6 lượt bản Release và bản Debug, vì chữ đọc được không có dấu cách như cách đó giả định.
- Cho phím vào một mình khi vị trí neo chưa được chữ đọc xác nhận làm hỏng ca đúng trong test offline: sau ⌘S hay Esc mà app chậm một, hai phím, "ddi hocj" ra "ddi hoc".
- Bỏ qua sự kiện bổ trợ theo mốc thời gian không tách được bản sao, vì bản sao mang mốc thời gian mới hơn mọi sự kiện trước nó; bản thử đó vẫn hỏi thừa khi nhả ⌘ 6 lần ở 5/9 ô.

## 4. Giữ chữ tới bản sao

`ModifierCopies` tách bản sao khỏi thay đổi của bàn phím. Bản sao lặp lại mã phím và phím bổ trợ của một thay đổi bàn phím chưa có bản sao, trong ba giây. Phím bổ trợ so cả bit phân biệt phím trái với phím phải; chỉ tám phím ⌘, ⇧, ⌥, ⌃ được xét, Caps Lock và Fn luôn là của bàn phím. Bản sao của Chrome có giữ bit trái phải không thì chưa đo; nếu không, không bản sao nào khớp và Lynk Key không giữ chữ (dòng `modifiers` ghi cờ thô ở trường `flags`). Bản sao khớp thay đổi gốc cũ nhất có cùng mã phím và phím bổ trợ; các thay đổi gốc đứng trước nó coi như mất bản sao, nên một bản sao mất không làm lệch các bản sao sau. Trước khi client gửi bản sao nào, chỉ hai loại được tính, vì bàn phím không gửi được chúng:

- Bản sao không đổi trạng thái và lặp lại đúng thay đổi mới nhất của bàn phím, như bản sao lúc trang rảnh. Nhả một ⇧ khi ⇧ kia còn giữ không đổi trạng thái nhưng lặp lại một thay đổi cũ hơn, nên không tính.
- Bản sao mà chính phím bổ trợ của nó trái trạng thái HID, tới sau thay đổi bàn phím gần nhất ít nhất 150 ms, như bản sao ⇧ của chữ hoa khi trang bận (522 đến 617 ms trong ba lượt). Trong log của lượt chạy, sự kiện ⌘ thật trái trạng thái HID tới 7 đến 9 ms sau thay đổi bàn phím trước nó. Lần nhả ⇧ thật trái trạng thái HID ở bit ⌘ (bộ gõ xử lý nó khi ⌘ đã nhả) tới 50 đến 59 ms sau, và khoảng đó dài thêm khi giữ ⌘⇧ lâu; vì vậy chỉ bit của chính phím được xét. Trạng thái ⇧ của bàn phím không có trong log và được suy ra.

Với các chuỗi đó, Thay đổi trái trạng thái HID chỉ là bản sao khi trạng thái HID là một trong bốn trạng thái bàn phím gần nhất bộ gõ đã thấy. Khi trang bận, bộ gõ có lúc xử lý lần nhấn ⌘ của ⌘⇧Z lúc bàn phím đã giữ cả ⇧, một trạng thái bộ gõ chưa thấy; không có luật này, lần nhấn đó bị tính là bản sao, bản sao thật về sau lệch đi và lần chờ hết hạn (lượt ngày 20/12/2026, `undo-redo` khi trang bận 900:1000, 3/3 lượt). TextEdit đưa mỗi thay đổi một lần nên không thành client gửi bản sao, kể cả khi trạng thái HID trễ (`ModifierCopiesTests`). Trạng thái HID trễ hơn 150 ms sau thay đổi trước thì vẫn bị tính là bản sao; điều đó chưa gặp trong log. Học nhầm chỉ làm chữ sau một phím tắt chậm tới hạn chờ một lần, vì sau lần chờ hết hạn Lynk Key cần bản sao của một thay đổi ⌘ mới giữ lại. Ở client đã gửi bản sao, mọi thay đổi khớp một thay đổi gốc và trái trạng thái HID là bản sao.

Ở client đó, sau một phím có ⌘ tới bộ gõ, Lynk Key nhận các phím ký tự mà không chèn. Khi bản sao của lần nhả ⌘ đầu tiên sau phím tắt tới, Lynk Key đưa các phím đó qua engine và chèn chữ ra được tại con trỏ (`NSNotFound`) trong một lần `insertText`. Theo mục 1.2, chữ đó tới trang sau SelectAll, Undo hay Redo. Bản sao của thay đổi gõ trước phím tắt (⇧ của chữ hoa) không kết thúc lần giữ. Phím khác ký tự, cú bấm, lần huỷ kích hoạt và mọi lần kết thúc từ khác chèn chữ đang giữ trước; đổi client thì bỏ chữ đang giữ. Chữ đang giữ đi qua engine như từ mới, không qua lần đọc của D20, vì lúc thôi giữ câu trả lời của Chrome có thể còn là trạng thái trước lệnh. Với ⌘Z, ⌘⇧Z thì chắc chắn (mục 1.4: không báo vùng chọn mới). Với ⌘A là suy luận: lúc bản sao tới, SelectAll còn xếp sau lần nhả ⌘ trong hàng của trang (mục 1.2), nhưng ở mục 2 câu trả lời ở phím đầu sau bản sao đã có vùng chọn mới. Nếu đọc khi đó còn cũ thì "⌘A sao" thêm dấu sắc vào từ trước. Đổi lại, phím dấu cho từ trước ngay sau ⌘S hay ⌘C ra chữ thường khi chữ bị giữ. Bản sao không tới sau `ModifierCopies.shortcutWait` thì Lynk Key chèn chữ đang giữ và chỉ giữ lại sau khi client gửi bản sao của một thay đổi ⌘; trang nuốt sự kiện ⌘ vì vậy chỉ chậm một lần. Ở trang rảnh, bản sao tới trước phím kế tiếp nên không phím nào phải giữ. Ở trang bận, trang không vẽ gì cho tới lúc trả phím tắt. Cách này không theo tên app (D5).

Bản sao không tới `UnseenShortcut`. Lần hỏi thừa khi nhả ⌘ ở Chrome còn ở 1/12 ô khi trang rảnh, sau phím tắt mà bộ gõ đã thấy ([`Compatibility.md`](../Compatibility.md) đầu mục 5).

## 5. Cần đo

- Bản sao của sự kiện từ bàn phím thật có giữ bit trái phải của cờ không (trường `flags`). Phím gửi giả của lượt gõ thử không có bit đó, nên lượt đo không trả lời được.
- Câu trả lời của Chrome ngay lúc bản sao ⌘ nhả sau ⌘A tới đã có vùng chọn mới chưa, để biết lần đọc của D20 có dùng được cho chữ đang giữ không.
- Cách giữ chữ ở ô chỉ giữ từ trước con trỏ của Cursor: Cursor gửi bản sao như Chrome (đo 20/12/2026), nhưng ô đó chưa có ca phím tắt nào.
- Bàn phím U.S. ở ca ⌘A khi trang bận, để biết chữ gõ thẳng có mất phần đầu như mục 1.2 suy ra không.
