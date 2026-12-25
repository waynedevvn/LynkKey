# Ghi chú đọc mã nguồn OpenKey

Tài liệu này là tài liệu tham khảo cho engine từ M1 (Engine) trở đi. Tài liệu ghi OpenKey làm gì, chỗ nào Lynk Key làm khác và vì sao. Tài liệu viết bằng lời của Lynk Key, **không chép mã**. Theo D10 (Engine tự viết), kết quả mong đợi trong test viết theo chính tả tiếng Việt và `docs/Decisions.md`, không lấy từ OpenKey. Người góp mã đọc khi viết hoặc đổi quy tắc engine, để biết chỗ nào Lynk Key cố ý khác OpenKey.

## Hiện trạng (12/11/2026)

- **Phạm vi đã đọc.** Bản đọc là OpenKey https://github.com/tuyenvm/OpenKey, commit `89c2fd3` (15/06/2026), clone ra ngoài repo. Phần đã đọc gồm `Sources/OpenKey/engine/` (`Engine.cpp`, `Engine.h`, `Vietnamese.cpp`, `DataType.h`, `Macro.cpp`, `SmartSwitchKey.cpp`, `ConvertTool.cpp`, `platforms/mac.h`) và `macOS/ModernKey/OpenKey.mm`, file cho biết OpenKey gọi engine thế nào.
- **Không chạy OpenKey.** Mọi hành vi dưới đây có từ lần đọc theo mã. Chỗ chưa chắc ghi "(suy luận)". D10 cấm dùng OpenKey làm đáp án, nên tài liệu không chạy OpenKey để kiểm chứng. Test của XKey, một engine chuyển từ OpenKey, cho một phần đối chiếu (mục 4).
- **Kiến trúc khác hẳn.** OpenKey chặn phím bằng event tap, gửi Backspace giả và giữ một bộ đệm toàn cục theo mã phím vật lý. Lynk Key là bộ gõ InputMethodKit, có một engine cho mỗi ô nhập và nhận ký tự (mục 1).
- **Lynk Key làm phần lớn tính năng gõ của OpenKey**, theo D15 (Cài đặt mặc định) và các quyết định ở mục 2. Các tính năng Lynk Key không làm là macro, viết hoa đầu câu, bảng mã cũ, chuyển mã, smart switch, phím chuyển và tạm tắt riêng, Quick Telex và `[ ]` thành ơ ư (D27 (Không có phím gõ nhanh ơ, ư)).
- **Bảng dưới ghi các chỗ Lynk Key cố ý khác OpenKey ở cùng một tính năng.**

| Điểm | OpenKey | Lynk Key |
|---|---|---|
| Ranh giới từ có khôi phục | Space và một tập dấu câu, không có `! ( )` (B10). Mũi tên cũng khôi phục. | Mọi ký tự kết thúc từ có in ra đều khôi phục. Mũi tên, Esc, chuột và tổ hợp phím chỉ reset (D4 (Từ nước ngoài), D21 (Gõ tắt phụ âm)). |
| Điều kiện khôi phục | chỉ khi có nguyên âm mang dấu/mũ/móc (B7) | mọi chữ không phải âm tiết hợp lệ khi kết thúc từ, trừ chữ đọc được có dấu cố ý và từ gõ nhầm có phím giống tiếng Việt (D4, D31 (Âm tiết tiếng Việt hợp lệ)) |
| Âm tiết hợp lệ | không xét c/k/q, g/gh, ng/ngh, p cuối với huyền/hỏi/ngã (B5, B6) | bảng vần tự lập có các luật đó (D31) |
| Gõ tắt phụ âm | mở rộng rồi giữ, kể cả ra chữ không hợp lệ ("big" → "bing", B9) | mở rộng rồi kiểm lại, nếu không hợp lệ thì khôi phục (D21) |
| "uơ"/"ươ" | Luôn "ươ", trừ sau "th", "q". Phép so phân biệt hoa thường (B4). | theo vị trí cặp trong từ (D35 ("uơ" và "ươ")) |
| Telex đơn giản | Simple Telex 1 có w → qu | không có w → qu (D29 (Telex đơn giản), D23 (w → qu chỉ ở VNI)) |
| "Đặt dấu tự do" | biến `vFreeMark` nghĩa là "không dời dấu" và bị ghi đè 0 khi khởi động (B18) | Phím dấu thanh gõ ở đâu cũng được. Dấu thanh tự dời (D28 (Đặt dấu tự do)). |
| Kiểm tra chính tả | có công tắc | luôn chạy (D30 (Kiểm tra chính tả)) |
| Từ dài | bộ đệm 32 phần tử, dịch trái (B15) | Từ quá 7 chữ cái thì khôi phục ngay. Engine để nguyên các phím sau đó cho bộ gõ tự chèn ký tự (N3; D33 (Độ dài từ)). |
| Backspace | Bỏ một chữ hiển thị và một phím gốc. Hai bộ đệm có thể lệch. OpenKey có lịch sử từ qua dấu cách (B12). | Bỏ chữ cuối cùng dấu trên chữ đó. Mốc khôi phục là chữ đang hiển thị (D32 (Backspace)). Lynk Key không có lịch sử từ, trừ từ D4 vừa khôi phục sau gõ đúp (D20). |
| Thêm dấu cho từ đã gõ | không có | có, cho cả phím dấu thanh và phím biến đổi (D20 (Thêm dấu cho từ đã gõ)) |
| VNI | 7 sau "a", 8 sau "o"/"u" làm bộ đệm lệch màn hình (B13) | Chữ số không áp được thì engine để nguyên chữ số cho bộ gõ tự chèn (N3). Chữ số sau âm tiết hợp lệ thành dấu (D36 (VNI: chữ số thành dấu)). |
| Chữ hoa | một số luật so cả cờ hoa nên chữ hoa ra khác chữ thường (B4, B14) | phím biến đổi không đổi kiểu hoa (D34 (Chữ hoa với phím biến đổi)) |

