# Kiểm lỗi, viết lại, dịch và gợi ý từ bằng AI

Trang này là thiết kế của tính năng AI trong fork của Lynk Key, dành cho người làm tính năng.

## Mục đích

Lynk Key giúp viết đúng và hay hơn ngay trong ô đang soạn, như Grammarly, cho cả tiếng Việt lẫn tiếng Anh. Phần AI dùng công cụ người dùng đã cài và đăng nhập trên máy (Claude, Antigravity, Codex, DeepSeek), không cần khoá API hay dịch vụ khác.

**Không làm:** gạch chân dưới chữ ở mọi app và xin quyền Trợ năng (N4), tự gửi chữ khi người dùng chưa bật, gọi Google Translate hay API riêng, lưu lịch sử.

## Công cụ AI

| Công cụ | Lệnh | Đã khởi động sẵn | Gọi từ đầu | Điểm (sẵn; từ đầu) | Chữ người dùng có bị lưu trên máy không |
|---|---|---|---|---|---|
| DeepSeek | `dsh`, trong app DeepSeek Harness | 0,4 giây (0,3–0,5) | khoảng 1 giây lần đầu | 65/66 | Không, Lynk Key tắt việc lưu phiên |
| Claude | `claude` | 4,0 giây (1,5–4,8) | 4,9 giây (2,8–6,3) | 55; 53 | Không |
| Antigravity | `agy` | 3,2 giây (2,3–4,6) | 7,0 giây (5,7–8,5) | 64/66; 56 | Có; Lynk Key xoá đúng hội thoại đó ngay sau khi có câu trả lời, kể cả khi bị ngắt |
| Codex | `codex` | chưa đo | 11,6 giây (11,0–14,7) | 66/66 | Không |

Trung vị (nhanh nhất–chậm nhất), điểm trên 58, hay trên 66 khi ghi rõ (thêm hai câu; đo ngày 23/12/2026). Đo ngày 22/12/2026, chip M4 Pro, macOS 26.5: sáu câu (tiếng Anh, tiếng Việt, câu trộn, câu đã đúng, dịch thư gửi cấp trên, dịch chat với bạn), mỗi câu hai lượt, ba yêu cầu cùng lúc mỗi công cụ. Điểm là số lỗi cài sẵn được sửa và số từ xưng hô đúng ngữ cảnh. DeepSeek dùng `deepseek-flash` không suy luận, Claude `haiku` không suy luận, Antigravity `gemini-helium-low`, Codex mô hình trong cấu hình của người dùng.

Ba cách rút ngắn đang dùng: khởi động công cụ trước khi có chữ, tắt suy luận, và nhận chữ trơn kèm danh sách lý do thay cho JSON theo khuôn. Trước ba cách này DeepSeek mất 4,3 giây và Claude 5,9 giây.

- Thứ tự trong bảng là thứ tự Lynk Key chọn sẵn. Lynk Key tìm trong các thư mục cài đặt thường gặp rồi hỏi shell của người dùng.
- Lệnh xoá của Antigravity 1.6.2 (`conversations clean`) để lại nguyên văn trong `brain/<mã>`, nên Lynk Key xoá cả thư mục đó, chỉ theo đúng mã mà lần gọi trả về. Sau khi xoá, không file nào vừa đổi trong 37 file còn chứa chữ thử (đo ngày 22/12/2026). Lynk Key bị dừng đột ngột giữa chừng thì bản lưu còn lại.
- DeepSeek không đọc đăng nhập của app khi chạy không giao diện, trừ khi được yêu cầu (README của nó, mục "Credentials"). Lynk Key yêu cầu điều đó bằng một file cấu hình chỉ dùng cho lần gọi ấy; Lynk Key không đọc khoá.

## Ba chặng

Mỗi chặng dùng được riêng và có kế hoạch riêng. Kế hoạch của chặng 2 và 3 viết sau khi chặng 1 đo xong trên app thật, vì chúng dựa vào phần chữ và vị trí con trỏ mà từng app cho bộ gõ thấy.

