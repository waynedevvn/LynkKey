# So sánh Lynk Key với các bộ gõ khác

Tài liệu này là nghiên cứu cho M10 (Học cách gõ), phục vụ trang "Lynk Key khác các bộ gõ khác thế nào". Nghiên cứu không thuộc M6 (Hiệu năng dưới tải) và không chặn phát hành. Người bảo trì đọc tài liệu này khi viết trang so sánh. Người góp mã đọc khi cần chạy lại phép đo.

## Hiện trạng (20/12/2026)

- **Phép so với Telex của macOS trong ứng dụng thật (mục 1) đo ngày 02/12/2026.**
  - Ở câu tiếng Việt, hai bộ gõ ngang nhau. Ở từ tiếng Anh và câu trộn Việt–Anh, Lynk Key giữ nguyên nhiều từ hơn, vì chỉ Lynk Key khôi phục từ không phải tiếng Việt (D4 (Từ nước ngoài)). Số đo nằm ở mục 1.1.
  - Số của Lynk Key đứng vững, vì chữ trong hai app trùng từng byte với engine chạy offline.
  - Số của Apple cũng đứng vững, vì lượt đo chuyển nguồn bằng phím tắt hệ thống, có kiểm focus và ra cùng số trong cả Safari lẫn Chrome.
- **Phép so ở mức engine với 10 bộ gõ khác (mục 2) đã xong và dùng số đã có.**
- **Phép so với Telex của iOS (mục 4) đã đo xong ngày 29/11/2026 trên Simulator, với 39 ca.** Với luật ⌫ hiện nay của Lynk Key, hai bên khác nhau ở 10 ca. Bảy ca nằm ở ⌫ ngay sau phím dấu thanh, phím biến đổi hay phím gõ đúp (D26 (Gõ đúp phím dấu), D32 (Backspace)). Ba ca còn lại là "huơ" (D35), "windows" (D4) và "xooongf" (D26).
  - Ở đoạn có sáu lần sửa bằng ⌫, mỗi lần một ý định (mục 4.2), Lynk Key ra đúng ý 1/6, Telex của macOS 0/6 và Telex của iOS 3/6. Không cách xử lý ⌫ nào đúng cả sáu, vì có những lần sửa cùng phím tới lúc ⌫ mà khác ý.
- **Dữ liệu công khai không trả lời được câu hỏi về nhịp gõ thật khi hai phím cách nhau dưới 10 ms (mục 3)**, vì không đủ độ chính xác. Câu hỏi của D13 (Gạch chân là đường lui cuối cùng) mà phép đo này phục vụ đã có câu trả lời ở các lượt Chrome khi trang bận (mục 3). App bận không dồn phím, còn lỗi khi Chrome bận là vị trí con trỏ cũ.

## 1. Trong ứng dụng thật: Lynk Key và Telex của macOS

Mục này hỏi: khi gõ thật trong ứng dụng, tiếng Việt thông dụng và từ tiếng Anh ra sao so với bộ gõ tiếng Việt có sẵn của macOS?

### 1.1 Kết quả (02/12/2026)

Lượt đo ngày 02/12/2026 dùng `scripts/research/compare-ims/run.sh` (mục 1.3), khoảng 5.700 phím mỗi app, 30 ms giữa hai phím. Máy đo là M1 Pro, macOS 27.2.1. Lynk Key chạy bản Release `9aa2bff`, mặc định theo D15 (Cài đặt mặc định). Telex của Apple (`com.apple.inputmethod.VietnameseIM.VietnameseTelex`) dùng cài đặt sẵn có trên máy. Lượt đo chọn nguồn này bằng phím tắt chuyển nguồn của hệ thống, có kiểm focus.

| Nhóm | Số từ | Lynk Key | Telex của Apple |
|---|---|---|---|
| Câu tiếng Việt | 678 | 677 | 677 |
| Câu trộn Việt–Anh | 188 | 184 | 169 |
| Từ tiếng Anh và từ trong mã | 105 | 88 | 53 |

