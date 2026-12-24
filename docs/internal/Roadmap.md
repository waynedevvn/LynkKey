# Lộ trình

Tài liệu này cho người phát triển Lynk Key khi cần biết mốc nào đã xong, mốc nào tới và điều kiện xong của từng mốc. Nó liệt kê các mốc từ khung dự án tới bản phát hành, tiêu chí xong của từng mốc và những việc tồn đọng chưa gắn mốc. Trạng thái của mốc đang làm và các bước còn lại nằm ở [`docs/internal/Progress.md`](Progress.md).

## Tiêu chí đóng mốc

Mỗi việc chỉ thuộc một mốc. Một mốc đóng khi đủ các điều kiện sau:
- Mọi test đều xanh.
- Mốc đã qua lượt tự rà soát với [`docs/Decisions.md`](../Decisions.md).
- Kiểm toán của mốc ĐẠT.
- Mục của mốc trong file này thành một dòng của bảng "Mốc đã đóng" ghi điều mốc đã làm được; câu hỏi còn mở chuyển sang mốc sau hay mục việc chưa gắn mốc.
- `docs/internal/Progress.md` không còn dòng nào của mốc.

## Mốc đã đóng

| Mốc | Đã làm được |
|---|---|
| M0 Khung dự án | Repo và `project.yml` với hai target app, hai package, build universal. |
| M1 Engine | `VietEngine` cho Telex, VNI và Telex đơn giản, kèm bộ test và số đo cho mỗi phím. |
| M2 Bộ gõ tối thiểu | Bộ gõ IMK thay chữ tại chỗ, với cách lấy vị trí thay chữ đã chốt. |
| M3 Độ tin cậy | Reset khi lệch ngữ cảnh, phòng thủ IMK, gạch chân theo danh sách tương thích, quy tắc theo ứng dụng và ma trận tương thích. |
| M4 App Cài đặt | Cửa sổ Cài đặt theo `docs/internal/UI.md` và cài đặt dùng chung qua App Group. |
| M5 Onboarding, cài, gỡ | Onboarding, phát hiện bộ gõ cũ, cài và gỡ bộ gõ. |
| M6 Hiệu năng dưới tải | Lynk Key gõ đúng khi app bận và khi cả máy dưới tải (`scripts/selftest/load/heavy.sh`, ngưỡng D42), có đối chứng với Telex của Apple. |
| M7 Phát hành | Beta đầu tiên tới người dùng qua DMG, Sparkle và Homebrew. |
| Chuyển sang Developer ID | Bản phát hành ký Developer ID và notarize, nên Gatekeeper không chặn lần mở đầu (D6). |

Phần nền của M9 (Đa ngôn ngữ) cũng đã xong: giao diện có tiếng Việt và tiếng Anh.

## Thứ tự các mốc còn lại

Các mốc còn lại làm theo thứ tự M11, M12, M9 rồi M10; số mốc giữ nguyên. Bản chính thức chỉ cần xong M11 và M12, vì giao diện tiếng Anh đã có và M9 chỉ làm nốt phần còn lại. M10 thêm tính năng mới nên làm sau bản chính thức. M13 làm song song và không chặn mốc nào.

## M11 — Gõ đúng sau beta

Mục đích của M11 là đóng các lỗi gõ sai đã đo và các việc mở về độ đúng khi gõ còn lại sau M7 và M8. Mốc mở ngày 01/12/2026.

- Trình soạn thảo Cursor còn ca "đeeuf" chưa rõ cơ chế và ca thế hoà ở đầu văn bản ([`docs/internal/research/MonacoInput.md`](research/MonacoInput.md) mục 6.7).
- Số ca khác theo lớp của bộ test ngoài ([`docs/internal/research/external-test-inputs/README.md`](research/external-test-inputs/README.md) mục 1) chỉ có bằng chứng trên máy đã xếp lớp, và máy M1 Pro không còn bằng chứng đó. Lynk Key cần lấy lại file lớp hoặc xếp lớp lại, rồi đưa vào repo một file lớp không chứa đáp án của nguồn ngoài, để `compare.sh --set` dựng lại được số.
- M11 xong khi đủ tiêu chí đóng mốc chung ở đầu file này cùng ba điều sau. Mỗi việc trên hoặc đã sửa và đo lại trên app thật, hoặc ghi "chưa rõ" kèm các giả thuyết đã loại, hoặc đã đo ranh giới và rõ cơ chế để xếp mức 3 theo D13 ý "Mức của lỗi gõ". Lỗi mức 3 không chặn mốc. `heavy.sh` đạt D42 trên bản cuối của mốc. Danh sách tương thích, trang web và canvas khớp `docs/internal/Compatibility.md`.

## M12 — Chuẩn bị bản chính thức

