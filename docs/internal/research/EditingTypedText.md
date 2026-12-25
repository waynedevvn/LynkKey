# Sửa chữ khi gõ: người gõ sửa thế nào, Lynk Key hỏng ở đâu và vì sao

Người gõ tiếng Việt sửa chữ theo nhiều cách: đổi dấu trong từ đang gõ, ⌫ về từ vừa gõ để thêm dấu, dùng mũi tên vào giữa một từ cũ hay xoá cả từ gõ lại. Tài liệu này lập ma trận các cách sửa đó thành chuỗi phím có đáp án, ghi Lynk Key hiện tại ra gì (mô phỏng offline), gom các chỗ hỏng theo nguyên nhân rồi đo các phương án sửa trong mô phỏng người gõ. Quyết định nằm ở [`docs/Decisions.md`](../../Decisions.md). Phương án d đã thành luật D26 (Gõ đúp phím dấu), còn các phương án khác ở mục 4.4 vẫn là đề xuất. Người góp mã đọc tài liệu này trước khi đổi cách Lynk Key xử lý ⌫, mũi tên và đổi dấu sau khi từ đã chốt.

## Hiện trạng (20/12/2026)

Trong file này, "engine để nguyên" một phím nghĩa là engine trả `.passThrough` cho phím đó. Bộ gõ tự chèn ký tự của phím như vậy bằng `insertText` (N3). Đường gửi đó không đổi các số đo và dự đoán dưới đây về lỗi của engine.

- **Trong từ đang gõ, Lynk Key sửa tốt.** Lynk Key ra đúng ở 17/21 ca khi người gõ đổi dấu, xoá dấu, đặt dấu ở cuối hay giữa từ (D28 (Đặt dấu tự do)), gõ nhầm chữ rồi ⌫ hoặc gõ chữ thừa làm sai chính tả rồi ⌫ trước dấu cách. Bốn ca hỏng do hai luật. Theo D33 (Độ dài từ), từ đã quá 7 chữ không quay lại. Theo D32 (Backspace), ⌫ xoá chữ và mốc khôi phục sau ⌫ là chữ đang hiện.
- **⌫ xoá chữ của phím gõ đúp thì mở khoá (phương án d, luật D26 (Gõ đúp phím dấu)).** Người lỡ gõ đúp phím dấu ("carr" ra "car") xoá chữ thừa bằng ⌫ rồi gõ lại dấu thì ra "cả". Nếu khoá còn sau ⌫ (K4) thì K4 là nguyên nhân ngõ cụt lớn nhất trong mô phỏng. K4 chiếm 60% số ngõ cụt ở cấu hình gốc và đứng đầu ở 42/45 cấu hình (mục 4.3). Độ lớn này phụ thuộc tỉ lệ lỡ gõ đúp phím dấu, là một số giả định không có nguồn (mục 4.4).
- **Từ đã bị khôi phục thì không sửa lại được (K1).** Số đo ở ý này lấy trước khi D4 giữ chữ đọc được ("đep", "viêt") và từ gõ nhầm có phím giống tiếng Việt ("đúngg"); "tôt" vẫn là K1. Khi kết thúc từ, D4 (Từ nước ngoài) trả từ không hợp lệ về đúng phím đã gõ ("ddungsg"). Mọi cách sửa sau đó đọc chữ này như chữ cái (D20 (Thêm dấu cho từ đã gõ)), nên engine để nguyên phím dấu ("ddungss"). Ca hay gặp nhất là **từ vần tắc quên dấu thanh** ("đep", "viêt", "tôt", "đươc"). D31 (Âm tiết tiếng Việt hợp lệ) cho các từ này là không hợp lệ, nên D4 khôi phục "đep" thành "ddep", rồi ⌫ thêm `j` ra "ddepj". K1 chiếm 21% số ngõ cụt khi đo với khoá gõ đúp còn sau ⌫ (mục 4.3). K1 đứng đầu khi mọi lỗi đều sửa sau dấu cách. Ở ứng dụng bật tự sửa chính tả của macOS, K1 phần lớn không tới tay người gõ, vì hệ thống sửa từ đã khôi phục thành từ đúng. Hệ thống cũng có ca sửa sai (Notes đổi "ddep" thành "đé"). Ở ứng dụng không có tự sửa thì K1 vẫn còn ([`docs/internal/Compatibility.md`](../Compatibility.md) mục 6.1). Khi người gõ ⌫ lùi vào từ đó rồi gõ lại đúng chữ vừa xoá, Lynk Key tính như gõ lại các phím từ đầu (D20, ý "Gõ lại chữ vừa xoá"), nên B31 và X4 ra "đúng". Các ca K1 khác vẫn hỏng.
  - Ma trận và mô phỏng không mâu thuẫn. Ở Telex, sửa sau dấu cách **theo chữ trên màn hình**, tức xoá tới chỗ còn đúng rồi gõ tiếp, đúng ngay lần đầu 1116/1117 lần. Sửa **theo phím đã nhớ** như trong ma trận, tức ⌫ qua dấu cách rồi gõ phím dấu còn thiếu, đúng 929/1086 lần. Mô phỏng chỉ có cách thứ nhất thì ra 99,4–100%, vì cách đó không chạm K1.
- **Từ tiếng Anh gõ nhầm một chữ rồi ⌫ trong từ bị hỏng (K3).** D32 đặt mốc khôi phục là chữ đang hiện. Ở từ tiếng Anh, chữ đang hiện là chữ Telex dở ("ưindows"). Phép đo trên 380 từ tiếng Anh mà Lynk Key giữ nguyên khi gõ thẳng cho thấy: thêm một chữ thừa cuối từ rồi ⌫ thì 93 từ hỏng ("with" → "ưith", "deep" → "dêp", "server" → "sẻver"). Hệ quả này là câu hỏi mở trong sổ quyết định, chưa ghi ở D32. D4 không hứa giữ từ tiếng Anh vì tiếng Việt thắng. D26 cũng đã chấp nhận làm hỏng một số từ. Vì vậy đây là chỗ cần chọn, không phải lỗi so với sổ. Trong mô phỏng, K3 không quá 3% số ngõ cụt (mục 4.3).
- **Chế độ gạch chân không có cách sửa nào sau khi từ đã chốt (K7).** Trong từ, gạch chân sửa như thay tại chỗ (đặt dấu tự do vẫn chạy). Mọi cách sửa sau dấu cách hay sau mũi tên mà thay tại chỗ làm được (33 ca) đều hỏng ở gạch chân, vì D20 không chạy ở chế độ đó (D13 (Gạch chân là đường lui cuối cùng)). Telex của Apple cũng vậy (đã đo ở Sublime Text và Notes). Đây là điều người dùng chế độ gạch chân gặp khi họ nói "không đặt dấu tự do được".
- **Phương án đo được** (số ngõ cụt mỗi 1000 từ ở bảng mục 4.2):
  - (d) ⌫ xoá chữ của phím đúp thì mở khoá D26. Phương án này đã chọn và là luật của Lynk Key. Ngõ cụt giảm ở mọi hồ sơ. Phương án không thêm lời gọi vào app (test bộ gõ `InPlaceComposerTests.backspaceReleasesDoubleLock`).
  - (b) Lynk Key nhớ phím của từ D4 vừa khôi phục và chỉ dùng chúng trong lần đọc D20 sẵn có. Phương án không thêm lời gọi nhưng phải đổi D20 ("không giữ lịch sử từ") và D4 (mốc khôi phục). Đánh đổi là 11/100 từ tiếng Anh vừa khôi phục, khi ⌫ rồi thêm s, ra chữ Việt ("boot␣⌫s" → "bốt").
  - (c) Mốc sau ⌫ theo phím ở phần đuôi engine để nguyên chỉ sửa từ tiếng Anh (93 → 1 từ hỏng) và gần như không đổi số ngõ cụt.
- **Cần đo thật:** có ba điều. Thứ nhất là chọn cả từ rồi gõ lại. Thứ hai là vị trí con trỏ sau khi thay cả từ quanh con trỏ (H7). Thứ ba, để biết mọi con số trên lớn cỡ nào, cần tỉ lệ lỡ gõ đúp phím dấu và tỉ lệ sửa theo phím (mục 5).

## 1. Hồ sơ người gõ

