# Đầu vào test lấy từ bộ gõ khác (thu thập và so sánh)

Trang này tả cách chạy engine của Lynk Key trên **chuỗi phím** lấy từ bộ test của 10 bộ gõ tiếng Việt khác, rồi so với đáp án của họ để tìm ca đáng xem lại. Đáp án của họ không bao giờ là kết quả mong đợi của Lynk Key (D10 (Engine tự viết)). Test kiểm engine bằng bất biến rút từ chính tả và `docs/Decisions.md`, còn đáp án của họ chỉ dùng để so. Ghi công nguồn và giấy phép nằm ở [`docs/internal/research/external-test-inputs/NOTICE.md`](NOTICE.md). Người góp mã đọc khi chạy lại phép so sánh hoặc xem lớp của một ca khác.

## Hiện trạng (20/12/2026)

- **Ở lượt quét từ điển (mục 7, 17/12/2026), mọi âm tiết chuẩn của hai danh sách tiếng Việt đều ra đúng chữ khi gõ theo 4 thứ tự phím, 3 kiểu chữ hoa và 4 cấu hình.** Ở phía tiếng Anh, 93.052 trên 97.592 từ giữ nguyên ở Telex mặc định. Từ mà chữ sau lần gõ đúp còn dấu thì D4 khôi phục từ mốc trước lần gõ đúp đó (mục 7.2).
- **Phép so gồm 10.303 ca** từ 10 nguồn (Telex 8.222, VNI 2.028, Telex đơn giản 53). Các nguồn không kiểm chữ ở 235 ca. Trong số còn lại, **8.082 ca khớp và 1.986 ca khác**.
- Ca khác chia theo lớp như sau (mục 1; định nghĩa lớp ở mục 3.3): **A 422** (Lynk Key cố ý khác theo một quyết định), **B 1.493** (do tuỳ chọn của nguồn mà Lynk Key không có), **C 67** (đáp án của họ sai chính tả) và **X 4** (không so được). Hai lớp còn lại là **D 0** (lỗi của Lynk Key) và **E 0** (cần quyết định mới). Không còn ca nào chưa xếp lớp.
- **Phép so tìm được bốn kiểu lỗi của Lynk Key, cả bốn đã sửa** (mục 2.1). Mười một câu hỏi về luật đã thành quyết định (mục 2.2).
- Các số trên là số đếm của lần chạy `scripts/research/external-tests/compare.sh` ngày 30/11/2026, với D26 (Gõ đúp phím dấu) và D32 (Backspace) như hiện nay. Khung test mô phỏng D20 (Thêm dấu cho từ đã gõ) theo cách đọc ở chữ cái đầu tiên cùng ba ngoại lệ (mục 3.4). Đây là mô phỏng, chưa chạy trên Lynk Key thật.
- **Số trên chưa tính ý "Mốc khôi phục" của D4 (17/12/2026).** Theo ý này, chữ sau lần gõ đúp mà còn dấu thì D4 khôi phục từ mốc trước lần gõ đúp đó. Vì vậy một số ca lớp A dòng D26 ra khác lần đếm ("worry␣", "express␣" giữ nguyên; "chuawrwz" kèm dấu cách ra "chuawrwz"). Muốn đếm lại thì cần đáp án của các nguồn và file lớp. Dựng lại file lớp là việc của M11 ([`Roadmap.md`](../../Roadmap.md) mục M11), vì không có file lớp thì mọi ca khác chỉ hiện là "unreviewed".
- Phép so không chạy mã nào của các dự án khác, chỉ đọc file. Thư mục này không chứa đáp án của họ. Vài ca ví dụ ở mục 1 và 2 nhắc đáp án của họ, có ghi nguồn.
- Không có khẳng định nào về API Apple trong file này.

## 1. Kết quả theo lớp

Bảng dưới chia ca theo nguồn. Các cột "Khác" gồm cả lớp X. Các cột có `src:` đếm ca có tuỳ chọn của nguồn mà Lynk Key không có (mục 4.2).

| Nguồn | Ca | Họ không kiểm chữ | Khớp, không `src:` | Khác, không `src:` | Khớp, có `src:` | Khác, có `src:` |
|---|---|---|---|---|---|---|
| gonhanh | 4.110 | 119 | 2.229 | 85 | 1.509 | 168 |
| ibus-teni | 3.050 | 1 | 0 | 0 | 1.627 | 1.422 |
| fcitx5-unikey | 1.325 | 1 | 7 | 0 | 1.225 | 92 |
| uvie-rs | 947 | 37 | 1 | 0 | 744 | 165 |
| ibus-telex | 323 | 11 | 283 | 28 | 0 | 1 |
| XKey | 263 | 30 | 216 | 4 | 10 | 3 |
| vi-rs | 182 | 12 | 166 | 4 | 0 | 0 |
| bamboo-core | 67 | 7 | 48 | 12 | 0 | 0 |
| ibus-bamboo | 32 | 17 | 14 | 1 | 0 | 0 |
| goxkey | 4 | 0 | 3 | 1 | 0 | 0 |
| **Tổng** | **10.303** | **235** | **2.967** | **135** | **5.115** | **1.851** |

Bảng dưới chia ca khác theo lớp.

| Nguồn | A | B | C | D | E | X | Chưa xếp |
|---|---|---|---|---|---|---|---|
| gonhanh | 197 | 21 | 34 | 0 | 0 | 1 | 0 |
| ibus-teni | 0 | 1.416 | 6 | 0 | 0 | 0 | 0 |
| fcitx5-unikey | 84 | 8 | 0 | 0 | 0 | 0 | 0 |
| uvie-rs | 102 | 46 | 17 | 0 | 0 | 0 | 0 |
| ibus-telex | 19 | 1 | 9 | 0 | 0 | 0 | 0 |
| XKey | 4 | 1 | 1 | 0 | 0 | 1 | 0 |
| vi-rs | 4 | 0 | 0 | 0 | 0 | 0 | 0 |
| bamboo-core | 10 | 0 | 0 | 0 | 0 | 2 | 0 |
| ibus-bamboo | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| goxkey | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| **Tổng** | **422** | **1.493** | **67** | **0** | **0** | **4** | **0** |

### 1.1 Lớp A: Lynk Key cố ý khác (422)