- Safari và Chrome cho đúng cùng một chữ, với cả hai bộ gõ. Chữ của Lynk Key trong hai app trùng từng byte với engine chạy offline.
- **Tiếng Việt:** từ sai duy nhất của cả hai là "taxi" ra "tãi", vì "tãi" là âm tiết hợp lệ và tiếng Việt thắng theo D4.
- **Từ Lynk Key không giữ nguyên (17), Apple cũng ra y như vậy:**
  - 7 từ sai thật, vì có chữ cái đôi trùng phím dấu thanh nên mất một chữ: password, coffee, office, assert, offset, session, error (D26 (Gõ đúp phím dấu); hệ quả đã chấp nhận).
  - 10 từ trùng Anh–Việt không chấm đúng sai (tiếng Việt thắng theo D4), nhưng bảng điểm vẫn tính là không giữ nguyên: seems → sếm, see → sê, door → dổ, moon → môn, soon → sôn, horse → hoé, mix → mĩ, box → bõ, max → mã, major → mảo.
  - Trong câu trộn có thêm reset → rết và test → tét.
- **Từ chỉ Apple sai (35 từ đơn, 15 từ trong câu trộn):** từ không phải âm tiết tiếng Việt vẫn bị biến đổi, vì Apple không khôi phục: windows → ưindows, good → gôd, book → bôk, google → gôgle, software → sờtare, work → ửok, push → púh, website → ưebsite, design → déign…

### 1.2 Giới hạn

- **Danh sách từ ở mục 1.1 lấy từ lượt ngày 09/11/2026** (macOS 27.2, Lynk Key bản Release `24e61ec`). Lượt đó có cùng số ở mọi ô với lượt 02/12/2026. Lượt đó chọn nguồn của Apple bằng API (`--source`) và chưa kiểm focus. Chữ Apple ra ở lượt đó là chữ kiểu Telex chứ không phải nguyên chuỗi phím, nên nguồn của Apple đã có tác dụng.
- Phép đo chỉ có một máy, một lượt, 30 ms giữa hai phím và Telex thứ tự chuẩn.
- Dữ liệu do Lynk Key tự viết. Danh sách từ tiếng Anh cố ý chọn từ có phím dấu thanh hoặc phím biến đổi của Telex. Từ không có các phím đó thì bộ gõ nào cũng để nguyên, nên 88/105 và 53/105 không phải tỉ lệ trên tiếng Anh nói chung.
- Cách chấm bỏ qua vị trí dấu thanh (hoà/hòa coi như nhau), nên không bắt được dấu đặt sai nguyên âm.
- Phép đo không đo đặt dấu tự do, kiểu đặt dấu, Backspace và D20 (Thêm dấu cho từ đã gõ), vì chỉ đo phần cả hai bộ gõ cùng hỗ trợ.
- Số đo này chỉ đưa lên website (M10) khi kèm các giới hạn ở mục này (N5).

### 1.3 Cách đo

Bộ gõ của Apple chỉ đo được bằng cách gõ thật, vì không có engine để chạy riêng. Trên máy đo, nguồn Telex của Apple đã bật sẵn (đọc bằng TIS 09/11/2026), nên không phải đổi cài đặt hệ thống.

- **Bộ gõ:** Lynk Key (bản Release đã cài, mặc định theo D15) và Telex của Apple.
- **Dữ liệu** nằm trong `scripts/research/compare-ims/`. Dữ liệu chỉ gồm phần cả hai cùng hỗ trợ, tức Telex thứ tự chuẩn, không đặt dấu tự do và không gõ tắt:
  - `vi-sentences.txt` có 60 câu văn xuôi hiện đại tự viết.
  - `mixed-sentences.txt` có 20 câu trộn Việt–Anh.
  - `en-words.txt` có khoảng 100 từ tiếng Anh và từ trong mã, hầu hết có phím dấu thanh hoặc phím biến đổi của Telex.
  - `Cases.swift` chuyển dữ liệu sang phím Telex thứ tự chuẩn, tổng khoảng 5.700 phím. Trước khi gõ thật, bộ chuyển phím đã kiểm offline bằng engine của Lynk Key (09/11/2026): 677/678 từ tiếng Việt đúng, từ còn lại là "taxi", nên bộ chuyển phím đúng.