Bốn hồ sơ dưới đây dùng để gắn nhãn kịch bản và làm đầu vào cho mô phỏng ở sau. Số đo lấy từ Dhakal và cộng sự, "Observations on Typing from 136 Million Keystrokes", CHI 2018 (bảng 3; DOI 10.1145/3173574.3174220). Bài báo đo 168.000 người gõ chép câu tiếng Anh trong trình duyệt. Tỉ lệ gõ thay chữ, bỏ sót và thừa chữ tính trên mẫu 783 người. Bài báo đo người gõ tiếng Anh, không có Telex. Chỗ nào nói về Telex là giả định.

| Hồ sơ | Số đo từ bài báo | Thói quen sửa giả định cho tiếng Việt |
|---|---|---|
| **M** — người mới học gõ | Nhóm chậm (10% chậm nhất, dưới khoảng 26 WPM): 20,9 WPM; khoảng cách giữa hai phím trung bình 481 ms; phím xoá chiếm 9,05% số phím; gõ thay chữ 3,72%, bỏ sót 1,29%, thừa 0,80%; gõ chồng phím 7,6%. | Giả định rằng người mới hay quên dấu thanh hay mũ, móc rồi sửa sau dấu cách hoặc sau cả câu. Họ kỳ vọng ⌫ xoá dấu chứ không xoá chữ và ít dùng đặt dấu tự do. |
| **T** — người gõ thường | Toàn bộ: 51,6 WPM; 239 ms; phím xoá 6,31%; lỗi để lại 1,17%; 1,17 phím mỗi ký tự; gõ chồng phím 25%. | Giả định rằng người gõ thường sửa ngay trong từ hoặc ⌫ qua dấu cách. Đôi khi họ dùng mũi tên hay click để sửa từ cũ. |
| **Đ** — người gõ điêu luyện | Không có nhóm tương ứng. Gần nhất là người đã học gõ: 54,4 WPM, 224 ms, phím xoá 5,90%. | Giả định rằng người gõ điêu luyện đặt dấu tự do (dấu cuối từ, đổi dấu bằng phím dấu thanh khác), sửa ngay bằng ⌫ và gõ đúp phím dấu để giữ chữ gốc. |
| **N** — người gõ rất nhanh | Nhóm nhanh (10% nhanh nhất, trên khoảng 78 WPM): 89,6 WPM; 122 ms (độ lệch chuẩn 12 ms); phím xoá 3,40%; lỗi để lại 0,71%; thay chữ 0,84%, bỏ sót 0,49%, thừa 0,50%; gõ chồng phím 49,9% (phần lớn 40–70%), hai phím chồng nhau trung bình 30 ms, tới 100 ms. Cận dưới khoảng cách giữa hai phím của mọi người: khoảng 60 ms. | Giả định rằng ⌫ và phím sửa đi liền nhau. Đôi khi phím nảy (gõ đúp vô ý). |

- **Ngược với giả định ban đầu:** bài báo cho thấy người gõ nhanh có **ít** lỗi thừa và bỏ sót chữ hơn người gõ chậm, tính theo ký tự. Số lỗi mỗi phút không có trong bài.
- **Không có trong bài:** bài báo không có tỉ lệ cặp phím cách nhau dưới 10 ms. Cách đo trong trình duyệt chỉ chính xác khoảng 10–15 ms ([`docs/internal/research/CompetitorComparison.md`](CompetitorComparison.md) mục 3). Khoảng cách từ ⌫ tới phím kế tiếp cũng không có. Hai số này là giả định.
- **Phím xoá là phím thường dùng:** phím xoá chiếm 3–9% số phím tuỳ nhóm. Bài báo ghi thêm rằng người gõ có thể chọn bằng chuột hay mũi tên để xoá nhiều chữ một lần. Nhật ký không cho biết điều đó xảy ra bao nhiêu.
- **Số trong mô phỏng (mục 4) đều là giả định:** tỉ lệ lỗi, loại lỗi, cách phản ứng và thói quen sửa của từng hồ sơ nằm ở `SimProfile` (`Packages/LynkKeyEngine/Tests/LynkKeyEngineTests/TypistSim/SimProfiles.swift`). Các số này không lấy từ bài báo, vì bài báo không đo Telex hay cách sửa. Mục 4.3 đo xem kết luận nào đứng vững khi các số đó đổi.

## 2. Ma trận kịch bản

Ma trận dùng cấu hình mặc định của D15 (Cài đặt mặc định): Telex, kiểu mới, đặt dấu tự do, tự khôi phục và thêm dấu cho từ đã gõ.

Ký hiệu:
- `␣` là dấu cách, `⌫` là xoá lùi, `←` `→` là mũi tên (con trỏ dời một chữ), `⌥⌫` là xoá cả từ và `⏎` là Return. Phím cách nhau 200 ms trừ khi ghi khác.
- `‸` là vị trí con trỏ khi nó không ở cuối.
- Cột "Gạch chân" là chữ sau khi chốt từ.
- Cột "Hồ sơ" dùng M, T, Đ, N theo mục 1.
- Cột "Nguyên nhân" dùng mã K ở mục 3. Lynk Key ✓ nghĩa là kết quả đúng mong muốn.

### A. Trong từ đang gõ

| Mã | Phím | Mong muốn | Lynk Key hiện tại | Gạch chân | Hồ sơ | Nguyên nhân |
|---|---|---|---|---|---|---|
| A1 | `tooisf␣` | tồi | tồi | tồi | T Đ | ✓ đổi dấu |
| A2 | `bansf␣` | bàn | bàn | bàn | T Đ | ✓ |
| A3 | `masz␣` | ma | ma | ma | T Đ | ✓ xoá dấu |
| A4 | `toosiz␣` | tôi | tôi | tôi | Đ | ✓ |
| A5 | `ddusng␣` | đúng | đúng | đúng | Đ | ✓ dấu giữa từ (D28) |
| A6 | `tiengse␣`, `tisenge␣` | tiếng | tiếng | tiếng | Đ | ✓ mũ sau dấu |
| A7 | `truongwf␣` | trường | trường | trường | Đ | ✓ |
| A8 | `nhaq⌫f␣` | nhà | nhà | nhà | M T N | ✓ gõ nhầm chữ rồi ⌫ |
| A9 | `ddeo⌫pj␣` | đẹp | đẹp | đẹp | M T N | ✓ |
| A10 | `vieetk⌫j␣` | việt | việt | việt | M T N | ✓ |
| A11 | `ddungsg⌫␣` | đúng | đúng | đúng | T N | ✓ chữ thừa, ⌫ trước dấu cách (D30 (Kiểm tra chính tả) tính lại) |
| A12 | `nhuwngg⌫x␣` | những | những | những | T N | ✓ |
| A13 | `ddooiwf␣` | đời | đời | đời | Đ | ✓ đổi mũ thành móc (D28) |
| A14 | `tieeng⌫⌫⌫eengs␣` | tiếng | tiếng | tiếng | M T | ✓ |
| A15 | `tooisf␣`, phím cách nhau 8 ms | tồi | tồi | tồi | N | ✓ |
| A16 | `nhaamff⌫f␣` (phím f nảy) | nhầm | nhầm | nhầm | N M | ✓ ⌫ xoá chữ của phím đúp thì mở khoá (D26; nếu không thì "nhâmf": K4) |
| A17 | `bass⌫s␣` (phím s nảy) | bá | bá | bá | N M | ✓ như A16 (nếu không thì "bas") |
| A18 | `nghieengg⌫␣` | nghiêng | nghieeng | nghieeng | T N | K5 |
| A19 | `bans⌫f␣` (tưởng ⌫ xoá dấu) | bàn | bà | bà | M | K6 |
| A20 | `windoes⌫⌫ws␣` | windows | ưindows | ưindows | T N | K3 |
| A21 | `Sunrisr⌫e␣` | Sunrise | Sủnise | Sủnise | T N | K3 |

