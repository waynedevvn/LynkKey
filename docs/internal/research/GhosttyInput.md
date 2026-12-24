# Ghostty nhận chữ của bộ gõ thế nào

Trang này gom mọi điều Lynk Key biết về Ghostty: Ghostty làm gì với từng lời gọi của bộ gõ, Lynk Key và các bộ gõ khác gõ ra sao trong đó, lỗi phía Ghostty và các hướng để Ghostty gõ đúng. Phần cơ chế đọc từ mã nguồn Ghostty. Phần kết quả đo bằng lượt gõ thử, có Telex của Apple làm đối chứng. Quyết định rút ra là D43 (Ô bỏ qua vùng thay chữ). Trang này không chép lại quyết định đó. Người góp mã đọc trang này khi sửa việc gõ trong Ghostty hay khi xét lại D43.

## Hiện trạng (20/12/2026)

- **Thay tại chỗ không làm được trong Ghostty.** Ghostty bỏ qua vùng thay, luôn báo con trỏ ở vị trí 0 và không trả lại chữ đã gõ (mục 1). Lynk Key không xử lý riêng Ghostty (D43), nên khi thay tại chỗ, chữ ra sai từ phím đầu (mục 2).
- **Gạch chân gõ đúng ngay từ từ đầu**, kể cả trong shell thật dùng hằng ngày. Ghostty mang nhãn "Đề xuất" (D13). Người dùng tự bật gạch chân cho app này. Lynk Key không bật gạch chân mặc định cho Ghostty (mục 5, hướng 2 đã loại).
- **Gạch chân còn một lỗi của Ghostty.** Ghostty nuốt phím Return nhấn ngay sau từ đang gạch chân, với cả Lynk Key lẫn Telex của Apple. Nếu Ghostty merge PR #15232 thì PR đó sẽ sửa lỗi này (mục 4).
- **Muốn gõ đúng khi thay tại chỗ thì phải mở lại D43.** Qua InputMethodKit chỉ còn cách gửi ký tự xoá để shell tự xoá chữ cũ (mục 5).
- **Mã đã đọc là Ghostty 1.4.0**, bản phát hành mới nhất. Phần nhập liệu không đổi ở `main` 69722b9 ngày 01/12/2026.

## 1. Ghostty làm gì với lời gọi của bộ gõ

Các ý dưới đây đọc từ mã Ghostty (`SurfaceView_AppKit.swift`, `String+Extension.swift`, `src/input/key_encode.zig`).

- **`insertText(_:replacementRange:)`** bỏ qua tham số vùng thay và gửi chuỗi xuống pty như phím gõ. Trong lúc xử lý phím, Ghostty gom chữ lại. Ngoài lúc đó, chữ đi qua `committedTextAction`.
- **`selectedRange`** trả `{0,0}` khi không bôi đen và trả vùng bôi đen trên màn hình khi có bôi đen. Apple quy định `{NSNotFound, 0}` khi không có vùng chọn.
- **`attributedSubstring`** trả chữ đang bôi đen bất kể vùng hỏi và không trả gì khi không bôi đen. Vì vậy D20 (Thêm dấu cho từ đã gõ) không chạy được trong Ghostty ở mọi chế độ.
- **Ghostty bỏ chữ bắt đầu bằng ký tự điều khiển nếu chữ đó tới trong lúc nó xử lý phím.** Ký tự điều khiển ở đây là mã dưới 0x20 hoặc DEL (`String.keyEventText`). Chữ đưa sau khi Ghostty xử lý xong phím thì đi qua `committedTextAction` và giữ nguyên DEL.
- **Ghostty tự vẽ chữ gạch chân.** Ghostty vẽ chữ đang soạn đè tại con trỏ, có gạch chân, bất kể thuộc tính bộ gõ gửi. `setMarkedText` cũng bỏ qua vùng thay.
- **Ghostty nuốt phần lớn phím đi sau khi bộ gõ chốt chữ gạch chân.** Khi bộ gõ chốt chữ rồi để phím đi tiếp, AppKit gọi `doCommand(by:)`, còn Ghostty bỏ qua lệnh đó. Ghostty chỉ gửi lại ↑ ↓ → (và ← có phím bổ trợ). Return, Tab, Esc, ← thường và ⌃C bị nuốt (`shouldReplayCommittedPreeditKey`).
- **Chữ chốt kèm `\r` đi nguyên xuống pty.** Ca này xảy ra khi đang có chữ gạch chân, còn bộ gõ đưa chữ chốt kèm `\r` trong một `insertText` lúc Ghostty xử lý Return rồi báo đã xử lý phím. Nhánh chốt chữ gạch chân chỉ bỏ chuỗi gồm đúng một ký tự điều khiển (`shouldSuppressComposingControlInput`), nên `\r` đưa riêng thì bị bỏ. Ý này chỉ đọc từ mã, chưa đo.
- **⌫ tới bộ gõ, còn phím tắt menu và bấm chuột thì không.** `keyDown` luôn gọi `interpretKeyEvents`, nên ⌫ tới bộ gõ. Phím tắt menu của Ghostty không tới bộ gõ. Bấm chuột cũng không tới, vì `mouseDown` không gọi `handleEvent`. Với Lynk Key, ý về bấm chuột là suy luận, chưa kiểm chứng. Lynk Key nhận ra cả hai qua bộ đếm của macOS (D43, `UnseenInput`).
- **Vùng bôi đen chỉ ảnh hưởng phím đầu.** Ghostty mặc định bỏ bôi đen khi gõ (`selection-clear-on-typing`), nên theo mã, vùng bôi đen bằng chuột chỉ ảnh hưởng phím đầu.