Mục đích của M12 là đủ điều kiện để phát bản chính thức đầu tiên. Ký Developer ID và notarize đã xong (mục "Mốc đã đóng"). Phát bản chính thức là quyết định riêng của người bảo trì, không thuộc mốc này.

- Lynk Key cần một quy trình sửa gấp bản chính thức từ một nhánh khi `main` đã có việc dở. Trong quy trình đó, `check-release-gate.sh` nhận nhánh phát hành, còn script phát hành từ chối số build đã phát.
- Lynk Key cần một lượt cài, bật và gõ thử trên macOS 14 và macOS 26, cài mới từ DMG ký Developer ID mang quarantine. Theo D1 (Nền tảng), tới lúc đó Lynk Key chỉ nói đã kiểm trên macOS 27 với máy Apple silicon và macOS 15 với máy Intel. Lượt này trả lời câu hỏi mở "Hộp thoại và đăng xuất khi bật bộ gõ" (`docs/Decisions.md`) trên cả macOS 14, 26 và 27.
- Gỡ cài đặt chưa xoá bộ đệm nguồn đầu vào của các app, và hậu quả của phần bộ đệm còn lại chưa đo. Lượt cài thử trên macOS 14 và 26 đo luôn phần này ([`docs/internal/research/InputMethodInstall.md`](research/InputMethodInstall.md) mục 10.7).
- Các nhánh lỗi của việc thay bộ gõ cần một lượt chạy thử bằng script, vì chưa lượt nào chạy qua chúng.
- Bước quảng bá phải viết lại mục appcast của beta cuối thành mục chính thức, để Sparkle, trang tải về và cask cùng đưa `lynkkey-X.Y.Z.dmg` với ghi chú và ngày của bản chính thức. Hiện mục đó giữ URL, ghi chú và ngày của beta. Kế hoạch và các quyết định chờ chốt nằm ở [`docs/internal/research/StablePromotion.md`](research/StablePromotion.md).
- Cần kiểm `generate_appcast` có ghi `sparkle:minimumSystemVersion` không và thêm nếu thiếu. Việc này phải xong trước lần nâng bản macOS tối thiểu.
- M12 xong khi đủ tiêu chí đóng mốc chung ở đầu file này cùng ba điều sau. Mỗi việc trên đã làm xong hoặc đã đo. Quy trình sửa gấp đã chạy thử một lần từ một nhánh tới bước dựng bản nháp, không công bố. Phần macOS 14, 26 và 27 của câu hỏi mở trên đã có câu trả lời bằng số đo, ghi vào `docs/Decisions.md` và `docs/internal/research/InputMethodInstall.md`.

## M9 — Đa ngôn ngữ (phần còn lại)

Mục đích của M9 là để người Việt có thể dùng Lynk Key rộng rãi và để người nước ngoài học tiếng Việt cũng muốn dùng nó. Quy tắc ngôn ngữ, khoá chuỗi, tên nguồn và cách đặt ngôn ngữ riêng cho Lynk Key theo D41 (Ngôn ngữ giao diện). Một ngôn ngữ khác chỉ được thêm khi có người nói thạo ngôn ngữ đó duyệt.

- Câu hỏi mở "Bộ gõ trong mục ngôn ngữ riêng từng ứng dụng" (`docs/Decisions.md`) cần trả lời bằng phép đo: bộ gõ có đặt được ngôn ngữ riêng hay không.
- Mục "Open Lynk Key Settings…" của hệ thống, mục cuối của menu nhập liệu, chỉ có khi bộ gõ khai báo được trang cài đặt riêng. Phần này cần một lượt nghiên cứu riêng trước khi làm.
- Canvas cần bản tiếng Anh cho các màn chính.
- Tên các nguồn tiếng Việt khác trong ghi chú của D14 cần artboard. Artboard này vẽ cùng lượt với canvas tiếng Anh.
- Bộ kiểm cửa sổ thật (`scripts/selftest/settings-window/run.sh`) cần chạy theo từng ngôn ngữ, vì độ dài chữ làm đổi bố cục. Hiện nay mọi lần mở đều ép tiếng Việt (`-AppleLanguages (vi)`).
- M9 xong khi một máy để tiếng Anh hẳn thấy toàn bộ app, bộ gõ, onboarding và hộp thoại bằng tiếng Anh, `run.sh` đạt ở cả hai ngôn ngữ và kiểm toán ĐẠT.

## M10 — Học cách gõ

Mục đích của M10 là để người dùng biết và học được cách gõ, đồng thời biết các bộ gõ khác nhau thế nào về cách gõ.

- Phần trong app gồm các việc sau:
  - Một ô gõ thử giải thích từng bước, ví dụ `vieetj` → vi → viê → việt và phím nào làm gì.
  - Một bảng tra cho Telex, Telex đơn giản và VNI.
  - Phần này theo D9 (Giao diện), tức là gọn như System Settings.
  - Phần này không lưu gì về chữ đã gõ (D8 (Không telemetry)).
