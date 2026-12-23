# Văn tiếng Việt: thói quen câu tiếng Anh và dấu câu

Tài liệu này tìm nguồn cho các thói quen câu tiếng Anh ("văn dịch") đang có trong văn tiếng Việt của repo, đo mức phổ biến của từng thói quen và xếp chúng theo mức chắc chắn. Kết quả này là cơ sở của luật viết theo D44 (Văn xuôi tiếng Việt). Người viết tài liệu đọc khi cần biết vì sao luật D44 có từng ý.

## Hiện trạng (20/12/2026)

- **Đo ngày 20/12/2026 trên commit `90e7868`, dấu phẩy trước "và/hoặc/hay" còn 19 chỗ khớp trong tài liệu chính và 213 chỗ trong `docs/internal/research/`.** Canvas còn 6, chuỗi giao diện tiếng Việt 2 và các `CLAUDE.md` 3. Đây là số chỗ khớp, chưa xem tay từng chỗ; số theo từng mục nằm ở mục 4.
- **`.claude/` nằm ngoài phạm vi D44**, vì các file agent và lệnh viết bằng tiếng Anh. Lần đo không đếm nhóm này.
- **Lỗi rõ nhất là dấu phẩy trước "và", "hoặc", "hay".** Hướng dẫn bản địa hoá tiếng Việt của Microsoft cấm dấu phẩy trước "và" và "hoặc". Hướng dẫn của Proton cũng cấm, còn *Ngữ pháp tiếng Việt* (2002) nói khi đã có kết từ thì thường bỏ dấu phẩy giữa các thành phần ngang hàng. Trên văn chưa sửa theo D44 (commit `0e70fb3`, 22/11/2026), tài liệu chính của repo có 426 chỗ dấu phẩy đứng trước ba từ này. Riêng `docs/Decisions.md` có 126 chỗ.
- **Không phải chỗ nào cũng sai như nhau.** Dấu phẩy trong chuỗi liệt kê từ ba mục trở lên ("A, B, và C") là lỗi chắc chắn. Dấu phẩy trước "và" nối hai vị ngữ chung một chủ ngữ cũng là lỗi, như câu "Lynk Key tự đặt dấu vào đúng chỗ theo chính tả, và dời dấu khi từ dài thêm". Dấu phẩy trước "và" nối hai vế có chủ ngữ riêng thì *Ngữ pháp tiếng Việt* cho phép. D44 vẫn chọn tách hai vế đó thành hai câu (luật 3 ở `docs/CLAUDE.md`).
- **Thói quen phổ biến thứ hai là bị động thừa.** Ở cùng commit, kiểu câu "X được đặt là…", "Nhật ký đã được chuyển…" có khoảng 335 chỗ trong tài liệu chính. Khoảng 7 trên 10 mẫu bỏ được "được" mà câu vẫn đủ nghĩa. Cơ sở là tiếng Việt thiên về cấu trúc đề–thuyết (Cao Xuân Hạo), nên tân ngữ có thể đứng đầu câu làm đề mà không cần dấu hiệu bị động. Mozilla và Gengo cũng khuyên đổi câu bị động tiếng Anh thành câu chủ động.
- **Nhiều thói quen trong danh sách ứng viên gần như không có trong repo.** Ngoài câu ví dụ trong tài liệu này và trong `docs/CLAUDE.md`, lần đo ngày 20/12/2026 không thấy "được/bị … bởi", thì chồng ("đã đang"), "tiến hành" hay "bởi vì". Luật vẫn nên ghi các mục này để chúng không xuất hiện về sau.
- **Ba chỗ chưa có nguồn chính thức.** Đó là "một cách", "của" chồng nhiều tầng và "là một" thừa. Các mục này chỉ dựa trên đối chiếu ngữ pháp, nên tài liệu xếp chúng vào mức (c).

## 1. Nguồn đã dùng

Bảng dưới ghi điều mỗi nguồn nói. Các mục ở phần 3 dẫn nguồn theo mã ở cột đầu.

