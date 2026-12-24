# Sửa chữ mà bộ gõ không thấy và phép chứng minh app chậm

Trang này phân tích vì sao Lynk Key đưa chữ đã xoá trở lại trong Terminal của macOS. Trang đo xem phím nào sửa dòng lệnh mà không đi qua bộ gõ và thử các tín hiệu có thể tách "app chậm" với "chữ đã bị sửa". Trang cũng ghi số đo của một luật thêm cho D11 (Kiểm tra ngữ cảnh) mà Lynk Key không dùng. D11 giữ nguyên. Người góp mã đọc trang này trước khi sửa phép chứng minh app chậm (`CursorTracker.prove`) hay đo một app có phím tự xử lý. Cơ chế của phép chứng minh nằm ở [`docs/internal/Architecture.md`](../Architecture.md) mục "App trả lời chậm". Số đo theo app nằm ở [`docs/internal/Compatibility.md`](../Compatibility.md) mục 5.5, 6.2 và 6.5.

## Hiện trạng (20/12/2026)

- **D11 giữ nguyên.** Chữ đã xoá hiện lại trong Terminal là hệ quả đã chấp nhận của D11, ý "App trả lời chậm". Luật ở mục 3 nằm trong mục "Đã cân nhắc và loại bỏ" của [`docs/Decisions.md`](../../Decisions.md), vì luật đó làm Firefox gõ sai khi trang bận.
- **Gốc của lỗi.** Theo phép chứng minh app chậm của D11, nếu chữ app trả trùng một trạng thái cũ trong các thao tác Lynk Key vừa gửi thì đó là bằng chứng app chưa áp các thao tác đó. Tiền đề của phép chứng minh có hai vế. Vế thứ nhất là app áp các thao tác theo đúng thứ tự Lynk Key gửi (D11, đoạn "Vì sao"). Vế thứ hai là app không tự đổi chữ theo phím mà bộ gõ không thấy. Terminal 2.15 không giữ vế thứ hai, vì app này tự xử lý mọi phím không phải ký tự mà không đưa cho bộ gõ (mục 1). Một ⌫, ⌃W, ⌃U hay ← mà Lynk Key không thấy để lại chữ trước con trỏ đúng bằng một trạng thái cũ, nên phép chứng minh qua và Lynk Key thay ở vị trí nó tự theo dõi. Đó là cách chữ đã xoá hiện lại.
- **Phím không tới bộ gõ trong Terminal.** Lượt đo ⌫, ⌃W, ⌃U, ←, →, ↑ và ⇥ ở 120 ms cho thấy không phím nào tới bộ gõ. Bốn phím đầu làm phép chứng minh của Lynk Key sai. Ba phím ⌫, ⌃W, ⌃U làm chữ ra sai ("hâ" thay cho "h", "chào ânh" thay cho "chào anh", "nh" thay cho "anh"), còn ← vẫn cho chữ đúng nhờ cách Terminal áp vùng thay. Ba phím sau không làm sai, vì chữ chúng để lại không trùng trạng thái cũ nào (mục 1).
- **Phím tắt ⌘ mà bộ gõ không thấy có một tín hiệu riêng.** App AppKit chạy phím tắt của menu (⌘A ở TextEdit và Notes) mà không đưa phím đó cho bộ gõ. Bộ gõ nhận thêm `flagsChanged`, nên thấy ⌘ nhả ra mà không phím nào tới giữa chừng. Khi đó Lynk Key hỏi vị trí một lần và reset nếu vị trí đã đổi (D11, ý "Sau phím tắt"). Tín hiệu này không giúp ở Terminal, nơi ⌫, ⌃W, ⌃U không kèm ⌘.
- **Không tín hiệu nào trong một phím tách được hai trường hợp.** Hỏi lại `selectedRange` trong lúc `handle` chạy không thấy câu trả lời đổi ở Terminal (cả khi Terminal chậm thật), Chrome lẫn Firefox. Hình dạng chữ cũng không tách được: Firefox khi trang bận trả đúng dạng chữ mà ⌫ không thấy để lại ở 17/19 phím chậm thật và ở 26/27 khi đo lại (mục 3.3). Bộ đếm phím của hệ thống đọc được nhưng cập nhật trễ, còn sự kiện nhả phím không tới bộ gõ (mục 2).
- **Luật đã đo cho D11** (mục 3) như sau. Ở nhịp người, chữ trước câu trả lời mà là phần đầu của chữ Lynk Key đã gõ chỉ chứng minh app chậm khi client đã đưa cho bộ gõ một ⌫ hay một phím di chuyển trong lần kích hoạt đó. Terminal không bao giờ đưa các phím ấy, nên câu trả lời của nó đứng và Lynk Key dựng lại từ chữ thật.
- **Luật đo bằng một bản Debug tạm và không dùng được** (mục 3.3). Bốn ô Terminal đúng 12/12. Trong bốn trình duyệt đã đo (Firefox, Chrome, Edge, Safari), luật chỉ làm Firefox sai. Ca sai là trang bận, nhịp người, trước ⌫ đầu tiên của lần kích hoạt: có luật thì sai 5/5 lượt, còn D11 hiện tại đúng 6/6. Firefox cũng có lúc trả lời chậm theo dạng phần đầu khi trang rảnh (3 phím trong 1/9 lượt). Sau một ⌫, Firefox có luật đúng 6/6. Chrome và Edge trả dạng (b), còn Safari không trả lời chậm ở phím nào. Vì vậy ở ba trình duyệt này, luật không từ chối phép chứng minh nào.