- **Cách chấm:**
  - Tiếng Việt đúng khi ra đúng chữ gốc sau chuẩn hoá NFC, chấp nhận cả hai kiểu đặt dấu (hoà/hòa).
  - Tiếng Anh đúng khi giữ nguyên chữ đã gõ. Từ vừa là tiếng Anh vừa là âm tiết tiếng Việt hợp lệ ("car", "as") tính riêng, không chấm đúng sai (D4). Bảng điểm vẫn đếm chúng là từ không giữ nguyên, nên mục 1.1 tách số từ sai thật và số từ trùng.
  - Đáp án lấy từ chữ gốc, không từ kết quả của bộ gõ nào (D10 (Engine tự viết)).
- **Ứng dụng:** phép đo dùng trang thử trong Safari và Chrome. Lynk Key gõ đúng trong Safari (WebKit) ở mọi tốc độ từ M2 (Bộ gõ tối thiểu). Trang thử thay cho app thử riêng vì script đã có sẵn. Khoảng cách giữa hai phím là 30 ms. Phép đo không chạy 120 ms, vì ở 30 ms Lynk Key đã đúng trong cả hai app (M3, Độ tin cậy) và lượt chạy sẽ dài gấp bốn.
- **Lệnh:** `scripts/research/compare-ims/run.sh` gọi `scripts/selftest/typing/run.sh` với `--source` (chọn nguồn theo ID), `--apps` (chọn app) và `--out` (lưu chữ đọc lại). Mọi ca sai (chuỗi phím và chữ ra) ghi trong thư mục `build/` của lần chạy.

## 2. Ở mức engine: Lynk Key và 10 bộ gõ khác

Mục này hỏi hành vi engine của Lynk Key khác các bộ gõ tiếng Việt khác ở đâu.

- **Kết quả:** mục này dùng lại phép so ở [`docs/internal/research/external-test-inputs/README.md`](external-test-inputs/README.md). Phép so đặt từng ca cạnh đáp án test của 10 bộ gõ khác, trong đó có Gõ Nhanh và XKey, rồi xếp theo lớp. XKey có engine chuyển từ OpenKey. Số ca theo lớp và nghĩa các lớp nằm ở mục Hiện trạng của file đó, không chép ở đây.
- Bảng khác biệt theo chủ đề (từ tiếng Anh, đặt dấu, uơ/ươ, Backspace…), mỗi chủ đề có ví dụ và số D, nằm ở phần kết quả so sánh của file đó. Trang M10 dùng bảng đó, không dựng bảng mới.
- Lệnh chạy lại offline, không chiếm màn hình, là `scripts/research/external-tests/compare.sh`.
- **Giới hạn:** đáp án test của họ cho biết hành vi engine theo cấu hình test, không phải hành vi trong ứng dụng thật với cài đặt mặc định.

## 3. Nhịp gõ thật: hai phím cách nhau dưới 10 ms

Mục này hỏi gõ tay thật có tạo ra hai phím cách nhau dưới 10 ms không (D13, `docs/internal/Compatibility.md` mục 6.2). Kết quả cần có là phân bố khoảng cách giữa hai phím liên tiếp và tỉ lệ cặp dưới 10 ms theo tốc độ gõ, từ dữ liệu công khai của nhiều người gõ thật. Nhật ký ghi trên máy người dùng không dùng để thay thế.

