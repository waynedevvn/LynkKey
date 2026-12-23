# Thói quen sửa chữ của người gõ tiếng Việt: các bộ gõ khác làm gì, người dùng nói gì

Trang này gom bằng chứng kiểm được về cách người gõ tiếng Việt sửa chữ. Bằng chứng gồm ba phần. Phần thứ nhất là cách các bộ gõ phổ biến xử lý ⌫ và gõ đúp phím dấu. Phần thứ hai là điều người dùng phàn nàn hay mong muốn. Phần thứ ba là các nghiên cứu đã công bố. Người bảo trì và người góp mã đọc trang trước khi bàn lại cách Lynk Key xử lý ⌫ sau phím dấu, gõ đúp rồi ⌫ hay đổi dấu. Trang không đề xuất đổi quyết định nào. Luật hiện hành nằm ở [`docs/Decisions.md`](../../Decisions.md), gồm D26 (Gõ đúp phím dấu) và D32 (Backspace). Ma trận ca sửa chữ và mô phỏng nằm ở [`EditingTypedText.md`](EditingTypedText.md).

## Hiện trạng (30/11/2026)

- **Các bộ gõ máy tính có mã nguồn mở đều cho ⌫ xoá chữ cuối đang hiện, không hoàn tác phím dấu.** Kết luận này lấy từ mã và test của engine UniKey (bản dùng trong fcitx5-unikey và ibus-unikey), bamboo, Gõ Nhanh, XKey, OpenKey và VietTelex. Bộ gõ m17n trên Linux có tuỳ chọn cho ⌫ hoàn tác phím vừa gõ, nhưng tuỳ chọn đó tắt theo mặc định. Telex của iOS 26.5 là bộ gõ duy nhất đã đo thấy ⌫ hoàn tác phím dấu ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4). Ở cả bốn ca của mục 1, Lynk Key cho cùng kết quả với nhóm xoá chữ khi so cùng kiểu đặt dấu. Telex có sẵn của macOS 27.2.1 cũng xoá chữ, nhưng sau `cass⌫` không cho gõ lại dấu (`cass⌫s` → cas).
- **Ca `hoaf⌫` ở kiểu đặt dấu mới ra "ho" ở mọi bộ gõ đã kiểm, kể cả Lynk Key.** Dấu thanh nằm trên chữ "à" vừa bị xoá nên mất theo chữ đó. Ở kiểu đặt dấu cũ thì mọi bộ gõ đều ra "hò". Không nguồn nào ở mục 2 nói về ca này. Lý do Lynk Key xoá dấu cùng chữ (D32) nằm ở [`BackspacePolicy.md`](BackspacePolicy.md).
- **Laban Key, Gboard, bàn phím Samsung và EVKey chưa kiểm.** Bốn bộ gõ này không công khai mã engine. Tài liệu chính thức của chúng cũng không tả hành vi của ⌫. Laban Key có hơn 50 triệu lượt cài trên Google Play, nên đây là chỗ trống lớn nhất của câu hỏi "thói quen do bộ gõ phổ biến tạo ra".
- **Người dùng nói về nhu cầu sửa được chữ, không nói về chuyện ⌫ nên xoá dấu hay xoá chữ.** Trong 32 nguồn đã đọc (issue GitHub, diễn đàn, đánh giá App Store), chủ đề nhiều nhất là sửa dấu cho từ đã gõ xong (12 nguồn, 8 nguồn từ người dùng Mac). Chủ đề kế tiếp là gõ đúp phím dấu rồi ⌫ mà không gõ lại dấu được (6 nguồn). Không nguồn nào đòi ⌫ chỉ xoá dấu hay chê ⌫ của Telex trên iOS. Một người dùng Mac mong ⌫ sau phím gõ đúp trả lại chữ có dấu, giống iOS, nhưng chấp nhận phương án gõ lại phím dấu (mục 2.2).
- **Chưa tìm thấy nghiên cứu nào đo cách người Việt sửa chữ khi gõ.** Có một bộ nhật ký phím công khai của 45 người gõ Telex, có ghi cả ⌫ ([Dong và cộng sự, 2026](https://arxiv.org/abs/2610.07700)). Bộ dữ liệu này có thể cho biết ⌫ theo sau phím dấu thanh thường đến mức nào. Phép tính đó chưa làm (mục 3, mục 4).

## 1. Thói quen do các bộ gõ phổ biến tạo ra

### 1.1 Bốn ca trên từng bộ gõ

Bốn ca lấy theo [`CompetitorComparison.md`](CompetitorComparison.md) mục 4. Cột "Nguồn" ghi kết quả dựa vào đâu: đo trên bộ gõ thật, test của chính dự án đó hay đọc mã. Tài liệu chỉ đọc mã của các bộ gõ, không chạy mã. Kết quả của họ chỉ dùng để so, không phải đáp án cho test của Lynk Key (D10 (Engine tự viết)).

Hai bộ gõ đặt dấu thanh khác nhau tuỳ kiểu đặt dấu, nên cột ghi cả hai kiểu khi khác nhau. Kiểu mới đặt dấu là "hoà", kiểu cũ là "hòa". Lynk Key mặc định dùng kiểu mới (D15 (Cài đặt mặc định)).

| Bộ gõ (kiểu đặt dấu mặc định) | `toans⌫` | `cas⌫` | `cass⌫`, rồi `s` | `hoaf⌫` | Nguồn |
|---|---|---|---|---|---|
| Lynk Key (mới) | toá | c | ca, rồi cá | ho | Đo offline ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4). `carr⌫r` → cả là ví dụ của D26. |
| Telex của iOS 26.5 | toan | c | cá, rồi cas | ho | Đo trên Simulator ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4.1 và 4.2) |
| Telex của macOS 27.2.1 (mới) | ca cùng dạng `ngoans⌫` → ngoá | chưa đo | ca, rồi cas | ho | Đo trong Safari ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4.2) |
| UniKey: engine của fcitx5-unikey và ibus-unikey (cũ) | mới: toá; cũ: tóa | c | ca, rồi cá | mới: ho; cũ: hò | Đọc mã |
| bamboo: bamboo-core và ibus-bamboo (cũ) | mới: toá; cũ: tóa | c | ca, rồi cá | mới: ho; cũ: hò | Test của bamboo cho ca cùng dạng, cộng đọc mã |
| Gõ Nhanh (mới) | toá | c | ca, rồi cá | ho | Đọc mã. Test của họ có ca cùng dạng `chaof⌫o`. |
| XKey (mới) | toá | c | ca, rồi cá | ho | Đọc mã. Test của họ có ca cùng dạng `nhaamff⌫f`. |
| OpenKey (mới) | toá | c | ca, rồi cá khi bật kiểm tra chính tả | ho | Đọc mã. Ca `cass⌫s` theo [`OpenKeyNotes.md`](OpenKeyNotes.md) mục 2.3. |
| VietTelex (macOS, iOS, Android) | chưa kiểm | chưa kiểm | ca, rồi chưa kiểm | chưa kiểm | Test của họ: `lass⌫` → la, `khoo⌫` → kh |
| m17n (Linux) | chưa kiểm | chưa kiểm | chưa kiểm | chưa kiểm | Tài liệu trong mã: ⌫ xoá chữ (mặc định) hoặc hoàn tác phím |
| Laban Key (iOS, Android) | chưa kiểm | chưa kiểm | chưa kiểm | chưa kiểm | Mã đóng. Trang App Store không tả ⌫. |
| Gboard tiếng Việt Telex | chưa kiểm | chưa kiểm | chưa kiểm | chưa kiểm | Mã đóng. Không có tài liệu chính thức. |
| Bàn phím Samsung tiếng Việt | chưa kiểm | chưa kiểm | chưa kiểm | chưa kiểm | Mã đóng. Không tìm thấy tài liệu tả ⌫. |
| EVKey | chưa kiểm | chưa kiểm | chưa kiểm | chưa kiểm | Repo chỉ có trình cập nhật và trang web. Trang chủ không tả ⌫. |