- Mục 5 ghi ca thử cho từng điểm khác, kèm tên test. Mục 3 ghi lỗi và điểm lạ của OpenKey để Lynk Key tránh (B1–B19). Mã engine của Lynk Key dẫn theo các mã này.
- Trong tài liệu này, `␣` là phím Space và "bộ đệm" là từ đang gõ.

## 1. Kiến trúc engine OpenKey

- **Trạng thái là biến toàn cục** (`Engine.cpp`), nên mọi ứng dụng dùng chung một bộ đệm. Lynk Key có một `VietEngine` cho mỗi client.
- **Đầu vào là mã phím vật lý** theo vị trí bàn phím US (`platforms/mac.h`), nên OpenKey hiểu sai phím của Dvorak hay AZERTY, trừ khi bật "layout compat". Engine của Lynk Key nhận `Unicode.Scalar`.
- **Đầu ra** gồm mã hành động (không làm gì, xử lý, khôi phục, thay macro, khôi phục rồi mở từ mới), số Backspace cần gửi và chuỗi ký tự mới. Tầng macOS gửi Backspace giả rồi gõ chuỗi mới qua event tap. Lynk Key đã loại cách này (`docs/Decisions.md`, mục "Đã cân nhắc và loại bỏ"). Khi khôi phục, tầng macOS tự gõ thêm phím vừa nhấn.
- **Engine có hai bộ đệm song song**, mỗi bộ 32 phần tử. Bộ đệm chữ giữ chữ cái kèm cờ hoa, mũ, móc/trăng, dấu thanh và "w đứng riêng". Bộ đệm phím gốc dùng để khôi phục.
- **Cờ "tạm tắt xử lý"** (`tempDisableKey`) bật khi từ sai chính tả hoặc vừa gõ đúp. Khi cờ bật, mọi phím biến đổi còn lại đi thẳng như chữ thường. Bộ đệm chỉ reset ở ranh giới từ.
- **Lịch sử từ trong dòng** (`_typingStates`) cho Backspace lùi qua dấu cách để lấy lại từ trước và sửa tiếp (mục 2.17).
- OpenKey gửi lại cả đoạn từ vị trí đổi sớm nhất tới cuối từ. Engine của Lynk Key so phần đầu chung giữa chữ đang hiển thị và chữ mới rồi chỉ xoá và chèn phần khác (`VietEngine.commonPrefix`), nên số chữ thay là nhỏ nhất.

## 2. Từng tính năng

| # | Tính năng OpenKey (biến cấu hình) | Lynk Key |
|---|---|---|
| 1 | Telex | D15 |
| 2 | VNI | có (mục 2.4) |
| 3 | Simple Telex 1 và 2 | một kiểu "Telex đơn giản" (D29; mục 2.5) |
| 4 | Đặt dấu kiểu mới/cũ (`vUseModernOrthography`) | D15, mặc định kiểu mới |
| 5 | Đặt dấu tự do (`vFreeMark`) | D28, nghĩa khác (mục 2.7) |
| 6 | Kiểm tra chính tả (`vCheckSpelling`) | D30, D31 |
| 7 | Khôi phục khi sai chính tả (`vRestoreIfWrongSpelling`) | D4 |
| 8 | Gõ đúp phím dấu để giữ chữ gốc | D26 |
| 9 | Quick Telex (`vQuickTelex`) | không làm |
| 10 | Gõ tắt phụ âm đầu (`vQuickStartConsonant`: f→ph, j→gi, w→qu) | D21, D22 (Gõ tắt loại trừ z, f, w, j), D23 |
| 11 | Gõ tắt phụ âm cuối (`vQuickEndConsonant`: g→ng, h→nh, k→ch) | D21 |
| 12 | Cho phép z, f, w, j (`vAllowConsonantZFWJ`) | D22 |
| 13–16 | Macro, viết hoa đầu câu, bảng mã cũ, công cụ chuyển mã | không làm (D3 (Không macro, chỉ Unicode dựng sẵn)) |
| 17–18 | Smart switch, nhớ bảng mã theo ứng dụng | không làm (D5 (Quy tắc theo ứng dụng), D2 (Chuyển Việt/Anh), D3) |
| 19–21 | Phím chuyển Việt/Anh riêng, tạm tắt chính tả bằng ⌃, tạm tắt bộ gõ bằng ⌘ | không làm (D2, D30) |
| 22 | Tắt tiếng Việt khi bàn phím hệ thống không phải tiếng Anh (`vOtherLanguage`) | không cần, vì Lynk Key tự là một nguồn đầu vào (suy luận) |
| 23 | Sửa gợi ý tự hoàn thành của trình duyệt, gửi từng phím | Lynk Key không làm mẹo của event tap. Lynk Key thay gợi ý bôi đen sau con trỏ cùng với từ trong một lệnh `insertText` (D11 (Kiểm tra ngữ cảnh)). |
| 24 | `[` → ơ, `]` → ư | không làm (D27 (Không có phím gõ nhanh ơ, ư)) |
| 25 | Lịch sử từ qua Backspace | không làm, vì D20 phủ ca này |
| 26 | Thêm dấu cho từ đã gõ | D20 (OpenKey không có tính năng này) |
| 27 | Giới hạn độ dài từ | D33 |
| 28 | Backspace trong từ | D32 |