- **Phép đo dừng ngày 09/11/2026, vì dữ liệu công khai không trả lời được.**
  - Bộ dữ liệu duy nhất tải được công khai, có dấu thời gian từng phím của nhiều người, là bộ 136 triệu lần gõ phím của Đại học Aalto (Dhakal và cộng sự, CHI 2018, https://userinterfaces.aalto.fi/136Mkeystrokes/). Bộ này đo bằng trình duyệt. Chính bài báo ghi độ chính xác của cách đo khoảng 10–15 ms, nên không phân biệt được hai phím cách nhau dưới 10 ms.
  - Bài báo không công bố tỉ lệ cặp phím dưới 10 ms. Chỉ số "rollover" trong bài (phím trước còn đang giữ khi nhấn phím sau) là chỉ số khác.
  - Giấy phép ghi "nghiên cứu, phi thương mại, ghi nguồn". Chưa rõ giấy phép có cho công bố số phái sinh không.
  - Bộ Buffalo phải xin qua email. KeyRecs chỉ có độ trễ theo cặp chữ khi gõ câu cố định.
  - Kể cả khi có dữ liệu, người trong đó gõ tiếng Anh. Telex có cặp phím riêng ("ee", "ow", phím dấu thanh ở cuối từ), nên số liệu đó chỉ cho ước lượng.
- **Câu hỏi đặt sai chỗ (đo ở M6, 09/11/2026).** App bận không dồn phím. Lỗi khi Chrome bận là vị trí con trỏ cũ, ở nhịp gõ bình thường. Khi dùng bộ gõ Debug, trang chặn luồng chính 300 ms mỗi giây và phím cách nhau 100 ± 30 ms, phím tới bộ gõ cách nhau từ 20 ms trở lên, còn Chrome trả `selectedRange` cũ. Lynk Key xử lý câu trả lời cũ đó theo D11 (Kiểm tra ngữ cảnh), ý "App trả lời chậm" ([`WebInputDelay.md`](WebInputDelay.md)). Phép đo đó loại giả thuyết rằng phím dồn dưới 10 ms không do người gõ nhanh mà do app đích bận (Chrome đang tải trang, VS Code đang lập chỉ mục) rồi chuyển một loạt phím đã xếp hàng cùng lúc. Nếu giả thuyết đó đúng thì bài tải nặng của M6 mới là chỗ trả lời câu hỏi của D13.

## 4. Telex của iOS

Mục này hỏi bàn phím Telex của iPhone khác Lynk Key ở những ca nào và mỗi ca chạm tới quyết định nào.

### 4.1 Kết quả (29/11/2026)

Đo ngày 29/11/2026 trên máy M3 Max, macOS 27.2.1, Xcode 27.2. Phía iOS là iOS Simulator (iPhone 17 Pro, iOS 26.5) với bàn phím "Vietnamese – Telex" bố cục QWERTY. Phía Lynk Key là `InPlaceComposer` với `VietEngine` chạy offline ở commit `498b4e2`, mặc định theo D15 (Cài đặt mặc định). Các ca có ⌫ phía Lynk Key chạy offline ngày 30/11/2026 với luật ⌫ hiện nay (D32). Mỗi ca chạy một lần. Trong bảng, ␣ là dấu cách và ⌫ là Backspace.

Hai bên khác nhau ở 10 trong 39 ca:

| Chuỗi phím | iOS | Lynk Key | Quyết định |
|---|---|---|---|
| `cass⌫` | cá | ca | D26 (Gõ đúp phím dấu), D32 (Backspace) |
| `carr⌫r` | car | cả | D26 |
| `tieengs⌫` | tiêng | tiến | D32 |
| `tieengs⌫⌫` | tiên | tiế | D32 |
| `nguowif⌫` | ngươi | ngườ | D32 |
| `vieetj⌫` | viêt | việ | D32 |
| `toans⌫` | toan | toá | D32 |
| `huow␣` | hươ | huơ | D35 ("uơ" và "ươ") |
| `windows␣` | ưindows | windows | D4 (Từ nước ngoài) |
| `xooongf␣` | xoongf | xoòng | D26 |

Hai bên giống nhau ở 29 ca còn lại:
- ⌫ sau chữ cái thường và sau dấu nằm ở chữ cuối: `cas⌫` → c, `hoaf⌫` → ho, `tosan⌫` → toá.
- Thêm dấu sau khi ⌫ qua dấu cách (D20 (Thêm dấu cho từ đã gõ)): `ca␣⌫s` → cá.
- Đặt dấu kiểu mới (D15): hoà, thuý, khoẻ, quá, già.
- Đặt dấu tự do (D28 (Đặt dấu tự do)): `tosan␣` → toán, `truongwf␣` → trường, `vieejt␣` → việt.
- Chữ ư và cặp u-o (D23 (w → qu chỉ ở VNI), D35): `w␣` → ư, `ww␣` → w, hương, thuở, đường.
- Dấu ngoặc, chữ hoa và phím z (D27 (Không có phím gõ nhanh ơ, ư), D34 (Chữ hoa với phím biến đổi), D40 (Chữ dựng sẵn và phím z)): `[` giữ nguyên, `dD` → đ, `Dd` → Đ, `VIEETJ` → VIỆT, `aasz` → â, `casz` → ca.
- Gõ đúp và từ tiếng Anh (D4, D26, D30 (Kiểm tra chính tả)): `test` → tét, `tesst` → test, `carrs` → cars, `password` → pasword, `ddd` → dd, `clas` → clas.

Phần lớn chỗ khác nhau nằm ở ⌫. Ngay sau phím dấu thanh hay phím biến đổi, ⌫ của iOS bỏ tác dụng của chính phím đó (`vieetj⌫` → viêt, `toans⌫` → toan, `cass⌫` → cá). Khi dấu nằm ở chữ cuối, ⌫ của iOS xoá cả chữ đó (`cas⌫` → c, `hoaf⌫` → ho). Lynk Key luôn xoá chữ cuối đang hiện cùng mọi dấu trên chữ đó (D32).

### 4.2 Sửa chữ theo ý người gõ: Lynk Key, Telex của macOS và Telex của iOS (29/11/2026)

Đoạn thử gồm sáu câu, mỗi câu có một lần sửa bằng ⌫ với một ý định rõ. Cả ba bộ gõ gõ cùng chuỗi phím:

`Bes ngoans⌫ hocj gioir. Hoaf⌫ ddepj quas. Cass⌫ bowi vui. Cass⌫s bowi vui. Bans⌫f ghees mowis. Hoaf⌫e nowr ddepj. `

Người gõ muốn ra "Bé ngoan học giỏi. Hoa đẹp quá. Cá bơi vui. Cá bơi vui. Bàn ghế mới. Hoè nở đẹp."

| Lần sửa | Ý người gõ | Lynk Key | Telex của macOS | Telex của iOS |
|---|---|---|---|---|
| `ngoans⌫` | lỡ gõ phím dấu, ⌫ để bỏ nó | ngoá | ngoá | **ngoan** |
| `Hoaf⌫` | như trên, dấu ở chữ cuối | Ho | Ho | Ho |
| `Cass⌫` | phím dấu nảy, ⌫ để bỏ phím thừa | Ca | Ca | **Cá** |
| `Cass⌫s` | phím dấu nảy, ⌫ rồi gõ lại dấu | **Cá** | Cas | Cas |
| `Bans⌫f` | ⌫ để bỏ dấu rồi gõ dấu khác | Bà | Báf | **Bàn** |
| `Hoaf⌫e` | gõ nhầm nguyên âm cuối, giữ dấu | Hoe | Hoe | Hoe |

Chữ đậm là kết quả đúng ý. Lynk Key đúng 1/6 câu, Telex của macOS 0/6 và Telex của iOS 3/6. Cột Lynk Key là luật ⌫ hiện nay, gõ trong Safari và Chrome ngày 30/11/2026 ([`Compatibility.md`](../Compatibility.md) mục 5.1). Cách đặt lại dấu, phương án đã loại ở [`BackspacePolicy.md`](BackspacePolicy.md), ra "Hò" và "Hoè", nên đúng 2/6.
- Không cách xử lý ⌫ nào đúng cả sáu câu. `Hoaf⌫` và `Hoaf⌫e` có cùng phím tới lúc ⌫ nhưng khác ý: một người muốn bỏ dấu vừa gõ, một người muốn sửa chữ cuối và giữ dấu. Tương tự, `Cass⌫` và `Cass⌫s` là hai thói quen sửa phím nảy khác nhau.
- Vì vậy, cách xử lý nào có lợi hơn phụ thuộc vào ý nào hay gặp hơn và mỗi cách tốn bao nhiêu phím để chữa khi đoán sai ý. Repo chưa có số đo tần suất các ý này ([`EditingTypedText.md`](EditingTypedText.md) mục 5).

Điều kiện đo:
- Lynk Key và Telex của macOS gõ trong Safari bằng `scripts/selftest/typing/run.sh`, 30 ms giữa hai phím, máy M3 Max, macOS 27.2.1. Lynk Key chạy bản Release đã cài, mặc định theo D15. Telex của Apple dùng `--source com.apple.inputmethod.VietnameseIM.VietnameseTelex` với cài đặt sẵn có trên máy. Mỗi bộ gõ chạy một lượt, mỗi lượt khoảng 12 giây. Chữ Lynk Key ra trong Safari trùng với chữ khi chạy offline.
- Telex của iOS gõ trên Simulator theo cách ở mục 4.4, một lượt.

### 4.3 Giới hạn

- Số đo lấy trên Simulator, không phải iPhone thật. Ca `cass⌫` cho cùng kết quả với một lần thử trên iPhone thật.
- Phím vào Simulator qua lệnh gõ phím của công cụ điều khiển Simulator. Hai ca `hoaf⌫` và `cass⌫` gõ lại bằng cách bấm phím ảo trên màn hình và cho cùng kết quả.
- Ô nhập tắt tự sửa, tự viết hoa và gợi ý chữ. iPhone để mặc định thì bật các tính năng đó, nên từ tiếng Anh như "windows" có thể ra khác.
- Các ca chưa đo là VNI, gõ tắt phụ âm (D21 (Gõ tắt phụ âm)), từ dài hơn 7 chữ cái (D33 (Độ dài từ)) và thêm dấu cho từ đã gõ ngoài ca ⌫ qua dấu cách.

### 4.4 Cách đo

- **iOS:** Safari trong Simulator mở một trang cục bộ qua `127.0.0.1`. Trang có một ô `textarea` và một nút gửi giá trị của ô về máy Mac rồi xoá ô, nên mỗi ca bắt đầu từ ô trống. Chữ ghi lại kèm mã Unicode và đều ở dạng NFC.
- **Lynk Key:** chuỗi phím chạy qua `InPlaceComposer.handle` với một ô giả. Ô giả áp mọi `insertText` lên bộ đệm UTF-16 và tự xoá một ký tự khi bộ gõ không nhận ⌫, như app thật. Trước khi chạy, công cụ này cho đúng kết quả của 6 ca trong test engine (như `carr⌫r` → cả, `test␣⌫⌫st␣` → test).

## Để sau

Phép đo các bộ gõ chặn phím (OpenKey, Gõ Nhanh, chế độ chặn phím của XKey) trong ứng dụng thật để sau, vì chúng cần cài phần mềm bên ngoài và cấp quyền Accessibility. Phép đo này chỉ làm khi mục 1 và mục 2 cho thấy cần, theo cách không cần người dùng làm gì thêm.