Phép đo thêm cho K3 dùng 380 từ tiếng Anh mà Lynk Key giữ nguyên khi gõ thẳng (danh sách ở phụ lục):
- Gõ thêm "q" cuối từ rồi ⌫ thì 93 từ hỏng. Gõ "q" giữa từ rồi ⌫ thì 36 từ hỏng.
- Gõ sai chữ cuối, ⌫ rồi gõ lại chữ đúng thì 91 từ hỏng.
- Ví dụ: "with" → "ưith", "good" → "gôd", "keep" → "kêp", "text" → "tẽt", "server" → "sẻver", "where" → "ưhere".
- `keyboarf⌫d␣` đúng ("keyboard"), vì từ quá 7 chữ đi theo D33, không qua D32.

### B. Ngay sau khi kết thúc từ, ⌫ quay lại

| Mã | Phím | Mong muốn | Lynk Key hiện tại | Gạch chân | Hồ sơ | Nguyên nhân |
|---|---|---|---|---|---|---|
| B1 | `ban␣⌫f␣` | bàn | bàn | banf | M T | ✓ / K7 |
| B2 | `bans␣⌫f␣` | bàn | bàn | bánf | M T | ✓ / K7 |
| B3 | `bans␣⌫z␣` | ban | ban | bánz | M T | ✓ / K7 |
| B4 | `Ban␣⌫f␣` | Bàn | Bàn | Banf | M T | ✓ / K7 |
| B5 | `ban.⌫f.` | bàn. | bàn. | banf. | M T | ✓ / K7 |
| B6 | `ban⏎⌫f` | bàn | bàn | banf | M T | ✓ / K7 |
| B7 | `viet␣⌫ej␣` | việt | việt | vietẹ | M T | ✓ / K7 |
| B8 | `cow␣⌫o␣` | cô | cô | cơo | M T | ✓ / K7 |
| B9 | `nguoi␣⌫wf␣` | người | người | nguoiừ | M | ✓ / K7 |
| B10 | `duong␣⌫w␣` | dương | dương | duongư | M | ✓ / K7 |
| B11 | `thuongw␣⌫f␣` | thường | thường | thươngf | M T | ✓ / K7 |
| B12 | `vieejt␣⌫s␣` | viết | viết | việts | T | ✓ / K7 |
| B13 | `khoongf␣⌫z␣` | không | không | khồngz | T | ✓ / K7 |
| B14 | `chaos␣⌫f␣` | chào | chào | cháof | T | ✓ / K7 |
| B15 | `nhaamff␣⌫⌫f␣` | nhầm | nhầm | nhâmf | N | ✓ D4 giữ "nhâmf", phím f thêm dấu cho "nhâm" (D20) / K7 |
| B16 | `duow␣⌫cj␣` | dược | dược | duơcj | M | ✓ / K7 |
| B17 | `hoc␣⌫j␣` | học | học | hocj | M T | ✓ / K7 |
| B18 | `hocf␣⌫⌫j␣` | học | học | hocj | M | ✓ / K7 |
| B19 | `muoon␣⌫s␣` | muốn | muốn | muôns | M | ✓ / K7 |
| B20 | `cach␣⌫s␣` | cách | cách | cachs | M | ✓ / K7 |
| B21 | `nhanf␣⌫⌫␣` | nhà | nhà | nhà | T N | ✓ |
| B22 | `toi␣di␣hoc␣⌫j␣` | học | học | hocj | M | ✓ / K7 |
| B23 | `viet␣⌫j␣` | việt | vietj | vietj | M | K8 |
| B24 | `ddep␣⌫j␣` | đẹp | đẹp | đepj | M | ✓ D4 "Chữ đọc được" / K7 |
| B25 | `vieet␣⌫j␣` | việt | việt | viêtj | M | ✓ / K7 |
| B26 | `toot␣⌫s␣` | tốt | toots | toots | M | K1 |
| B27 | `dduwowc␣⌫j␣` | được | được | đươcj | M | ✓ / K7 |
| B28 | `hocf␣⌫j␣` | học | hocfj | hocfj | M | K1 (đổi dấu trên từ đã khôi phục) |
| B29 | `ddungsg␣⌫⌫␣` | đúng | đúng | đúng | T N | ✓ D4 giữ "đúngg" |
| B30 | `ddungsg␣⌫⌫s␣` | đúng | đúngs | đúngs | T N | dấu sắc đã có, phím s là chữ cái (D26) |
| B31 | `ddungsg␣⌫⌫⌫s␣` | đúng | đúns | đúns | T N | xoá quá một chữ: chữ hiện sau dấu cách là "đúngg", ⌫⌫ đã đủ |
| B32 | `nghieengg␣⌫⌫␣` | nghiêng | nghieeng | nghieeng | T N | K5, K1 |
| B33 | `ban␣⌫f␣`, phím cách nhau 30 ms | bàn | bàn | banf | N | ✓ / K7 |
| B34 | `ban␣⌫` nghỉ 1,2 s rồi `f␣`, phím 30 ms | bàn | bàn | banf | N | ✓ / K7 |
| B35 | `hoc␣`, hệ thống sửa thành "học", `⌫j␣` | học | học | — | M T | ✓ (D20 "Từ hệ thống vừa sửa") |
| B36 | `cat␣`, hệ thống sửa thành "cắt", `⌫s␣` | cát | căts | — | M T | K10 |

### C. Quay xa hơn: nhiều ⌫, mũi tên, click

Click và mũi tên đi cùng một đường trong bộ gõ (reset, D4), nên một dòng mũi tên đại diện cho cả click ở cùng chỗ.

| Mã | Phím | Mong muốn | Lynk Key hiện tại | Gạch chân | Hồ sơ | Nguyên nhân |
|---|---|---|---|---|---|---|
| C1 | `ban␣awn␣⌫⌫⌫⌫f␣awn␣` | bàn ăn | bàn ăn | banf ăn | M T | ✓ / K7 |
| C2 | `ban␣awn←←←←f` | bàn ăn | bàn ăn | bafn ăn | M T | ✓ / K7 |
| C3 | `tooi←s` | tối | tố‸i | tôsi | T | ✓ / K7 |
| C4 | `tooif←s` | tối | tố‸i | tồsi | T | ✓ / K7 |
| C5 | `tieng←←e→→s` | tiếng | tiếng | tieengs | M | ✓ / K7 |
| C6 | `muon←os` | muốn | muố‸n | muoón | M | ✓ / K7 |
| C7 | `hoan←s` | hoán | hoá‸n | hoasn | M | ✓ / K7 |
| C8 | `nguoi←wf` | người | nguờ‸i | nguoừi | M | K11 / K7 |
| C9 | `duong←←w` | dương | duơ‸ng | duoưng | M | K11 / K7 |
| C10 | `ddungsg␣laf←←←⌫` | đúng là | đúng‸ là | đúng là | T N | ✓ như B29 (suy từ mã) |
| C11 | `ddungsg␣laf←←←⌫s` | đúng là | đúngs‸ là | đúngs là | T N | như B30 (suy từ mã) |
| C12 | `tooi←s`, phím cách nhau 30 ms | tối | tố‸i | tôsi | N | ✓ / K7 |

### X. Xoá cả từ rồi gõ lại (mốc phải giữ đúng)

| Mã | Phím | Mong muốn | Lynk Key hiện tại | Gạch chân | Hồ sơ | Nguyên nhân |
|---|---|---|---|---|---|---|
| X1 | `ddungsg␣⌥⌫ddungs␣` | đúng | đúng | đúng (theo mã) | mọi hồ sơ | ✓ |
| X2 | `toi␣ddungsg⌥⌫ddungs␣` | toi đúng | toi đúng | toi đúng (theo mã) | mọi hồ sơ | ✓ |
| X3 | `ddungsg␣` rồi 8 lần ⌫, `ddungs␣` | đúng | đúng | đúng | M T | ✓ |
| X4 | `ddungsg␣` rồi 6 lần ⌫ (còn "dd"), `ungs␣` | đúng | úng | úng | M T | xoá theo số phím đã gõ, nhưng màn hình chỉ có 5 chữ |
| X5 | Bấm đúp chọn từ, gõ lại | từ mới | cần đo thật | cần đo thật | mọi hồ sơ | — |

X5: theo mã, D20 không gieo khi có vùng chọn và phím đầu bắt đầu từ mới, nên dự đoán là đúng. Đồ giả hiện có không mô phỏng được app thay vùng chọn bằng phím mà engine để nguyên.

### E. Gạch chân và ô bỏ qua vùng thay chữ