## 1. Phím sửa dòng lệnh mà không tới bộ gõ

Đo ngày 03/12/2026, 14:03–14:21, máy M1 Pro, macOS 27.2.1, Terminal 2.15, nhịp 120 ms, gửi bằng CGEvent. Bản Debug của cây làm việc trên `099439a` có thêm đầu dò tạm (mục 2), không commit. Cửa sổ Terminal chạy zsh không plugin, có một dòng lịch sử và một tệp cho ⇥ (`scripts/research/terminal-unseen-keys/zshrc`). Mỗi ô chạy một lượt, riêng ô ⌫ chạy ba lượt với Lynk Key. Telex của Apple làm đối chứng.

Khi một phím tới bộ gõ, bản Debug ghi một dòng `perf` cho phím đó (`pass`, `reset`…). Ở mỗi ô dưới đây, log thiếu đúng một dòng. Dòng thiếu là của phím đang đo.

| Ô | Phím | Shell làm gì | Đáp án | Lynk Key | Telex của Apple | Phím tới bộ gõ |
|---|---|---|---|---|---|---|
| `bksp` | `ha⌫as⌫as⌫as⌫` | ⌫ xoá chữ trước con trỏ | h | hâ (3/3) | h | không |
| `ctrlw` | `chaof a␗anh` (␗ là ⌃W) | xoá từ "a" | chào anh | chào ânh | chào anh | không |
| `ctrlu` | `ba␕anh` (␕ là ⌃U) | xoá cả dòng | anh | nh | anh | không |
| `left` | `chao←f` | dời con trỏ về trước "o" | chào | chào | chafo | không |
| `right` | `chaof→ anh` | không đổi (cuối dòng) | chào anh | chào anh | chào anh | không |
| `up` | `xin↑ nhes` | thay dòng bằng "echo xin chào" | echo xin chào nhé | đúng | đúng | không |
| `tab` | `cat ha⇥` | điền "hanoi.txt " | cat hanoi.txt | đúng | đúng | không |

