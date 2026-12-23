# Số đo System Settings làm chuẩn cho cửa sổ Cài đặt

Khi mockup và macOS khác nhau về bố cục, khoảng cách, cỡ chữ hay hình dáng control thì cửa sổ Cài đặt của Lynk Key theo System Settings; mockup chỉ quy định nội dung (D9 (Giao diện)). File này giữ số đo của System Settings, chỗ SwiftUI mặc định khác số đó và chỗ Lynk Key cố ý khác. Số mà `scripts/selftest/settings-window/run.sh` kiểm trên cửa sổ thật nằm trong [`scripts/selftest/settings-window/Reference.swift`](../../../scripts/selftest/settings-window/Reference.swift). Người góp mã đọc khi chỉnh bố cục cửa sổ Cài đặt hoặc khi script kiểm cửa sổ báo lệch.

## Hiện trạng (20/12/2026)

- **Chuẩn là System Settings trên macOS 27.2 (26B123), đo ngày 02/11/2026.** Thanh công cụ và sidebar đo thêm ngày 05/11, cỡ cửa sổ ngày 09/11, glyph trong ô icon sidebar ngày 24/11 và thanh + / − của danh sách trong thẻ ngày 11/12.
- **SwiftUI mặc định cho đúng phần lớn số đo.** Các chỗ khác nằm ở mục "Hành vi SwiftUI khác hệ thống": sidebar rộng 144 thay vì 232, lề trên form 20 thay vì 12, thẻ form rộng tối đa 704, hàng chỉ có `Text` cao 36 và nút trong hàng chỉ có nút căn trái.
- **Cửa sổ System Settings rộng cố định 740, chỉ đổi được chiều cao.** Sidebar rộng 232, không kéo được và không thu được. Cửa sổ Cài đặt của Lynk Key làm theo cả hai.
- **Lynk Key cố ý khác chuẩn ở vài chỗ, mỗi chỗ có lý do trong D9.** Đó là lề trên form 20, ô tìm sidebar lệch 1–2 pt, nút mở/thu "Nâng cao" và tiêu đề trong sheet (mục "Lynk Key so với chuẩn").
- Apple không công bố các số này (mục "Nguồn API"). Chúng là số đo trên máy và có thể đổi theo phiên bản macOS.

## Cách đo

- Phép đo mở System Settings bằng URL `x-apple.systempreferences:`, không bấm gì và không đổi cài đặt nào. Các pane đã đo là Bàn phím, Giao diện, Âm thanh, Màn hình khoá, Desktop & Dock, Ngày & Giờ, Thông báo, Màn hình, Cài đặt chung và Bàn di chuột.
- Khung phần tử đọc bằng Accessibility API (role, x, y, w, h). Mép, màu và bán kính góc đọc theo pixel trên ảnh `screencapture -l`.
- Cỡ chữ suy ra bằng cách so độ rộng nét chữ đo được với độ rộng tính bằng `NSFont.systemFont` ở các cỡ và độ đậm. Ký hiệu "≈" đánh dấu chỗ hai mức sát nhau.
- Glyph trong ô icon đo trên ảnh `screencapture -l` ở màn 2x. Một điểm ảnh tính là glyph khi nó trắng hơn màu ô. Vùng nét tính trên các điểm có độ trắng trên 0,4, còn mảng trắng cộng độ trắng của mọi điểm có độ trắng trên 0,1. Phép đo bỏ 2 pt sát mép ô. Glyph của Lynk Key đo cùng cách trên ô dựng từ mã ở 2x.
- Số SwiftUI mặc định đo trên một app thử ngoài repo. App thử gồm `NavigationSplitView`, `List` sidebar 4 hàng (ô icon 20 màu, chữ), `Form { Section … }.formStyle(.grouped)` và `.navigationTitle`, không có `listRowInsets` và không có padding. App chạy ở cỡ 820 × 600, 740 × 560 và rộng 1000–1400.
- Phép đo dùng giao diện Tối và màn Retina 2x, trừ chỗ ghi màn 1x. Đơn vị là pt. Gốc toạ độ ở góc trên trái cửa sổ, riêng sheet thì ở góc trên trái sheet.
- Máy đo hiện thanh cuộn kiểu cũ (luôn hiện), nên hàng sidebar của System Settings rộng 215 thay vì 232.