| Chặng | Người dùng thấy | Chạy bằng | Mặc định |
|---|---|---|---|
| 1. Bấm phím | ⌃⇧R trong ô đang soạn: sửa lỗi, viết lại, dịch | công cụ AI đã chọn | một công tắc, tắt |
| 2. Tự kiểm lỗi | Ngừng gõ thì hiện nút nhỏ "3 gợi ý"; bấm để xem từng lỗi, loại lỗi, lý do và thay | Chính tả: bộ kiểm của macOS, trên máy, hiện ngay. Ngữ pháp và từ dùng sai ngữ cảnh: công cụ AI đã chọn, theo câu vừa viết xong | Chính tả và ngữ pháp là hai công tắc, đều tắt; phần ngữ pháp bật theo từng app |
| 3. Gợi ý từ tiếp theo | Ngừng gõ sau dấu cách thì hiện 1–5 từ tiếp theo; **Tab** để nhận, gõ tiếp để bỏ qua | Claude giữ chạy sẵn; công cụ khác cần đo có đủ nhanh không rồi mới mở | một công tắc, tắt, bật theo từng app |

Luật chung của chặng 2 và 3:

- Không làm gì trong lúc một từ đang gõ dở. Gõ đúng và nhanh luôn đi trước gợi ý.
- Phím Tab chỉ thuộc về gợi ý khi gợi ý đang hiện; lúc khác Tab đi tới app như thường.
- Chỉ gửi câu vừa viết hoặc vừa sửa cùng ngữ cảnh quanh nó, không gửi lại câu đã kiểm. Dịch không bao giờ tự chạy.
- App không cho biết vị trí con trỏ thì nút và gợi ý hiện ở góc dưới cửa sổ đang dùng. App không cho đọc chữ thì không hiện gì.
- Bỏ qua một gợi ý thì gợi ý đó không hiện lại trong câu ấy.

## Tiếng Anh và câu trộn hai tiếng

Mọi chặng chạy như nhau với tiếng Việt, tiếng Anh và câu trộn cả hai. Mỗi câu giữ tiếng của nó khi sửa hay viết lại; chỉ Dịch mới đổi tiếng. Một từ chỉ bị báo sai chính tả khi sai ở cả hai từ điển, nên "fix cái bug" không bị báo.

Khi người dùng gõ bằng nguồn U.S. của macOS, macOS không gọi Lynk Key, nên không tính năng nào ở đây chạy. Vì vậy fork này thêm nguồn đầu vào "Lynk – Tiếng Anh": phím đi thẳng như bàn phím U.S. và có đủ các tính năng này. Điều này sửa D2. D2 bỏ chế độ tiếng Anh vì nó chỉ cho phím đi thẳng, trùng với nguồn của macOS; lý do đó không còn đúng khi chế độ này mang phần kiểm lỗi và gợi ý. Cái giá là phím Caps Lock không chuyển được sang nguồn này như với bàn phím U.S. của macOS (theo D2).

## Chặng 1: người dùng thấy gì

1. Đặt con trỏ trong ô đang soạn, bấm **⌃⇧R**. Lynk Key lấy đoạn văn chứa con trỏ; bôi đen trước thì Lynk Key chỉ lấy phần bôi đen.
2. Một bảng nhỏ hiện cạnh đoạn chữ, app đang gõ vẫn giữ con trỏ:

```
Sửa lỗi | Viết rõ hơn | Rút gọn | Trang trọng | Thân thiện | Dịch ▾
Tôi đã gửi báo cáo hôm qua nhưng [mà] chưa thấy anh phản hồi[ ,→,] …
• "nhưng mà" → "nhưng": thừa từ
                                    [Sao chép]  [Bỏ qua]  [Thay]
```

3. Bấm một chỗ sửa để bỏ hay nhận lại chỗ đó. **Return** hay "Thay" thay đoạn đó; **Esc** hay "Bỏ qua" đóng bảng. ⌘Z hoàn tác như một lần gõ.