- Ở bốn ô `bksp`, `ctrlw`, `ctrlu`, `left`, phím kế tiếp có thay chữ. Phép chứng minh app chậm qua (kind `late`). Cả năm lần chứng minh (hai ở `bksp`, mỗi ô kia một) đều ở dạng (a). Ở cả năm lần, chữ app trả là phần đầu của chữ Lynk Key đã gõ, phím không thuộc loạt phím dồn và app thiếu 1–2 thao tác. Ở `bksp`, chữ trước câu trả lời ở phím a sau ⌫ thứ hai khớp trạng thái cách 3 thao tác, quá `humanPaceEdits`. Vì vậy phép chứng minh không qua. Lynk Key dựng lại từ chữ thật (`resync_pass`) và ra đúng. Đây là đường mà luật ở mục 3 đưa ba ô kia vào (mục 3.3 đo được đúng 12/12).
- Ở `left`, Lynk Key thay vùng (167, 2), gồm cả chữ "o" nằm sau con trỏ của Terminal. Terminal áp vùng thay theo chữ nó giữ, nên chữ ra đúng. Phép chứng minh vẫn sai về vị trí con trỏ, chỉ là vùng thay tình cờ khớp.
- Ở `up` và `tab`, chữ sau phím không trùng trạng thái cũ nào. Ở `up`, câu trả lời đi trước vị trí Lynk Key theo dõi 10 đơn vị, nên Lynk Key tin câu trả lời và ra đúng.
- Telex của Apple không có D20 (Thêm dấu cho từ đã gõ), nên "chafo" ở ô `left` là chữ của chính nó.
- Ba trường hợp chưa đo. ⌘V (dán) chưa đo vì script không đặt clipboard cho Terminal. Return chưa đo vì script không bao giờ nhấn Return trong Terminal. zsh-autosuggestions chưa đo vì máy đo không cài. Phím nhận một gợi ý của zsh-autosuggestions là →, mà → không tới bộ gõ. Chữ thêm vào khi đó không trùng trạng thái cũ, như ô `tab`.

Lệnh đo là `scripts/research/terminal-unseen-keys/run.sh (--all | --cases ID,ID) [--runs N]`. Lệnh cần bản Debug (`scripts/dev/install-app.sh --debug`).

## 2. Tín hiệu đã thử

Một bản Debug tạm thêm ba đầu dò. Các đầu dò đã gỡ sau lượt đo. Đầu dò thứ nhất hỏi lại `selectedRange` mỗi 2 ms, tối đa 20 ms, ngay sau lần đọc của phép chứng minh. Đầu dò thứ hai ghi dạng của phép chứng minh và ghi chữ app trả có là phần đầu của chữ Lynk Key đã gõ hay không. Đầu dò thứ ba ghi bộ đếm phím của hệ thống và mọi sự kiện nhả phím (keyUp) tới bộ gõ. Lượt đo chạy cùng ngày, cùng máy và cùng bản Terminal như mục 1. Chrome 158.0.8127.107 và Firefox 161.0 chạy với trang bận `--busy 300:1000`, câu `std`, 120 ms, ba lượt mỗi app.

| Tín hiệu | Terminal, sửa chữ không thấy | Terminal chậm thật (`std`, 10 ms, 2 lượt) | Chrome trang bận | Firefox trang bận |
|---|---|---|---|---|
| Câu trả lời đổi khi hỏi lại trong 20 ms | 0/12 | 0/53 (33 lần app thật sự chậm 1–10 thao tác) | 0/3 | 0/19 |
| Dạng chứng minh | (a), phần đầu: 5/5 | không ghi | (b): 3/3 | (a), phần đầu: 17/19; (a) thiếu một phép thay: 2/19 |
| D11 hiện tại | sai | sai 2/2 lượt, giới hạn đã biết (mục 5.5 của `Compatibility.md`) | đúng 3/3 | đúng 3/3 |