| Mã | Nguồn | Điều nguồn nói |
|---|---|---|
| NPTV | Trung tâm KHXH&NV Quốc gia, *Ngữ pháp tiếng Việt*, Nxb Khoa học Xã hội, 2002, tr. 282–287, mục "Dấu phẩy", bản trích trên [ngonngu.net](https://ngonngu.net/cv_daucau_khxh_03/92) | Mục 5.2: giữa các yếu tố của liên hợp song song, khi đã dùng kết từ thì thường lược bớt dấu phẩy. Mục 5.3: trong câu ghép, khi có kết từ thì có thể lược bớt dấu phẩy giữa các vế. Mục 5.4: thường không đặt dấu phẩy giữa đề và thuyết, trừ khi phần đề dài. |
| MS | Microsoft, *Vietnamese Localization Style Guide*, bản PDF sửa ngày 04/09/2024, [download.microsoft.com](https://download.microsoft.com/download/b/f/e/bfecb1b4-21ab-48fd-a48c-c2471b026f8f/vie-vnm-StyleGuide.pdf) | Mục 4.1.14: tiếng Anh hay đặt dấu phẩy trước "and", "or", còn tiếng Việt không áp quy tắc này, nên không dùng dấu phẩy trước "và" và "hoặc". Mục 4.1.5: tiếng Việt chỉ viết hoa chữ đầu, ví dụ "Chọn tất cả" chứ không phải "Chọn Tất Cả". Mục 4.1.4: mạo từ "a/an/the" không cần dịch, trừ khi "a" mang nghĩa "một". Mục 4.1.13: chủ ngữ giả "It" không dịch thành "Nó" ("Khó làm…", "Trời đang mưa"). Mục 4.1.17: danh động từ tiếng Anh dịch thẳng thành động từ, không cần thêm "việc" ("Đọc cuốn sách này là bắt buộc"). Mục 2.1.3: tránh dịch từng chữ, ví dụ "Không lưu được hình ảnh" thay cho "Lưu hình ảnh thất bại". Mục 4.1.7 có ví dụ bỏ "bởi vì… nên" và bỏ "được" khi viết lại câu. |
| MOZ | Mozilla, hướng dẫn văn phong tiếng Việt, [mozilla-l10n.github.io](https://mozilla-l10n.github.io/styleguides/vi/) | Cố đổi câu bị động tiếng Anh thành câu chủ động. Tránh viết hoa kiểu Title Case ("Thiết lập hệ thống", không phải "Thiết Lập Hệ Thống"). Cẩn thận với số nhiều: "Settings" là "Thiết lập", không phải "Các thiết lập". |
| PRO | Proton, "Guidance for Vietnamese", 28/10/2025, [localize.proton.me](https://localize.proton.me/t/guidance-for-vietnamese/3345) | Không đặt dấu phẩy trước "và", "hoặc" khi nối các thành phần liên quan ("người dùng hoặc nhóm", không phải "người dùng, hoặc nhóm"). Tiếng Việt cần ít lặp hơn tiếng Anh, nên bớt đại từ và sở hữu ("danh sách liên hệ" thay cho "danh sách liên hệ của bạn"). Tránh lạm dụng từ tiếng Anh. |
| GEN | Gengo, hướng dẫn văn phong tiếng Việt, [gengo.com](https://gengo.com/vi/?p=85205), không ghi ngày | Tránh câu bị động: "Không tìm thấy tập tin %s" thay cho "Tập tin %s không được tìm thấy". Tránh dịch từng chữ. Ví dụ liệt kê không có dấu phẩy trước "và" ("văn bản, hình ảnh và chuông đa âm điệu"). |
| CXH | Nguyễn Văn Hiệp, "Vài nét về lịch sử nghiên cứu cú pháp tiếng Việt: Từ 1990 đến nay", 24/11/2006, [ngonngu.net](https://ngonngu.net/cuphap_lichsu05/156), giới thiệu Cao Xuân Hạo, *Tiếng Việt – Sơ thảo ngữ pháp chức năng*, Quyển 1, 1991 | Cao Xuân Hạo phản đối việc áp khuôn ngữ pháp châu Âu ("Dĩ Âu vi trung") lên câu tiếng Việt. Câu tiếng Việt có cấu trúc đề–thuyết. Khả năng thêm "thì", "là", "mà" đánh dấu ranh giới đề–thuyết. |
| CXH2 | Nguyễn Tiến Hải, bài về câu bị động tiếng Việt, 29/05/2011, [blog](https://nguyentienhai.blogspot.com/2011/05/vietnamese-passive-sentences-from.html), nguồn thứ cấp | Bài dẫn Cao Xuân Hạo (2001, "Hai phép cộng và trừ trong ngôn ngữ", *Ngôn ngữ* số 10): tiếng Việt không có dạng bị động. Ông coi "được", "bị" là động từ mang nghĩa riêng chứ không phải dấu hiệu bị động. Tác giả bài viết không đồng ý với quan điểm này. |
| VNE | Tường Minh, "Lạm dụng tiếng Anh", VnExpress, 18/10/2021, [vnexpress.net](https://vnexpress.net/lam-dung-tieng-anh-4373194.html) | Chêm từ tiếng Anh khi đã có từ Việt thông dụng là lạm dụng. Cụm "đến từ" (ví dụ "Ông A… đến từ trường ĐH Bách khoa") là cấu trúc tiếng Anh, bỏ đi thì câu tự nhiên hơn. Thuật ngữ công nghệ khó dịch thì chêm được. |
| APL | Apple Style Guide, trang giới thiệu, [support.apple.com](https://support.apple.com/guide/applestyleguide/apsg1eef9171/web) | Văn phong của hướng dẫn này theo quy ước tiếng Anh Mỹ. Với nội dung đã bản địa hoá, người viết tra nguồn riêng của ngôn ngữ đó. Apple không công bố hướng dẫn văn phong tiếng Việt. |

Các nguồn đã tìm mà không đọc được bản số hoá có nội dung liên quan: sách của Diệp Quang Ban và Nguyễn Đức Dân, cuốn *Tiếng Việt, văn Việt, người Việt* của Cao Xuân Hạo và bài trên Tạp chí Khoa học ĐHQGHN về dịch câu bị động tiếng Anh (bản quét không có lớp chữ). Tài liệu này không dẫn các nguồn đó.

## 2. Danh mục

Cột "Tài liệu chính" đếm số chỗ khớp biểu thức tìm trong `README.md`, `CONTRIBUTING.md` và `docs/*.md`, trên commit `0e70fb3` (22/11/2026), tức văn chưa sửa theo D44. Cột này cho biết mỗi thói quen hay gặp tới đâu khi viết không theo luật. Cột "Đúng" ghi số mẫu thật sự là lỗi trên mười mẫu xem tay. Số hiện tại theo từng nhóm tài liệu nằm ở phần 4.

| Mục | Mức | Tài liệu chính | Đúng | Nguồn |
|---|---|---|---|---|
| A1. Dấu phẩy trong chuỗi liệt kê ("A, B, và C") | a | 42 | 6/10 | MS, PRO, GEN, NPTV |
| A2. Dấu phẩy trước "và/hoặc" nối hai vị ngữ chung chủ ngữ hoặc hai bổ ngữ | a | 94 | 4/10 | NPTV, MS, PRO |
| A3. "được/bị V bởi X" | a | 0 | — | NPTV (trật tự từ), CXH |
| A4. Tiêu đề viết hoa kiểu Title Case | a | 0 | — | MS, MOZ |
| A5. Thì chồng ("đã đang", "sẽ đã") | a | 0 | — | chưa có nguồn riêng |
| B1. Bị động thừa "được + V" không nêu ai làm | b | 335 | 7/10 | MOZ, GEN, CXH |
| B2. Danh hoá bằng "việc", "sự", "tiến hành" | b | 44 | 5/10 | MS |
| B3. "Nó", "Điều này", "Điều đó" mở câu | b | 24 | 7/10 | MS |
| B4. Ngoặc đơn dài chen giữa câu | b | 179 | 6/10 | D44 |
| B5. Nhiều dấu hai chấm trong một câu | b | 7 | 7/10 | D44 |
| B6. "đến từ" theo nghĩa "do", "lấy từ" | b | 2 | 8/10 | VNE |
| C1. Dấu phẩy trước "và/hoặc" nối hai vế có chủ ngữ riêng | c | khoảng 290 | — | NPTV |
| C2. "là một" với "một" thừa | c | 31 | 2/10 | MS (mạo từ) |
| C3. "của" chồng nhiều tầng | c | 14 | 2/10 | chưa có nguồn |
| C4. "Với X," mở câu | c | 55 | 3/10 | chưa có nguồn |
| C5. "sẽ được" | c | 8 | 4/10 | MOZ |
| C6. "Nếu…," không có "thì" | c | 106 | — | CXH (giữ "thì") |
| C7. Từ tiếng Anh chêm khi có từ Việt | c | 48 | 2/10 | VNE, PRO, `docs/internal/Glossary.md` |
| C8. "các/những" thừa | c | 2 | — | MOZ |
| C9. "của bạn" và đại từ thừa | c | 3 | 2/10 | PRO |
| C10. "thất bại" trong câu báo lỗi | c | 1 | 2/10 | MS |
| C11. "trong khi", "khi mà" | c | 4 | 1/10 | MS |
| C12. "một cách" + tính từ, "bởi vì… nên" | c | 0 | — | MS (bởi vì… nên) |

## 3. Từng mục

Mỗi mục ghi lý do, ngoại lệ, cách sửa và một cặp trước/sau lấy từ repo. Câu "sau" chỉ minh hoạ cách sửa. Người sửa thật vẫn giữ nguyên nghĩa và số liệu theo D44.

### Mức (a): chắc chắn sai, sửa theo khuôn và soát từng chỗ

**A1. Dấu phẩy trong chuỗi liệt kê.** Tiếng Anh Mỹ đặt dấu phẩy trước "and" ở cuối chuỗi (Oxford comma). MS nói rõ tiếng Việt không áp quy tắc này. PRO và GEN cũng không đặt dấu phẩy ở đó. NPTV mục 5.2 nói khi đã có kết từ thì thường lược dấu phẩy. Luật áp cho mọi chuỗi từ ba mục trở lên, kể cả khi mỗi mục là một vế câu ngắn.

- Ngoại lệ: khi một mục trong chuỗi đã chứa "và", bỏ dấu phẩy có thể làm người đọc nhầm ranh giới. Khi đó nên đổi cấu trúc thay vì giữ dấu phẩy, chẳng hạn đặt mục có "và" cuối chuỗi, dùng gạch đầu dòng hoặc tách câu. Cách này dựa trên đối chiếu ngữ pháp, chưa có nguồn riêng.
- Cách sửa: bỏ dấu phẩy ngay trước "và", "hoặc", "hay" cuối chuỗi.
- Trước (`docs/Decisions.md`, mục lục, D11): "Khi vị trí lệch, Lynk Key dựng lại bộ đệm, chứng minh app chậm, hoặc reset."
- Sau: "Khi vị trí lệch, Lynk Key dựng lại bộ đệm, chứng minh app chậm hoặc reset."

**A2. Dấu phẩy trước "và/hoặc" nối hai thành phần không phải hai vế câu.** Hai vị ngữ chung một chủ ngữ, hay hai bổ ngữ của một động từ, là một liên hợp. NPTV mục 5.2 nói khi đã có kết từ thì thường lược dấu phẩy, còn MS cấm hẳn. Chuỗi giao diện của repo cũng có lỗi này: `Localizable.xcstrings` có "Không thấy hộp thoại, hoặc đã chọn %@?", chép dấu phẩy của câu tiếng Anh "Don’t see the dialog, or chose %@?".

- Cách nhận ra: sau "và" không có chủ ngữ mới. Chủ ngữ của vế sau chính là chủ ngữ của vế trước.
- Ngoại lệ: vế sau rất dài hoặc có ngoặc, trạng ngữ chen giữa. Khi đó nên tách câu hơn là giữ dấu phẩy.
- Trước: "Lynk Key tự đặt dấu vào đúng chỗ theo chính tả, và dời dấu khi từ dài thêm."
- Sau: "Lynk Key tự đặt dấu vào đúng chỗ theo chính tả và dời dấu khi từ dài thêm."
- Trước (`CONTRIBUTING.md`): "Bạn hãy sửa `project.yml`, và không sửa hay commit `.xcodeproj`."
- Sau: "Bạn hãy sửa `project.yml` và không sửa hay commit `.xcodeproj`."

**A3. "được/bị V bởi X".** Tiếng Việt đặt tác thể ngay sau "được/bị" và trước động từ ("bị mẹ mắng"), không đẩy nó ra sau bằng "bởi" như "by" của tiếng Anh. CXH cho thấy khuôn này là áp ngữ pháp châu Âu lên câu tiếng Việt. Không có nguồn nào trong phần 1 nêu riêng chữ "bởi", nên lý do chính là trật tự từ.

- Cách sửa: chuyển tác thể lên ngay sau "được/bị" hoặc viết câu chủ động.
- Trước: "`known` không còn bị ghi đè bởi một `selectedRange` cũ"
- Sau: "một `selectedRange` cũ không còn ghi đè `known`"

**A4. Tiêu đề viết hoa kiểu Title Case.** MS và MOZ cùng nói tiếng Việt chỉ viết hoa chữ đầu và tên riêng. Repo hiện không có tiêu đề nào vi phạm, kể cả chuỗi giao diện tiếng Việt ("Gõ Nhanh" là tên app). Luật này giữ cho tiêu đề mới không chép cách viết hoa của bản tiếng Anh, vì [`docs/internal/Glossary.md`](../Glossary.md) đòi Title Case cho nút và tiêu đề tiếng Anh.

**A5. Thì chồng.** Tiếng Việt chỉ dùng một trong "đã", "đang", "sẽ" và thường bỏ cả ba khi ngữ cảnh đã rõ thời gian (MS mục 4.1.17). Ghép hai từ chỉ thời ("đã đang", "sẽ đã") là dịch máy móc từ thì hoàn thành hay tiếp diễn của tiếng Anh. Repo không có chỗ nào như vậy. Điểm "không ghép" dựa trên đối chiếu ngữ pháp. MS không nói riêng điểm này.

### Mức (b): sai trong đa số trường hợp, cần đọc cả câu

**B1. Bị động thừa.** Câu tiếng Anh hay dùng bị động khi không cần nêu ai làm. Tiếng Việt thiên về đề–thuyết (CXH), nên đối tượng đứng đầu câu làm đề là đủ: "Nhà này xây năm 1990" là câu tự nhiên, không cần "được". MOZ và GEN khuyên đổi bị động thành chủ động. Ngoài ra, CXH2 dẫn Cao Xuân Hạo coi "được" và "bị" là động từ có nghĩa riêng (được là có lợi, bị là chịu thiệt). Vì vậy dùng "được" cho việc trung tính, nhất là việc bất lợi, nghe như văn dịch. Phần nghĩa lợi, hại này là suy luận từ CXH2 và cần kiểm chứng với bản gốc.

- Khi vẫn đúng: "được" mang nghĩa "có thể" ("gõ được", "không đọc được"), "được" chỉ việc có lợi cho chủ ngữ hoặc câu cần nhấn mạnh rằng một việc do người khác làm.
- Cách sửa: bỏ "được" và để đối tượng làm đề. Khi biết ai làm và việc ai làm là thông tin quan trọng thì viết câu chủ động.
- Trước (`docs/internal/Glossary.md`): "Phím Enter của bàn phím Mac được gọi là Return."
- Sau: "Phím Enter của bàn phím Mac gọi là Return."
- Trước (`docs/internal/Compatibility.md`): "Vì vậy hạn chờ được đặt là 20 ms (ngưỡng p99 của D42)"
- Sau: "Vì vậy hạn chờ là 20 ms (ngưỡng p99 của D42)"
- Trước (`docs/internal/Glossary.md`): "Từ mới phải được thêm vào đây trước khi viết câu dùng nó."
- Sau: "Phải thêm từ mới vào đây trước khi viết câu dùng từ đó."

**B2. Danh hoá.** Tiếng Anh biến động từ thành danh từ ("the removal of", "-ing") để làm chủ ngữ. Tiếng Việt dùng thẳng động từ làm chủ ngữ hay bổ ngữ. MS mục 4.1.17 nói không cần thêm "việc". Repo không có "tiến hành" hay "thực hiện việc".

- Khi vẫn đúng: "việc" là danh từ chỉ công việc ("Việc này cần xong trước bản chính thức", "việc đang chờ"). Mẫu đếm đã loại phần lớn các chỗ này, nhưng còn khoảng một nửa số chỗ khớp là nghĩa "công việc".
- Cách sửa: bỏ "việc", "sự" hoặc viết lại để động từ làm vị ngữ.
- Trước (`docs/internal/Glossary.md`): "Việc bỏ app khỏi danh sách nguồn luôn được viết đủ là "bỏ Lynk Key khỏi nguồn đầu vào"."
- Sau: "Khi nói tới bỏ app khỏi danh sách nguồn, luôn viết đủ là "bỏ Lynk Key khỏi nguồn đầu vào"."

**B3. "Nó", "Điều này", "Điều đó" mở câu.** MS mục 4.1.13 nói chủ ngữ giả "It" của tiếng Anh không dịch thành "Nó". Trong văn viết, câu tiếng Việt thường nhắc lại danh từ kèm "này" thay cho "nó" chỉ vật. "Điều này" mở câu là bản dịch của "This". Nhiều khi chủ ngữ thật của câu là một sự việc cụ thể hơn. Phần về văn viết là đối chiếu ngữ pháp. MS chỉ nói về chủ ngữ giả.

- Khi vẫn đúng: câu ngắn ngay sau câu có danh từ đó, khi nhắc lại danh từ làm câu nặng hơn.
- Trước (`docs/internal/Releasing.md`): "Đường quảng bá (`promote-release.sh`) cũng chưa chạy thật. Nó cần một bản beta đã công bố trên GitHub…"
- Sau: "Đường quảng bá (`promote-release.sh`) cũng chưa chạy thật. Script này cần một bản beta đã công bố trên GitHub…"
- Trước (`docs/internal/Compatibility.md`): "Điều này được phát hiện ở lượt đo D20 ngày 30/10/2026"
- Sau: "Lượt đo D20 ngày 30/10/2026 phát hiện lỗi này"

**B4. Ngoặc đơn dài chen giữa câu.** D44 cấm nhồi ý bằng ngoặc đơn chỉ để lấy ngắn. MS mục 4.1.14 nói phần trong ngoặc là lời chú thích, bỏ đi thì nghĩa không đổi. Một ngoặc dài hơn khoảng 50 ký tự thường chứa một ý riêng, nên nó nên thành câu riêng. Biểu thức đếm đã bỏ ngoặc chỉ chứa số D/N, mã hay đường dẫn.

- Khi vẫn đúng: ngoặc ghi điều kiện đo ngắn (máy, ngày, commit) đứng sát số đo hoặc ghi tên mã.
- Trước (`docs/README.md`): "Luật ghi thông tin (mỗi sự kiện chỉ ghi ở một chỗ, file nào cập nhật lúc nào) nằm ở…"
- Sau: "Luật ghi thông tin nằm ở… Luật đó quy định mỗi sự kiện chỉ ghi ở một chỗ và file nào cập nhật lúc nào."

**B5. Nhiều dấu hai chấm trong một câu.** D44 cấm nối các vế bằng dấu hai chấm. MS mục 4.1.14 chỉ dùng dấu hai chấm để mở một danh sách hay một lời dẫn. Khuôn "Nhãn: nội dung; nhãn: nội dung" là cách ghi chú của tài liệu tiếng Anh. Biểu thức đếm chặt nên chỉ bắt 7 chỗ trong tài liệu chính (đếm ngày 22/11/2026).

- Trước (`docs/internal/research/OpenKeyNotes.md`): "Kiểu cũ: mặc định nguyên âm đầu; cụm ba nguyên âm hoặc cụm có phụ âm cuối hợp lệ: chữ thứ hai; cụm có ê, ơ: chữ đó."
- Sau: "Với kiểu cũ, dấu mặc định đặt ở nguyên âm đầu. Cụm ba nguyên âm và cụm có phụ âm cuối hợp lệ đặt dấu ở chữ thứ hai. Cụm có ê hay ơ đặt dấu ở chính chữ đó."

**B6. "đến từ".** VNE coi "đến từ" là cấu trúc tiếng Anh ("comes from"). Trong tài liệu kỹ thuật, cụm này thường thay cho "do… gây ra" hay "lấy từ".

- Trước (`docs/internal/research/JetBrainsInput.md`): "lỗi D4 ở WebStorm đến từ JBR hay từ chỗ khác"
- Sau: "lỗi D4 ở WebStorm do JBR hay do chỗ khác gây ra"

### Mức (c): tuỳ ngữ cảnh, chỉ sửa khi câu nặng nề

**C1. Dấu phẩy trước "và/hoặc" nối hai vế có chủ ngữ riêng.** NPTV mục 5.3 cho phép giữ hay bỏ dấu phẩy giữa các vế câu ghép có kết từ. MS cấm dấu phẩy trước "và" mà không phân biệt, nhưng các ví dụ của MS đều là chuỗi liệt kê. Đây là phần lớn trong 426 chỗ của tài liệu chính. Mật độ cao cho thấy thói quen nối hai câu bằng ", và" của tiếng Anh. Theo D44, hai ý ngang hàng nên viết thành hai câu.

- Cách sửa đề xuất: vế nào là một ý riêng thì tách thành câu riêng. Hai vế ngắn và gắn chặt thì bỏ dấu phẩy. Chỉ giữ dấu phẩy khi bỏ nó làm người đọc ghép nhầm chủ ngữ của vế sau vào vế trước.
- Trước (`CONTRIBUTING.md`): "Lynk Key là phần mềm tự do theo giấy phép GPLv3 (`[LICENSE](LICENSE)`), và mọi đóng góp gửi vào repo cũng theo giấy phép này."
- Sau: "Lynk Key là phần mềm tự do theo giấy phép GPLv3 (`[LICENSE](LICENSE)`). Mọi đóng góp gửi vào repo cũng theo giấy phép này."

**C2. "là một".** MS mục 4.1.4 nói mạo từ "a" chỉ dịch khi nó mang nghĩa "một". Câu phân loại "X là một Y" vẫn tự nhiên trong tiếng Việt, nên phần lớn chỗ khớp không cần sửa. Chỉ bỏ "một" khi nó không thêm nghĩa và câu đã dài. Ví dụ "`advanced` là một enum" (`docs/internal/Architecture.md`) đọc được cả hai cách.

**C3. "của" chồng nhiều tầng.** Câu như "bộ đệm của app thử và của Telegram" là tiếng Việt bình thường. Chỉ khi ba tầng "của" nối liền ("phần còn lại của việc đo lại của…") mới nên viết lại bằng định ngữ ghép hoặc tách câu. Mục này chưa có nguồn.

**C4. "Với X," mở câu.** "Với" có thể là bản dịch của "With" hay "For", nhưng "Với trình duyệt, …" vẫn là cách nêu đề quen thuộc của tiếng Việt. Chỉ đổi thành "Khi…", "Ở…" khi "Với" làm câu mơ hồ. Ví dụ trong `docs/internal/Compatibility.md`, "Với hạn 20 ms, mỗi lần chờ…" rõ hơn khi viết "Khi hạn là 20 ms, mỗi lần chờ…". Mục này chưa có nguồn.

**C5. "sẽ được".** Đây thường là bị động tương lai dịch từ "will be". Chuỗi giao diện "Lynk Key sẽ được thêm vào nguồn đầu vào của macOS" đúng ngữ pháp. Muốn sửa thì sửa theo B1. Chuỗi giao diện sửa qua String Catalog và canvas theo D41 (Ngôn ngữ giao diện).

**C6. "Nếu…," không có "thì".** Cả hai dạng đều đúng. CXH cho thấy "thì" là dấu ranh giới đề–thuyết của tiếng Việt, nên người sửa không coi "thì", "là", "mà" là từ thừa và không xoá chúng hàng loạt.

**C7. Từ tiếng Anh chêm vào câu.** VNE và PRO khuyên dùng từ Việt khi đã có từ thông dụng, nhưng chấp nhận thuật ngữ công nghệ. Trong repo, thuật ngữ đã chốt ở [`docs/internal/Glossary.md`](../Glossary.md) và tên giao diện của macOS (D38 (Chữ trên giao diện)) đứng trên mọi luật ở đây. Phần lớn chỗ khớp là nhãn tiếng Anh trích nguyên văn hoặc thuật ngữ ("GitHub issue", "input mode"), nên chỉ sửa từ chêm không có lý do, ví dụ "user" khi có "người dùng".

**C8. "các/những" thừa.** MOZ nói "Settings" là "Thiết lập", không phải "Các thiết lập". Tiêu đề như "Các hướng không chọn" (`docs/internal/research/`) vẫn đọc được, nên chỉ bỏ "các" khi danh từ đã đủ nghĩa số nhiều.

**C9. "của bạn" và đại từ thừa.** PRO nói tiếng Việt cần ít đại từ và sở hữu hơn tiếng Anh. Repo chỉ có vài chỗ, phần lớn nằm trong lời giao việc ("ngữ cảnh của bạn"), nơi đại từ có lý do.

**C10. "thất bại" trong câu báo lỗi.** MS mục 2.1.3 nói câu báo lỗi viết "Không lưu được hình ảnh" thay cho "Lưu hình ảnh thất bại". Trong văn kỹ thuật, "làm `enable()` thất bại" vẫn đúng nghĩa. Luật này nên áp chủ yếu cho chuỗi giao diện.

**C11. "trong khi", "khi mà".** MS mục 4.1.9 dùng "trong khi" cho "while" và "during". Repo dùng "trong khi" để đối lập hai việc ("…, trong khi Telex của Apple gõ đúng các từ đó"), một cách nói tự nhiên. Repo không có "khi mà".

**C12. "một cách" + tính từ, "bởi vì… nên".** Repo không có hai mẫu này. "Một cách" ghép trước tính từ để dịch đuôi "-ly" chưa có nguồn chính thức. Tiếng Việt đặt thẳng tính từ sau động từ ("chạy nhanh", "đọc kỹ"). Ví dụ của MS mục 4.1.7 viết lại câu "Bởi vì… nên…" thành "Nhờ… nên…".

## 4. Số đo theo nhóm tài liệu

Đo ngày 20/12/2026 bằng lệnh ở mục "Cách đo lại", trên nội dung repo ở commit gần nhất sửa bảng này. Cột `docs/internal/research/` đo sau khi các tài liệu nghiên cứu đã viết lại theo D44. Bảng đếm số chỗ khớp, không phải số lỗi. Muốn ước số lỗi thì nhân với tỉ lệ "Đúng" ở phần 2. Nhóm "Các `CLAUDE.md`" gồm mọi file `CLAUDE.md` của repo và `docs/internal/CodeComments.md`. `.claude/` viết bằng tiếng Anh nên không đếm.

| Mục | Tài liệu chính | `docs/internal/research/` | Canvas | Chuỗi giao diện tiếng Việt | Các `CLAUDE.md` |
|---|---|---|---|---|---|
| Mọi dấu phẩy trước "và/hoặc/hay" | 19 | 12 | 6 | 2 | 3 |
| A1. Chuỗi liệt kê | 0 | 2 | 1 | 0 | 1 |
| A2. Hai vị ngữ hoặc bổ ngữ | 6 | 4 | 2 | 2 | 2 |
| A3. "được/bị … bởi" | 0 | 5 | 0 | 0 | 1 |
| A5. Thì chồng | 0 | 9 | 0 | 0 | 0 |
| B1. "được + V" | 66 | 245 | 13 | 6 | 14 |
| B2. "việc", "sự" danh hoá | 9 | 23 | 0 | 0 | 7 |
| B3. "Nó", "Điều này" mở câu | 0 | 1 | 0 | 0 | 0 |
| B4. Ngoặc dài | 26 | 229 | 0 | 0 | 8 |
| B5. Nhiều dấu hai chấm | 2 | 15 | 27 | 4 | 0 |
| B6. "đến từ" | 1 | 9 | 0 | 0 | 0 |
| C2. "là một" | 10 | 56 | 2 | 0 | 3 |
| C3. "của" chồng | 10 | 49 | 0 | 0 | 1 |
| C4. "Với X," mở câu | 14 | 81 | 2 | 1 | 2 |
| C5. "sẽ được" | 0 | 5 | 5 | 2 | 0 |
| C6. "Nếu…," không "thì" | 18 | 70 | 9 | 3 | 2 |
| C7. Từ tiếng Anh chêm | 20 | 222 | 15 | 0 | 3 |
| C11. "trong khi" | 0 | 21 | 0 | 0 | 1 |
| C12. "một cách", "bởi vì" | 0 | 9 | 1 | 0 | 0 |

Ở `docs/internal/research/`, 11 trong 12 dấu phẩy trước "và/hoặc/hay" nằm trong câu ví dụ và bảng nguồn của tài liệu này. Chỗ còn lại ở `ChromeStaleAnswerPastEditLimit.md` là dấu phẩy đúng, đặt giữa hai vế của cặp "hoặc … hoặc …". Mọi chỗ khớp của A3, A5 và "bởi vì" là câu ví dụ trong tài liệu này và trong `docs/CLAUDE.md`.

Chỗ khớp không phải lỗi thường thuộc các loại sau:

- Câu ví dụ cố ý minh hoạ lỗi nằm trong tài liệu này và trong `docs/CLAUDE.md`.
- "Được" mang nghĩa "có thể", "được phép" hay làm tính từ, còn "việc" mang nghĩa công việc.
- Biểu thức không tách được ngoặc ghi điều kiện đo (máy, ngày, commit, số lượt) và dấu hai chấm trong nhãn, giờ hay chữ giao diện. Canvas có nhiều chỗ khớp B5 vì biểu thức nối các nhãn ngắn sau khi bỏ thẻ HTML.

### Cách đo lại

Lệnh dưới tạo một file văn bản cho mỗi nhóm, bỏ tiền tố tên file và số dòng, rồi đếm từng biểu thức. `rg` không lọc bằng `--glob` những file ghi thẳng trên dòng lệnh, nên lệnh bỏ `docs/CLAUDE.md` khỏi danh sách file trước khi gọi `rg`. Canvas chỉ lấy dòng có chữ tiếng Việt sau khi bỏ thẻ HTML. Chuỗi giao diện chỉ lấy giá trị tiếng Việt trong String Catalog. Cần `rg` có PCRE2 và `jq`.

```zsh
D=$(mktemp -d); cd /path/to/lynkkey
rg -N --no-filename . README.md CONTRIBUTING.md $(ls docs/*.md | grep -vx docs/CLAUDE.md) > $D/main
rg -N --no-filename . docs/internal/research -g '*.md' > $D/research
for f in docs/canvas/src/*.dc.html; do sed -E 's/<[^>]*>/ /g' $f; done | rg '[à-ỹđ]' > $D/canvas
jq -r '.strings[] | .localizations.vi.stringUnit.value // empty' Apps/LynkKey/Resources/Localizable.xcstrings > $D/xcs
cat $(git ls-files '*CLAUDE.md') docs/internal/CodeComments.md > $D/claudemd
# Đếm một biểu thức P trên một nhóm G:
rg --pcre2 -o -- "$P" $D/$G | wc -l
```

Các biểu thức, mỗi dòng gồm mã mục, một dấu tab và biểu thức:

```text
comma_all	,\s+(và|hoặc|hay)\s
A1	(?:^|[.;:(]\s|-\s|\*\*\s)([^,.;:\n]{1,40}),\s([^,.;:\n]{1,40}),\s(?:[^,.;:\n]{1,40},\s){0,4}(và|hoặc|hay)\s[^,.;:\n]{1,40}?(?=[.;:)\n]|$)
A2	,\s+(và|hoặc|hay)\s+(không|chưa|chỉ|có thể|cũng|vẫn|đã|sẽ|đang|mới|luôn|được|bị|là|có|gọi|ghi|đặt|dời|hiện|mở|chạy|thêm|bỏ|xoá|giữ|dùng|đọc|chờ|trả|đổi|khớp|cần|phải|tự|làm|cài|gõ|kiểm|đo|sửa|thay)\b
A3	\b(được|bị)\s[^.,;:\n]{1,40}\sbởi\b
A5	\b(đã đang|đã sẽ|sẽ đang|sẽ đã)\b
B1	(?<!không |chưa |gõ |làm |đọc |dùng |thay |sửa |cài |bật |chạy |ra |xoá |đo |giữ |đổi |mở |lấy |thấy |hiện |nhận |đúng |có |thì |là |nào |nên |phải |ai |sẽ |vẫn |cũng |đã )\bđược (?!không|nữa|rồi|$|\.|,)\p{Ll}+
B2	(?:\b(?:cho|thay cho|về|để|nhờ|vì|bằng|của|với|là|tránh|chấp nhận|cho phép) việc\b|(?:^|[.!?]\s|-\s|\*\*\s?)Việc \p{Ll})|\bsự (?!cố|kiện|thật|việc|khác|thể)\p{Ll}+|\b(tiến hành|thực hiện việc)\b
B3	(?:^|[.!?]\s|-\s|\*\*\s?)(Nó|Điều này|Điều đó)\b
B4	\((?![DN]\d|`|http)[^)\n]{50,}\)
B5	^(?!\s*[|#])(?:[^:`\n]*:\s){2,}
B6	\bđến từ\b
C2	\blà một (?!lần|số|phần|trong|cách|chỗ)\p{Ll}+
C3	\bcủa\s[^.,;:()\n]{1,25}\scủa\b
C4	(?:^|[.!?]\s|-\s|\*\*\s?)Với [^,\n]{1,40},
C5	\bsẽ được\b
C6	\b[Nn]ếu\b(?:(?!\bthì\b)[^.;:\n])*,
C7	(?<![`\w/.-])(?i:user|feature|default|fix|support|issue|workaround|fallback|edge case|use case|setting|check|update|flow|step|output|input)(?![`\w/.-])
C11	\btrong khi\b
C12	\bmột cách (?!khác|để|gõ|làm|sửa|duy nhất|nào|vá)\p{Ll}+|\bbởi vì\b
```

Tỉ lệ "Đúng" ở phần 2 lấy từ mười mẫu xem tay, hoặc từ toàn bộ số mẫu khi có ít hơn mười, lấy rải đều trong tài liệu chính và `docs/internal/research/`. Mục A1 xem 30 mẫu, đúng 19. Mục A2 xem 16 mẫu, đúng 6. Mục B1 xem 13 mẫu, đúng 9.

## 5. Giới hạn

- Biểu thức tìm chỉ là bộ lọc thô. Mẫu A2 không phân biệt được chủ ngữ mới bắt đầu bằng động từ tồn tại ("và không có lệnh…") với vị ngữ chung chủ ngữ, nên mỗi chỗ cần người đọc. Số "khoảng 290" của C1 là phép trừ, không phải số đếm trực tiếp.
- Canvas đếm theo dòng sau khi bỏ thẻ, nên một câu trải trên nhiều thẻ có thể bị tách hoặc bị bỏ sót.
- Mục B1 dựa trên lập luận đề–thuyết của Cao Xuân Hạo qua hai nguồn thứ cấp. Ý "được là có lợi, bị là chịu thiệt" là suy luận và cần kiểm chứng với bản gốc. Chính MS vẫn dùng bị động trong ví dụ tiếng Việt ("Địa chỉ website sẽ được gửi cho Microsoft"), nên B1 không phải luật cấm tuyệt đối.
- Các mục C3, C4, C12 ("một cách") và quy tắc đổi cấu trúc ở ngoại lệ của A1 chưa có nguồn chính thức. Chúng chỉ dựa trên đối chiếu ngữ pháp.