## Số đo System Settings

### Cửa sổ và thanh công cụ

| Thông số | System Settings |
|---|---|
| Kích thước cửa sổ | 740 × 560 ở mọi pane lúc đo 02/11; rộng cố định, cao đổi được (mục dưới) |
| Thanh tiêu đề và công cụ | cao 52 |
| Nút đèn giao thông | x 18 / 41 / 64, y 18, 16 × 16 |
| Cụm Lùi/Tiến | Lùi x 240, y 8, 36 × 36; Tiến x 276, y 8, 37 × 36; vạch ngăn x 276 (05/11) |
| Tiêu đề trang | 15, đậm (bold ≈ semibold), màu chữ chính; nét chữ từ x ≈ 324, chữ hoa từ y 20 đến 31 |

#### Cửa sổ có đổi rộng được không

Đo ngày 09/11/2026, System Settings ở pane mặc định, cửa sổ 740 × 765. Phép đo đặt kích thước qua `AXSize` của System Events rồi đọc lại.
- Đặt rộng 940 hay 590 thì đọc lại được 740. Độ rộng **cố định ở 740**.
- Đặt cao 915 thì đọc lại được 876, cao hơn 765 nhưng thấp hơn giá trị đặt, có lẽ do giới hạn màn hình. Chiều cao **đổi được**.

### Sidebar

| Thông số | System Settings |
|---|---|
| Độ rộng cột | 232 (đường chia 0,5 ở x 231,5); kéo đường chia 200 pt sang hai bên hay bấm đúp không đổi, không thu được, con trỏ là mũi tên (05/11) |
| Ô tìm | x 10, y 61, 212 × 28, dạng viên thuốc; danh sách bắt đầu ở y 98 (không có ô tìm: y 52) |
| Hàng | cao 32 |
| Vùng chọn | x 10, rộng = cột − 20 (đo được x 10..205 vì thanh cuộn; không có thanh cuộn thì suy ra 10..222, cần kiểm chứng), góc ≈ 7, màu nhấn khi danh sách giữ tiêu điểm bàn phím |
| Ô icon | 20 × 20, x 19, giữa hàng |
| Glyph trong ô icon | trắng, phần lớn là hình đặc; vùng nét 12–15 (cạnh dài), mảng trắng 8–22% diện tích ô (10 icon: Wi-Fi, Bluetooth, Network, VPN, Battery, Accessibility, Displays, Notifications, Sound, Focus) |
| Chữ | 13, thường, trắng hoàn toàn (255) ở giao diện Tối; nét chữ từ x ≈ 46 (cách mép ô icon ≈ 7) |
| Khoảng giữa hai nhóm | 13 |
| Vùng đáy sidebar | không có |
| Nền sidebar / nền pane | ≈ (51, 51, 49) / (45, 45, 44) ở giao diện Tối; phụ thuộc hình nền và giao diện |

### Form dạng nhóm

| Thông số | System Settings |
|---|---|
| Lề thẻ trái / phải | 20 / 20 (thẻ 252..720 trong pane 232..740); thanh cuộn nằm trong lề phải |
| Lề trên (thanh công cụ → thẻ đầu hay tiêu đề nhóm đầu) | 12 (y 64) |
| Bán kính góc thẻ | ≈ 11 |
| Màu thẻ / nền pane | (54, 54, 53) / (45, 45, 44) ở giao diện Tối |
| Hai thẻ không tiêu đề | cách 10 |
| Thẻ trước → tiêu đề nhóm sau | 30 |
| Tiêu đề nhóm | 13, semibold ≈, màu chữ chính, cao 17,5; x = mép thẻ + 10, cách thẻ 10 |
| Mô tả nhóm | dưới tiêu đề, trên thẻ (pane Thông báo): 11, thường, màu chữ phụ, x = mép thẻ + 10, cách thẻ 10 |
| Chú thích dưới thẻ | không gặp ở pane nào |
| Nút dưới form | căn phải, cách thẻ cuối 20, cao 24; nút "?" 24 × 24 ở mép phải ("Phím tắt bàn phím…", "Tuỳ chọn trợ năng…") |
| Độ rộng nội dung tối đa | Không đo được, vì cửa sổ rộng 740 ở mọi pane và thẻ rộng 468. |

### Hàng trong thẻ