- **Hỏi lại.** Ở cả bốn trường hợp, câu trả lời đứng yên trong lúc bộ gõ còn chặn phím. Khi phím dồn, VS Code và Terminal cũng vậy: hỏi lại 10 lần cách 2 ms, câu trả lời vẫn y nguyên (đo ngày 29/10/2026). Terminal chậm thật cũng không cập nhật trong lúc `handle` chạy, nên chờ không phân biệt được hai trường hợp.
- **Hình dạng chữ.** Firefox khi trang bận thiếu những ký tự Lynk Key vừa chèn tại con trỏ. Chữ Firefox trả là phần đầu của chữ Lynk Key đã gõ, y như sau một ⌫ không thấy. Chrome thì ghi ngay ký tự chèn tại con trỏ vào bộ đệm (dạng b), nên chữ nó trả không phải phần đầu. Một luật chỉ dựa vào hình dạng sẽ làm sai 17/19 phím chậm thật ở Firefox.
- **Bộ đếm phím** (`CGEventSource.counterForEventType(.hidSystemState, .keyDown)`). Bộ gõ chạy sandbox đọc được bộ đếm này mà không cần quyền nào. Tổng số phím từ h tới s cuối của ô `bksp` khớp (10). Tuy vậy, giá trị đọc ở từng phím cập nhật theo cụm 2–4 phím. Ở phím a có phép chứng minh sai lần thứ hai, bộ đếm chưa có ⌫ vừa nhấn (bằng giá trị ở phím trước). Bộ đếm còn đếm phím của mọi app, nên không dùng được ở từng phím. Sau một lần ngừng gõ thì dùng được: Lynk Key so nó trong terminal (`UnseenInput`, D43), với `.combinedSessionState`. Giờ của sự kiện cuối theo `secondsSinceLastEventType` lệch dưới 0,01 mili giây so với `NSEvent.timestamp` (2 lần bấm chuột, đo ngày 24/12/2026, máy macOS 26.5).
- **Sự kiện nhả phím.** Khi `recognizedEvents` có thêm keyUp, không keyUp nào tới bộ gõ, ở Terminal (ba ô) lẫn ở Firefox (`hoaf⌫f `). Bộ gõ vì thế không biết có phím nào nhấn mà nó không nhận.
- **Thời gian.** Khi ⌫ không thấy chen vào, thao tác mà Lynk Key cho là app thiếu đã gửi từ hai nhịp phím trước. Trang bận có thể giữ app chậm lâu hơn thế (300 ms trong phép đo, lâu hơn khi trang thật treo). Hai khoảng thời gian chồng nhau, nên không có ngưỡng nào tách được.
- **Sau phím.** Ở Terminal, sau lần thay sai, chữ của app và chữ Lynk Key theo dõi lại khớp nhau ("hâ" ở vị trí 167), nên phím sau cũng không cho biết phép chứng minh đã sai.

Kết luận: trong một phím, câu trả lời của app chậm và câu trả lời sau một phím sửa chữ mà bộ gõ không thấy giống nhau ở vị trí, chữ và lần hỏi lại. Thông tin để tách chúng chỉ có qua nhiều phím: client có đưa ⌫ và phím di chuyển cho bộ gõ hay không. Phép chứng minh chỉ đúng ở client có đưa các phím ấy.

## 3. Luật đã loại cho D11

**Luật thêm vào ý "App trả lời chậm":** ở phím không thuộc loạt phím dồn, chữ trước câu trả lời mà là phần đầu của chữ Lynk Key đã gõ tới vị trí nó theo dõi chỉ chứng minh app chậm khi client đã đưa cho bộ gõ một ⌫ hay một phím di chuyển trong lần kích hoạt đó. Một ⌫, ⌃W, ⌃U hay ← mà app tự xử lý để lại đúng chữ ấy. Khi chưa thấy client đưa các phím đó, câu trả lời của app đứng và Lynk Key dựng lại từ chữ thật như ý "Dựng lại khi lệch", cả ở lần thay đầu của từ. Nếu Lynk Key tin `selectedRange` ở lần thay đầu của từ thì nó thay các chữ trước câu trả lời theo từ mà engine đang giữ, nên xoá nhầm chữ (mục 3.3). Luật áp cho mọi lần dùng phép chứng minh (phím thay chữ, lần đọc của D20, từ đã hết hợp lệ, ô chỉ giữ từ trước con trỏ) và cho lần thay đầu của từ khi app chậm trong giới hạn (`late_guess`). Luật không theo tên app (D5 (Quy tắc theo ứng dụng)) và không thêm lời gọi nào (N3 (Ít lời gọi vào ứng dụng đích)).