| Quyết định | Ca | Điểm khác |
|---|---|---|
| D26 (Gõ đúp phím dấu) | 213 | Gõ đúp phím dấu thanh hay phím biến đổi bỏ biến đổi và khoá tới hết từ hoặc tới khi ⌫ xoá chữ của phím gõ đúp. Mốc khôi phục là chữ đang hiển thị (D4 (Từ nước ngoài)). Trong số này có 84 ca của fcitx5-unikey. UniKey dùng w thứ hai để thêm móc cho u ("uow" rồi w ra "ươ"), còn Lynk Key coi đó là gõ đúp và để D35 ("uơ" và "ươ") quyết uơ/ươ. 4 ca là dấu thanh của vần oo ở o thứ hai ("xoòng"). 1 ca là "ww" trên "ưa" bỏ móc ("chuawrwz" → "chủawz"). Ca này không có ranh giới từ. Thêm dấu cách thì D4 khôi phục "chuawrwz", vì chữ sau lần gõ đúp còn dấu hỏi (D4, ý "Mốc khôi phục"). |
| D30 (Kiểm tra chính tả), dấu thanh trên vần tắc | 36 | Engine nhận huyền, hỏi, ngã trên vần có âm cuối p, t, c, ch khi đang giữa từ ("catr" hiện "cảt"). Khi kết thúc từ, D4 khôi phục. Tắt tự khôi phục thì chữ đó ở lại. |
| D31, nới cho địa danh | 33 | K đứng được trước mọi nguyên âm ("kò", "ká", "Kẩ", "kô" hợp lệ). Âm cuối k chỉ đứng sau ă và phải có sắc/nặng, nên "Busk", "Ddawk" được khôi phục. |
| D4, tiếng Việt thắng | 21 | Từ vừa là tiếng Anh vừa là âm tiết hợp lệ ra chữ Việt (sims → sím). Từ có phím giống tiếng Anh hơn hẳn thì giữ nguyên (per, wrong). |
| D32 (Backspace) | 20 | ⌫ xoá chữ cuối đang hiển thị cùng dấu trên chữ đó và ở kiểu đặt dấu cũ không đặt lại dấu (kiểu cũ "loạn" ⌫ → "loạ", bamboo-core ra "lọa"). Nguồn khác xoá theo phím ("thật" ⌫⌫ → "th", uvie-rs ra "thạ"). |
| D30 | 19 | Từ đã sai chính tả thì engine để nguyên phím sau như chữ cái, không biến đổi và không nuốt phím đó. |
| D30, D20, không tự thêm dấu phụ | 15 | Engine không tự thêm mũ hay móc mà người gõ chưa gõ. "thuocs" giữa từ hiện "thuóc" rồi khôi phục khi kết thúc từ, còn uvie-rs ra "thuốc". |
| D26, giới hạn đã biết | 13 | Từ tiếng Anh có chữ lặp trùng phím dấu thanh hay phím biến đổi mất một chữ ("versus" → "veus"). Số ca là của lần đếm 30/11/2026. Theo D4, ý "Mốc khôi phục", "worry" và "express" giữ nguyên, nên số này chưa đếm lại. |
| D4, chỉ khôi phục khi kết thúc từ | 10 | Giữa từ, Lynk Key còn hiện chữ đã biến đổi, còn uvie-rs bỏ biến đổi ngay khi vần sai. Khi kết thúc từ, hai bên ra cùng chữ. |
| D35 | 10 | "uow", "uwo", "nuo7" ở cuối từ ra uơ ("uwo␣" → "uơ␣", "nguwo" → "nguơ", "huwo" → "huơ"). |
| D4, D31, khôi phục khi kết thúc từ | 8 | Chữ không phải âm tiết hợp lệ (đs, đm, đz, "saax", "tiesz") trả về đúng phím đã gõ. |
| D31, b, m, p, v với âm đệm | 5 | "more", "bore", "pore" ra "moẻ", "boẻ", "poẻ" (hợp lệ, tiếng Việt thắng theo D4). |
| D28 (Đặt dấu tự do) | 3 | Các ca chạy khi đặt dấu tự do tắt. Phím d sau nguyên âm biến d đầu từ thành đ. |
| D28, phím biến đổi khác loại | 3 | "aaw" → "ă", "ooww" → "ow" (đổi dấu, rồi "ww" bỏ móc theo D26). |
| D15 (Cài đặt mặc định) | 2 | Kiểu cũ ra "hòa". Đáp án của uvie-rs là kiểu mới dù test chạy kiểu cũ. |
| D20, D26 | 2 | Sau ⌫ qua dấu cách, phím biến đổi đọc lại từ trước và gõ đúp bỏ mũ ("tuân" + a → "tuana", "tiêng" + e → "tienge"). Còn gonhanh coi a, e là chữ. |
| D31, "qui" không hợp lệ | 2 | "quis", "quir" (kiểu cũ) giữ nguyên, còn uvie-rs ra "quí", "quỉ". |
| D40 (Chữ dựng sẵn và phím z) | 2 | Phím z khi từ chưa có dấu thanh là chữ z, không bỏ mũ ("kongoz" hiện "kôngz" khi tắt tự khôi phục). Còn gonhanh bỏ mọi dấu phụ. |
| D31, iê không đứng đầu âm tiết | 1 | "ieje" không biến đổi. |
| D31, chữ cái đứng một mình | 1 | "aw␣" ra "ă␣", còn gonhanh khôi phục "aw" theo danh sách từ tiếng Anh (`src:`, lớp B nhường A). |
| D21 (Gõ tắt phụ âm), D23 (w → qu chỉ ở VNI), D36 (VNI: chữ số thành dấu) | 1 mỗi quyết định | Gõ tắt phụ âm chỉ áp khi kết thúc từ. Telex không có w → qu. Chữ số không đặt được dấu thì đi thẳng. |

Có 7 ca đưa chữ tiếng Việt dựng sẵn tới engine như một phím (mục 4.1). Cả 7 ca khớp với họ (D40).

### 1.2 Lớp B: do tuỳ chọn của nguồn (1.493)

| Tuỳ chọn | Ca | Ghi chú |
|---|---|---|
| `src:dictionary` (ibus-teni) | 1.416 | Gần hết là từ viết tắt có đ (đbp, hđqt, tnđh…), từ mượn nhiều âm tiết (amiđan, bôxit, café) và từ tiếng Anh giữa từ. Lynk Key không dùng từ điển (D4, D31). |
| `src:englishDictionary` (gonhanh, uvie-rs) | 67 | Giữa từ, họ đã hiện chữ tiếng Anh ("good"), còn Lynk Key hiện "gôd" và khôi phục khi kết thúc từ. Từ sai không có trong danh sách của họ thì họ giữ nguyên (chứcc, tàoo, đc). Với "good←book", "gôd" có sẵn không phải tiếng Việt nên "book" đi thẳng ("gôdbook", D20 ngoại lệ (b)), còn họ ra "goodbook". |
| `src:spellcheck=off` (fcitx5-unikey, XKey, ibus-telex) | 10 | Họ biến đổi cả chữ không phải âm tiết ("baao␣" ra "bâo␣"). Ở Lynk Key, kiểm tra chính tả luôn chạy (D30). |

### 1.3 Lớp C: đáp án của họ sai chính tả (67)