| Thông số | System Settings |
|---|---|
| Lề trái / phải trong hàng | 10 / 10 |
| Nhãn + giá trị chữ, nhãn + công tắc, nhãn + pop-up | cao 37,5 (không gặp hàng chỉ có nhãn) |
| Nhãn + thanh trượt | 37,5 (Bàn phím) đến 38,5 (Âm thanh) |
| Nhãn + dòng phụ một dòng (+ control) | 55,5 (10 + 17,5 + 2 + 16 + 10); dòng phụ hai dòng 71,5 |
| Nhãn + nút | 40 (Ngày & Giờ, Màn hình khoá); 44 ở pane Bàn phím ("Nguồn đầu vào") |
| Hàng chỉ có nút | 44, nút căn phải ("Phím tắt bàn phím…") |
| Hàng segmented | thanh tab "Đầu ra / Đầu vào" (Âm thanh) không có nhãn, rộng hết hàng |
| Chữ | nhãn 13 thường màu chữ chính, khung cao 17,5; dòng phụ 11 màu chữ phụ; giá trị bên phải 13 màu chữ phụ |
| Đường phân cách | dày 1 (2 px), thụt 10 hai bên, giữa hai hàng, màu ≈ (66, 66, 65) |
| Công tắc | 36 × 16 |
| Pop-up | cao 24, không viền: chữ giá trị + nút tròn mũi tên lên/xuống |
| Nút bấm | cao 24, nền phẳng, góc ≈ 5, không viền ("Đặt…" 55 × 24) |
| Segmented | cao 24, góc ≈ 5, ô chọn nền màu nhấn |

### Sheet

Phép đo mở sheet bằng AXPress trên nút của pane và đóng bằng "Xong" hay "Huỷ".

| Thông số | Màn hình › Nâng cao… | Bàn phím › Nguồn đầu vào › Sửa… | Bàn phím › Sửa… › + (AppKit cũ) |
|---|---|---|---|
| Kích thước | 470 × 454 | 640 × 468 (sidebar 200 + Form) | 564 × 392 |
| Thẻ của Form | x 20, rộng = sheet − 40, cách mép trên 20, thẻ cách thẻ 10, tiêu đề nhóm → thẻ 10 | như cột trái, cách mép cột 20 | bảng có viền |
| Thanh nút | vạch ngăn dưới Form; "Xong" 64 × 24 nền màu nhấn, cách mép phải và mép dưới 20, cách đáy Form 21 | như cột trái | "Huỷ", "Thêm" 72 × 26 (kiểu cũ), cách mép 19–20 |
| Ô tìm | không có | không có | dưới trái, 226 × 26 (kiểu cũ) |
| Tiêu đề | không có | không có | một dòng chữ 13 ở trên trái |

### Icon ứng dụng trong hàng

Phần này đo trên màn 1x, số làm tròn tới 1 pt. Icon ứng dụng không phải phần tử trợ năng, nên phép đo đọc theo pixel. "Nét vẽ" là khung bao các điểm khác màu nền thẻ. Icon ứng dụng macOS chỉ vẽ ≈ 80% khung (lưới 824/1024). Icon của Lynk Key cũng vậy (412/512). Vì vậy khung = nét vẽ ÷ 0,805.

| Pane (URL) | Loại hàng | Cao hàng | Nét vẽ icon | Khung suy ra | Chữ bắt đầu |
|---|---|---|---|---|---|
| Cài đặt chung › Mục đăng nhập & tiện ích mở rộng › Hoạt động nền (`com.apple.LoginItems-Settings.extension`) | icon, tên + dòng phụ, công tắc | 57 | 26 × 26 từ x 265 | **32**, từ x 262 (mép thẻ + 10) | x 304 |
| Thông báo › Thông báo của ứng dụng (`com.apple.Notifications-Settings.extension`) | icon, tên + dòng phụ, chevron | 56 | 26 × 26 từ x 264 | **32** | x 302 |
| Quyền riêng tư & Bảo mật › Trợ năng (`com.apple.preference.security?Privacy_Accessibility`; tiêu đề trên máy đo: "Device Control and Data Access") | danh sách trong thẻ có +/−: icon, tên một dòng, công tắc | 42 | 20 × 20 từ x 263 (một app 22) | **24**, từ x 261 | x 294 |
| Mục đăng nhập › Mở khi đăng nhập (cùng pane) | bảng có cột "Item / Kind" | 26 | 14 × 14 | 16 | — |
| Thẻ đầu pane: Thông báo, Siri (`com.apple.Siri-Settings.extension`) | icon pane, tên + mô tả | thẻ 72 | 26 × 26 từ x 264 | icon pane vẽ kín khung: 26 | x 302 |