- **Gạch chân (D13):**
  - Kết quả nằm ở cột "Gạch chân" của các bảng trên. Trong từ (nhóm A), kết quả trùng thay tại chỗ, vì `MarkedComposer` áp cùng `Action` của engine.
  - Sau khi từ đã chốt, mọi ca mà thay tại chỗ sửa được ở nhóm B và C đều hỏng (K7).
  - Telex của Apple cũng hỏng ở đây. Khi gõ `tooisf ba ⌫j tooi←s`, Lynk Key thay tại chỗ ra "tồi bạ tối", còn Lynk Key gạch chân và Telex của Apple ra "tồi baj tôsi". Ở Notes, `tieeng←→s` ra "tiêngs" ([`docs/internal/research/TerminalAndUnderline.md`](TerminalAndUnderline.md) mục 3). Ca Notes đo ngày 11/11/2026 trên bản Release `30830f7`, ở cả Lynk Key gạch chân lẫn Telex của Apple.
- **Ô bỏ qua vùng thay chữ (D43 (Ô bỏ qua vùng thay chữ)):**
  - Lynk Key không xử lý riêng các ô này mà thay tại chỗ như ở mọi ô. Ô lại bỏ qua vùng thay, nên mọi phím có thay chữ đều ra sai, kể cả ở nhóm A.
  - Khi người dùng bật gạch chân cho app (D13), kết quả như cột "Gạch chân": nhóm A đúng, còn nhóm B và C hỏng (K7).
  - Terminal của Apple không chuyển phím ⌫ cho bộ gõ, nên ⌫ trong từ không qua D32 ([`docs/internal/Architecture.md`](../Architecture.md) mục "Thêm dấu cho từ đã gõ").

### F. Từ tiếng Anh và mã (kiểm hướng sửa không làm hỏng)

| Mã | Phím | Mong muốn | Lynk Key hiện tại | Gạch chân | Hồ sơ | Nguyên nhân |
|---|---|---|---|---|---|---|
| F1 | `test␣` | tét (D4: tiếng Việt thắng) | tét | tét | T | ✓ theo D4 |
| F2 | `tesst␣` | test | test | test | T Đ | ✓ |
| F3 | `test␣⌫⌫st␣` | test | test | tést | T | ✓ / K7 |
| F4 | `windoes␣⌫⌫⌫ws␣` | windows | windows | windoứ | T | ✓ / K7 |
| F5 | `carr␣⌫s␣` | cars | cars | cars | Đ | ✓ (ví dụ của D20) |
| F6 | `windows␣⌫⌫␣` | window | window | window | T | ✓ |
| F7 | `bosss␣⌫y␣` | bossy | bossy | bossy | Đ | ✓ |
| F8 | `teh␣⌫⌫⌫he␣` | the | the | the | T N | ✓ |
| F9 | `functon←←i` | function | functi‸on | function | T | ✓ |
| F10 | `taxxi␣` | taxi | taxi | taxi | Đ | ✓ (`taxi␣` ra "tãi" theo D4) |

Số ca theo kết quả ở chế độ thay tại chỗ, không tính X5:
- Có 65 ca đúng và 18 ca hỏng (A: 4, B: 10, C: 4). Riêng K3 có thêm số đo 93/380 từ tiếng Anh.
- Chế độ gạch chân hỏng thêm 35 ca. Có 33 ca hỏng vì K7, còn B31 và X4 hỏng vì K1.

## 3. Nguyên nhân

| Mã | Nguyên nhân | Quyết định | Số ca hỏng | Ca |
|---|---|---|---|---|
| K1 | Từ đã bị D4 khôi phục (hay chữ đang hiện dạng phím Telex) không đọc lại được như phím. D20 đọc chữ cái. Chữ cái đó không hợp lệ nên rơi vào ngoại lệ (b), vì vậy engine để nguyên phím. Nhóm này gồm từ vần tắc quên dấu thanh và từ có chữ thừa. D31 cho từ vần tắc thiếu dấu thanh là không hợp lệ, nên D4 khôi phục "đep" thành "ddep". | D4 (mốc khôi phục), D20 (đọc chữ cái; không giữ lịch sử từ; ngoại lệ (b)), D31, D30 | 10 | B24–B30, B32, C10, C11 |
| K3 | Sau ⌫ trong từ, mốc khôi phục là chữ đang hiện. Ở từ tiếng Anh đã khoá chính tả, chữ đó là chữ Telex dở, nên kết thúc từ "khôi phục" về chữ dở. | D32, D4 (mốc) | 2 ca + 93/380 từ | A20, A21 |
| K4 | Khoá gõ đúp còn tới hết từ, kể cả khi ⌫ đã xoá chữ của phím đúp. D26 mở khoá khi ⌫ xoá chữ đó, nên K4 không còn ca hỏng. | D26 | 0 | A16, A17 |
| K5 | Từ quá 7 chữ thì khôi phục ngay và engine để nguyên các phím sau. ⌫ về 7 chữ thì từ không trở lại biến đổi. | D33 | 2 | A18, B32 |
| K6 | ⌫ xoá chữ cuối, không xoá dấu thanh. Telex của iOS bỏ dấu thanh ở ⌫ ngay sau phím dấu khi dấu không nằm ở chữ cuối ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4), nên người quen iPhone có thể chờ ⌫ xoá dấu. Tỉ lệ người gõ như vậy chưa có số. Nguyên nhân này cũng làm hỏng ca lỡ gõ một phím dấu rồi ⌫ (`ngoans⌫` ra "ngoá"), đo ở mục 4.2 của file đó. Bằng chứng về thói quen nằm ở [`TypingCorrectionHabits.md`](TypingCorrectionHabits.md). Trong bốn luật ⌫ đã so, hai luật sửa được K6 bằng một ⌫ là hoàn tác phím và bỏ dấu trước. Cả hai đều cho kết quả ⌫ khác nhau trên cùng chữ đang hiện. Cách sửa bằng một phím là z ([`BackspacePolicy.md`](BackspacePolicy.md) mục 5). | D32 | 1 | A19 |
| K7 | Chế độ gạch chân không có D20. Từ đã chốt nằm ngoài vùng gạch chân. Chế độ đó cũng không thay chữ đã chốt. | D13, D20 (phạm vi), N3 (Ít lời gọi vào ứng dụng đích) | 33 | các ô "/ K7" đúng ở thay tại chỗ |
| K8 | D20 không tự thêm mũ/móc để từ thành hợp lệ. | D20, "Đã biết nhưng không làm" | 1 | B23 |
| K10 | Tự sửa chính tả của macOS đổi từ thành chữ khác kết quả của phím. | D4 (giới hạn đã biết), D20 | 1 | B36 |
| K11 | D20 chỉ đọc phần trước con trỏ, trong khi dấu móc hay vị trí dấu cần cả từ. Ví dụ "nguo‸i" + w và "duo‸ng" + w ra "uơ" của D35 ("uơ" và "ươ"). | D20 (phạm vi), D35 | 2 | C8, C9 |

Không có ca nào hỏng vì reset khi dời con trỏ hay vì ⌫ qua nhiều từ (C1–C7 đúng). Ở nhóm C, chỉ có K1 (từ đã khôi phục) và K11 làm hỏng.

## 4. Phương án sửa, đo trong mô phỏng

### 4.1 Mô phỏng và độ tin

- **Mô phỏng người gõ** (`TypistSimTests`, `TypistSimOptionsTests`): bốn hồ sơ gõ kho câu tiếng Việt có lẫn từ tiếng Anh bằng Telex và VNI. Mỗi hồ sơ có thứ tự phím riêng, gây lỗi rồi sửa như người nhìn màn hình. Mọi tỉ lệ là giả định (mục 1).
- **Bộ gõ trong mô phỏng là bản chép** (`ImkField`). Bản chép gồm engine thật cộng lần đọc D20 chép từ `InPlaceComposer` (`ExternalCasesTests.seedTypedWord`), chạy trên ô nhập đồng bộ có con trỏ luôn ở cuối. Test `matrixRows` chạy lại 54 dòng của ma trận mục 2 (đo bằng `InPlaceComposer` thật) và 7 đầu vào ở bảng 4.2. Bản chép ra đúng cả 61.
  - Các phần bản chép mới gần đúng là app trả lời chậm hay không cho đọc, lần dựng lại của D11 (Kiểm tra ngữ cảnh) khi lệch vị trí, tự sửa chính tả ("Từ hệ thống vừa sửa"), gạch chân, ô D43 (Ô bỏ qua vùng thay chữ), mũi tên và click giữa từ.