| Luật | Ca |
|---|---|
| vần không có trong tiếng Việt: âi, êi, ăi, ăo, âo, oâ, ôa, ơng, aum, âum, uôp, uên, ưn, ươ đứng một mình, "uo" không mũ trước âm cuối, oo không âm cuối | 25 |
| iê không đứng đầu âm tiết, phải viết yê (D31) | 20 |
| vần kết thúc p, t, c, ch chỉ mang sắc hoặc nặng (D31): âp, ăp, ăc, ôc, têp, ưc, ưt, ưp, ươc, ươt, ươp | 11 |
| dấu thanh của vần oo ở o thứ hai (soóc, moóc), không ở o thứ nhất | 6 |
| phân bố c/k, g/gh, ng/ngh, q+u (D31): cí, ghá, nghá, qá, qư | 5 |

### 1.4 Lớp X: không so được (4)

| Nguyên nhân | Ca | Ghi chú |
|---|---|---|
| `←` là `clear()` của engine họ, không phải phím mũi tên (mục 4.1) | 1 | Ở ca gonhanh `integration_test.rs:complex_mau_sac_continuous_session#24`, sau `clear()` họ gõ tiếp sát chữ cũ như trong ô mới. Khung test của Lynk Key coi `←` là mũi tên, nên D20 đọc từ ngay trước con trỏ ("mà" + "sawsc" ra "măsc", họ ra "sắc"). Muốn so được thì khung test phải chạy `clear()` như đổi ô nhập. |
| Họ không kiểm chữ trên màn hình | 2 | Đây là "raw-keys view" của bamboo-core. |
| Nhánh `if` trên trạng thái engine của họ không xảy ra ở Lynk Key | 1 | Ca XKey `VNEngineTests.swift:testTelex_BackspaceAndRetype_LY#3` chỉ chạy khi engine của họ còn "l" sau hai ⌫. Ở Lynk Key, "lý" ⌫⌫ còn rỗng (D32). Nhánh kia (`#2`) khớp. |

## 2. Lỗi của Lynk Key và câu hỏi đã chốt

### 2.1 Lỗi của Lynk Key đã tìm và đã sửa

Phép so tìm ra bốn kiểu lỗi (lớp D). Các lỗi này đã sửa ở commit 4d908e3, cùng commit 36da993 cho VNI "u7o". Luật ghi ở D26, D29 (Telex đơn giản), D31 và D35. Các ca dưới đây giữ các luật đó.

| Kiểu | Ví dụ (nguồn, id) | Phím | Lynk Key ra | Dựa vào |
|---|---|---|---|---|
| 1. w sau "gi" thành ư (2 ca) | vi-rs `simple_telex.txt:56.1`, `57.1` | `giw`, `giwax` | giư, giữa (khớp) | D29, D31 |
| 2. w thứ hai trên "ưa" bỏ móc (3 ca) | ibus-teni `nodict.tdata:9`; vi-rs `simple_telex.txt:65.1` | `huaww`, `chuawrwz` | huaw (khớp); chủawz (lớp A, D26: vi-rs đặt dấu hỏi ở a; thêm dấu cách thì D4 khôi phục "chuawrwz") | D26, D4 |
| 3. "uwo" cho uơ/ươ (3 ca) | gonhanh `permutation_test.rs:horn_order_diphthong#4`; uvie-rs `bugfix_tests.rs:test_uw_then_o_open_syllable#1`; bamboo-core `bamboo_test.go:TestDoubleTyping#2` | `uwo␣`, `nguwo`, `buwoo` | uơ␣, nguơ (lớp A, D35: hai bộ gõ kia ra ươ); buô (khớp) | D35, D28 |
| 4. bảng vần có "oao" (2 ca) | vi-rs `simple_telex.txt:54.1`; gonhanh `english_auto_restore_test.rs:pattern2_aa_vowel_pair#8` | `ngoaos`, `ngoafo␣` | ngoáo, ngoào␣ (khớp) | D31 |

### 2.2 Câu hỏi đã chốt thành quyết định

Mười một câu hỏi lớp E (mã E1–E9 và hai câu không mã) đã thành quyết định ở `docs/Decisions.md`. Ca nào còn khác thì thuộc lớp A.
- D30 nhận huyền/hỏi/ngã trên vần tắc khi đang giữa từ và khôi phục khi kết thúc từ (E1).
- Theo D28, phím biến đổi khác loại đổi sang dấu mới, kể cả "ươ" + o → "uô" (E2).
- D31 nhận dấu ngay sau "qu", nhưng "qui" vẫn không hợp lệ (E3). D31 cũng cho b, m, p, v đi với âm đệm (E5) và thêm vần "uêu", "oao" (E7). Theo D32, "quá" ⌫ → "qu".
- Theo D26, từ tiếng Anh mất hơn một chữ do mốc khôi phục sau gõ đúp là giới hạn đã biết (E4).
- Theo D40, phím z khi từ chưa có dấu thanh là chữ (E6).
- Theo D20, chữ cái gõ sát chữ có sẵn cũng đọc từ trước con trỏ và chỉ nối khi từ ghép còn là tiền tố hợp lệ (E8; `⟦q⟧uer⏎` ra "quẻ⏎"), cùng ba ngoại lệ (mục 3.4).
- Theo D33 (Độ dài từ), xoá hết một từ dài quá 7 chữ bằng ⌫ thì hết trạng thái engine để nguyên phím (E9; `permission` + 10 ⌫ + `vieetj` ra "việt").

## 3. Cách làm

### 3.1 Bất biến thay cho đáp án từng ca

`ExternalCasesTests` (`Packages/LynkKeyEngine/Tests/LynkKeyEngineTests`) chạy mọi ca qua engine và kiểm các bất biến rút từ chính tả và `docs/Decisions.md`. Test ghi đầu ra của Lynk Key vào `build/external-lynkkey-output/`. Đáp án của họ không vào test. Không ai viết đáp án cho từng ca. Người viết test chỉ đọc các file `*.tsv` cùng file này, không mở đáp án của họ.

### 3.2 So với đáp án của họ

`scripts/research/external-tests/compare.sh` (helper `compare.py`) ghép ba file theo `id`, so ở dạng NFC, ghi `build/external-review/` và in hai bảng ở mục 1. Ba file đó là `docs/internal/research/external-test-inputs/<nguồn>.tsv`, `build/external-lynkkey-output/<nguồn>.tsv` và `build/external-answers/<nguồn>.tsv`.

Trước khi so, script chuẩn hoá theo `their_note` như sau.
- Script bỏ phím commit cuối (⏎, ß…) và phần chữ sau con trỏ khi họ chỉ kiểm phần chữ đã commit.
- Với bộ corpus của ibus-telex, script bỏ một ␣ cuối (và ⏎/⇥ ngay trước nó), vì khung test của họ gõ thêm Space rồi xoá dấu cách cuối.
- Với ghi chú "current word only", "getCurrentWord()" hay "preedit", script chỉ so từ cuối. Với "covers only the last N keys" hay "committed part only", script chỉ so phần cuối.