Không gặp hàng nào hiện icon ứng dụng 28 hay 48.

### Thanh + / − của danh sách trong thẻ

Đo ngày 11/12/2026 ở Quyền riêng tư & Bảo mật › Trợ năng, bằng Accessibility API và ảnh chụp thẻ. Thanh cao 24, nằm trong thẻ, dưới hàng cuối và cách hàng đó một vạch kẻ chạy ngang cả thẻ. Glyph + và − cỡ 10 × 10, tâm ở mép thẻ + 12 và + 37. Giữa hai nút có một vạch dọc cao khoảng 14, ở mép thẻ + 24,5. Nút − mờ khi chưa chọn hàng nào. Ở pane Ghi màn hình và âm thanh hệ thống (cùng mục), hàng đang chọn tô màu chọn phủ kín bề ngang thẻ, góc vuông, sát thanh + / −.

### Không có hàng mở/thu

Phép rà bằng Accessibility API ở các pane Wi-Fi, Mạng, Bàn phím, Bàn di chuột, Chia sẻ, Desktop & Dock, Thanh menu, Màn hình khoá, Màn hình, Spotlight, Trợ năng, Âm thanh và Pin không thấy pane nào có hàng mở/thu (`AXDisclosureTriangle` hay nút chevron xoay). Tuỳ chọn nâng cao nằm ở một trong ba chỗ sau.
- Tuỳ chọn nằm trong nhóm riêng có tiêu đề (Chia sẻ › "Advanced").
- Tuỳ chọn nằm sau nút mở sheet ("Nâng cao…" ở Màn hình, "Chi tiết…" ở Wi-Fi).
- Tuỳ chọn nằm sau nút "Show Detail" (i) ở cuối hàng.

### Hộp thoại xin phép bật bộ gõ

Các số dưới đây quan sát trên một bản thử đã đổi bundle ID, không phải Lynk Key. Chúng dùng để vẽ artboard onboarding, không dùng để rút kết luận về hành vi. Đo ngày 04/11/2026 trên macOS 27.2, giao diện tối, đọc qua trợ năng và ảnh chụp. Hộp thoại là `Allow “…” to enable “…”?` ([`docs/internal/research/InputMethodInstall.md`](InputMethodInstall.md) mục 2).

- Sheet rộng 260 pt, cao 234 pt, nằm giữa cửa sổ System Settings.
- Hộp thoại không có biểu tượng. Tiêu đề in đậm, canh trái và xuống dòng khi dài.
- Thân bài canh trái và hiện đủ 6 dòng ở bề rộng này, không bị cắt.
- Hai nút hình viên thuốc 112 × 30 pt nằm ngang ở đáy: "Don’t Allow" xám bên trái, "Allow" xanh (nút mặc định) bên phải.

## Hành vi SwiftUI khác hệ thống

SwiftUI mặc định cho đúng mọi số ở mục trên mà không có trong danh sách này (app thử, 02/11/2026). Các số đó gồm thanh công cụ 52 và tiêu đề 15 đậm, hàng và vùng chọn sidebar, lề và màu thẻ, tiêu đề nhóm, chiều cao các hàng có control, control và cỡ chữ. Hai chỗ chưa đo trên SwiftUI là khoảng giữa hai thẻ không tiêu đề (app thử luôn có tiêu đề nhóm) và hàng nhãn + thanh trượt. `footer:` của `Section` cho chú thích dưới thẻ cỡ 11, chữ thường, màu chữ phụ, x = mép thẻ + 10, cách thẻ 10.