- **Hai thói quen sửa**, chia theo `byKeysPercent` (giả định 50%):
  - Người sửa theo màn hình xoá tới chỗ chữ trên màn hình còn đúng rồi gõ tiếp.
  - Sau dấu cách, người sửa theo phím đã nhớ ⌫ qua dấu cách rồi gõ đúng cách sửa họ sẽ làm trong từ ("ddep␣⌫j"). Trong từ tiếng Anh, nơi chữ đang hiện là Telex dở ("ưith"), họ ⌫ một lần cho mỗi phím tính từ chỗ sai rồi gõ lại phím đúng.
  - Thói quen thứ nhất không bao giờ gõ phím dấu lên từ đã khôi phục, nên không chạm K1. Mô phỏng chỉ có thói quen đó thì 99,4–100% sửa sau dấu cách thành công. Khi tách theo thói quen (3000 câu mỗi hồ sơ), ở Telex, sửa theo màn hình đúng ngay lần đầu 1116/1117 lần, còn sửa theo phím đúng 929/1086 lần. Ở VNI, hai số tương ứng là 1133/1133 và 958/1130. Lượt đo chạy ngày 30/11/2026 với D32 hiện nay.
- **Hai loại số, đừng gộp:** số ca ở mục 2 và cột "ca ma trận" dưới đây đếm dòng của ma trận, mỗi kịch bản một lần, không theo tần suất. "Ngõ cụt mỗi 1000 từ" đếm trong mô phỏng, theo tần suất giả định.
- **Ngõ cụt** là khi cách sửa tự nhiên của người gõ không ra chữ muốn. Người gõ sau đó thường xoá cả từ gõ lại, nên số từ sai cuối cùng gần như không đổi giữa các phương án (Telex 21,2 → 20,2–21,2 mỗi 1000 từ). Ngõ cụt tốn phím và làm người gõ khựng nhưng không để lại nhiều chữ sai.

### 4.2 Bảng phương án

Các phương án b, b′ và c chỉ có trong test (`SimVariant`), không đổi mã của Lynk Key. Phương án d là luật D26, nên không còn là `SimVariant`.

- **a** — khoá gõ đúp còn sau ⌫ (engine không có d).
- **b** — nhớ phím của từ vừa khôi phục, bản hẹp. Khi một ký tự kết thúc từ làm D4 khôi phục từ, phương án nhớ chữ Lynk Key đã trả, chính là chuỗi phím. Phương án giữ chữ đã nhớ qua ký tự đó và tối đa một ký tự kết thúc nữa (". "), qua các ⌫ xoá chúng và qua ⌫ trong từ, trong đó mỗi ⌫ bỏ phím cuối. Chữ đã nhớ mất khi gặp mọi phím khác, mũi tên, click hay từ mới. Ở phím chữ cái hay phím dấu đầu tiên, trong lần đọc D20 sẵn có, nếu chữ đọc được đúng bằng chữ đã nhớ thì phương án gõ lại chuỗi phím đã nhớ cộng phím này vào một engine mới. Nếu kết quả là tiền tố hợp lệ (D30 (Kiểm tra chính tả)) khác chữ đang hiện thì phương án thay cả từ bằng kết quả đó qua lần `insertText` D20 vốn có, rồi engine đi tiếp từ chuỗi phím đó. Nếu không thì D20 chạy như hiện nay. Phương án không chạy ở gạch chân, ô D43 và phím dồn.
- **b′** — b cộng viết lại ngay ở ⌫ khi chuỗi phím còn lại là âm tiết đủ (D31). Ví dụ "ddungsg␣⌫⌫" hiện "đúng".
- **c** — mốc khôi phục sau ⌫ theo phím, chỉ cho phần đuôi engine để nguyên. Khi ⌫ xoá một chữ mà engine đã để nguyên sau khi từ bị khoá chính tả, ⌫ chỉ bỏ phím cuối và engine về đúng trạng thái trước phím đó. Các ⌫ khác theo D32.
- **d** — ⌫ xoá chữ do phím đúp thêm vào thì mở khoá D26. Ví dụ "carr⌫r" → "cả", còn "tesst⌫s" vẫn là "tess" vì ⌫ xoá "t". **Phương án này đã chọn và là luật D26.**

Bảng dưới ghi số ngõ cụt mỗi 1000 từ với luật hiện nay, theo hồ sơ M / T / Đ / N (mục 1). Trong `SimProfile`, bốn hồ sơ này là người mới, bình thường, thạo và rất nhanh. Mọi dòng đã có d. Số lấy từ lệnh `optionsRun` với 3000 câu mỗi hồ sơ và kiểu gõ, seed 20261111, chạy ngày 30/11/2026 với D32 hiện nay (⌫ bỏ dấu cùng chữ bị xoá):

| Phương án | Telex | VNI | Từ sai cuối cùng / 1000 từ (Telex; VNI) |
|---|---|---|---|
| Lynk Key hiện nay (d) | 1,94 / 1,69 / 0,74 / 2,21 | 2,15 / 1,20 / 0,55 / 1,88 | 20,56; 11,52 |
| b | 1,32 / 1,11 / 0,34 / 1,29 | 0,89 / 0,43 / 0,18 / 0,98 | 20,35; 11,37 |
| b′ | 0,80 / 0,89 / 0,28 / 1,08 | 0,49 / 0,31 / 0,12 / 0,74 | 20,26; 11,31 |
| c | 1,84 / 1,57 / 0,74 / 2,12 | 2,15 / 1,20 / 0,55 / 1,88 | 20,54; 11,52 |
| b+c | 1,23 / 0,98 / 0,34 / 1,20 | 0,89 / 0,43 / 0,18 / 0,98 | 20,32; 11,37 |
| b′+c | 0,71 / 0,77 / 0,28 / 0,98 | 0,49 / 0,31 / 0,12 / 0,74 | 20,24; 11,31 |

Bảng thứ hai ghi vì sao chọn d và đánh đổi của b, b′, c. Bảng dùng cùng lệnh và seed nhưng đo với luật ⌫ của D32 khi ⌫ chưa bỏ dấu cùng chữ bị xoá. Vì vậy số Telex của dòng d cao hơn bảng đầu ở hai hồ sơ đầu, còn cột VNI trùng. Ngõ cụt của b, b′ và c khi đã có d nằm ở bảng đầu. Cột "Từ được sửa / mới hỏng" so với a.

| Phương án | Telex | VNI | Từ được sửa / mới hỏng so với a (Việt; Anh) | Ca ma trận sửa được | Test engine đỏ | Phải đổi | N3 (Ít lời gọi vào ứng dụng đích) |
|---|---|---|---|---|---|---|---|
| a | 7,50 / 3,72 / 1,29 / 4,21 | 7,44 / 2,86 / 1,51 / 3,54 | — | — | — | — | — |
| d | 2,03 / 1,72 / 0,74 / 2,21 | 2,15 / 1,20 / 0,55 / 1,88 | 155 / 0; 1 | 2: A16, A17 | 5: `carr⌫r`, `carr⌫⌫as`, `aaa⌫a␣`, `ddd⌫d␣`, `a11⌫1` (test đã đổi theo D26) | D26 "kể cả sau Backspace" | không thêm |
| b | bảng đầu | bảng đầu | 48 / 0; 0 | B24–B28; B31 và X4 cũng đúng, như luật hiện nay | 0 | D20 "Không giữ lịch sử từ", D4 "Mốc khôi phục" | không thêm lời gọi |
| b′ | bảng đầu | bảng đầu | 68 / 1; 0 | B24–B29; làm hỏng B31 ("đuns") và X4 ("úng") | 0 | như b, cộng N3 và D32 | ⌫ đó thêm một `selectedRange`, một lần đọc và một `insertText` |
| c | bảng đầu | bảng đầu | 3 / 0; 0 | 2: A20, A21 | 1: `Hasak⌫i␣` ra "Hasai" thay vì "Hấi" | D32, D4 "Mốc khôi phục" | không thêm, ⌫ đó đi thẳng |