Để chạy lại, chạy `swift test --package-path Packages/LynkKeyEngine` (ghi đầu ra của Lynk Key), rồi `scripts/research/external-tests/compare.sh`. Để xem từng ca, người so chạy engine qua API công khai bằng chương trình tạm ngoài repo.

### 3.3 Xếp lớp

Mỗi ca mà Lynk Key và đáp án của họ khác nhau thuộc đúng một lớp:
- **A**: Lynk Key cố ý khác. Ca chỉ thuộc lớp này khi quyết định được dẫn thật sự sinh ra đầu ra của Lynk Key.
- **B**: Lynk Key khác do tuỳ chọn `src:` của nguồn mà Lynk Key không có (mục 4.2).
- **C**: đáp án của họ sai chính tả.
- **D**: Lynk Key có vẻ sai và không quyết định nào biện minh.
- **E**: `docs/Decisions.md` chưa nói hoặc nói chưa rõ, nên cần người bảo trì quyết.
- **X**: ca không so được.

Ca vừa thuộc B vừa có quyết định cụ thể của Lynk Key xếp vào A ("pass" ở nguồn có từ điển tiếng Anh, Lynk Key ra "pas" theo D26). Các ca còn lại mang nhãn `agree` (khớp), `no-answer` (họ không kiểm chữ) hoặc `unreviewed` (khác nhưng chưa xếp).

Script không tự xếp lớp. Ca khác giữ lớp cũ nếu phím, đầu ra của Lynk Key và đáp án của họ không đổi. Các ca còn lại thành `unreviewed` (lớp cũ ghi trong `rule_notes`). Người so xem từng ca rồi áp lớp bằng `compare.sh --set`. Ca lớp D là lỗi của Lynk Key, cần sửa ở engine. Ca lớp E thành câu hỏi về luật, rồi câu trả lời ghi thành quyết định.

### 3.4 Mô phỏng D20 trong khung test

Khung test chạy bước đọc chữ trước con trỏ của D20 như lớp IMK (`ExternalCasesTests.seedTypedWord`, mô hình theo `InPlaceComposer`). Đây là mô phỏng, chưa chạy trên Lynk Key thật. Khung test đọc ở phím dấu thanh/biến đổi và ở chữ cái đầu tiên khi bộ đệm trống. Chữ cái chỉ nối khi từ ghép còn là tiền tố hợp lệ. Có ba ngoại lệ: (a) chữ hoa sau chữ thường bắt đầu từ mới, (b) từ có sẵn không phải tiếng Việt nhận chữ gõ tiếp nguyên văn tới hết từ, (c) phím dấu thanh/biến đổi đầu tiên không áp được lên từ tiếng Việt có sẵn thì bắt đầu từ mới. Từ dài hơn 7 chữ vào trạng thái đi thẳng của D33 bằng `VietEngine.seedOverflow`.

Phép mô phỏng trên 10.303 ca và các tình huống sửa chữ (05/11/2026) cho kết quả sau.
- So với chỉ đọc ở phím dấu thanh/biến đổi, cách **luôn nối** chữ cái vào từ đọc được ra khác ở 38 ca và làm hỏng 34 ca, vì dính từ mới vào từ trước con trỏ ("ddi␣⌫hocj" ra "đihocj" thay vì "đihọc").
- Cách **nối có điều kiện** (tiền tố hợp lệ) ra khác ở 4 ca, cả 4 ca khớp với họ.
- Ba ngoại lệ đổi đầu ra ở (a) 0 ca, (b) 2 ca, (c) 24 ca, không bất biến nào hỏng.
D20 chọn nối có điều kiện cùng ba ngoại lệ. Lớp IMK cài cách này ở `InPlaceComposer` (test `InPlaceComposerLetterTests`, `InPlaceComposerExceptionTests`).

### 3.5 Đếm sơ bộ không xem đáp án

`scripts/research/external-tests/answer_stats.py` đếm đáp án của họ có từ không phải âm tiết hợp lệ bằng một bộ kiểm âm tiết tạm. Script chỉ in số đếm và chỉ dùng trước khi xem từng ca. Kết quả hiện hành là các lớp ở mục 1.

## 4. Định dạng dữ liệu

### 4.1 Cột `keys`

Mỗi ký tự là một phím gửi vào engine theo thứ tự, như `Typist.type` trong test của Lynk Key. Chữ hoa là phím chữ có Shift (hoặc Caps Lock).

| Ký hiệu | Nghĩa |
|---|---|
| `␣` | phím Space |
| `⏎` | Return |
| `⇥` | Tab |
| `⌫` | Backspace |
| `←` | Sự kiện **reset engine của họ**, gồm `clear()`/`reset()`, mũi tên, Home/End hoặc tổ hợp có ⌃/⌘ mà engine của họ chỉ coi là reset. Ký hiệu này không nói gì về chữ trước con trỏ, vì trong test của họ `clear()` thường là ô nhập mới. Khung test của Lynk Key chạy `←` như phím mũi tên (D4: chỉ reset, không khôi phục), nên D20 có thể đọc từ ngay trước con trỏ. Ca nào họ mở ô mới bằng `clear()` rồi gõ tiếp sát chữ cũ thì không so được (lớp X, mục 1.4). |
| `⎋` | Esc (với Lynk Key: chỉ reset, D4) |
| `⟦chữ⟧` ở đầu chuỗi | Chữ có sẵn trước con trỏ. Test nạp engine từ chữ đó (D20, `Typist.seed`), rồi các phím sau đó gõ tiếp. |
| `⟦trước\|sau⟧` | Như trên, với `\|` là vị trí con trỏ. Phần sau con trỏ nằm trong ô nhưng D20 không đọc. |
| chữ tiếng Việt dựng sẵn ngoài `⟦⟧` (7 ca) | Ký tự đó tới engine như một phím (bố cục khác, nhập kiểu dán). Theo D40, Lynk Key coi nó là một chữ cái của từ. |

Các phím khác (chữ số, dấu câu, `ß`…) là chính ký tự đó. TSV không chứa ký tự tab hay xuống dòng thật.

Một số ca dùng chung một engine qua nhiều lời gọi trong cùng test của họ. Với các ca này, `keys` là mọi phím từ lúc tạo engine (hoặc từ lần `clear`/`reset` gần nhất), còn `their_note` ghi rằng đáp án chỉ phủ phần cuối. Ca là trạng thái giữa từ (họ kiểm chữ đang gõ) thì `keys` không kết thúc bằng `␣`/`⏎`. Đầu ra của Lynk Key ở các ca đó cũng là chữ hiển thị giữa từ.

### 4.2 Cột `options`

Các mục cách nhau bằng `;`. Cột rỗng nghĩa là mặc định của Lynk Key (D15: Telex, đặt dấu kiểu mới, đặt dấu tự do bật, tự khôi phục bật, Nâng cao tắt). Cột `method` ghi kiểu gõ, là `telex`, `vni` hoặc `simple-telex` (D29).