### 2.1 Telex: các phím biến đổi

Engine xử lý các phím `a e o w d s f r x j z` (`IS_SPECIALKEY`). Riêng Telex còn xử lý `[ ]`.

- **aa → â, ee → ê, oo → ô** (`insertAOE`). Phím không cần đứng sát nguyên âm. Nếu đuôi từ khớp một mẫu vần (`_vowel`), engine tìm ngược tới chữ cùng loại gần nhất, ví dụ "viet" + `e` → "viêt". Nguyên âm đang có móc hay trăng thì đổi sang mũ ("ă" + `a` → "â").
- **aw → ă, ow → ơ, uw → ư** (`insertW`). Ở cụm hai nguyên âm, "uo" thành "ươ". Sau "th", w chỉ móc "o" để có "thuở", trừ khi theo sau là "n". Sau "q", w cũng chỉ móc "o". Cụm "ua", "ui", "uu", "oi" móc chữ đầu, còn cụm "io", "oa" móc chữ sau. Ở cụm khác, w không làm gì và tạm tắt cả từ. Phím w cũng bỏ mũ ("â" + `w` → "ă").
- **Engine tự sửa "ưo"/"uơ" thành "ươ"** (`checkGrammar`) khi sau "uo" có n, c, i, m, p hoặc t.
- **w đứng riêng → ư** (`checkForStandaloneChar`) không có ở Simple Telex 1. Luật này áp khi w đứng đầu từ, khi w đứng sau đúng một phụ âm trừ w, e, y, f, j, k, z (danh sách `_standaloneWbad` có lẫn e và y) và khi w đứng sau tr, th, ch, nh, ng, kh, gi, ph, gh. Gõ w lần nữa thì về chữ "w".
- **dd → đ** (`insertD`). Chữ d thứ hai có thể đứng sau nguyên âm và phụ âm cuối ("did" → "đi"). Có một luật lạ: engine luôn nhận d sau một phụ âm khác và gỡ cờ tạm tắt (B19).
- **`[` → ơ, `]` → ư.** Gõ đúp thì ra ngoặc. Ngoặc là ranh giới từ.
- **w → qu không bao giờ chạy ở Telex.** Chữ w đầu từ đã thành "ư" trước khi engine xét gõ tắt. Gõ `ww` thì bật cờ tạm tắt, mà gõ tắt cần cờ này tắt. Simple Telex 1 thì có w → qu (mục 2.5).

Lynk Key làm theo D23, D26, D27, D28 và D35. Lynk Key khác OpenKey ở "uơ"/"ươ" (B4, D35) và ở `[ ]` (D27).

### 2.2 Phím dấu thanh s f r x j và z

- Phím dấu thanh chỉ có tác dụng khi đuôi từ khớp mẫu vần `_vowelForMark`, nếu không thì nó là chữ ("b" + `s` → "bs"). Gõ phím dấu thanh khác thì đổi dấu. Phím dấu thanh gõ được cả sau phụ âm cuối ("vieetj" → "việt").
- `checkCorrectVowel` chặn f, r, x khi vần kết thúc bằng c hoặc t, nhưng không chặn với p ("cap" + `f` → "càp", B5).
- **Phím z xoá dấu thanh** (`removeMark`) nhưng không xoá mũ hay móc. Khi từ không có dấu, z là chữ.

Lynk Key làm theo D31 (vần tắc chỉ mang sắc hoặc nặng) và D40 (Chữ dựng sẵn và phím z).

### 2.3 Gõ đúp để giữ chữ gốc

**OpenKey:**

- Gõ lại cùng phím dấu thanh, phím mũ, w hoặc d thì engine bỏ biến đổi và thêm phím đó như chữ: "as" + `s` → "as", "â" + `a` → "aa", "đ" + `d` → "dd", "ư" (w đứng riêng) + `w` → "w".
- Sau gõ đúp, cờ tạm tắt bật. Cờ này cũng là cờ "từ sai chính tả", nên phím biến đổi gõ sau đó đều là chữ ("tess" + `t` → "test").
- Khi bật kiểm tra chính tả, mỗi lần thêm chữ hay Backspace, engine kiểm lại phần chữ đang có và đặt cờ theo kết quả. Chữ còn lại sau gõ đúp thường không hợp lệ, nên khoá thường giữ tới hết từ. Nhưng khi Backspace đưa từ về lại chữ hợp lệ thì khoá mở ("nhâmf" ⌫ → "nhâm", rồi `f` đặt dấu). Kết luận này rút từ đọc mã, chưa chạy.
- Ngoại lệ là "oo": "ô" + `o` → "oo" không bật cờ, để gõ được "thoòng". Vì vậy "xooongf" → "xoòng".
- Bộ đệm phím gốc bớt một phím sau gõ đúp ("car", không phải "carr"), nên lần khôi phục sau trả về đúng chữ đang hiển thị.

**Lynk Key (D26 (Gõ đúp phím dấu)):** Lynk Key dùng cùng luật, kể cả với phím biến đổi và VNI ("a11" → "a1"). Lynk Key cũng có cùng ngoại lệ "ooo". Về Backspace, Lynk Key mở khoá khi ⌫ xoá chữ của phím gõ đúp ("nhâmf" ⌫ rồi `f` → "nhầm", "aaa" ⌫ a → "â"). Điều kiện mở khoá khác OpenKey: Lynk Key xét chữ đó đã bị xoá chưa, còn OpenKey xét từ đã về lại chữ hợp lệ chưa. Kết quả vẫn trùng ở các ca đã xem. Khi chữ của phím gõ đúp còn hiện, từ không phải tiếng Việt nên OpenKey vẫn khoá. Khi phần còn lại không hợp lệ, D30 (Kiểm tra chính tả) của Lynk Key vẫn khoá.