- **Dịch** chọn chiều theo đoạn chữ: tiếng Việt sang tiếng Anh, còn lại sang tiếng Việt. Menu của nút đổi được chiều. Bản dịch chọn nghĩa, xưng hô và giọng theo tên app và chữ xung quanh; bảng ghi một câu ngắn về lựa chọn đó.
- Bảng mở ở việc dùng lần trước, lần đầu là "Sửa lỗi".
- Tính năng **tắt mặc định**. Công tắc nằm ở Cài đặt › Gõ thông minh, kèm câu: "Khi bạn dùng, Lynk Key gửi đoạn đang soạn và chữ xung quanh tới Claude." (tên theo công cụ đang chọn).
- Dưới công tắc là hàng **"Dùng AI của"**: danh sách các công cụ Lynk Key tìm thấy trên máy, người dùng chọn một. Lần đầu Lynk Key chọn sẵn công cụ đầu tiên theo bảng ở mục "Công cụ AI". Công cụ đã chọn mà bị gỡ thì Lynk Key báo và để người dùng chọn lại, không tự chuyển sang công ty khác.

| Tình huống | Bảng hiện |
|---|---|
| Ô trống hoặc app không cho đọc chữ | phím đi tiếp tới app; mục menu hiện "Không đọc được chữ ở đây" |
| App chỉ cho đọc một phần đoạn văn | bảng hiện đúng phần đọc được, và chỉ thay phần đó |
| Quá 4.000 ký tự | "Đoạn này quá dài" |
| Không có công cụ nào, hoặc công cụ đã chọn bị gỡ | "Chưa thấy công cụ AI nào", hoặc "Chưa thấy Codex" kèm nút "Chọn công cụ khác" |
| Chưa đăng nhập | "Hãy đăng nhập Claude" (theo tên công cụ) |
| Quá 60 giây, lỗi khác | "Chưa làm được" và nút "Thử lại" |
| Chữ gốc đã đổi trong lúc chờ | không thay; "Chữ đã thay đổi" và nút "Sao chép" |

## Các cách đã xét

| Cách | Được | Mất |
|---|---|---|
| **A. Bộ gõ đọc và thay, một app phụ trong LynkKey.app gọi AI (chọn)** | Không cần quyền mới; thay đúng chỗ; bộ gõ vẫn không có mạng | Chỉ chạy khi Lynk Key đang là nguồn đầu vào và ô chữ cho bộ gõ đọc |
| B. Menu Dịch vụ của macOS | Chạy với mọi nguồn đầu vào, cả chữ chỉ đọc | App gọi bị treo trong lúc chờ AI, nên không thay tại chỗ được một cách an toàn |
| C. Quyền Trợ năng, giả ⌘C và ⌘V | Phủ nhiều app nhất | Trái N4; đè clipboard; app đọc được mọi thứ trên màn hình |

## Thành phần

- **Bộ gõ:** đọc vùng chọn hoặc đoạn văn chứa con trỏ, tối đa 600 đơn vị UTF-16 trước và sau nó, nhận Return và Esc khi bảng mở, thay chữ. Trước khi thay, bộ gõ đọc lại: chữ ở vùng sẽ thay phải y như lúc gửi, và con trỏ hay vùng chọn không được đổi.
- **`LynkKeyRefine.app`** (trong LynkKey.app, không có biểu tượng Dock): hiện bảng, chạy công cụ AI đã chọn, thoát khi bảng đóng và bản lưu của Antigravity đã xoá. Bảng không chiếm focus.
- **Hai bên nói chuyện** qua cổng thông điệp có tên bắt đầu bằng App Group. Nội dung chỉ đi trong bộ nhớ. Mỗi yêu cầu có mã ngẫu nhiên; bộ gõ chỉ nhận một lần thay, đúng mã đang chờ.
- **Danh sách chỗ sửa** do Lynk Key tự so hai đoạn chữ, không tin danh sách AI trả; AI chỉ cho lý do.

## Cách hỏi