| Mục | Cài đặt của Lynk Key |
|---|---|
| `tone=classic` | đặt dấu kiểu cũ (hòa, thúy), `EngineOptions.tonePlacement = .classic` |
| `freeMarking=off` | tắt đặt dấu tự do (D28) |
| `autoRestore=off` | tắt "Tự khôi phục từ không phải tiếng Việt" (D4, D30) |
| `advanced=consonantShortcuts` | gõ tắt phụ âm (D21) |
| `advanced=allowZFWJ` | cho phép z, f, w, j (D22 (Gõ tắt loại trừ z, f, w, j)) |

Mục bắt đầu bằng `src:` là **tuỳ chọn của nguồn mà Lynk Key không có**. Ca vẫn chạy với cài đặt Lynk Key gần nhất.

| Mục | Nghĩa ở nguồn | Ở Lynk Key |
|---|---|---|
| `src:spellcheck=off` | họ tắt kiểm tra chính tả | kiểm tra chính tả luôn chạy (D30) |
| `src:dictionary` | ibus-teni quyết định bằng từ điển từ (có viết tắt, từ mượn) | không dùng từ điển (D4, D31) |
| `src:englishDictionary` | khôi phục từ tiếng Anh theo danh sách từ (gonhanh "English auto-restore", uvie-rs "english override") | khôi phục theo luật âm tiết hợp lệ (D4) |
| `src:modifySurroundingText=off` | fcitx5-unikey đọc chữ xung quanh nhưng không được sửa | D20 sửa được chữ trước con trỏ |
| `src:relaxedCoda=on` | uvie-rs nới luật âm cuối | không có (D31) |
| `src:customConsonants=…` | XKey cho thêm phụ âm đầu (liệt kê chữ) | Gần nhất là D22. Với `K`, mục này có lẽ cho k đứng trước a, o, u (suy luận, cần kiểm chứng). D31 đã nhận điều này. |

Cách quy đổi kiểu gõ của từng nguồn sang `method` và `options` nằm ở mục 5.

### 4.3 Bố cục file

- `docs/internal/research/external-test-inputs/<nguồn>.tsv` (commit) có hàng tiêu đề, một ca mỗi hàng và các cột `id`, `method`, `options`, `keys`, `source_ref`. `id` ổn định, dạng `file:tên test#thứ tự` (hoặc `file:dòng`), đủ để tìm lại ca trong repo của họ ở commit ghi ở mục 5. `source_ref` là đường dẫn file của họ. File không có cột đáp án.
- `build/external-answers/<nguồn>.tsv` (git bỏ qua) có các cột `id`, `their_expected` (cùng ký hiệu với `keys`; trống khi họ không kiểm chữ) và `their_note` (họ kiểm cái gì).
- `build/external-review/<nguồn>.tsv` (git bỏ qua, do `compare.sh` ghi) có các cột `id`, `keys`, `lynkkey_output`, `their_expected`, `class` (mục 3.3) và `rule_notes` (nhãn lớp như `A-D32`).
- `scripts/research/external-tests/extract.sh` lấy từng nguồn ở đúng commit ghi ở mục 5 vào thư mục tạm rồi gọi các helper cùng thư mục. Script chỉ đọc file văn bản, không build và không chạy gì của các bản clone. Script tạo lại đúng từng byte các TSV đã commit cùng `build/external-answers/`.
  - Script trải vòng lặp có số lần ghi trong mã, nên mỗi phím trong vòng được ghi đủ số lần. Gặp vòng có số lần tính lúc chạy thì script bỏ các ca sau vòng đó.
  - Script bỏ test chỉ in kết quả mà không kiểm gì.

## 5. Nguồn và giấy phép

Chuỗi phím là dữ liệu ngắn, gần như không có tính sáng tạo. Dù vậy, [`NOTICE.md`](NOTICE.md) vẫn ghi công mọi nguồn bằng tên, URL, commit, SPDX, dòng bản quyền nguyên văn và toàn văn giấy phép MIT/BSD-3-Clause. Thư mục chỉ giữ nguồn có giấy phép tương thích GPLv3.

| Nguồn | SPDX | Dùng cho Lynk Key (GPLv3) |
|---|---|---|
| bamboo-core | MIT | được, giữ thông báo bản quyền |
| ibus-bamboo | GPL-3.0 (file LICENSE, không ghi "or later") | được, cùng GPLv3 |
| fcitx5-unikey (thư mục test) | GPL-2.0-or-later (SPDX trong file test) | được, nhờ "or later" |
| goxkey | BSD-3-Clause | được, giữ thông báo bản quyền |
| vi-rs | MIT | được |
| ibus-teni | GPL-3.0-or-later (thư mục test-data có LICENSE riêng) | được |
| uvie-rs | MIT OR Apache-2.0 | được (chọn MIT) |
| ibus-telex | GPL-3.0-or-later, chỉ khai trong `Cargo.toml`, repo không có file LICENSE | được, giữ kèm ghi chú đó |
| gonhanh.org | BSD-3-Clause | được, giữ thông báo bản quyền |
| XKey | MIT (file LICENSE); engine ghi là chuyển từ OpenKey (GPL-3.0) | được ở cả hai trường hợp |

Số "ca" là số hàng trong TSV. "Bỏ" ghi kèm đơn vị, là ca (một chuỗi phím) hoặc test (một hàm test của họ).

### 5.1 bamboo-core (Go)

- https://github.com/BambooEngine/bamboo-core, commit `b2e49a2b48c7d3772a3673142a7747eccd9d5f79` (16/09/2024). MIT, © 2018 Luong Thanh Lam.
- File: `bamboo_test.go` (`rules_parser_test.go`, `utils_test.go` là test hàm nội bộ).
- 67 ca: Telex 66, VNI 1; 60 ca có đáp án chữ, 7 ca họ chỉ kiểm cờ hợp lệ.
- Cấu hình: kiểu "Telex 2" (có `[ ]` và w đứng riêng thành ư) → `telex`; cờ `EstdFlags` = đặt dấu tự do + `EstdToneStyle`, mà `findToneTarget` cho thấy là kiểu cũ → `tone=classic`; một test bỏ cờ đó → mặc định Lynk Key. Họ kiểm chữ của từ đang gõ, không có ranh giới từ.
- Ba ca đưa chữ dựng sẵn ("tôi", "tối", "chuyển") vào engine rồi gõ tiếp. Các ca này ghi thành `⟦…⟧`.
- Bỏ: 7 ca D27 (Không có phím gõ nhanh ơ, ư); 4 ca "EnglishMode" (D2 (Chuyển Việt/Anh)); 2 test "khôi phục từ vừa gõ"; 3 ca bố cục "Microsoft layout"; 1 ca trùng; benchmark; 6 test hàm nội bộ.