### 2.4 VNI

- Phím 1 đến 5 lần lượt là sắc, huyền, hỏi, ngã, nặng. Phím 6 đặt mũ cho a, e hay o gần cuối từ nhất. Phím 7 đặt móc cho o và u (cả "uo" → "ươ"), phím 8 đặt trăng cho a, phím 9 tạo đ và phím 0 xoá dấu. Gõ đúp số thì huỷ như Telex.
- Số gõ khi bộ đệm rỗng và Shift+số đều là ranh giới từ, nên "2024" đi thẳng.
- Ở VNI, w là chữ, nên gõ tắt w → qu có tác dụng ("wen␣" → "quen␣").
- Khi phím 7 gặp "a" không có "u" đứng trước hay phím 8 gặp "o" hoặc "u", engine báo "đã xử lý" mà không đổi gì và không ghi phím. Phím vẫn ra ứng dụng, nên bộ đệm lệch với màn hình (B13, suy luận).

Lynk Key làm theo D36 và D23. Lynk Key khác OpenKey ở B13.

### 2.5 Simple Telex

OpenKey có hai biến thể. Ở cả hai, phím dấu thanh, aa/ee/oo, aw/ow/uw, dd và z giống Telex. Bảng dưới ghi các điểm hai biến thể khác Telex.

| | Telex | Simple Telex 1 | Simple Telex 2 |
|---|---|---|---|
| `[` → ơ, `]` → ư | có | không (ngoặc là ký tự thường, kết thúc từ) | không |
| w đứng riêng → ư | có | **không**, vì w chỉ biến đổi sau a/o/u | có |
| w → qu khi bật gõ tắt phụ âm đầu | không bao giờ (mục 2.1) | **có**, vì w đầu từ còn là w | không |

Mã không có khác biệt nào khác. Lần đọc đã tìm mọi nhánh theo kiểu gõ trong `Engine.cpp` và `DataType.h`.

Telex đơn giản của Lynk Key (D29) theo Simple Telex 1 nhưng bỏ w → qu, vì D23 chỉ cho w → qu ở VNI. Telex đơn giản có sẵn của macOS hoạt động ra sao thì chưa kiểm chứng. Apple cũng không có tài liệu về kiểu gõ này. Khi trang so sánh M10 cần, có thể đo bằng `scripts/selftest/typing/run.sh --source com.apple.inputmethod.VietnameseIM.VietnameseSimpleTelex`.

### 2.6 Đặt dấu kiểu mới, kiểu cũ

Hai hàm xử lý là `handleModernMark` và `handleOldMark`. Engine bỏ "u" sau "q" và "i" sau "g" khỏi cụm nguyên âm (`findAndCalculateVowel`), còn "gì" đi qua một nhánh riêng.

Kiểu mới đặt dấu như sau:

- Một nguyên âm thì đặt dấu trên chính nó. Cụm oai, oeo, uyu, uya đặt dấu ở giữa. Cụm oi, ai, ui, ay và cụm có chữ thứ hai là o/u đặt dấu ở chữ đầu.
- Cụm bắt đầu bằng o/u (oa, oe, uy, uê…) đặt dấu ở chữ sau, tức **hoà, hoè, thuý**.
- Cụm iê, yê, uô, ươ đặt dấu ở chữ thứ hai nếu sau đó còn phụ âm hoặc nguyên âm.
- Cụm ia, iu, io đặt dấu ở chữ đầu. Cụm ua không có q và không có phụ âm cuối đặt dấu ở chữ đầu ("mùa"), còn có q thì đặt ở chữ sau ("quá"). Cụm oo đặt dấu ở chữ cuối ("xoòng").

Với kiểu cũ, dấu mặc định đặt ở nguyên âm đầu. Cụm ba nguyên âm và cụm có phụ âm cuối hợp lệ đặt dấu ở chữ thứ hai. Cụm có ê hay ơ đặt dấu ở chính chữ đó. Kết quả là **hòa, hòe, thúy**. Hai kiểu chỉ khác ở oa, oe, uy không có phụ âm cuối.

Điểm lạ trong mã ở mục này là B2, B3 và B4. Lynk Key làm theo D15.

### 2.7 Đặt dấu tự do

- Sau mỗi phím, nếu từ có dấu thanh, engine gỡ ra và đặt lại theo cụm nguyên âm hiện tại (`checkGrammar`): "ho" + `f` → "hò", thêm `a` → "hoà".
- Biến `vFreeMark` nghĩa ngược với tên: bật thì **không** đặt lại dấu. Bản macOS luôn gán 0 khi khởi động (`OpenKey.mm`), nên trên thực tế dấu luôn đặt lại và nút "FreeMark" chỉ có tác dụng tới lần mở app sau (B18).

Lynk Key làm theo D28, với nghĩa khác `vFreeMark`. Khi bật, phím dấu thanh gõ ở đâu cũng được. Khi tắt, phím dấu thanh phải gõ sát nguyên âm.

### 2.8 Kiểm tra chính tả âm tiết

`checkSpelling` chạy sau mỗi phím mà engine thêm như chữ. Ở ranh giới từ, hàm chạy thêm chế độ "ép", có kiểm tổ hợp nguyên âm.