- Phần trên trang web là trang "Lynk Key khác các bộ gõ khác thế nào":
  - Trang chỉ ghi những khác biệt đã đo được (N5).
  - Nguồn là [`docs/internal/research/CompetitorComparison.md`](research/CompetitorComparison.md), [`docs/internal/research/OpenKeyNotes.md`](research/OpenKeyNotes.md) và bộ dữ liệu kiểm thử (đặt dấu kiểu mới hay kiểu cũ, đặt dấu tự do, khôi phục từ nước ngoài, uơ và ươ…).
  - Trang dẫn tới mục "Đã biết nhưng không làm" của `docs/Decisions.md`.
- Nội dung có bản tiếng Việt và tiếng Anh nếu M9 đã xong.
- M10 xong khi nội dung trên canvas đã duyệt, mọi ví dụ trong phần học có test engine tương ứng và kiểm toán ĐẠT.

## M13 — Bản Windows

Mục đích của M13 là đưa Lynk Key lên Windows với cùng lõi của bản macOS (D1). Mốc làm song song với các mốc trên và gồm bốn bước:

1. Lõi chung build và đạt test trên Windows, bản macOS giữ nguyên hành vi.
2. Bộ gõ Windows trên Text Services Framework gõ được Telex và VNI, chuyển Việt/Anh và đọc cài đặt từ app của Lynk Key.
3. Viết và dịch cùng AI (D46, D47) chạy trên Windows, kể cả kiểm chính tả và cất khoá bằng API của Windows.
4. Nút cạnh chữ bôi đen, gợi ý khi chat (D48) và dịch ảnh chạy trên Windows.

Bước 1 và 2 đã có. Bước 3 còn thiếu kiểm chính tả bằng API của Windows và danh sách từ của tôi. Gợi ý từ tiếp theo và gợi ý khi chat đã có mã, chưa thử với app chat thật. Bước 4 đã có mã cho nút cạnh chữ bôi đen và dịch ảnh. Bản Windows cũng chưa có tự cập nhật, báo lỗi và bản cho app 32-bit hay máy ARM. Bảng AI chưa nhận ra ô chỉ đọc: chữ đã sửa không vào được ô đó và người dùng phải bấm Sao chép.

Trước khi phát hành còn cần gõ thử trên máy Windows thật, duyệt giao diện và chứng chỉ ký mã; bản không ký bị SmartScreen cảnh báo. M13 xong khi đủ tiêu chí đóng mốc chung và bộ cài đã cài, bật và gõ đúng trên một máy Windows.

## Sau bản chính thức

Các việc dưới đây làm sau khi đã phát bản chính thức đầu tiên:
- Lynk Key sẽ có phát hành theo đợt (D7) và quay về bản trước (D19 (Quay về bản trước)).
- `test-all.sh` sẽ có phép đếm cấp phát (`malloc_logger`).

## Tồn đọng chưa gắn mốc

- Lỗi gõ mức 3 của D13 (Mức của lỗi gõ) chỉ gặp ở điều kiện dựng ra và không chặn mốc nào. Danh sách, ranh giới đã đo và cơ chế nằm ở [`docs/internal/Compatibility.md`](Compatibility.md) mục 6.11.
- Cần nghiên cứu cách để Lynk Key thay tại chỗ đúng trong terminal dựng bằng xterm.js (VS Code, Cursor, app Claude). Cơ chế của lỗi đã rõ, nhưng chưa có hướng nào vừa sửa được vừa không chạm một quyết định đã chốt ([`TerminalAndUnderline.md`](research/TerminalAndUnderline.md) mục 2.1). Trong lúc chờ, Lynk Key giữ D43 (Ô bỏ qua vùng thay chữ).
- Làm phần ghi nhận người ủng hộ theo D39 (Ủng hộ dự án): file danh sách tên trong repo, mục "Người ủng hộ" ở trang Cập nhật & hỗ trợ (`docs/internal/UI.md`) và dòng cảm ơn trong ghi chú phát hành (thêm vào `docs/internal/Releasing.md` khi làm). Phần trên trang web thuộc M8 (`docs/internal/Website.md`, mục Góp sức).
- Phần ma trận tương thích còn lại ([`docs/internal/Compatibility.md`](Compatibility.md), mục 7: các app chưa đo, bài click hay bấm mũi tên rồi gõ tiếp và tự sửa chính tả của macOS). Người thử báo lỗi thay vì đo trước.
- Lynk Key cần kiểm tra bản mới cả khi LynkKey.app không mở (D7, ý "Khi nào kiểm tra"). Hiện app chỉ kiểm tra lúc mở Lynk Key.