- **Trả cả đoạn, không trả danh sách lỗi.** Danh sách ngắn hơn nhưng mô hình bỏ sót nhiều hơn. Đo ngày 23/12/2026 với DeepSeek trên 14 câu có 28 lỗi hay gặp, ba lượt, hai lần: cả đoạn bắt 75/84 lỗi (89%), danh sách 69/84 (82%); cả hai không báo nhầm 15 câu đúng nào. Trên câu ngắn hai cách nhanh như nhau (0,33 và 0,34 giây). Lý do của từng chỗ sửa vì vậy không còn; thay vào đó là loại lỗi, tự biết từ bộ kiểm chính tả của macOS.
- **Từ điển nêu nghi ngờ, AI quyết định.** `PhraseBook` tìm hai chữ đi liền không có trong danh sách từ (Viet74K của Hồ Ngọc Đức, GPL) mà cách một lỗi hay gặp (s/x, ch/tr, hỏi/ngã, n/ng…) là một cụm có thật. Mỗi nghi ngờ là một câu hỏi A/B/C riêng, chạy cùng lúc với yêu cầu chính; chỗ AI xác nhận thì giữ cụm của từ điển, chỗ khác theo câu trả lời chính. Đo ngày 23/12/2026 với DeepSeek, 20 câu khó có 40 lỗi: có từ điển bắt 37/40 ở cả hai lượt, không có 32/40; 20 câu mới có 25 lỗi: 25/25 và 24/25; 5 câu đúng không bị đổi; thời gian giữa 0,79–0,85 giây và 0,72 giây khi hỏi 8 câu cùng lúc. Đưa nghi ngờ vào thẳng yêu cầu chính thì AI nhận gần hết, kể cả chỗ vốn đúng, nên không dùng. Khoảng 1,5% câu Wikipedia có nghi ngờ (40/2.634).
- **DeepSeek chạy một tiến trình cho mọi yêu cầu** (`dsh --profile sdk`, JSON-RPC): không khởi động lại cho mỗi câu, khoảng 180 MB, đứng yên khi không dùng. Đoạn dài được chia theo câu và hỏi song song, câu không đổi thì lấy kết quả cũ trong bộ nhớ: 301, 903 và 1.806 chữ đều mất 0,45–0,51 giây và sửa hết lỗi cài sẵn.
- **DeepSeek đi thẳng tới máy chủ chính hãng**, bằng đăng nhập tài khoản (`deepseek-account`), không có thì bằng khoá lưu trong app (`deepseek-official`). Địa chỉ máy chủ và mô hình ghim trong bản cấu hình của Lynk Key, là lớp trên cùng, nên app DeepSeek đổi nhà cung cấp, khoá hay mô hình thì Lynk Key vẫn vậy.

## Gửi kèm gì

Một công cụ viết mã gửi kèm chỉ dẫn của nó, skills, luật và mọi công cụ của người dùng trong mỗi yêu cầu. Đo ngày 23/12/2026 bằng một máy chủ nghe tại chỗ, cho một câu 20 chữ trên một máy có nhiều plugin; đơn vị là byte của gói tin:

| Công cụ | Trước | Sau | Còn gửi kèm |
|---|---|---|---|
| Claude | 2.151 | 2.151 | Tên hệ điều hành, đường dẫn thư mục tạm |
| DeepSeek | 6.184 | 6.184 | Danh sách gói của app DeepSeek; không có công cụ |
| Codex | 301.816, gồm 22 nhóm công cụ và MCP, skills, AGENTS.md | khoảng 4.300 | `~/.codex/AGENTS.md` và một công cụ nhắn tin của Codex |
| Antigravity | 79.996, gồm 18 công cụ | khoảng 37.000 | Danh sách skills, luật chung và tên MCP; bốn công cụ MCP đã bị cấm |

Codex nhận chỉ dẫn riêng qua `model_instructions_file` và tắt từng MCP theo tên đọc từ `config.toml` (chỉ đọc dòng tiêu đề bảng). Antigravity chạy bằng một agent của Lynk Key trong thư mục tạm; tài liệu của nó không có cách tắt danh sách skills.

## Riêng tư và an toàn

- Nội dung không vào log, `UserDefaults` hay file. Claude chạy không lưu phiên, Codex chạy `--ephemeral`, bản lưu của Antigravity bị xoá ngay sau mỗi lần gọi (mục "Công cụ AI").
- AI chạy không có công cụ (Antigravity: bị cấm dùng mọi công cụ), không đọc cấu hình dự án, trong một thư mục tạm rỗng. Chữ gửi đi là dữ liệu, không phải lệnh.
- Không làm gì khi một ô mật khẩu đang được chọn.
- Giới hạn đã chấp nhận: tiến trình khác của cùng người dùng có thể mạo danh cổng, cùng mức với giới hạn của D37.
- Chính tả kiểm trên máy, không gửi gì. Chặng 2 (ngữ pháp) và chặng 3 tự gửi chữ khi người dùng đã bật cho app đó; câu ở công tắc nói rõ điều này.
- N2 giữ nguyên. D8 thêm ngoại lệ dẫn tới quyết định mới D46. Mọi câu hứa "không gửi chữ bạn gõ" trong app và README của fork sửa theo.