- Cột "Từ được sửa / mới hỏng" đếm trên khoảng 260.000 từ (hai kiểu gõ, bốn hồ sơ) những từ cuối cùng sai ở a mà đúng với phương án và chiều ngược lại. Từ Việt mới hỏng ở b′ là "Owng␣⌫⌫…" (muốn "Ông"), vì ⌫ thứ hai viết lại thành "Ơn" ngay dưới tay người gõ. Từ Anh mới hỏng ở d là một lần "office", từ mà D26 vốn làm mất một chữ "f". Người gõ rất nhanh đảo hai chữ khi gõ `ofif`, bấm ⌫⌫ rồi gõ `ffice.`. Ở a, `ofif` hiện "oif" và khoá. Sau ⌫⌫, màn hình còn "o" mà khoá vẫn còn, nên engine để nguyên `ffice` và tình cờ ra "office". Ở d, ⌫ đầu xoá chữ của phím đúp và mở khoá. `ff` sau đó là gõ đúp như khi gõ "office" liền một lần, nên ra "ofice". Đây đúng là hệ quả D26 đã chấp nhận ("coffee" → "cofee"). D4 cũng không hứa giữ từ tiếng Anh. Kết quả này chấp nhận được.
- Cột "Test engine đỏ" chạy mọi `Case` và `expectTyped` có ⌫ trong test engine (54 ca) qua engine có phương án. Về test bộ gõ, theo grep thì không test nào gõ từ D4 vừa khôi phục rồi ⌫ rồi phím, nên b không làm đỏ test nào. b cần test mới.

Bảng dưới ghi số từ ra đúng trên các danh sách từ (Telex; [`TypistSimOptionsTests`](../../../Packages/LynkKeyEngine/Tests/LynkKeyEngineTests/TypistSimOptionsTests.swift) `wordLists`), cùng lượt với bảng trên. Cột d là luật hiện nay.

| Dạng | Số từ | a | b | c | d | b+d | b+c+d |
|---|---|---|---|---|---|---|---|
| Từ Anh Lynk Key giữ nguyên, thêm "q" cuối từ rồi ⌫ | 380 | 287 | 287 | 379 | 287 | 287 | 379 |
| Như trên, "q" giữa từ | 380 | 344 | 344 | 378 | 344 | 344 | 378 |
| Từ Anh, sai chữ cuối, ⌫, gõ lại | 380 | 289 | 289 | 378 | 289 | 289 | 378 |
| Từ Anh D4 khôi phục, ⌫ qua dấu cách, thêm "s" (muốn số nhiều) | 100 | 100 | 89 | 100 | 100 | 89 | 89 |
| 10 từ (đẹp, việt, tốt, được, nước, việc, đất, nhất, phát, tiếp): quên dấu, ⌫ qua dấu cách, gõ dấu | 10 | 1 | 10 | 1 | 1 | 10 | 10 |
| 10 từ: thừa "q" rồi ⌫ trong từ, quên dấu, sửa sau dấu cách (`ddeq⌫p␣⌫j␣`) | 10 | 10 | 10 | 1 | 10 | 10 | 10 |
| 10 từ: lỡ gõ đúp dấu, ⌫, gõ lại dấu (`ddepjj⌫j␣`) | 10 | 0 | 0 | 0 | 10 | 10 | 10 |
| 339 từ có dấu thanh của kho câu: quên dấu, sửa sau dấu cách | 339 | 291 | 335 | 291 | 291 | 335 | 335 |
| 339 từ: thừa "q", ⌫, quên dấu, sửa sau dấu cách | 339 | 335 | 335 | 291 | 335 | 335 | 335 |
| 339 từ: lỡ gõ đúp dấu, ⌫, gõ lại dấu | 339 | 0 | 0 | 0 | 335 | 335 | 335 |

- Đánh đổi hẹp của b là 11/100 từ Anh vừa khôi phục, khi ⌫ qua dấu cách rồi thêm "s", ra chữ Việt như khi gõ liền ("boot␣⌫s" → "bốt", "root" → "rốt", "meet" → "mết", "keep" → "kếp"). Kết quả này đúng ý "tiếng Việt thắng" của D4, nhưng người muốn số nhiều phải gõ lại cả từ. Nếu người gõ ⌫ qua dấu cách, ⌫ chữ cuối rồi gõ lại chữ đó thì 100/100 từ vẫn đúng ở mọi phương án.
- Như mọi cách đặt mốc sau ⌫ theo phím, c làm hỏng từ Việt mà a và d sửa được. `ddeq⌫p␣` ra "ddep" thay vì "đep", vì engine để nguyên phím "q" sau khi khoá. Sau đó ⌫j ra "ddepj" (dòng thứ sáu và thứ chín: 10 → 1, 335 → 291). Khi đi cùng b thì lỗi này hết.

Bảng kiểm chéo dưới đây ghi các đầu vào mà phương án và luật đang có cho kết quả khác nhau.

| Đầu vào | Luật hiện nay | Phương án khác | Bên nên thắng |
|---|---|---|---|
| `ddep␣⌫j␣` | ddepj | b: đẹp | b (tiếng Việt thắng, D4) |
| `ddungsg␣⌫⌫⌫⌫⌫⌫ungs␣` (X4 ở mục 2) | đúng (D20 "Gõ lại chữ vừa xoá") | b: đúng; b′: úng | b |
| `ddungsg␣⌫⌫␣` (B29) | ddungs | b: ddungs; b′: đúng | b′ thắng ca này nhưng làm hỏng B31 và X4 |
| `ddungsg␣⌫⌫s␣` (B30) | ddungss | b: ddungss; b′: đungs | chưa phương án nào ra "đúng" |
| `boot␣⌫s␣` | boots | b: bốt | theo D4 là b, nhưng chưa quyết |
| `carr⌫r` | cả (d) | a: car | d (đã chọn), vì người gõ xoá đúng chữ phím đúp vừa thêm để gõ lại dấu |
| `tesst⌫s` | tess (d) | a: tess | như nhau (ví dụ của D26 vẫn giữ) |
| `aaa⌫a␣`, `ddd⌫d␣`, `a11⌫1` | â, đ, á (d) | a: aa, dd, a1 | d (đã chọn; test đã đổi theo D26) |
| `withq⌫␣` | ưith | c: with | c |
| `ddeq⌫p␣⌫j␣` | đẹp | c: ddepj; b+c: đẹp | c chỉ đi cùng b |
| `Hasak⌫i␣` | Hấi | c: Hasai | chưa quyết (test `backspaceMovesRestoreBaseline` ghi "Hấi") |

Phần tự phản biện ghi, với mỗi phương án, kết quả nào chứng tỏ phương án đó sai.

- **b:** lợi ích chỉ có ở người sửa theo phím sau dấu cách (giả định 50%). Nếu ai cũng sửa theo màn hình thì b không đổi ngõ cụt nào (mục 4.3, K1 = 0%). b sai nếu nhật ký phím thật cho thấy ⌫ qua dấu cách rồi phím dấu trên từ vừa khôi phục là hiếm hoặc phần lớn là từ Anh muốn thêm "s". Khi app tự sửa từ vừa khôi phục, chữ đọc được khác chữ đã nhớ, nên b lùi về D20 như hiện nay.
- **b′:** phương án sửa B29 nhưng làm hỏng B31 và X4 ở mục 2, vì chữ đổi ngay dưới tay người đang đếm ⌫. Phương án còn thêm lời gọi ở ⌫. Số đo đã cho thấy b′ sai ở đúng những ca đó.
- **c:** trong mô phỏng, c gần như không đổi gì (3 từ), vì ca của c cần từ Anh gõ ở chế độ tiếng Việt, gõ nhầm trong từ rồi ⌫ theo phím. c vô ích nếu người dùng gõ tiếng Anh bằng U.S. như D2 (Chuyển Việt/Anh) gợi ý. Đứng riêng thì c làm hỏng `ddeq⌫p␣⌫j␣`.
- **d:** lợi ích dựa vào tỉ lệ lỡ gõ đúp phím dấu (giả định 5–10% số lỗi, không có nguồn). d sai nếu nhật ký phím cho thấy lỡ gõ đúp hiếm hoặc người gõ thường muốn chữ gốc ("aa", "dd") hơn chữ có dấu sau phím đúp rồi ⌫.