- Phụ âm đầu hợp lệ gồm ngh, ph, th, tr, gi, ch, nh, ng, kh, gh, g, c, q, k, t, r, h, b, m, v, n, l, x, p, s, d, đ. Engine thêm f, w, z, j khi bật "cho phép zfwj" hoặc f, w, j khi bật gõ tắt phụ âm đầu.
- Cụm nguyên âm dài tối đa 3 chữ. Ở chế độ ép, cụm phải nằm trong `_vowelCombine`. Mỗi mục của bảng này có cờ "được có phụ âm cuối".
- Phụ âm cuối hợp lệ gồm c, ch, m, n, ng, nh, p, t. Engine thêm g, h, k khi bật gõ tắt phụ âm cuối.
- Vần kết thúc bằng t hoặc ch không mang huyền, hỏi hay ngã.
- Hàm **không** kiểm phân bố c/k/q, g/gh, ng/ngh. Hàm cũng không kiểm p cuối với huyền/hỏi/ngã hay c cuối khi phím dấu thanh gõ trước phụ âm cuối (B5). Hàm không kiểm ă/â đứng cuối âm tiết và âm tiết tắc không dấu (B6).

Lynk Key làm theo D30 và D31. Lynk Key nhận "p" đầu từ, có các luật phân bố và bảng vần tự lập. Ở Lynk Key, vần tắc chỉ mang sắc hoặc nặng, còn vần tắc không dấu là sai. Ă và â không đứng cuối, trừ khi là chữ đứng một mình.

### 2.9 Khôi phục khi sai chính tả

- Khôi phục chỉ chạy khi kiểm tra chính tả cũng bật, ở Space hoặc phím ranh giới từ (mục 2.16). Khi cờ tạm tắt đang bật, engine thay cả từ bằng chuỗi phím gốc, rồi tầng macOS gõ thêm phím vừa nhấn ("Sunrise␣").
- Hàm còn có một điều kiện ẩn (`checkRestoreIfWrongSpelling`): engine chỉ khôi phục khi từ có nguyên âm mang dấu, mũ hoặc móc. Engine không khôi phục từ chỉ bị đổi phụ âm như đ hay Quick Telex (B7).
- Engine không khôi phục từ trùng Anh–Việt hợp lệ (car → cả, test → tét).

Lynk Key làm theo D4 và khác OpenKey ở B7.

### 2.10 Quick Telex

Gõ hai lần c, g, k, n, q, p, t thì ra ch, gi, kh, ng, qu, ph, th (`handleQuickTelex`). Luật này chạy ở **bất kỳ vị trí nào** trong từ ("conn" → "cong"), nên Quick Telex phá từ tiếng Anh có phụ âm đôi. Theo B7, engine không khôi phục từ bị phá như vậy ("connect" → "congect"). Chữ hoa của chữ đầu lấy theo phím thứ hai (B14). Lynk Key không làm Quick Telex (`docs/Decisions.md`, mục "Đã biết nhưng không làm"). Gõ tắt phụ âm (D21) là một tính năng khác.

### 2.11 Gõ tắt phụ âm

- `checkQuickConsonant` chỉ chạy khi từ có từ 2 chữ trở lên. Ở đầu từ, f → ph, j → gi, w → qu. Ở cuối từ, sau nguyên âm, g → ng, h → nh, k → ch. Chữ thứ hai của phụ âm mở rộng chỉ viết hoa khi cả chữ gốc lẫn chữ kế tiếp đều hoa ("Fan" → "Phan", "FAN" → "PHAN").
- Gõ tắt chạy ở Space và Return , . / ; ' \ - = (`_macroBreakCode`), không chạy ở Tab, Esc hay mũi tên.
- Thứ tự ở Space là macro, rồi gõ tắt, rồi khôi phục, theo kiểu "nếu không thì". Khi gõ tắt chạy được thì engine không khôi phục.
- Khi bật gõ tắt, kiểm tra chính tả nới ra: f, j, w thành phụ âm đầu, còn g, h, k thành phụ âm cuối. Vì vậy "big␣" → "bing␣" và engine không kiểm lại (B9). Trong lúc gõ, chữ hiện ra chưa mở rộng ("fán"). Engine chỉ thay chữ ở Space.
- Telex không có w → qu (mục 2.1), còn Simple Telex 1 và VNI có.

Lynk Key làm theo D21 và D23. Theo D21, Lynk Key mở rộng rồi kiểm lại, nếu không hợp lệ thì khôi phục. Gõ tắt của Lynk Key chạy ở mọi ranh giới từ của D4 và dùng cùng luật chữ hoa.

### 2.12 Cho phép z, f, w, j

Tuỳ chọn này chỉ nới kiểm tra chính tả, không đổi chữ. Ở Telex, w đầu từ đã thành "ư" trước khi engine xét, nên "cho phép w" không có tác dụng ở Telex. OpenKey cho bật tuỳ chọn này cùng gõ tắt phụ âm. Khi đó gõ tắt chạy trước.

Lynk Key làm theo D22. Ở Lynk Key, hai tuỳ chọn loại trừ nhau. Giao diện ghi chú rằng "w" không có tác dụng với Telex.

### 2.13 Chữ hoa, Caps Lock

Mỗi chữ có cờ hoa riêng. Shift hay Caps Lock đều ra chữ hoa. Bật cả hai cùng lúc vẫn ra chữ hoa. Phím biến đổi không đổi kiểu hoa của chữ bị biến đổi ("Dd" → "Đ", "dD" → "đ"). Riêng w đứng riêng lấy kiểu hoa của phím w. Khôi phục giữ chữ hoa như đã gõ. Lỗi liên quan là B4 và B14.

Lynk Key làm theo D34.

### 2.14 Chữ số