### 5.2 ibus-bamboo (Go)

- https://github.com/BambooEngine/ibus-bamboo, commit `49e03d7a36b8a8b796950c158b545af8cf9707d4` (19/05/2026). GPL-3.0, © 2018 Luong Thanh Lam.
- File: `engine_test.go`, `tests/xtest.data` (14 câu cho script gõ thử X11 của họ, không đáp án).
- 32 ca đều là `simple-telex`, `tone=classic`. 15 ca có đáp án. Kiểu "Telex" của bamboo (w chỉ biến đổi u, o, a; không `[ ]`) đúng là Telex đơn giản của Lynk Key.
- Bỏ: 12 test bật macro (D3 (Không macro, chỉ Unicode dựng sẵn)); 8 test lặp chuỗi phím đã có; 6 test Ctrl+A hoặc sự kiện rỗng; 3 test emoji và hàm phụ.

### 5.3 fcitx5-unikey (C++, engine ukengine của UniKey)

- https://github.com/fcitx/fcitx5-unikey, commit `ed9170c35c1a6275d105e03d7f9bc4f674c1469c` (05/09/2026). Thư mục test GPL-2.0-or-later, © 2021 CSSlayer.
- File: `test/testunikey.cpp`.
- 1.325 ca đều là `telex`. 1.324 ca có đáp án, gồm 1.307 mục đang chạy của `expectedTelexData` (mỗi chuỗi phím rồi Return), 11 ca đầu `testBasic`, 6 ca dùng chữ quanh con trỏ (`⟦…⟧`) và 1 ca `testType`.
- Cấu hình: Telex của UniKey → `telex`; `ModernStyle` mặc định tắt → `tone=classic`; `expectedTelexData` chạy với `AutoNonVnRestore=False`, `SpellCheck=False` → `autoRestore=off;src:spellcheck=off`. Đáp án `testBasic` là hàng đợi chữ commit. Nhóm `baao␣` (Macro và ModifySurroundingText tắt) chỉ commit phần sau chữ b, nên `their_note` ghi "committed part only" (cách đọc mã của người trích).
- Bỏ: 414 mục của bảng đang bị comment trong mã của họ.

### 5.4 goxkey (Rust, macOS)

- https://github.com/huytd/goxkey, commit `b197c57218ceb9096c341a9862acfabf7cb6932b` (23/09/2026). BSD-3-Clause, © 2023 Huy Tran. Engine là vi-rs (mục 5.5).
- File: `src/main.rs`. 4 ca: Telex 3, VNI 1, đều có đáp án.
- Bỏ: 2 test gọi hàm khôi phục với chữ mà chuỗi phím không sinh ra được; 1 test danh sách từ được phép (D4); 1 test kiểu Telex+VNI gộp; 76 test hàm nội bộ.

### 5.5 vi-rs (Rust)

- https://github.com/zerox-dg/vi-rs, commit `192e246d37e83094a1228e798b160f3cee14c879` (22/06/2026). MIT, © 2020 Hung Nguyen.
- File: `testdata/input/simple_telex.txt`, `non_vietnamese_telex.txt`, `simple_vni.txt`, `non_vietnamese_vni.txt` (đáp án: các file `.snap` trong `testdata/output/`), `tests/incremental.rs`.
- 182 ca: Telex 139, VNI 43; 170 có đáp án. Họ biến đổi từng từ riêng (không ranh giới từ, không khôi phục), nên mỗi từ là một ca, không có `␣`. Mặc định là kiểu mới, 1 ca chạy kiểu cũ.
- Bỏ: `all_telex.txt`, `all_vni.txt` (kho lớn, mục 6); 20 test hàm nội bộ; 2 test không có chuỗi phím.

### 5.6 ibus-teni (Go)

- https://github.com/teni-ime/ibus-teni, commit `a3824854c0f5e85dcfea66d984b9bad0c16c2bf2` (10/04/2020). GPL-3.0-or-later, © 2018 Nguyen Cong Hoang.
- File: `test-data/*.tdata` và `src/teni/teni_coverage_test.go`. Mỗi dòng `.tdata` gồm đáp án, dấu cách và chuỗi phím. Chuỗi phím do `test-data/test-data-gen.go` của họ sinh từ từ điển trong `dict/`, theo ba thứ tự gõ.
- 3.050 ca: Telex 1.533, VNI 1.517; 3.049 ca có đáp án. Các ca gồm `nodict`, `vietnamese.std.dict.*` (kiểu cũ → `tone=classic`), `vietnamese.new.dict.*` (kiểu mới), `vietnamese.sp.dict.*` (viết tắt, từ mượn có đ) và 4 ca của `teni_coverage_test.go`. Mọi ca mang `src:dictionary`. Họ kiểm chữ giữa từ.
- Quy đổi: "Teni" → `telex`; file `.telexw` (có `[ ]`) chỉ giữ ca không có ngoặc.
- Bỏ: 11 ca D27; 1 dòng khung test của họ cũng bỏ; `vietnamese.cm.dict.*` (kho lớn).

### 5.7 uvie-rs (Rust)

- https://github.com/uvie-project/uvie-rs, commit `555ef9dd31b6bf208343a70484e84db79f1bddfe` (21/10/2026). MIT OR Apache-2.0, © 2026 thuupx.
- File: `tests/*.rs`. Trích tự động `type_seq`, `type_seq_vni`, `type_diff`, hàm phụ hai tham số, vòng lặp trên mảng cặp, chuỗi `type_chars`/`press_space`/`press_backspace` và hàm phụ xoá một chữ kèm kiểm `screen`, vòng trên chuỗi và mảng chữ.
- 947 ca: Telex 925, VNI 22; 922 có đáp án.
- Cấu hình: `set_modern_orthography` mặc định tắt → `tone=classic`; "english override" mặc định bật → `src:englishDictionary`; `set_quick_start` → `advanced=consonantShortcuts`; `set_relaxed_coda` → `src:relaxedCoda=on`.
- Bỏ: 14 ca Quick Telex (`docs/Decisions.md` mục "Đã biết nhưng không làm"); 3 test đọc file dữ liệu (kho lớn); 9 test chỉ in kết quả; 68 test không trích được (bảng nội bộ, kích thước diff, lịch sử sửa từ, bất biến ngẫu nhiên).

### 5.8 ibus-telex (Rust)

- https://github.com/manhavn/ibus-telex, commit `fb522b4804c2ef8496ec8746f7b1e4043b3716c2` (05/10/2026). GPL-3.0-or-later (khai trong `Cargo.toml`), tác giả commit Bùi Văn Mạnh.
- File: `tests/parity_corpus.tsv` (chuỗi phím và kết quả họ ghi là chụp từ ibus-unikey 0.7.0), `tests/typing.rs`.
- 323 ca: Telex 311, VNI 10, Telex đơn giản 2; tất cả có đáp án.
- Quy đổi: mặc định của họ (kiểu cũ) → `tone=classic`; `standalone_w: false` → `simple-telex`; `free_marking: false` → `freeMarking=off`; `spell_check: false` → `src:spellcheck=off`; khung `parity.rs` gõ thêm một Space rồi xoá dấu cách cuối, nên ca corpus kết thúc bằng `␣` và `their_note` ghi rõ điều này.
- Bỏ: 9 ca D27; 2 test chỉ gọi API; `keys.rs`, `protocol.rs`.