## 2. Lynk Key trong Ghostty

### Thay tại chỗ

Lynk Key không nhận ra riêng ô này (D43), nên thấy vị trí 0 khác vị trí nó tự theo dõi (`CursorTracker`). Ở vài chữ đầu, Lynk Key coi app là chậm (D11 (Kiểm tra ngữ cảnh), ý "App trả lời chậm", nhánh `lateGuess`) và thay có vùng thay, nên phần thay bị nối thêm. Ở từ dài hơn, `plan` báo `.mismatch`. Khi đó phím đi thẳng như chữ gốc.

Chữ ra sai từ phím đầu, ví dụ `toois` ra "toôis" và `dd` ra "dđ". Kiểu chữ sai đi theo nhịp gõ thật. Ở nhịp nhanh, phần thay bị nối thêm ("toôi yeêu"). Ở nhịp chậm hơn, chữ ra nguyên phím ("carr tooi yeeu"). Số đo theo nhịp và cách gửi phím nằm ở [`Compatibility.md`](../Compatibility.md) mục 5.6.

### Gạch chân

Gạch chân ra đúng ngay từ từ đầu, ở dấu nhắc zsh, trong vim và trong shell thật có oh-my-zsh, powerlevel10k và zsh-autosuggestions. Gạch chân không thuộc tính gạch không giúp gì, vì Ghostty tự vẽ gạch chân cho chữ đang soạn.

Ghostty nuốt phím Return nhấn ngay sau từ đang gạch chân (mục 1). Với `toois vieetj↩`, Ghostty không gửi Return xuống shell và byte gửi đi không có `<0d>`. Return gõ sau dấu cách thì tới shell, vì dấu cách đã chốt từ. Telex của Apple cũng mắc lỗi này.

### Gửi ký tự xoá (đã loại)

Cách này gửi DEL (U+007F) cho từng chữ cần xoá rồi tới chữ mới, trong một `insertText` tại con trỏ. Chương trình trong terminal xoá rồi in lại. Theo mục 1, DEL phải đưa sau khi Ghostty xử lý xong phím. Gửi trong lúc xử lý phím thì mọi lần thay có DEL đều mất.

Khi Lynk Key đã biết ô là Ghostty, cách gửi sau phím ra đúng, cả ở 30 ms lẫn trong vim. Lynk Key nhận ra ô theo hành vi và cần vài phím mới nhận ra, nên một, hai từ đầu sau mỗi lần chuyển vào Ghostty vẫn sai. Lệnh thật thường ngắn, nên trong shell dùng hằng ngày, chữ gần như luôn sai. Cách này còn những chỗ sai sau:

- Return hay Tab kết thúc một từ cần khôi phục (D4) đi trước phần sửa, nên từ giữ như đang hiện.
- vim ở chế độ lệnh và less nhận DEL như phím thường.

Lynk Key không dùng cách này (D43). Mã của cách này còn trong git ở commit d916a0d.

## 3. Bộ gõ khác trong Ghostty