Ghi chú theo từng bộ gõ:

- **UniKey.** `UkEngine::processBackspace` bỏ một chữ khỏi bộ đệm chữ. Khi dấu thanh nằm trên chính chữ bị xoá, dấu mất theo chữ đó. Khi dấu nằm trên chữ khác mà vị trí đúng của dấu đổi, engine dời dấu sang chỗ mới. Cờ `m_reverted` (gõ đúp vừa bỏ dấu) chỉ sống trong một phím, nên sau `cass⌫` không còn khoá nào và phím `s` lại đặt dấu. fcitx5-unikey mặc định kiểu cũ (`ModernStyle` là `false`). Trang mã nguồn chính thức của UniKey nói engine của bản Windows mới nhất gần như không đổi so với engine đã mở ([unikey.org](https://www.unikey.org/source.html)). Vì vậy bản Windows có lẽ cũng làm như trên, nhưng chưa kiểm trên bản Windows, kể cả kiểu đặt dấu mặc định của nó.
- **bamboo.** `BambooEngine.RemoveLastChar` bỏ chữ cuối cùng cùng mọi biến đổi đặt lên chữ đó, rồi đặt lại vị trí dấu thanh. Test `TestProcessRefresh2` của họ gõ `reff⌫f` (cùng dạng với `cass⌫s`) và mong "rè". Test `TestBambooEngine_RemoveLastChar` gõ "loạn" rồi ⌫ và mong "lọa", tức engine dời dấu theo kiểu cũ. ibus-bamboo mặc định bật `EstdToneStyle` ("dấu thanh chuẩn"), tức kiểu cũ.
- **Gõ Nhanh.** Nhánh `keys::DELETE` trong `core/src/engine/mod.rs` bỏ chữ cuối khỏi bộ đệm, kể cả dấu thanh đặt trên chữ đó. Nhánh này cũng xoá cờ khoá của gõ đúp (`stroke_reverted`, `reverted_circumflex_key`), để người gõ đặt lại biến đổi được. Gõ Nhanh không có cờ khoá riêng sau khi gõ đúp phím dấu thanh, nên ca `cass⌫s` suy ra từ mã, chưa có test trực tiếp.
- **XKey.** `handleDelete` bỏ chữ cuối, rồi `checkGrammar` dời dấu thanh còn lại về đúng chỗ. Comment trong hàm ghi lại một lỗi người dùng báo (mục 2.2): gõ "nhầm", thêm `f` ra "nhâmf", ⌫, rồi `f` không đặt lại dấu. Bản hiện tại xoá khoá ở mỗi lần ⌫ để sửa lỗi đó.
- **OpenKey.** Nhánh `KEY_DELETE` của `vKeyHandleEvent` giảm `_index` (bỏ chữ cuối cùng với dấu trên chữ đó), rồi `checkGrammar(1)` chỉ dời dấu nào còn lại trên các nguyên âm. Với "hoà" ở kiểu mới, dấu nằm trên "à" (`handleModernMark`), nên ⌫ ra "ho". [`OpenKeyNotes.md`](OpenKeyNotes.md) mục 2.17 ghi cùng cách đọc. Cả hai đều chỉ dựa vào đọc mã, chưa chạy.
- **VietTelex.** Comment của `TelexEngine.backspace` nói ⌫ xoá cả chữ đang hiện cuối cùng, không chỉ hoàn tác một phím. Test `testBackspaceDeletesWholeGlyph` ghi rằng một người dùng đã báo lỗi khi "khô" ⌫ ra "kho" thay vì "kh".
- **m17n.** Các file `vi-telex.mim`, `vi-vni.mim`, `vi-viqr.mim` và `vi-tcvn.mim` có biến `backspace-is-undo`. Theo mô tả của biến, giá trị mặc định 0 làm ⌫ xoá chữ trước con trỏ ("quais" ⌫ → "quá"), còn giá trị 1 làm ⌫ hoàn tác phím vừa gõ ("quais" ⌫ → "quai"). Đây là nơi duy nhất tìm thấy một bộ gõ cho người dùng chọn giữa hai cách.

### 1.2 Hai nhóm hành vi

Các bộ gõ đã kiểm chia thành hai nhóm:

- **Xoá chữ đang hiện.** UniKey, bamboo, Gõ Nhanh, XKey, OpenKey, VietTelex, m17n ở mặc định và Lynk Key thuộc nhóm này. Trong nhóm, các bộ gõ chỉ khác nhau khi dấu thanh nằm trên chính chữ bị xoá. UniKey, bamboo, Gõ Nhanh, XKey, OpenKey và Lynk Key đều để dấu mất theo chữ đó ("hoà" ⌫ → "ho"). Riêng UniKey, bamboo và OpenKey dời dấu còn lại theo kiểu đặt dấu, còn Lynk Key để dấu còn lại nguyên chỗ (D32).
- **Hoàn tác phím vừa gõ.** Telex của iOS thuộc nhóm này khi phím vừa gõ là phím dấu thanh hay phím biến đổi. m17n thuộc nhóm này khi người dùng tự bật tuỳ chọn. Khi phím vừa gõ là chữ cái, iOS xoá chữ như nhóm kia, nên `cas⌫` ra "c" ở mọi bộ gõ.

Người gõ tiếng Việt trên máy tính (Windows, Linux, bộ gõ bên thứ ba trên Mac) đã quen với nhóm thứ nhất qua mọi bộ gõ mã mở đã kiểm. Người gõ trên iPhone quen với nhóm thứ hai nếu dùng bàn phím của Apple. Người gõ trên Android và người dùng Laban Key quen với nhóm nào thì chưa biết.

### 1.3 Độ phổ biến

Không tìm thấy khảo sát nào về thị phần bộ gõ tiếng Việt. Các số dưới đây là số cài hoặc số sao, không phải số người dùng:

- **Laban Key** có hơn 50 triệu lượt cài và 4,2 sao từ khoảng 319 nghìn đánh giá trên [Google Play](https://play.google.com/store/apps/details?id=com.vng.inputmethod.labankey) (xem ngày 29/11/2026). Trên [App Store Việt Nam](https://apps.apple.com/vn/app/laban-key-g%C3%B5-ti%E1%BA%BFng-vi%E1%BB%87t/id929865547) có 3,9 sao từ khoảng 15 nghìn đánh giá.
- **Gboard** có hơn 10 tỉ lượt cài trên [Google Play](https://play.google.com/store/apps/details?id=com.google.android.inputmethod.latin) cho mọi ngôn ngữ, không có số riêng cho tiếng Việt.
- **Bàn phím Samsung** cài sẵn trên máy Galaxy và không có số công khai.
- **UniKey trên Windows** không có số công khai. Bài báo của Dong và cộng sự (mục 3) ghi rằng phần lớn người tham gia dùng Windows gõ bằng UniKey, còn macOS có sẵn Telex.
- **Số sao GitHub** ngày 29/11/2026 lần lượt là ibus-bamboo 1.515, OpenKey 981, Gõ Nhanh 784, XKey 554, EVKey 313, ibus-unikey 147, fcitx5-unikey 134, VietTelex 107.

## 2. Tiếng nói người dùng

### 2.1 Phạm vi và cách đếm

Nguồn đã đọc gồm 32 nguồn thuộc ba nhóm:

- Nhóm thứ nhất là issue GitHub của OpenKey, EVKey, ibus-unikey, fcitx5-unikey, ibus-bamboo, Gõ Nhanh, XKey và VietTelex. Các issue tìm bằng các từ khoá "backspace", "xóa", "xoá", "xóa dấu", "bỏ dấu", "sửa dấu", "đổi dấu", "gõ lại" và "undo". Chỉ tính issue nói về hành vi sửa chữ. Issue về tương thích từng app (trình duyệt, Telegram, Excel…) không tính.
- Nhóm thứ hai là một thread trên tinhte.vn về bàn phím ảo iPhone.
- Nhóm thứ ba là 540 đánh giá gần nhất của Laban Key trên App Store Việt Nam, từ 12/08/2024 tới 25/11/2026, lấy qua RSS công khai của Apple.

Ba nguồn chưa đọc được. Công cụ tra cứu không vào được Reddit. Ở voz.vn, tìm kiếm không ra thread phù hợp, còn trang tìm kiếm của diễn đàn cần đăng nhập. Trang Google Play không cho đọc danh sách đánh giá của Gboard và Laban Key khi chưa chạy script.

Một nguồn có thể thuộc nhiều chủ đề. "Mac" nghĩa là nguồn ghi rõ macOS hoặc bộ gõ chỉ chạy trên macOS.

### 2.2 Các chủ đề

**Sửa dấu cho từ đã gõ xong: 12 nguồn, 8 nguồn Mac.** Người gõ quên dấu hay gõ sai dấu, đã gõ dấu cách hoặc cả chữ tiếp theo, rồi muốn quay lại thêm hay đổi dấu mà không phải xoá cả từ.

- Ca ⌫ sau dấu cách rồi gõ phím dấu có ở [OpenKey #7](https://github.com/tuyenvm/OpenKey/issues/7) (Mac), [OpenKey #23](https://github.com/tuyenvm/OpenKey/issues/23), [VietTelex #40](https://github.com/ptrinh/viettelex/issues/40) (Mac), [VietTelex #52](https://github.com/ptrinh/viettelex/issues/52) (Mac), [VietTelex #148](https://github.com/ptrinh/viettelex/issues/148) (Android).
- Ca đã gõ chữ tiếp theo, xoá chữ đó rồi sửa dấu từ trước có ở [OpenKey #43](https://github.com/tuyenvm/OpenKey/issues/43) (Mac). Người báo viết rằng mỗi lần như vậy "phải xóa hết nguyên chữ rồi gõ lại từ đầu".
- Ca đưa con trỏ về từ cũ bằng chuột hay phím mũi tên có ở [Gõ Nhanh #32](https://github.com/khaphanspace/gonhanh.org/issues/32) (Mac), [XKey #160](https://github.com/xmannv/xkey/issues/160) (Mac), [XKey #176](https://github.com/xmannv/xkey/issues/176) (Mac), [VietTelex #163](https://github.com/ptrinh/viettelex/issues/163) (Mac).
- Trên iPhone, chạm vào văn bản đặt con trỏ sau dấu cách. Xoá dấu cách thì hai từ dính nhau và không thêm dấu được ([tinhte.vn, 16/02/2025](https://tinhte.vn/thread/xin-loi-minh-van-thich-ban-phim-ao-cua-iphone.3955338/)). Một đánh giá Laban Key khen rằng "chữ bị dính nhau vẫn gõ được dấu" ([App Store, 01/09/2025](https://apps.apple.com/vn/app/laban-key-g%C3%B5-ti%E1%BA%BFng-vi%E1%BB%87t/id929865547)).

Người dùng thường dẫn bộ gõ khác làm chuẩn: GoTiengViet (OpenKey #23, #43), UniKey, EVKey và OpenKey (VietTelex #40, #52; Gõ Nhanh #32). Người bảo trì XKey (#160) và Gõ Nhanh (#32) trả lời rằng bộ gõ mất ngữ cảnh khi con trỏ dời đi, nên đây là thiết kế chứ không phải lỗi. Người dùng vẫn đòi tính năng này. OpenKey, VietTelex và XKey về sau đều làm. Lynk Key có tính năng này qua D20 (Thêm dấu cho từ đã gõ).

**Gõ đúp phím dấu rồi ⌫ mà không gõ lại dấu được: 6 nguồn, 3 nguồn Mac.** Người gõ lỡ gõ thừa phím dấu, gõ đúp làm mất dấu, ⌫ chữ thừa, rồi mong phím dấu lại có tác dụng.

- [XKey #174](https://github.com/xmannv/xkey/issues/174) (Mac) gõ "nhầm", thêm `f` ra "nhâmf", rồi ⌫. Người báo mong từ "phải giữ nguyên trạng thái có dấu" sau ⌫, tức "nhầm", giống iOS ở ca `cass⌫`. Phương án thứ hai họ chấp nhận là gõ lại `f` để đặt lại dấu. XKey sửa theo phương án thứ hai, cũng là cách D26 đang làm.
- Ở [OpenKey #145](https://github.com/tuyenvm/OpenKey/issues/145), người báo gõ `thaaa⌫⌫aa` và mong "thâ".
- Ở [ibus-bamboo #109](https://github.com/BambooEngine/ibus-bamboo/issues/109), người báo gõ `sacjj⌫j` và mong "sạc". Một người bình luận trong issue kể rằng hễ gõ sai là họ xoá cả từ bằng Ctrl+W rồi gõ lại.
- Ở [Gõ Nhanh #217](https://github.com/khaphanspace/gonhanh.org/issues/217) (Mac), khoá của "eee" còn sang cả từ gõ sau khi đã xoá.
- Ở [Gõ Nhanh #197](https://github.com/khaphanspace/gonhanh.org/issues/197) (Mac), `serv⌫` ra "sẻ", còn người gõ mong một phím `r` đủ để bỏ dấu.
- Ở [VietTelex #25](https://github.com/ptrinh/viettelex/issues/25), người báo gõ `airrw⌫` và mong "air".

**Xoá dấu bằng z rồi gõ lại dấu: 3 nguồn, 1 nguồn Mac.** [VietTelex #78](https://github.com/ptrinh/viettelex/issues/78) (Mac) gõ `tooiszs` và mong "tối". Người bảo trì VietTelex sửa lại theo cách UniKey và OpenKey làm. [OpenKey #100](https://github.com/tuyenvm/OpenKey/issues/100) và [ibus-bamboo #41](https://github.com/BambooEngine/ibus-bamboo/issues/41) là lỗi z của từng bộ gõ. Lynk Key chưa kiểm ca `tooiszs`.

**Đặt dấu tự do nên là mặc định: 4 nguồn, cả 4 nguồn Mac.** Người gõ đặt dấu ở cuối từ và ngạc nhiên khi bộ gõ không nhận: [XKey #122](https://github.com/xmannv/xkey/issues/122) (Mac), [XKey #172](https://github.com/xmannv/xkey/issues/172) (Mac), [Gõ Nhanh #32](https://github.com/khaphanspace/gonhanh.org/issues/32) (Mac), [OpenKey #7](https://github.com/tuyenvm/OpenKey/issues/7) (Mac). Người báo XKey #122 hỏi vì sao đây không phải mặc định, vì dùng UniKey thì chưa từng phải nghĩ tới. Lynk Key bật đặt dấu tự do theo mặc định (D15, D28 (Đặt dấu tự do)).

**⌫ phải xoá đúng chữ đang thấy và trả dấu về chỗ đúng: 2 nguồn.** Ở [OpenKey #70](https://github.com/tuyenvm/OpenKey/issues/70), người báo gõ "sửa", lỡ thêm "n" thành "sưản", rồi ⌫ chữ "n" mà dấu không về lại chữ "ư". VietTelex ghi một báo lỗi khi "khô" ⌫ ra "kho" thay vì "kh" (test `testBackspaceDeletesWholeGlyph`). Issue gốc chưa tìm thấy. Cả hai người dùng đều mong ⌫ theo chữ trên màn hình, không theo phím đã gõ.

**Xoá cả từ rồi gõ lại: 13 nguồn, 10 nguồn Mac.** Nhiều người gõ chọn xoá cả từ khi sửa không được: OpenKey #23, #43, #70; XKey #160, #174, #176; Gõ Nhanh #32, [#98](https://github.com/khaphanspace/gonhanh.org/issues/98), [#252](https://github.com/khaphanspace/gonhanh.org/issues/252); ibus-bamboo #109. Họ tả đó là cách chữa cháy gây khó chịu, không phải cách họ muốn. Một số người xoá cả từ bằng phím tắt (⌥⌫, ⌘⌫, Shift+Home rồi ⌫). Bộ gõ phải theo kịp sau các phím đó, như ở [Gõ Nhanh #293](https://github.com/khaphanspace/gonhanh.org/issues/293), [#298](https://github.com/khaphanspace/gonhanh.org/issues/298), [#251](https://github.com/khaphanspace/gonhanh.org/issues/251), cả ba đều trên Mac.

**Phím hoàn tác về đúng phím đã gõ: 2 nguồn Mac.** [XKey #128](https://github.com/xmannv/xkey/issues/128) muốn chọn phím cho tính năng hoàn tác thay vì Esc. [XKey #334](https://github.com/xmannv/xkey/issues/334) muốn hoàn tác "traffic" ra đủ hai chữ f. Lynk Key không có phím hoàn tác. D4 (Từ nước ngoài) khôi phục từ không phải âm tiết hợp lệ khi kết thúc từ.

**⌫ chỉ xoá dấu hoặc chê ⌫ của iOS: 0 nguồn.** Không nguồn nào trong phạm vi ở mục 2.1 đòi ⌫ chỉ bỏ dấu thanh mà giữ chữ hay chê Telex của iOS vì ⌫ hoàn tác phím dấu. Một bình luận trên tinhte.vn chê iPhone ở "lỗi đặt dấu câu và xóa từ", nhưng không nói rõ là lỗi gì. Trong 540 đánh giá Laban Key, mọi đánh giá có chữ "xoá" hay "xóa" đều nói về lỗi không xoá được trên iOS 26 hoặc xoá app, không nói về cách ⌫ xử lý dấu.

## 3. Nghiên cứu đã công bố

Không tìm thấy nghiên cứu HCI, luận văn hay bài báo nào đo cách người Việt sửa lỗi khi gõ. Các nguồn đã tìm gồm Crossref, Semantic Scholar và tìm kiếm web bằng tiếng Việt và tiếng Anh. Giới hạn lượt gọi của Semantic Scholar làm phần tìm kiếm ở đó chưa trọn. Các nguồn gần nhất như sau:

- **Dong, Ngo, LynkKey, Kumar, "Detecting LLM-Assisted Vietnamese Writing via Keystrokes under Behavioral Manipulation", ICTAI 2026 ([arXiv 2610.07700](https://arxiv.org/abs/2610.07700)).** Nhóm tác giả thu nhật ký phím của 45 người Việt gõ Telex trên trang web, bằng máy của chính họ. Nhật ký có sự kiện ⌫. Các đặc trưng mà bài dùng gồm quãng dừng trước khi xoá và các cụm xoá liên tiếp. Bài không báo số liệu nào về tần suất xoá hay cách sửa của người thật. Bộ dữ liệu công khai qua [repo của nhóm](https://github.com/dongphuthanh/VietnameseKeystrokes). Tệp dữ liệu nằm trên Google Drive. Repo không ghi giấy phép. Bước tiền xử lý của họ tách ⌫ giả do UniKey gửi khỏi ⌫ thật bằng luật đoán, nên số ⌫ thật có sai số chưa biết.
- **Hai bài sửa lỗi chính tả tiếng Việt** liệt kê lỗi gõ Telex như một loại lỗi, ví dụ quên bật tiếng Việt nên "hà nội" ra "haf nooij". Đó là Tran và cộng sự, IEA/AIE 2021 ([arXiv 2105.13578](https://arxiv.org/abs/2105.13578)) và Ngo Trung và cộng sự, ACIIDS 2022 ([arXiv 2405.02573](https://arxiv.org/abs/2405.02573)). Cả hai bài đều sinh lỗi bằng luật. Tỉ lệ lỗi Telex 30% ở bài thứ hai là tỉ lệ nhóm tác giả chọn khi sinh dữ liệu, không phải số đo trên người gõ.
- **Dhakal và cộng sự, CHI 2018** đo người gõ tiếng Anh, không có Telex. [`EditingTypedText.md`](EditingTypedText.md) mục 1 đã dùng bài này.
- **Tài liệu thiết kế của m17n** (mục 1.1) cho thấy người làm bộ gõ coi xoá chữ và hoàn tác phím là hai lựa chọn đều hợp lý và chọn xoá chữ làm mặc định. Đây là tài liệu của bộ gõ, không phải nghiên cứu người dùng.

## 4. Điều đã đủ chắc, điều còn thiếu và câu hỏi cho người dùng thật

### 4.1 Đủ chắc để kết luận

- Trên máy tính, mọi bộ gõ mã mở đã đọc đều xoá chữ đang hiện khi ⌫. Telex có sẵn của macOS cũng xoá chữ (`ngoans⌫` → ngoá, `hoaf⌫` → ho), nên người gõ trên máy tính quen với cách này. Riêng sau `cass⌫`, Telex của macOS không cho gõ lại dấu (`cass⌫s` → cas), khác các bộ gõ mã mở và khác D26.
- Sau khi gõ đúp phím dấu rồi ⌫ chữ thừa, UniKey, bamboo, XKey, OpenKey (khi bật kiểm tra chính tả) và Gõ Nhanh cho gõ lại phím dấu, giống D26. Người dùng báo lỗi khi bộ gõ không cho làm vậy (6 nguồn, mục 2.2).
- Điều người dùng đòi nhiều nhất là sửa được dấu cho từ đã gõ xong mà không phải xoá cả từ. D20 nhắm đúng nhu cầu này.
- Lynk Key thuộc nhóm xoá chữ ở cả bốn ca. Lý do chọn nhóm này nằm ở [`BackspacePolicy.md`](BackspacePolicy.md) mục 5.

### 4.2 Còn thiếu

- Chưa có hành vi của Laban Key, Gboard, bàn phím Samsung và EVKey ở bốn ca. Laban Key và Gboard đo được theo cách đã đo Telex của iOS: máy ảo Android có Google Play cài hai bộ gõ này, mỗi ca một lần. Bàn phím Samsung cần máy Galaxy thật. EVKey cần máy Windows hay máy Mac có cài EVKey.
- Chưa kiểm bản Windows của UniKey ở bốn ca, kể cả kiểu đặt dấu mặc định của bản đó.
- Chưa có số đo tần suất, tức chưa biết người gõ bấm ⌫ ngay sau phím dấu thanh thường đến mức nào. Con số này không đổi lựa chọn luật ⌫ ([`BackspacePolicy.md`](BackspacePolicy.md) mục 5), nhưng cho biết nên bỏ bao nhiêu công để người gõ biết phím z và cách đổi dấu. Bộ dữ liệu của Dong và cộng sự có thể trả lời một phần cho người gõ Telex trên máy tính, nếu giấy phép cho dùng.
- Chưa có tiếng nói của người dùng điện thoại Android và iPhone. Gần hết nguồn ở mục 2 là người dùng máy tính có tài khoản GitHub, tức là nhóm biết kỹ thuật. Đánh giá trên store hầu như không nói về sửa chữ.

### 4.3 Câu hỏi về hành vi ⌫

Lựa chọn giữa các cách xử lý ⌫ ("hò" hay "ho", xoá chữ hay hoàn tác phím, bỏ dấu trước) không cần hỏi ý người gõ. Lựa chọn đó quyết bằng ba phép đo trên mọi âm tiết ở [`BackspacePolicy.md`](BackspacePolicy.md): ⌫ có cho cùng kết quả trên cùng chữ đang hiện không, thói quen sửa có ra đúng không và cần bao nhiêu phím để sửa xong.

## Nguồn

Mã nguồn đọc ở các commit sau, clone ra ngoài repo. Lần đọc không chạy mã nào.

- fcitx5-unikey: https://github.com/fcitx/fcitx5-unikey, commit `e1bd21c`.
- ibus-unikey: https://github.com/vn-input/ibus-unikey, commit `ede78c3`.
- bamboo-core: https://github.com/BambooEngine/bamboo-core, commit `b2e49a2`.
- ibus-bamboo: https://github.com/BambooEngine/ibus-bamboo, commit `49e03d7`.
- Gõ Nhanh: https://github.com/khaphanspace/gonhanh.org, commit `ef65b30`.
- XKey: https://github.com/xmannv/xkey, commit `e847037`.
- OpenKey: https://github.com/tuyenvm/OpenKey, commit `89c2fd3`.
- VietTelex: https://github.com/ptrinh/viettelex, commit `ef8f161`.
- m17n-db: https://git.savannah.nongnu.org/git/m17n/m17n-db.git, commit `ea13b5a`.
- EVKey: https://github.com/lamquangminh/EVKey (repo không có engine) và https://evkeyvn.com.

Chuỗi phím từ bộ test của các bộ gõ khác đã trích sẵn ở [`external-test-inputs/`](external-test-inputs/README.md). Issue, đánh giá và bài báo có liên kết ngay tại chỗ dẫn.