### 4.3 Độ nhạy

Phép đo chạy trên engine của phương án a (khoá D26 còn sau ⌫) và là cơ sở để chọn d. Phép đo đổi từng số giả định của cả bốn hồ sơ, gồm ×0,5 và ×2 cho tỉ lệ lỗi, từng loại lỗi, từng cách phản ứng và các thói quen, rồi thêm các cấu hình cực đoan. Mỗi hồ sơ và kiểu gõ chạy 800 câu. Mỗi ngõ cụt của a nhận nguyên nhân bằng cách gõ lại đúng chuỗi phím đó với từng phương án. Nếu d sửa được thì ngõ cụt là K4. Nếu không mà b′ sửa được thì là K1. Nếu vẫn không mà c sửa được thì là K3. Phần còn lại là "khác".

| Cấu hình | Ngõ cụt / 1000 từ (Telex; VNI) | K4 | K1 | K3 | Khác |
|---|---|---|---|---|---|
| Gốc | 4,21; 3,46 | 60% | 21% | 0% | 18% |
| Tỉ lệ lỗi ×0,5 / ×2 | 2,16; 1,79 / 8,19; 7,12 | 58% / 60% | 23% / 22% | 0% / 2% | 19% / 16% |
| Lỡ gõ đúp phím dấu ×0,5 / ×2 | 3,63; 2,77 / 6,20; 5,16 | 47% / 75% | 32% / 13% | 2% / 1% | 19% / 10% |
| Sửa sau dấu cách ×0,5 / ×2 | 3,75; 4,30 / 4,55; 3,98 | 69% / 43% | 15% / 39% | 0% | 16% / 17% |
| Sửa ngay trong từ ×0,5 / ×2 | 3,69; 3,55 / 4,44; 4,38 | 43% / 69% | 39% / 17% | 0% | 18% / 14% |
| Luôn sửa theo màn hình / luôn theo phím | 2,74; 2,54 / 6,05; 4,67 | 87% / 43% | 0% / 35% | 0% / 2% | 13% / 20% |
| Chỉ sửa sau dấu cách | 5,88; 5,94 | 0% | 77% | 0% | 23% |
| Không ai lỡ gõ đúp phím dấu | 2,34; 1,50 | 4% | 55% | 3% | 38% |

- **K4 đứng đầu ở 42/45 cấu hình**, ở cả Telex lẫn VNI, kể cả khi mọi người gõ một thứ tự phím. K1 đứng đầu ở 2 cấu hình là chỉ sửa sau dấu cách và không ai lỡ gõ đúp. Một cấu hình (chỉ xoá cả từ gõ lại) không có ngõ cụt.
- **Thứ hạng không phải do số giả định, độ lớn thì có.** Mọi số đổi trong ×0,5…×2 vẫn giữ K4 rồi K1. Ngoài hai cấu hình K1 đứng đầu, phần của K4 đi từ 43% tới 87%. Gần như toàn bộ phần đó nằm ở một số chưa có nguồn là tỉ lệ lỡ gõ đúp. Nếu chỉ tính ngõ cụt trong từ của người gõ chỉ sửa theo màn hình thì phần của K4 là 80–90%.
- K3 không quá 3% ở cấu hình nào, vì kho câu ít từ Anh. Lỗi K3 cần người gõ gõ nhầm trong từ Anh rồi sửa theo phím.

### 4.4 Đề xuất và tự phản biện

Phương án d là luật D26. Tài liệu đề xuất thêm b, nhưng chưa quyết.

- d: ngõ cụt mỗi 1000 từ trong mô phỏng giảm ở mọi hồ sơ so với a (bảng thứ hai của mục 4.2). Độ lớn đó dựa vào tỉ lệ lỡ gõ đúp phím dấu, là số giả định không có nguồn (5–10% số lỗi, `SimProfile`). Theo số đo của Dhakal và cộng sự, tỉ lệ thừa chữ, tính mọi chữ thừa, là 0,80% số ký tự ở người chậm và 0,50% ở người nhanh (mục 1). So với số đó, tỉ lệ thật có lẽ chỉ bằng nửa giả định hoặc ít hơn. Nếu lấy nửa giả định thì ngõ cụt ở cấu hình gốc là 3,63 thay vì 4,21 (Telex) và K4 là 47% thay vì 60% (mục 4.3). Phương án chỉ đổi engine, không thêm lời gọi vào app và giữ ví dụ "tesst⌫s → tess" của D26.
- b sửa thêm phần K1 (dòng b ở bảng đầu của mục 4.2) mà không thêm lời gọi và không làm hỏng từ Việt nào. Đánh đổi đã đo là 11/100 từ Anh vừa khôi phục cộng "s". b cần đổi D20 và D4, giống như "Từ hệ thống vừa sửa" đã nhớ đúng một từ.
- c để riêng, vì c chỉ lợi cho từ Anh gõ ở chế độ tiếng Việt, gần như không đổi ngõ cụt và phải đổi một test đang ghi rõ ý ("Hasak⌫i␣" → "Hấi"). Tài liệu không đề xuất b′, vì b′ làm hỏng hai ca ma trận và thêm lời gọi.

Tự phản biện:

- Cả hai phần lợi đều dựa vào hai số không có nguồn: tỉ lệ lỡ gõ đúp (cho d) và tỉ lệ sửa theo phím (cho b). Nếu cả hai gần 0 thì d và b gần như không đổi gì. Khi đó hai phương án cũng không làm hỏng gì ngoài các ca ở bảng kiểm chéo.
- d đảo một câu D26 viết có chủ ý. Câu đó không ghi lý do riêng cho ⌫. Lý do của D26 là giữ được chữ gốc. Phương án d vẫn giữ chữ gốc khi ⌫ không xoá chữ của phím đúp. Nếu có người gõ "aaa⌫a" để được "aa" thì d làm hỏng chữ của họ.
- Mô phỏng dùng ô đồng bộ. b thay chữ ở đúng lần đọc của D20 và đi qua phép kiểm D11, nên rủi ro khi app trả lời chậm cũng như D20 hiện nay. Rủi ro này chưa đo trên app thật.
- Đề xuất sai nếu nhật ký phím cho thấy sau một phím đúp rồi ⌫, phím kế tiếp hiếm khi là chính phím đó. Đề xuất cũng sai nếu ⌫ qua dấu cách rồi "s" trên từ vừa khôi phục chủ yếu là số nhiều tiếng Anh. Nhật ký phím chỉ có ở bản Debug với khoá `LynkKeyPerfLog`, do người dùng tự bật (D8 (Không telemetry)).

### 4.5 Hướng chưa đo trong mô phỏng

- **H2**, không khôi phục từ vần tắc chỉ thiếu dấu thanh. Hướng này sửa B24–B27 nhưng làm 13 từ Anh đang giữ nguyên ra chữ Việt dở ("boot" → "bôt"). Hướng này cũng phải đổi D4 và D31. b sửa các ca đó mà không làm hỏng từ nào.
- **H3**, D20 đọc chữ như chuỗi phím khi đọc như chữ cái thì không hợp lệ. Hướng này sửa được cả sau click, nhưng đổi 90 cặp từ Anh và phá ví dụ "carr → car, rồi s → cars" của D20. Nếu giới hạn vào từ Lynk Key vừa khôi phục thì hướng này thành b.
- **H6**, ⌫ về 7 chữ thì trở lại biến đổi (K5). Hướng này sửa A18 và B32 (B32 cần thêm b) nhưng phải đổi D33.
- **H7**, D20 xét cả từ quanh con trỏ (K11). Hướng này sửa C8 và C9, nhưng cần đo con trỏ về đâu sau khi thay (mục 5) và phải đổi D20.
- **H8**, sửa sau khi chốt ở gạch chân (K7). Hướng này cần hỏi `selectedRange` ở chế độ không được phép hỏi (D13, N3). Theo D13, hướng đúng là làm thay tại chỗ chạy được ở app người dùng đang bật gạch chân.

## 5. Giới hạn và phần cần đo thật