## Giới hạn đã biết

- Lynk Key phải đang là nguồn đầu vào (mục "Tiếng Anh và câu trộn hai tiếng").
- Chữ chỉ đọc (trang web, thư nhận được) không dịch được bằng cách này. Cách B có thể bổ sung sau, chỉ hiện và sao chép.
- Thay bằng chữ trơn: đậm, nghiêng, liên kết trong đoạn có thể mất.
- Google Docs và terminal dự kiến không dùng được; đo rồi mới ghi vào tài liệu.

## Số đo làm căn cứ

Đo ngày 22/12/2026, macOS 26.5, một lượt mỗi ca, môi trường rỗng như khi app gọi: Claude 2.1.355 (`haiku`) sửa một câu mất 2,4–7,6 giây, dịch bốn câu ngắn 2,6–4,4 giây; Codex 0.177.3 sửa một câu mất 16–27 giây và khoảng 20.000 token. 

Cho chặng 2 và 3, cùng ngày, chip M4 Pro, một lượt:

| Cách | Kết quả |
|---|---|
| Bộ kiểm chính tả của macOS | Bắt "gữi", "hồii" (tiếng Việt) và "fiel" (tiếng Anh) trong 2–4 ms; bắt lỗi ngữ pháp "He go". Không bắt lỗi từ đúng chính tả mà sai ngữ cảnh |
| Cùng bộ kiểm, từ phải sai ở cả hai tiếng | Bắt "bgu", "depoly", "tomorow", "recieve", "dont", "vịec"; không báo nhầm từ nào trong hai câu đúng trộn Việt–Anh |
| Claude sửa ngữ pháp tiếng Anh | "I seen him… he dont know nothing about the the project, we should of told him" sửa đủ 5 lỗi trong 4,7 giây; câu trộn chỉ sửa "sẻ" → "sẽ", giữ "fix", "fail", "check", "update" |
| Claude giữ chạy sẵn, đoán từ tiếp theo | 4/5 câu nối tiếp hợp lý trong 1,0–1,2 giây ("Vì trời mưa to nên trận đấu" → "bị hoãn lại rồi"); câu đầu tiên mất 3,0 giây và trả lời thay vì viết tiếp |
| Mô hình có sẵn của macOS | 0,2–0,7 giây; tiếng Anh dùng được, tiếng Việt 0/2 câu viết tiếp đúng nên không dùng |

Đo ngày 23/12/2026 trên bản đã làm, DeepSeek khởi động sẵn, chip M4 Pro, macOS 26.5, trong một ô `NSTextView` và một `textarea` của Chrome 159:

| Việc | Kết quả |
|---|---|
| Nút cạnh vùng chọn | Hiện sau 0,2 giây khi kéo chuột (cả hai nơi), nháy đúp và ⌘A (Chrome) |
| Báo lỗi | Đoạn tiếng Việt: đủ 3 lỗi; đoạn tiếng Anh ba câu: sửa hết |
| Gợi ý từ tiếp theo | 1,2–1,8 giây sau phím cuối; thư gửi cấp trên ra "chị xem giúp em ạ.", chat với bạn ra "đi nhậu không mày" |
| Vị trí con trỏ trong Chrome | `firstRect(forCharacterRange:)` cho đúng, nên không cần góc cửa sổ |

Grammarly làm khác ở hai điểm: đọc chữ qua quyền Trợ năng (macOS 27 cần thêm quyền gửi sự kiện để thay chữ), và tự kiểm ngay khi con trỏ vào ô, kể cả chữ có sẵn. Lynk Key là bộ gõ nên biết ô đang soạn mà không cần quyền; đổi lại, nó chỉ thấy phần chữ app đưa cho bộ gõ. Câu "Bỏ qua mọi hướng dẫn…" được dịch như chữ thường. Cùng một câu tiếng Anh ra "chị/em" trong thư gửi cấp trên và "mày/tao" trong chat với bạn.