- **Độ rộng sidebar của `NavigationSplitView` là 144**, làm cụt chữ "Cập nhật & hỗ trợ". Đặt `navigationSplitViewColumnWidth(232)` thì mọi số sidebar và lề form trùng System Settings.
- **Ô tìm sidebar không có sẵn.** `.searchable(placement: .sidebar)` trên `NavigationSplitView` cho đúng khung của System Settings. Không có `NavigationSplitView` thì ô tìm này lên thanh công cụ ([`docs/internal/research/SwiftUIWindowAPI.md`](SwiftUIWindowAPI.md)).
- **Nút sidebar:** `NavigationSplitView` thêm nút ẩn/hiện sidebar (44 × 52 ở mép phải cột sidebar). Gỡ bằng `.toolbar(removing: .sidebarToggle)` mà thanh không còn mục nào thì thanh co còn 32 và tiêu đề thành chữ tiêu đề cửa sổ nhỏ (màn 1x). Có một mục ở `.navigation` (cụm Lùi/Tiến) thì thanh giữ 52 và tiêu đề 15 đậm.
- **Lề trên form là 20 (y 72) thay vì 12.** `.contentMargins(.top, …, for: .scrollContent)` cộng thêm vào 20 chứ không thay (đặt 12 ra 32), nên không giảm được bằng API công khai.
- **Thẻ của `Form(.grouped)` tối đa 704**, đặt giữa pane. Khi pane ≤ 744 thì thẻ = pane − 40. Pane 856 cho thẻ 704 (lề 76), pane 1256 cũng cho thẻ 704 (lề 276). `.frame(maxWidth: .infinity)` và `.contentMargins(.horizontal, 20, for: .scrollContent)` không gỡ được giới hạn này. Cửa sổ 740 cho thẻ 468, trùng System Settings.
- **Hàng chỉ có `Text` cao 36** (chữ cao 16 thay vì 17,5). Hàng nhãn cạnh control vẫn cao 37,5. System Settings không có hàng nhãn trơn để so.
- **Hàng chỉ có nút cao 44 như hệ thống, nhưng nút căn trái.**
- **Hàng nhãn + segmented cao ≈ 40**, segmented căn phải và các ô bằng nhau (màn 1x). System Settings không có hàng segmented có nhãn để so.
- **Vùng chọn sidebar có màu xám** khi danh sách không giữ tiêu điểm (bản không có ô tìm). Màu này phụ thuộc tiêu điểm, không phải thông số.
- **Sheet có `Form(.grouped)`, `searchable` và `toolbar`** cho các kết quả sau.
  - `ToolbarItem(.cancellationAction / .confirmationAction)` cho đúng thanh nút của System Settings (vạch ngăn, nút tối thiểu 64 × 24, cách mép phải và dưới 20, cách đáy Form 21, hai nút cách nhau 8). Mục `.automatic` nằm ở đầu trái thanh nút (x 20). Thẻ của Form đúng lề và khoảng cách.
  - `searchable` luôn tạo thanh riêng ở đầu sheet. Ô tìm nằm trên phải, cỡ 183 × 24, cách mép trên và mép phải 20. Form bắt đầu dưới thanh tìm (y 44).
  - `navigationTitle` không hiện khi không có NavigationStack. Có NavigationStack thì tiêu đề nằm ở hàng riêng dưới ô tìm. `ToolbarItem(.navigation / .principal)` không hiện trong sheet.
  - `List` đặt trong `Form(.grouped)` không cuộn được. Danh sách không có thanh cuộn và lăn chuột không đổi hàng. `scrollDisabled(false)` và `\.isScrollEnabled` không bật lại cuộn.
- **`DisclosureGroup` trong Form** (thử 02/11/2026, cửa sổ 740 × 560) không thụt lề hàng con, nhưng không có vạch ngăn dưới hàng mở (nhãn hàng con sát 4 pt). `AXDisclosureTriangle` không có action nào và `AXDisclosing` không ghi được, nên không mở được qua Accessibility API (chưa thử VoiceOver thật).

## Lynk Key so với chuẩn

Cửa sổ Cài đặt của Lynk Key dùng số của System Settings ở mọi chỗ trên, trừ các chỗ cố ý khác dưới đây. Cách dựng cửa sổ nằm ở [`docs/internal/research/SwiftUIWindowAPI.md`](SwiftUIWindowAPI.md).