- **Mô phỏng:**
  - Mọi cột "Lynk Key hiện tại" và "Gạch chân" ở mục 2 chạy bằng `InPlaceComposer` và `MarkedComposer` thật, với ô nhập giả đồng bộ (vị trí và chữ luôn mới, áp phím ngay). Mô phỏng người gõ ở mục 4 dùng bản chép `ImkField`. Các phần còn gần đúng ghi ở mục 4.1.
  - Mô phỏng không phủ app trả lời chậm, tự sửa chính tả (trừ B35, B36, mô phỏng bằng hàm sửa từ) và gợi ý tự hoàn thành.
  - Click mô phỏng bằng sự kiện reset như mũi tên, đúng đường mã của `LynkKeyInputController`.
- **Danh sách từ tiếng Anh** (phụ lục) gồm 507 từ thường gặp và từ khoá lập trình. Danh sách tự lập, không phải mẫu đại diện. Số ở mục 2–4 chỉ nói "có loại hỏng này và nhiều cỡ nào trên danh sách đó".
- **Hồ sơ người gõ:** số đo lấy từ một nghiên cứu gõ tiếng Anh, còn gắn hồ sơ cho từng kịch bản là giả định. Mọi tỉ lệ của mô phỏng là giả định. Hai số quyết định độ lớn của mục 4 là tỉ lệ lỡ gõ đúp phím dấu và tỉ lệ sửa theo phím.
- **Kho câu của mô phỏng** (`SimCorpus`) gồm câu tiếng Việt có nghĩa, một phần lẫn từ Anh và mã. Kho câu không phải mẫu đại diện cho văn bản người dùng.
- **Cần đo thật, gộp được một lượt ngắn.** Lượt này chiếm màn hình. Mỗi ô kèm Telex của Apple làm đối chứng:
  - X5: bấm đúp chọn từ rồi gõ lại, ở Notes và Chrome.
  - H7: khi thay một vùng có cả phần sau con trỏ thì con trỏ về đâu, ở Notes, Chrome và VS Code. Phép đo này chỉ cần nếu chọn H7.
  - Telex của Apple ở các ca chữ thừa (B29–B31, `ddungsg␣⌫⌫`), để có đối chứng cho nhóm K1. Telex của Apple không khôi phục từ, nên dự đoán nó giữ "đúngg". Dự đoán này chưa đo.
- **Không đo được bằng lượt chạy ngắn:** tỉ lệ lỡ gõ đúp phím dấu và người gõ sửa theo phím hay theo màn hình (mục 4.4). Hai số này cần nhật ký phím của người gõ thật. D8 (Không telemetry) chỉ cho ghi nhật ký đó ở bản Debug với khoá `LynkKeyPerfLog`, trên máy người dùng tự bật.
- **Ngoài phạm vi:** phím dấu không ăn khi gõ nhanh trong trình soạn thảo web. Lượt đo riêng trên TipTap/ProseMirror trong Chrome ngày 12/11/2026 dùng Lynk Key Release, câu mẫu 41 phím, khoảng cách phím 5/10/20 ms, 3 lượt mỗi mức và đối chứng Telex của Apple. Lượt đo không tái hiện lỗi, Lynk Key đúng 9/9. Mọi ca nhóm A ở đây đúng cả khi phím cách nhau 8 ms trong ô giả.

## 6. Phương pháp

- **Cách chạy, mục 2:** mục 2 dùng hai file test tạm, không nằm trong repo.
  - Một file trong `Packages/LynkKeyInputMethodCore/Tests` dựng lại ô nhập giả theo kiểu `InPlaceComposerTests` và `MarkedComposerTests`, thêm mũi tên dời con trỏ, ⌥⌫ xoá từ và sửa từ kiểu tự sửa chính tả. File này chạy bằng `swift test --package-path Packages/LynkKeyInputMethodCore --filter …`.
  - Một file trong `Packages/LynkKeyEngine/Tests` dùng `typed` của `Typist` cho các số đo trên danh sách từ tiếng Anh. File này chạy bằng `swift test --package-path Packages/LynkKeyEngine --filter …`.
- **Cách chạy, mục 4** (Swift Testing; in bảng ra stdout):
  - `LYNKKEY_SIM=1 swift test --package-path Packages/LynkKeyEngine --filter TypistSimOptions`: `matrixRows` (cũng chạy trong mọi `swift test`), `wordLists`, `existingCases` và `optionsRun`.
  - `LYNKKEY_SIM_SENS=1 swift test --package-path Packages/LynkKeyEngine --filter TypistSimOptionsTests/sensitivity`: mục 4.3.
  - `LYNKKEY_SIM_SENTENCES` và `LYNKKEY_SIM_SEED` đổi số câu và seed. Phương án nằm ở `SimVariant`, còn hồ sơ nằm ở `SimProfile`.
- **Mã nguồn đã đọc:** `VietEngine` (`backspace`, `seed(displayed:)`, `finishWord`, `startOverflow`), `InPlaceComposer` (`handleKey`, `addMarks`, `seedWord`, `checkLockedWord`, `continueForeignWord`), `MarkedComposer.handle`.
- **Mỗi số ở mục 2–4 lấy lại được** bằng chuỗi phím trong bảng, cấu hình D15 (Cài đặt mặc định), danh sách ở phụ lục và các lệnh trên với seed 20261111.
- **Các phép đo trên danh sách:**
  - "Giữ nguyên khi gõ thẳng" nghĩa là kết quả của `W␣` là `W␣`.
  - K3 đo ba dạng. Dạng thứ nhất là `W` + `q⌫` + `␣`. Dạng thứ hai là `W` có `q⌫` chèn giữa. Dạng thứ ba là `W` bỏ chữ cuối + `q⌫` + chữ cuối + `␣`.
  - H2: từ giữ nguyên mà chữ giữa từ khác `W` và thêm s hay j cho chữ khác.
  - H3: từ có chữ cuối là phím dấu thanh hay phím biến đổi mà gõ thẳng `W␣` không ra `W`.
- **Nguồn ngoài:** V. Dhakal, A. M. Feit, P. O. Kristensson, A. Oulasvirta. Observations on Typing from 136 Million Keystrokes. CHI 2018. https://www.pokristensson.com/pubs/DhakalEtAlCHI2018.pdf ; trang dữ liệu https://userinterfaces.aalto.fi/136Mkeystrokes/

## Phụ lục: danh sách từ tiếng Anh dùng để đo

the be to of and a in that have it for not on with he as you do at this but his by from they we say her she or an will my one all would there their what so up out if about who get which go me when make can like time no just him know take people into year your good some could them see other than then now look only come its over think also back after use two how our work first well way even new want because any these give day most us is was are has had did does said made went got test tests best list post cost lost fast last past rest west east must trust boot boots root roots foot feet meet meets seat seats sheet street keep deep sleep need seed feed food goods cook book took hook door poor floor moon soon noon room cool pool tool fool school books cars car card cards carr star start part party art arts bar bars far jar war wars saw raw law draw shaw show snow how wow cow row bow low slow flow window windows sunrise sun run fun gun bus plus thus focus set sets net let bet yet wet met pet jet vet hot lot pot dot shot spot top stop shop drop hop cop tap map cap lap gap rap trap wrap sap app apps apple happy sorry worry carry marry error errors terror mirror coffee toffee office officer offer differ different difference effect effort affair staff stuff cliff off ask task mask desk risk disk dish fish wish rush push bush cash crash flash hash dash wash mesh fresh text next taxi tax box boxes fox mix fix six sex wax max relax index tex vex hex flex complex express press dress less mess guess pass mass class glass grass bass boss loss moss toss cross across process access success password assess possess mission session passion fashion lesson message massage passage bossy fussy messy jazz fuzz buzz quiz size zone zero lazy crazy easy busy quite quit quick quiet query quote equal sequence keyboard key keys kid kind king kiss kit kitchen kick knife known keen kept karma kansas hawk hawks tasks masks desks asks asked function return string struct enum var func self super init deinit import public private static final void int char bool true false null nil none data date type user users name names value values item items array map dict json html css java swift rust python ruby perl php sql api url http https www com org dev web site page code file files debug build release main master branch merge commit pull fetch clone diff log status reset revert rebase stash tag tags note notes view views model models controller service server client request response event events state states store props render hooks route router query mutation schema table column rows join where order group limit offset select insert update delete create alter grant begin