**Vì sao:** trong một phím, hai trường hợp giống hệt nhau ở mọi thứ bộ gõ đo được (mục 2). Chỉ có một điều cho biết tiền đề của phép chứng minh có đúng ở một client hay không: client đó có đưa phím sửa chữ cho bộ gõ hay không. Lynk Key kiểm tiền đề bằng điều nó thấy, thay vì giả định tiền đề đúng ở mọi app.

**Hệ quả của luật:**

- Ở Firefox, trước ⌫ hay phím di chuyển đầu tiên của lần kích hoạt, khi app thiếu đúng các ký tự vừa chèn, Lynk Key dựng lại phím đó từ chữ cũ và ra sai. Khi trang bận, câu `std` (không có ⌫) sai 2/2 lượt, mỗi phím bị từ chối thành một từ sai (mục 3.3). Firefox cũng chậm như vậy khi trang rảnh ở nhịp người, nên cái giá có ở mọi trang Firefox, không chỉ trang bận. Nếu không có phép chứng minh ở nhịp người, Chrome khi trang bận ra "ạnn" thay cho "bạn".
- Một ⌫ mà app tự xử lý ngay trong loạt phím dồn (dưới 50 ms sau phím trước) vẫn có thể đưa chữ đã xoá trở lại, vì luật không áp trong loạt phím dồn.
- Ở app có đưa ⌫ cho bộ gõ, Lynk Key vẫn coi là app chậm khi một thao tác khác mà bộ gõ không thấy trả chữ về trạng thái cũ (như ⌘Z). Trường hợp này chưa đo ở app nào.

### 3.1 Bảng các trường hợp

"Phần đầu" nghĩa là chữ trước câu trả lời trùng phần đầu của chữ Lynk Key đã gõ tới vị trí nó theo dõi.