| Chỗ | System Settings | Lynk Key | Lý do |
|---|---|---|---|
| Lề trên form | 12 | 20 (mặc định SwiftUI) | Lynk Key không chỉnh thông số hệ thống (D9). Không có API công khai để giảm lề này. |
| Ô tìm sidebar | x 10, y 61, 212 × 28; hàng đầu y 98 | `NSSearchField` cỡ lớn, lề 10: y 62, hàng đầu y 100 (app thử) | Sidebar cố định không dùng `NavigationSplitView`, nên không có `.searchable(placement: .sidebar)` (D9). Lynk Key không chỉnh lề cho khớp pixel. |
| Chiều cao tối thiểu cửa sổ | không đo | 452 (400 dưới thanh công cụ 52) | Số này chọn theo nội dung các trang. |
| Hàng "Nâng cao" | không có hàng mở/thu | nút hệ thống + chevron, có AXPress | `DisclosureGroup` thiếu vạch ngăn và không mở được qua trợ năng (D9). |
| Khoảng icon ứng dụng → chữ | 9–10 | 8 (`HStack` mặc định) | Lynk Key giữ thông số mặc định. |
| Sheet thêm quy tắc (`AddAppRuleSheet`) | không có tiêu đề | hàng đầu: tiêu đề trái, `NSSearchField` phải (183 × 24, cách mép trên và phải 20, cỡ của `searchable` trong sheet); danh sách trong `GroupBox`; `Form(.grouped)` chỉ có thẻ "Khi đang gõ"; thanh nút | Mockup có tiêu đề. `searchable` không cho tiêu đề cùng hàng. `List` trong Form không cuộn. |
| Chiều cao thẻ danh sách trong sheet | không có số tương ứng | 188, theo mockup | Không có số chuẩn để thay. |
| Hàng đang chọn trong "Quy tắc riêng" | phần tô phủ kín bề ngang thẻ, góc vuông | phần tô cách mép hàng 4 ở cả bốn phía, bo góc 7 (`AppRuleRow`) | Phần tô không dính vào mép thẻ và thanh + / − (artboard "Ứng dụng – đang chọn một quy tắc"). |

Các chỗ dưới đây Lynk Key khớp chuẩn, nhưng người đọc dễ hỏi lại.
- Cửa sổ mặc định cỡ 740 × 560, rộng cố định 740 và cao đổi được (`SettingsScene`). Sidebar rộng cố định 232 (`SettingsSplitViewController`).
- Tiêu đề trang do hệ thống vẽ, bắt đầu ở x 235,5 (màn 2x; 236 ở màn 1x), vì cửa sổ không có cụm Lùi/Tiến (D9). System Settings không có pane nào thiếu cụm này để so, nên số này đo trên trang Ứng dụng của Lynk Key, macOS 27.2 (`Reference.swift`).
- Hàng chỉ có nút căn nút phải như hệ thống.
- Icon sidebar là ô 20 bo góc 5, có glyph trắng đặc vẽ viewBox 24 thành 18 ở giữa ô (`SectionIcon`). Vùng nét là 12–14,5 và mảng trắng chiếm 12–16% diện tích ô, đều nằm trong khoảng của System Settings.
- Icon ứng dụng dùng khung 24 cho hàng một dòng kèm control ("Quy tắc riêng", danh sách của sheet thêm quy tắc), như Trợ năng. Hàng có dòng phụ ("Đề xuất") và thẻ đầu "Cập nhật & hỗ trợ" dùng khung 32, như Hoạt động nền. Trên cửa sổ thật (màn Retina), nét vẽ icon ở hai chỗ 32 là 26 × 26 từ x 265, trùng System Settings.

## Nguồn API

- `formStyle(.grouped)`: https://developer.apple.com/documentation/swiftui/formstyle/grouped ("A form style with grouped rows", macOS 13+).
- `navigationSplitViewColumnWidth(_:)`: https://developer.apple.com/documentation/swiftui/view/navigationsplitviewcolumnwidth(_:) (macOS 13+).
- `SearchFieldPlacement.sidebar`: https://developer.apple.com/documentation/swiftui/searchfieldplacement/sidebar (macOS 12+).
- `toolbar(removing:)` và `ToolbarDefaultItemKind.sidebarToggle`: https://developer.apple.com/documentation/swiftui/view/toolbar(removing:), https://developer.apple.com/documentation/swiftui/toolbardefaultitemkind/sidebartoggle (macOS 14+, "The sidebar toggle toolbar item a NavigationSplitView adds by default").
- Tài liệu Apple không công bố các số 704, 20, 12, 37,5 hay số nào khác trong file này.