- **Telex của Apple** dùng chữ gạch chân và ra đúng, trừ lỗi nuốt Return (mục 1). Một PR mà Ghostty không merge tả rằng trong Ghostty, bộ gõ đó giữ từ gạch chân tới ký tự ngắt từ: https://github.com/ghostty-org/ghostty/pull/12976
- **VieLotus** nhận ra Ghostty theo bundle ID. Tuỳ chọn "Terminal Direct" của VieLotus mặc định bật và gửi DEL trong lúc xử lý phím. Theo mục 1, Ghostty bỏ chữ đó, nên VieLotus với cài đặt mặc định mất gần như mọi lần thêm dấu trong Ghostty. Ý này là suy luận, chưa đo. Mã VieLotus ghi ở [`TerminalAndUnderline.md`](TerminalAndUnderline.md) mục 4.
- Ghostty có lỗi ⌫ riêng với IME: https://github.com/ghostty-org/ghostty/issues/7225

## 4. Bản sửa phía Ghostty

Tình trạng dưới đây kiểm ngày 02/12/2026.

- **PR #15232** của một người bảo trì Ghostty viết lại phần IME. PR mở ngày 14/11/2026, đang chờ PR #15204 và chưa ai duyệt. Trong PR, `keyDown` làm theo `NSTextView`: có `doCommand` thì gửi phím đi tiếp. PR cũng bỏ `shouldReplayCommittedPreeditKey`. Theo mã của PR và lượt thử với IME tiếng Hàn ghi trong PR, Return sau chữ gạch chân sẽ tới shell. PR không đổi `insertText`, `selectedRange` hay `attributedSubstring`, nên không giúp thay tại chỗ. https://github.com/ghostty-org/ghostty/pull/15232
- **PR #15048 và #14272** tả đúng lỗi nuốt Return với IME tiếng Hàn và đều đã đóng mà không merge. #14272 đóng tự động vì Ghostty chưa duyệt cho tác giả mở PR (vouch). Tác giả của #15048 tự đóng PR vì người bảo trì nói trên đang làm lại toàn bộ phần IME.
- **Người mới muốn góp mã phải xin vouch qua discussion trước khi mở PR.** PR của người chưa được duyệt bị đóng tự động.
- Không có issue, PR hay discussion nào của Ghostty về `replacementRange`, `selectedRange` hay IME tiếng Việt trên macOS (tìm ngày 10/11/2026 và 02/12/2026).

## 5. Các hướng để Ghostty gõ đúng (xét ngày 02/12/2026)

Ghostty không làm theo vùng thay và không báo vị trí con trỏ (mục 1). Vì vậy qua InputMethodKit chỉ còn một cách thay tại chỗ: gửi ký tự xoá để chương trình trong terminal tự xoá chữ cũ. Bảng dưới so các hướng với quyết định hiện hành. Chưa hướng nào làm đổi D43.

| Hướng | Quyết định bị chạm | Chi phí | Chỗ còn sai | Bằng chứng |
|---|---|---|---|---|
| 1. Giữ D43, người dùng tự bật gạch chân | Không | Không có | Chưa bật thì chữ sai từ phím đầu. Đã bật thì Return ngay sau từ đang gạch chân bị nuốt, tới khi Ghostty sửa (mục 4). | Gạch chân đúng trong zsh, vim và shell thật (mục 2). |
| 2. Gạch chân mặc định cho Ghostty | D13 (mặc định mọi app không gạch chân) | Nhỏ. Mặc định nằm trong mã dùng chung với bộ gõ để có hiệu lực ngay sau khi cập nhật. Quy tắc người dùng đã đặt thắng mặc định. Trang "Ứng dụng" và artboard của trang đó phải sửa theo. | Như hướng 1 khi đã bật. | Như hướng 1. |
| 3. Nhận Ghostty theo bundle ID, gửi ký tự xoá từ phím đầu | D43, D5 và mục "Đã cân nhắc và loại bỏ" | Lớn, vì phải dựng lại đường gửi sau phím (mã cũ ở commit d916a0d). | Return hay Tab kết thúc một từ cần khôi phục (D4) giữ từ như đang hiện. vim ở chế độ lệnh và less nhận DEL như phím thường. D20 không chạy. Hướng này dựa vào cách Ghostty xử lý phím, mà PR #15232 đang viết lại phần đó. | Gửi sau phím đúng khi đã nhận ra ô (mục 2). Dùng bundle ID thì bỏ được khâu nhận ra, nhưng chưa đo. |
| 4. Góp bản sửa để Ghostty làm theo vùng thay | Không | Lớn. Ghostty phải tự theo dõi chữ bộ gõ đã gửi xuống shell. | Không có số đo. | Một người bảo trì Ghostty đang làm lại phần IME. PR IME độc lập #15048 đã không được nhận. Chưa ai bàn về vùng thay (mục 4). |
| 5. Thử PR #15232 rồi báo kết quả cho Ghostty | Không | Nhỏ. | Hướng này chỉ sửa Return, không sửa thay tại chỗ. | Chưa thử. |
| 6. Ở chế độ gạch chân, gửi chữ chốt kèm `\r` trong một `insertText` | D5, nếu chỉ áp cho Ghostty | Nhỏ. | Áp cho mọi app thì ô chat xuống dòng thay vì gửi tin, nên hướng này chỉ dùng riêng cho Ghostty được. PR #15232 làm hướng này thừa. | Hướng này suy từ mã (mục 1), chưa đo. |