| Trường hợp | Số đo hay ví dụ | Dạng câu trả lời | D11 hiện tại | Theo luật ở mục 3 |
|---|---|---|---|---|
| Chrome, Edge, app Electron khi trang bận, nhịp người | `std`, 120 ms, 3/3; Chrome và Edge 6 lượt mỗi trình duyệt (mục 3.3) | (b), không phải phần đầu | `late`, đúng | Không đổi. Lượt đo không thấy phép chứng minh nào bị từ chối. |
| Safari khi trang bận, nhịp người | 7 lượt `std` (mục 3.3) | không trả lời chậm | đúng | không đổi |
| App thiếu một phép thay, nhịp người | 2/19 phím Firefox; Chrome theo mã nguồn | (a), không phải phần đầu | `late`, đúng | không đổi |
| Bộ đệm Chromium trả giữa hai lần cập nhật (dạng thiếu đơn vị cuối) | không gặp trong 3 lượt Chrome, rồi trong 6 lượt Chrome và 6 lượt Edge (mục 3.3) | phần đầu | `late` | Trước ⌫ đầu tiên, Lynk Key dựng lại từ chữ thật. Ca này chưa gặp. |
| Firefox khi trang bận, nhịp người | 17/19 phím, `std`, 120 ms; đo lại 26/27 (mục 3.3) | (a), phần đầu | `late`, đúng 10/10 (có và không có ⌫) | Sau ⌫ thì không đổi, đúng 6/6. Trước ⌫ thì Lynk Key dựng lại, sai 5/5 lượt (3–8 từ mỗi lượt). |
| Firefox khi trang rảnh, nhịp người (80 ± 30 ms) | 3 phím trong 1/9 lượt `std` (mục 3.3) | (a), phần đầu | `late`, đúng | Trước ⌫, Lynk Key dựng lại từ chữ cũ như khi trang bận. Ca này không gặp trong 3 lượt có luật. |
| Loạt phím dồn (Chrome, VS Code, Firefox, Terminal; `late_same`, `late_burst`) | `Compatibility.md` mục 5.2, 5.3, 5.5 | mọi dạng | như D11 | không đổi |
| Đầu văn bản trong loạt phím dồn | D11, ý "Ở đầu văn bản" | không cần chữ của app | như D11 | không đổi |
| Ô chỉ giữ từ trước con trỏ (Cursor) | `MonacoInput.md` mục 6 | (b) ở bộ đệm Chromium | như D11 | Không đổi với dạng (b). Với dạng (a) phần đầu trước ⌫ đầu tiên, câu trả lời đứng. Cursor ở nhịp người chưa đo. |
| Lần thay đầu của từ, app chậm 1–2 và trước câu trả lời không đủ cả từ (`late_guess`) | D11 | không có phép chứng minh | thay ở vị trí theo dõi | Nếu chữ là phần đầu và chưa thấy ⌫, Lynk Key dựng lại từ chữ thật. Ca này không gặp ở các lượt của mục 3.3. |
| Lần đọc của D20 sau ⌫ | `LateAnswerFixes.md` mục 1 | (b) | `late` | không đổi (⌫ vừa tới bộ gõ) |
| Terminal: ⌫, ⌃W, ⌃U, ← không thấy, nhịp người | mục 1, 5/5 lần chứng minh | (a), phần đầu | sai ("hâ", "chào ânh", "nh") | Dựng lại từ chữ thật, đúng 12/12 (mục 3.3). |
| Terminal: ↑, ⇥, → không thấy | mục 1 | không trùng trạng thái cũ | đúng | không đổi |
| Ô bỏ qua vùng thay (Ghostty, xterm.js; D43) | `Compatibility.md` mục 6.8 | trái với các thao tác | câu trả lời đứng | không đổi |
| ⌫ không thấy trong loạt phím dồn | chưa đo | (a), phần đầu | sai | vẫn sai (hệ quả) |
| ⌘Z hay thao tác khác không thấy ở app có đưa ⌫ | chưa đo | có thể là phần đầu hay không | Coi là app chậm. Riêng với phím tắt ⌘, lần nhả ⌘ làm Lynk Key hỏi vị trí và reset khi vị trí đổi (D11, ý "Sau phím tắt"). | không đổi (hệ quả) |

### 3.2 Các hướng đã loại

- **Chờ rồi hỏi lại** không dùng được, vì câu trả lời không đổi trong lúc `handle` chạy ở Terminal, Chrome và Firefox (mục 2).
- **Chỉ dựa vào hình dạng chữ**, tức bỏ phép chứng minh khi chữ là phần đầu ở nhịp người, thì sai 17/19 phím chậm thật ở Firefox khi trang bận (26/27 khi đo lại).
- **Hạ `humanPaceEdits` về 0 hay 1** không tách được hai trường hợp. ⌫ không thấy chỉ cần 1 thao tác, mà phần lớn phím chậm thật ở Firefox cũng chỉ thiếu 1 thao tác (11/19; 12/27 khi đo lại).
- **Bộ đếm phím của hệ thống, sự kiện nhả phím và ngưỡng thời gian** đã loại ở mục 2.
- **Nhớ theo app trong suốt lúc bộ gõ chạy**, tức một lần thấy ⌫ ở Firefox là đủ cho mọi ô sau đó. Cách này giảm cái giá ở Firefox nhưng thành một hành vi riêng gắn với tên app, trái tinh thần D5. Luật ở mục 3 nhớ theo lần kích hoạt, như ý "Chỉ chờ khi có ích" của N3.
- **Giữ nguyên và để Terminal dùng nhãn "Đề xuất"** không hợp D13 (Gạch chân là đường lui cuối cùng), vì D13 coi gõ sai là lỗi của Lynk Key phải sửa. Lỗi cũng nằm ở tiền đề của phép chứng minh chứ không ở riêng Terminal.