### 5.9 gonhanh.org — Gõ Nhanh (Rust, macOS)

- https://github.com/khaphanspace/gonhanh.org, commit `1fdac7aec67663f2c23df6addfb13c59bbc5f374` (05/11/2026). BSD-3-Clause, © 2025 Gõ Nhanh Contributors.
- File: `core/tests/*.rs`. Trích tự động mảng hằng cặp phím/đáp án và các hàm `telex`, `vni`, `telex_auto_restore`, `telex_traditional`, `vni_traditional`; hàm phụ, vòng lặp, chuỗi `type_word`; `restore_and_type` → `⟦…⟧`; chuỗi mã phím `on_key` (chỉ phím). `<` của họ là Backspace → `⌫`.
- 4.110 ca: Telex 3.680, VNI 411, Telex đơn giản 19; 3.992 có đáp án.
- Cấu hình: mặc định kiểu mới, "English auto-restore" tắt → `autoRestore=off`, bật → `src:englishDictionary`; `set_modern_tone(false)` → `tone=classic`; `set_allow_foreign_consonants(true)` → `advanced=allowZFWJ`; `set_skip_w_shortcut(true)` → `simple-telex`; `set_free_tone(true)` → `src:spellcheck=off`. Người trích đọc hàm tạo engine trong file test (`engine_on()`, `engine_off()`, `setup()`) như `Engine::new()` cộng các lệnh `set_…` bên trong.
- Bỏ: 34 test viết hoa đầu câu và 62 test macro (D3); 4 ca D27; 124 ca `rstest` sinh lúc chạy; 13 test đọc file dữ liệu hoặc sinh đầu vào; 43 test không trích được; kho `core/tests/data/`.

### 5.10 XKey (Swift, macOS)

- https://github.com/xmannv/xkey, commit `398e78e9c1a92f740d5cbf1673914a3b3c458eff` (11/10/2026). MIT, © 2025 XKey.
- File: `XKeyTests/VNEngineTests.swift`, `VNEngineBackspaceRestoreTests.swift`, `VNEngineBufferIntegrationTests.swift`, `TypingBufferTests.swift` (chuỗi `processKey`/`typeWord`/`typeTelex`/`vni([...])` và các lần kiểm `getCurrentWord()`), danh sách `corpus` của `ScreenSimulationTests.swift` (chỉ phím).
- 263 ca: Telex 240, VNI 23; 234 có đáp án (từ đang gõ). Hai nhánh của một `if … else` trên trạng thái engine của họ là hai ca riêng. `their_note` ghi điều kiện của nhánh.
- Engine của XKey ghi là bản chuyển từ engine OpenKey (`XKey/Core/Engine/VNEngine.swift`), nên đáp án gần với hành vi OpenKey (`docs/internal/research/OpenKeyNotes.md` mục 4).
- Cấu hình mặc định của XKey là kiểu mới, kiểm tra chính tả và khôi phục bật, **Quick Telex bật**. Ca có cặp phụ âm đôi mà Quick Telex có thể đổi thì bỏ, ca còn lại chạy với mặc định Lynk Key. Các mục khác quy đổi như sau: `vUseModernOrthography = 0` → `tone=classic`; `vCheckSpelling = 0` → `src:spellcheck=off`; `vCustomConsonants` → `advanced=allowZFWJ` và/hoặc `src:customConsonants`.
- Bỏ: `XKeyTests/Resources/telex_test_suite.csv` (8.046 ca, chính tác giả ghi là do một engine khác sinh ra, không nêu engine hay giấy phép); 4 test macro và file viết hoa đầu câu (D3); 14 ca D27; 1 ca Quick Telex; kiểu "adaptive" Telex+VNI; 166 test không có chuỗi phím kèm kiểm chữ; các file test của phần ứng dụng.

## 6. Không trích; nguồn chưa xem

**Không trích:**
- Kho lớn sinh máy móc (vi-rs `all_*.txt`, ibus-teni `vietnamese.cm.dict.*`, `tests/data/` của uvie-rs và `core/tests/data/` của gonhanh) là bảng phủ toàn bộ âm tiết hoặc danh sách từ, không phải ca người viết chọn. Lynk Key đã thử trên kho âm tiết của riêng mình (mốc M1 (Engine)).
  - Hai danh sách đã nhập là `vi-rs-all-syllables.txt` (`testdata/all_syllables.txt` của vi-rs) và `gonhanh-vietnamese-22k.txt` (`core/tests/data/vietnamese_22k.txt` của Gõ Nhanh, từ gồm một hay nhiều âm tiết). Chúng không phải chuỗi phím nên nằm riêng ở `word-lists/`, dạng UTF-8, NFC, mỗi dòng một mục, bỏ dòng trùng và không có dòng tiêu đề. Danh sách từ tiếng Anh `english_100k.txt` của Gõ Nhanh không commit vì repo của họ không nêu nguồn; `scripts/research/external-tests/fetch-word-lists.sh` tải nó về `build/word-lists/english-100k.txt` lúc chạy và kiểm SHA-256. Script này cũng tạo lại hai file kia từ các commit đã ghim ở `NOTICE.md`. Các danh sách là đầu vào để quét engine, không kèm đáp án. Đáp án theo chính tả tiếng Việt và `Decisions.md`.
  - Hai nguồn chưa nhập là `tests/data/` của uvie-rs và các file `dict/` của ibus-teni. `dict/LICENSE` của ibus-teni ghi bộ từ trích một phần từ Wiktionary tiếng Việt theo CC-BY-SA mà không nêu phiên bản, nên không rõ có ghép được với GPLv3 không.
- Test sinh lúc chạy (`rstest`, hoán vị, bất biến ngẫu nhiên): đầu vào không nằm trong mã.
- Test API (số Backspace, cờ hợp lệ, cấu trúc bộ đệm, hoàn tác): không phải chuỗi phím với chữ mong đợi.
- Tính năng Lynk Key không có: macro, viết hoa đầu câu, bảng mã cũ (D3); chế độ Anh riêng (D2); `[ ]` thành ơ ư (D27); Quick Telex; Telex+VNI gộp; danh sách từ được phép (D4); Esc khôi phục chuỗi phím (D4).
- ibus-unikey, OpenKey, fcitx5-bamboo: không có bộ test chuỗi phím.