Ở Telex, số giữa từ là chữ và làm từ sai chính tả. Số gõ khi bộ đệm rỗng và Shift+số là ranh giới từ. Chữ số ở VNI nằm ở mục 2.4.

### 2.15 Từ dài

Bộ đệm có 32 phần tử. Khi tràn, engine dịch bộ đệm sang trái và lưu phần đầu ra một danh sách phụ (`_longWordHelper`). Bộ đệm phím gốc dịch theo nhịp riêng, nên khôi phục từ dài hơn 32 có thể sai (B15, suy luận).

Lynk Key làm theo D33.

### 2.16 Ranh giới từ

Các ranh giới từ dưới đây rút từ `_breakCode` và nhánh đầu của `vKeyHandleEvent`.

- Các phím có khôi phục gồm Space, Esc, Tab, Enter, Return, bốn mũi tên và các phím , . / ; ' \ - = cùng backtick, kể cả khi có Shift (? : " | _ + ~ < >). Nhấn chuột chỉ reset, vì tầng macOS bỏ qua kết quả.
- Shift+số (! @ # $ % ^ & * ( )) và mọi tổ hợp có ⌘, ⌃, ⌥, Fn không khôi phục, nên "Sunrise!" giữ chữ đã biến đổi (B10).
- Space không reset ngay mà đếm số dấu cách để Backspace quay lại (mục 2.17).
- Khi phím không in ra (Tab, mũi tên) gây khôi phục, tầng macOS gõ chuỗi khôi phục rồi gửi lại chính phím đó.

Lynk Key làm theo D4 (ý "Ranh giới từ") và D21. Ở Lynk Key, mọi ký tự kết thúc từ có in ra đều khôi phục và chạy gõ tắt. Mũi tên, Esc, chuột và tổ hợp ⌘/⌃/⌥ chỉ reset, vì con trỏ có thể đã đi chỗ khác.

### 2.17 Backspace và lịch sử từ

- Backspace bỏ một chữ hiển thị cùng dấu thanh nằm trên chữ đó và một phím gốc, rồi `checkGrammar` dời dấu còn lại (nếu có) về đúng chỗ. Ở kiểu đặt dấu mới (mặc định), dấu của "hoà" nằm trên "à", nên "hoà" ⌫ → "ho". Ở kiểu cũ, "hòa" ⌫ → "hò". Kết luận này rút từ đọc nhánh `KEY_DELETE` của `vKeyHandleEvent`, chưa chạy. Lynk Key ra cùng chữ ở cả hai ca (D32) nhưng không dời dấu còn lại về chỗ khác. Chữ tạo từ nhiều phím ("ệ" = e, e, j) làm hai bộ đệm lệch (suy luận).
- Khi bộ đệm rỗng hoặc Backspace xoá dấu cách vừa gõ, engine lấy từ trước ra khỏi lịch sử để sửa tiếp ("viet␣" ⌫ `j` → "việt"). Engine xoá lịch sử ở Enter, Tab, mũi tên, Esc, chuột và tổ hợp phím. Từ lấy ra chỉ có bộ đệm chữ, không có phím gốc (B12).
- OpenKey không có "Thêm dấu cho từ đã gõ". Khi bộ đệm rỗng, chẳng hạn sau khi click vào chữ có sẵn, phím dấu là chữ ("hoc" + `j` → "hocj").

Lynk Key làm theo D32 và D20. Theo D32, mốc khôi phục là chữ đang hiển thị. Theo D20, Lynk Key không có lịch sử từ, trừ từ D4 vừa khôi phục sau gõ đúp và chữ vừa xoá khỏi từ D4 để nguyên rồi gõ lại. Phím đầu tiên khi bộ đệm trống đọc lại chữ trước con trỏ.

### 2.18 Mũi tên, chuột, tổ hợp phím

Mũi tên, chuột và tổ hợp phím đều reset bộ đệm, riêng mũi tên còn khôi phục (mục 2.16). Tổ hợp có ⌘/⌃/⌥ reset, nhưng tổ hợp với phím dấu câu còn chạy khôi phục (B11, suy luận). Lynk Key làm theo D4.

### 2.19 Smart switch

Smart switch lưu chế độ Việt/Anh (cùng bảng mã) theo bundle ID (`SmartSwitchKey.cpp`, `OpenKey.mm`). OpenKey ghi app gặp lần đầu theo chế độ hiện tại. Khi người gõ đổi chế độ, OpenKey cập nhật chế độ cho app đang dùng. Độ dài bundle ID lưu trong 1 byte, nên ID dài hơn 255 bị cắt.

Lynk Key không làm tính năng này (D5, D2). Lynk Key chỉ có một input mode tiếng Việt, còn tiếng Anh gõ bằng U.S. Tuỳ chọn macOS "Tự động chuyển sang nguồn đầu vào của tài liệu" đảm nhận phần nhớ nguồn theo cửa sổ (N1 (Không làm lại việc hệ thống đã có)).

### 2.20 Macro, viết hoa đầu câu, bảng mã, chuyển mã

Macro tra cụm vừa gõ ở Space hoặc dấu câu. Macro có thể tự viết hoa theo kiểu gõ và chạy cả ở chế độ Anh. Tính năng viết hoa chữ đầu chạy sau ". " hoặc Enter. OpenKey có các bảng mã TCVN3, VNI-Windows, Unicode tổ hợp, CP1258 và công cụ chuyển mã. Lynk Key không làm các tính năng này (D3) và chỉ xuất NFC.

## 3. Lỗi và điểm lạ (B1–B19)

Các mục dưới rút từ đọc mã. Mục ghi "(suy luận)" là chưa chạy để xác nhận. Đây là danh sách để Lynk Key **tránh**. Mã B1–B19 cố định. Mã nguồn của Lynk Key (`VietEngine.swift`, `VNITests.swift`) dẫn theo các mã này.

- **B1.** Khi w, `[` hoặc `]` là phím đầu từ, `checkForStandaloneChar` đọc phần tử ngay trước đầu mảng bộ đệm. Đây là hành vi không xác định trong C++. Kết quả thường vẫn đúng nhờ nhánh bộ đệm rỗng chạy sau.
- **B2.** Nhánh iê/yê của `handleModernMark` dùng AND bit thay cho so bằng, nên khớp cả chữ có mã trùng bit với e. Các luật chạy sau che hậu quả của lỗi này (suy luận).
- **B3.** Trong `handleModernMark`, hai nhóm điều kiện ("ch/nh/ng sau iê", nhóm "ia/ya/ua") luôn sai vì so cùng một vị trí với hai chữ khác nhau. Đây là mã chết.
- **B4.** `insertW` kiểm "th" và "q" trước "uo" bằng giá trị kèm cờ hoa, nên "thuowr" → "thuở" nhưng "THUOWR" → "THƯỞ". Chỉ "th" có ngoại lệ, nên "huow" → "hươ" thay vì "huơ". Lynk Key làm theo D35.
- **B5.** Ràng buộc giữa dấu thanh và âm cuối tắc không nhất quán. Lúc gõ phím dấu thanh, engine chặn f/r/x với c, t, ch nhưng không chặn với p ("capf" → "càp"). Khi phím dấu thanh gõ trước phụ âm cuối, chỉ `checkSpelling` kiểm, mà hàm này chỉ chặn t và ch ("carc" → "cảc", suy luận). Theo chính tả, vần p, t, c, ch chỉ mang sắc hoặc nặng.
- **B6.** Engine không kiểm phân bố c/k/q, g/gh, ng/ngh và ă/â đứng cuối (mục 2.8).
- **B7.** Engine chỉ khôi phục khi có nguyên âm mang dấu/mũ/móc, nên "pdd␣" → "pđ␣" (suy luận) và "connect␣" → "congect␣".
- **B8.** Khi bật gõ tắt phụ âm, nhánh dấu câu gọi gõ tắt thay vì kiểm chính tả ở chế độ ép. Vì vậy engine không khôi phục từ có tổ hợp nguyên âm sai khi theo sau là dấu phẩy, nhưng có khôi phục khi theo sau là Space (suy luận).
- **B9.** Gõ tắt phụ âm chạy trước và chặn khôi phục. Kiểm tra chính tả bị nới, nên "big" → "bing".
- **B10.** Tập phím kết thúc từ không nhất quán: "Sunrise," khôi phục, còn "Sunrise!" thì không.
- **B11.** ⌘ với phím dấu câu (⌘, ⌘. ⌘/) sau một từ sai chính tả vẫn khôi phục và gõ thêm dấu câu. Phím tắt gốc có thể bị nuốt (suy luận từ `vKeyHandleEvent`, `OpenKeyCallback`).
- **B12.** Khi Backspace qua dấu cách lấy từ khỏi lịch sử, engine không khôi phục bộ đệm phím gốc. Ví dụ "nhaf␣x" ⌫ ⌫ rồi `k␣` xoá "nhàk" mà chỉ ghi lại "k" (suy luận). Bài học cho D20 là mốc khôi phục là chữ đang hiển thị cộng phím mới gõ.
- **B13.** Ở VNI, 7 sau "a" và 8 sau "o"/"u" làm bộ đệm lệch với màn hình. Chuỗi "a71" có thể mất ký tự (suy luận).
- **B14.** Quick Telex đổi "Cc" thành "ch" và mất chữ hoa, trong khi bộ đệm ghi "Ch" (suy luận).
- **B15.** Khi từ dài hơn 32, hai bộ đệm dịch theo nhịp khác nhau, nên khôi phục có thể sai vùng (suy luận).
- **B16.** Mọi ứng dụng dùng chung trạng thái toàn cục. Bảng toàn cục bị ghi thêm khoá rỗng trên đường nóng, vì engine tra bảng bằng `[]` của `std::map` (`checkSpelling`, `canHasEndConsonant`). Cách làm này không an toàn đa luồng.
- **B17.** Engine dựa trên mã phím vật lý, nên gõ sai với bố cục không phải QWERTY nếu không bật "layout compat".
- **B18.** Nút FreeMark lưu được giá trị nhưng app ghi đè 0 khi khởi động.
- **B19.** Luật "d sau phụ âm" gỡ cờ tạm tắt, làm từ đã sai bị biến đổi tiếp ("pd" + `d` → "pđ"). Mục đích của luật này không rõ.

## 4. Đối chiếu với test của XKey (05/11/2026)

XKey chạy trên macOS và theo giấy phép MIT. Commit đã đọc ghi ở `docs/internal/research/external-test-inputs/README.md` mục 5.10. Mã của XKey ghi rằng engine của họ là bản chuyển engine OpenKey sang Swift, nên test của XKey cho thấy hành vi kiểu OpenKey ở chỗ XKey chưa đổi. Bảng dưới ghi các điểm rút từ lần so ca thử (`docs/internal/research/external-test-inputs/README.md` mục 1, lớp A). Cột OpenKey có từ đọc mã. Cột XKey là đáp án trong test của XKey. Cột Lynk Key là đầu ra engine của Lynk Key. Theo D10, test của XKey chỉ dùng để tìm ca đáng xem lại.

| Hành vi | OpenKey (đọc mã) | XKey (test của họ) | Lynk Key |
|---|---|---|---|
| Khoá sau gõ đúp, rồi Backspace | Khoá mở lại khi phần còn lại hợp lệ (mục 2.3). Khi tắt kiểm tra chính tả thì khoá còn (suy luận). | "nhaamff⌫f" → "nhầm", "ddd⌫d" → "đ" | Theo D26, ⌫ xoá chữ của phím gõ đúp thì mở khoá: "nhaamff⌫f" → "nhầm", "ddd⌫d" → "đ". |
| "ooo" rồi phím dấu | Không khoá sau "ooo", nên phím dấu vẫn đặt dấu ("pooor" giữa từ hiện "poỏ", suy luận). | Khoá cả sau "ooo", nên "pooor" → "poor". Test của XKey gọi hành vi cũ là lỗi. | Theo D26, Lynk Key có ngoại lệ "ooo" như OpenKey, nên "pooor" giữa từ hiện "poỏ". Khi kết thúc từ, D4 khôi phục "poor␣". Chuỗi "xooongf" → "xoòng". |
| Móc trên "uo" cuối từ (VNI "nuo7", Telex "nuow") | luôn "ươ", trừ sau "th", "q" (B4) | "nuo7" → "nươ" | Theo D35, "nuo7" → "nuơ". Gõ thêm chữ thì "nuo7c" → "nươc". |
| Âm cuối k | không hợp lệ, trừ khi bật gõ tắt phụ âm cuối | hợp lệ sau mọi nguyên âm ("desk" → "dék", "oaks" → "oák") | Theo D31, k cuối chỉ hợp lệ sau ă (Đắk Lắk). "oaks" giữ nguyên. "desk" giữa từ hiện "dék", rồi khi kết thúc từ thì khôi phục "desk". |
| Backspace qua dấu cách rồi gõ tiếp | lấy từ trước khỏi lịch sử rồi nối phím vào (B12) | cũng có lịch sử từ | Theo D20, Lynk Key không có lịch sử từ, trừ từ D4 vừa khôi phục sau gõ đúp ("boorr␣⌫⌫r" → "bổ") và chữ vừa xoá khỏi từ D4 để nguyên rồi gõ lại ("their␣⌫⌫⌫ir" → "their"). Phím đầu tiên đọc lại chữ trước con trỏ ("du␣⌫j" → "dụ"). Chữ cái chỉ nối vào khi từ ghép còn hợp lệ ("ba␣⌫nj" → "bạn"); nếu không, chữ cái bắt đầu từ mới ("ddi␣⌫hocj" → "đihọc"). |

## 5. Ca Lynk Key cố ý khác OpenKey

Kết quả mong đợi theo chính tả và `docs/Decisions.md` (D10). Cấu hình là mặc định của D15, trừ khi dòng ghi khác. Mọi ca này nằm trong test của engine (`Packages/LynkKeyEngine/Tests/LynkKeyEngineTests`), trừ dòng ghi "chưa có test". Ca kiểm từng tính năng mà Lynk Key và OpenKey cho cùng kết quả cũng nằm trong các test đó.

| Chuỗi phím | Lynk Key | OpenKey | Căn cứ | Test |
|---|---|---|---|---|
| `Sunrise!` (và mọi dấu câu) | `Sunrise!` | giữ chữ đã biến đổi | D4; B10 | `EnglishVietnameseTests.everyPrintedBoundaryRestores` |
| `Sunrise←` (mũi tên) | `Sủnise` (chỉ reset) | khôi phục | D4 | `EnglishVietnameseTests.resetDoesNotRestore` |
| `pdd␣` | `pdd␣` | `pđ␣` | D4, D31; B7, B19 | `EnglishVietnameseTests.restoreAtBoundary` |
| `THUOWR`, `huow` | `THUỞ`, `huơ` | `THƯỞ`, `hươ` | D35, D34; B4 | `TransformTests.hornedUO` |
| `a71␣` (VNI) | `a71␣` | có thể mất ký tự | D36; B13 | `VNITests.digitsAsCharacters` |
| từ dài hơn 7 chữ cái + `␣` | giữ nguyên, không mất chữ | có thể sai khi quá 32 | D33; B15 | `EditingTests.sevenLetters` |
| `big␣` (gõ tắt phụ âm bật) | `big␣` | `bing␣` | D21; B9 | `ShortcutTests.consonantShortcuts` |
| `bak␣` (gõ tắt phụ âm bật) | `bak␣` | `bach␣` | D31 | `ShortcutTests.consonantShortcuts` |
| `capf␣` | `capf␣` | `càp␣` | D31; B5 | `SpellingTests.stopFinals` |
| `ghus` | `ghus` | `ghú` (suy luận) | D31; B6 | `SpellingTests.initialDistribution` |
| `u[` (Telex đơn giản), `[ ]` ở Telex | ngoặc là dấu câu | `[` → ơ ở Telex | D27 | `TransformTests.simpleTelexW`, `EnglishVietnameseTests.bracketsArePunctuation` |
| `wen␣` (Telex đơn giản, gõ tắt phụ âm bật) | `wen␣` | `quen␣` (Simple Telex 1) | D29, D23 | `ShortcutTests.simpleTelexWithConsonantShortcutsHasNoWToQu` |
| chữ có sẵn `hoc` + `j` | `học` | `hocj` | D20 | `SeedTests.seeded` |

## Nguồn

- OpenKey: https://github.com/tuyenvm/OpenKey, commit `89c2fd3`.
- XKey: https://github.com/xmannv/xkey (commit và giấy phép ghi ở `docs/internal/research/external-test-inputs/NOTICE.md`).