### 3.3 Đo luật bằng bản Debug tạm

Đo ngày 03/12/2026, 14:37–14:58, máy M1 Pro, macOS 27.2.1, Terminal 2.15, Firefox 161.0. Bản Debug của cây làm việc trên `b845cb8` có luật làm tạm theo mục 3, không commit. Luật bật cho từng app bằng một khoá `defaults` tạm đọc lúc kích hoạt. Khi tắt, bản đo chạy như mã hiện có. Ở Firefox, các ô và hai trạng thái của luật xen kẽ qua ba vòng.

Trong bản đo, phím bị từ chối đi đường "Dựng lại khi lệch" (`resync`) và dùng lần đọc đã có của phép chứng minh. Bảng dưới là số của cách này. Nếu phím bị từ chối thay chữ tại câu trả lời thì bốn ô Terminal sai 12/12: dòng trống thay cho "h", "chàoânh", "ânh" và "càoo". Lý do là ở lần thay đầu của từ, Lynk Key chưa có vị trí dự đoán, nên phím thay các chữ trước câu trả lời theo từ engine đang giữ.

| Ô | Không có luật | Có luật |
|---|---|---|
| Terminal: `bksp`, `ctrlw`, `ctrlu`, `left`, 120 ms, 3 lượt mỗi ô | sai (mục 1) | đúng 12/12. Mỗi lượt có 1 phím bị từ chối, riêng `bksp` có 3. Ô `bksp` đi `resync_pass`, ô `left` đi `resync`. Ở `ctrlw` và `ctrlu`, từ mới chưa có chữ, nên phím gõ lại một mình. |
| Firefox (a): trang bận `--busy 300:1000`, câu `std`, 120 ms | đúng 3/3. Có 27 phép chứng minh qua, 26 ở dạng phần đầu. | sai 2/2 lượt hợp lệ: 8 và 5 từ sai, thêm chữ thừa ở cuối câu. Mọi phép chứng minh bị từ chối (8/8, 5/5). |
| Firefox (b): như (a), nhưng "nayy⌫" ở từ thứ hai | đúng 3/3 | đúng 3/3. Không phím nào bị từ chối. Có 30 phép chứng minh qua. |
| Firefox (c): trang rảnh, 80 ± 30 ms, nghỉ 250 ms sau dấu cách | đúng 3/3. Một lượt có 3 phép chứng minh, cả 3 ở dạng phần đầu. | đúng 3/3. Không phím nào đi đường chứng minh. |

Telex của Apple ở bốn ô Terminal ra như mục 1. Ở Firefox (a), số từ sai của mỗi lượt bằng số phím bị từ chối.

Luật sửa được Terminal khi Lynk Key dựng lại phím bị từ chối từ chữ thật. Ở Firefox, luật đổi một ca đang đúng thành sai ở mọi lần kích hoạt chưa có ⌫ hay phím di chuyển. Ca đó gặp cả khi trang rảnh. Như đang viết, luật đổi lỗi của Terminal lấy lỗi của Firefox.

Lệnh cho Terminal là `scripts/research/terminal-unseen-keys/run.sh --runs 3 --cases bksp,ctrlw,ctrlu,left`. Lệnh cho Firefox là `scripts/selftest/typing/run.sh --keys "$(scripts/selftest/load/run.sh --text std --print keys)" --expect "$(scripts/selftest/load/run.sh --text std --print expect)" --apps firefox`, với `--delay 120 --busy 300:1000` cho (a) và (b), còn `--delay 80 --jitter 30 --word-pause 250` cho (c).