**Nguồn đã thấy nhưng chưa xem** (GitHub, 05/11/2026; chưa clone, chưa kiểm giấy phép): bogo-python (BoGoEngine, GPL-3.0); avim (1ec5, MIT); vietc (vndangkhoa, MIT); Funput (MIT); ibus-mangrs (fundokukiri, GPL-3.0, README nói có bảng 480 ca); bamboo-core bản Rust (bamboo-vi, MIT); TypeVN, gotivi, InputKey, unikey-rust; 1xkey-src (GPL-3.0); daukey (emizuki, GPL-3.0); PHTV. Nhiều repo mới năm 2026 có bộ test lớn sinh tự động. Nên ưu tiên repo có lịch sử và người dùng thật. Nguồn tra: `gh search repos "vietnamese input method"`, https://github.com/topics/telex, https://github.com/topics/vni, https://github.com/topics/vietnamese-ime, https://formulae.brew.sh/cask/gonhanh.

## 7. Quét engine trên từ điển

Lượt quét trả lời hai câu hỏi. Câu thứ nhất là gõ một từ tiếng Việt có thật theo các thứ tự phím người ta hay dùng thì có ra đúng từ đó không. Câu thứ hai là gõ một danh sách từ tiếng Anh lớn ở chế độ Tiếng Việt thì bao nhiêu từ giữ nguyên. Đáp án phía tiếng Việt là chính từ đó theo chính tả, không phải kết quả của bộ gõ khác (D10).

- **Đầu vào** gồm hai danh sách ở `word-lists/` (mục 6) và 100.000 từ tiếng Anh tải về `build/word-lists/` bằng `scripts/research/external-tests/fetch-word-lists.sh`.
- **Cách làm:** `DictionarySweepTests` đổi từ thành phím bằng bộ chuyển riêng, không gọi engine, theo 4 thứ tự của D28 (dấu thanh cuối âm tiết, dấu thanh ngay sau nguyên âm mang dấu, phím biến đổi sau cụm nguyên âm, mọi phím biến đổi ở cuối). Mỗi âm tiết gõ ở chữ thường, viết hoa đầu và viết hoa hết, kết thúc bằng Space. Một mẫu 1/20 âm tiết thử thêm 15 dấu câu kết thúc từ của D4. Bộ chuyển phải dựng lại đúng 30 chuỗi phím (29 chuỗi lấy từ test engine, cộng "giuwxa" cho thứ tự dấu thanh sau nguyên âm) thì lượt quét mới chạy. Lượt quét trượt khi có âm tiết chuẩn ra sai hay có ca phá bất biến. Một bộ kiểm D31 riêng trong test tách mục không theo chính tả chuẩn (lớp C) khỏi lỗi của engine. Bộ kiểm này dùng chung bảng vần chuẩn với engine, nên không bắt được vần mà bảng của engine thiếu hay thừa.
- **Lệnh** là `LYNKKEY_DICT=1 swift test -c release --package-path Packages/LynkKeyEngine --filter DictionarySweep` (khoảng 30 giây). Bảng in ra stdout, danh sách ca ghi vào `build/dict-sweep/`. Một lát cố định (150 mục mỗi danh sách, seed 20261217) chạy trong mọi `swift test`.

### 7.1 Phía tiếng Việt (17/12/2026)

Số giống nhau ở cả 4 cấu hình (Telex, Telex kiểu đặt dấu cũ, Telex đơn giản, VNI) và cả 4 thứ tự phím.

| Danh sách | Mục | Âm tiết chuẩn | Sai (thường/hoa đầu/hoa hết) | Mục không chuẩn (C) | C phá bất biến |
|---|---|---|---|---|---|
| vi-rs (`all_syllables.txt`) | 24.226 | 16.900 | 0/0/0 | 7.326 | 0 |
| Gõ Nhanh (`vietnamese_22k.txt`) | 22.140 | 22.111 | 0/0/0 | 29 | 0 |

- Danh sách vi-rs sinh máy móc từ phụ âm đầu ghép vần, nên khoảng 30 % không phải tiếng Việt (vần ngoài bảng như bơng, buơu; yê sau phụ âm như byết; c trước oa, uy). Mục không chuẩn phải ra đúng chuỗi phím (D4) hoặc một âm tiết chuẩn; bất biến này giữ ở mọi ca.
- Ở danh sách Gõ Nhanh, "quí, quì, quít, phú quí, qua quít…" là lớp A: D31 không nhận "qui", nên chúng ra đúng chuỗi phím. "hũu, kỉch, nhiêt, lưc" là lỗi chính tả của danh sách; 7 mục không đọc được (như "kho?", "Blowing dust and wind.").
- **Lượt quét bắt được một lỗi của Lynk Key:** engine nhận gh, ngh đứng trước y ("ghys" ra "ghý"), trái D31 (gh, ngh chỉ đứng trước i, e, ê). Lượt quét báo 30 ca phá bất biến ở danh sách vi-rs cho mỗi cấu hình và thứ tự phím. `Spelling.check` từ chối tổ hợp này, kèm test `ghAndNghOnlyBeforeIEE`.

### 7.2 Phía tiếng Anh (17/12/2026)

Lượt quét gõ 97.592 từ chỉ gồm chữ a–z, mỗi từ kết thúc bằng Space. "Thành tiếng Việt" xét bằng hàm kiểm âm tiết của chính engine, nên không bắt được âm tiết engine nhận nhầm.

| Cấu hình | Giữ nguyên | Thành tiếng Việt (D4) | Mất chữ vì gõ đúp (D26) | Để nguyên chữ đang hiện (D30) | Phá bất biến |
|---|---|---|---|---|---|
| Telex, mặc định (D15) | 93.052 | 2.106 | 2.434 | 0 | 0 |
| Telex, kiểu đặt dấu cũ | 93.052 | 2.106 | 2.434 | 0 | 0 |
| Telex đơn giản | 93.132 | 2.031 | 2.429 | 0 | 0 |
| VNI | 97.592 | 0 | 0 | 0 | 0 |
| Telex, bật gõ tắt phụ âm (D21) | 92.392 | 2.581 | 2.619 | 0 | 0 |
| VNI, bật gõ tắt phụ âm (D21) | 97.434 | 158 | 0 | 0 | 0 |
| Telex, tắt tự khôi phục | 69.285 | 2.106 | 2.910 | 23.291 | 0 |

- Ví dụ thành tiếng Việt: of → ò, is → í, this → thí, been → bên, did → đi. Ví dụ gõ đúp: different → diferent, possible → posible.
- "Mất chữ vì gõ đúp" chỉ còn từ mất một chữ cái mà không mang dấu (coffee → cofee). Từ mà chữ sau lần gõ đúp còn dấu thì D4 khôi phục từ mốc trước đó, nên ra đúng chữ gốc (monsoon, necessary, worry). Nếu không có luật này, 476 từ ở Telex mặc định ra chữ lai như "mónon", "nêcsary".