Lynk Key theo hướng 1. Hướng 2 đã loại, vì mặc định theo bundle ID là mã Lynk Key phải giữ cho một app mà nhiều người dùng không cài ([`Decisions.md`](../../Decisions.md) mục "Đã cân nhắc và loại bỏ").

Hướng 3 khác cách gửi ký tự xoá ở mục 2 chỉ ở chỗ bỏ khâu nhận ra ô, nên nó chỉ sửa được lỗi sai một, hai từ đầu. Các chỗ sai còn lại của cách đó vẫn giữ. Đường xử lý phím cũng thêm một nhánh riêng cho terminal.

## Giới hạn

- Số đo của mục 2 lấy trên một máy, phần lớn mỗi ô một lượt. Phạm vi từng lượt ghi cạnh số ở [`Compatibility.md`](../Compatibility.md) mục 5.6.
- Chưa đo Ghostty khi còn vùng bôi đen bằng chuột.
- Chưa đo Claude Code chạy trong Ghostty. Lượt gõ thử chỉ đo ở dấu nhắc zsh và trong vim.
- Chưa đo chữ chốt kèm `\r` (mục 1).
- Chưa đo cách gửi ký tự xoá theo bundle ID từ phím đầu.

## Phương pháp và bản mã đã đọc

- **Lượt gõ thử** dùng [`scripts/research/terminal-underline/run.sh`](../../../scripts/research/terminal-underline/run.sh) cho các ô Ghostty, [`scripts/research/terminal-underline/real-shell.sh`](../../../scripts/research/terminal-underline/real-shell.sh) cho shell thật và `scripts/selftest/typing/run.sh --apps ghostty,ghosttyvim`. Đáp án là chữ đúng theo luật Telex. Đối chứng là Telex của Apple trong cùng ô. Byte gửi cho shell đọc ở Ghostty.
- **Mã Ghostty** đọc trên một bản sao tạm ngoài repo của https://github.com/ghostty-org/ghostty. Lynk Key không chép mã nào từ đó (D10 (Engine tự viết)). Các bản đã đọc gồm:
  - Nhánh `main`, commit de70b9f476c39ce3f5b293ecba813b674f037a80 (10/11/2026), đã so với tag v1.4.0. Ở hai bản này, `SurfaceView_AppKit.swift` (vùng IME) và `src/input/key_encode.zig` giống hệt.
  - Nhánh `main`, commit 69722b9e8db99056eb19cbd707b8b0ca73ce834d (01/12/2026), so với de70b9f. Các file có `insertText`, `setMarkedText`, `selectedRange`, `attributedSubstring`, `keyEventText` và `committedTextAction` vẫn là cùng một tập. `key_encode.zig`, `String+Extension.swift`, `Ghostty.Input.swift` và `embedded.zig` không đổi. `SurfaceView_AppKit.swift` chỉ có commit 4edde79, về chuột khi chuyển ô chia.
  - PR #15232 ở head 65347e1.
- **Tài liệu Apple** đã đọc ghi ở [`TerminalAndUnderline.md`](TerminalAndUnderline.md) mục "Phương pháp và bản mã đã đọc".