#### Bốn trình duyệt

Đo ngày 03/12/2026, 16:47–17:12, máy M1 Pro, macOS 27.2.1, Firefox 161.0, Chrome 158.0.8127.107, Edge 157.0.4341.60 và Safari 27.2. Bản Debug của cây làm việc trên `aebb95b` có cùng luật tạm như bảng trên (phím bị từ chối đi đường dựng lại), không commit. Ở lượt luật tắt, bản đo chạy thêm phép chứng minh như khi luật bật, chỉ để ghi log, nên log ghi cả những phím mà luật sẽ từ chối. Lần chạy thêm đó không gọi vào app (N3). Mỗi trình duyệt chạy trọn rồi mới sang trình duyệt sau. Trong một trình duyệt, ba vòng xen kẽ trang bận có luật, trang bận không có luật và trang rảnh không có luật. Sau đó là một lượt phím dồn. Firefox có thêm câu có ⌫. Firefox Nightly cũng có trên máy nhưng script gõ thử không hỗ trợ. Firefox Nightly dùng cùng engine Gecko với Firefox.

| Trình duyệt | Trang bận, 120 ms, câu `std` | Trang bận, câu có "nayy⌫" | Trang rảnh, 80 ± 30 ms, nghỉ 250 ms sau dấu cách | Phím dồn 10 ms, trang bận |
|---|---|---|---|---|
| Firefox | D11 hiện tại đúng 3/3. Có 21 phép chứng minh qua, luật sẽ từ chối 19. Có luật: sai 3/3, với 6, khoảng 8 (hai từ dính nhau) và 3 từ sai, thêm chữ thừa ở cuối câu. Số phím bị từ chối là 5, 8 và 2. | Có luật đúng 3/3, D11 hiện tại đúng 1/1. Không phím nào bị từ chối. | D11 hiện tại đúng 3/3. Không phím nào trả lời chậm. | Có luật đúng 1/1. Có 10 phép chứng minh, nhưng luật không áp. |
| Chrome | Cả hai đúng 3/3. Có 7 phép chứng minh, không phím nào bị hay sẽ bị từ chối. | không đo (luật không động tới phím nào ở trang bận) | Đúng 3/3. Không phím nào trả lời chậm. | Có luật đúng 1/1. Có 11 phép chứng minh, nhưng luật không áp. |
| Edge | Cả hai đúng 3/3. Có 8 phép chứng minh, không phím nào bị hay sẽ bị từ chối. | không đo (như Chrome) | Đúng 3/3. Không phím nào trả lời chậm. | Có luật đúng 1/1. Có 14 phép chứng minh, nhưng luật không áp. |
| Safari | Cả hai đúng 3/3. Không phím nào trả lời chậm. | không đo (như Chrome) | Đúng 3/3. Không phím nào trả lời chậm. | Có luật đúng 1/1. Không phím nào trả lời chậm. |

Ở phím dồn, luật không áp ở phím nào, vì mọi phím đều thuộc loạt phím dồn. Ở Chrome, Edge và Safari, lượt có luật và lượt không có luật đi cùng một đường ở mọi phím, nên các ô khác của ba trình duyệt này không cần lượt có luật.

Kết luận: trong bốn trình duyệt, chỉ Firefox trả lời chậm theo dạng phần đầu. Luật cũng chỉ làm Firefox sai. Ca sai là trang bận, nhịp người, trước ⌫ hay phím di chuyển đầu tiên của lần kích hoạt. Gộp với bảng ở trên, Firefox sai 5/5 lượt có luật và đúng 6/6 lượt không có luật ở ô đó. Khi trang rảnh, Firefox trả lời chậm theo dạng phần đầu ở 1/9 lượt.

Lệnh của mỗi ô giống lệnh Firefox ở trên, chỉ đổi tên app (`chrome`, `edge`, `safari`) và dùng `--delay 10 --busy 300:1000` cho phím dồn.
