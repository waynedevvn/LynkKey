# Tổng quan

Trang này cho người mới tới Lynk Key: Lynk Key là gì, đang ở đâu, tiếp theo là gì và các quyết định chính. Mỗi mục dẫn tới tài liệu có chi tiết.

## Lynk Key là gì

Lynk Key là bộ gõ tiếng Việt miễn phí, mã nguồn mở (GPLv3), chỉ dành cho macOS. Lynk Key cài vào macOS như một bàn phím và thay chữ tại chỗ qua InputMethodKit, không giả lập phím Backspace. Engine viết từ đầu bằng Swift.

## Đang ở đâu

- Bản beta mới nhất là `v0.1.0-beta.6`, ra ngày 21/12/2026 trên GitHub Releases; bản đầu tiên `v0.1.0-beta.1` ra ngày 28/11/2026. Từ `v0.1.0-beta.4`, bản beta ký bằng Developer ID và đã notarize; các bản trước ký bằng Personal Team và chưa notarize.
- Trang [lynkkey.codefastlabs.com](https://lynkkey.codefastlabs.com) cho tải DMG và phát bản cập nhật cho Sparkle. Lệnh cài bằng Homebrew là `brew install --cask codefastlabs/tap/lynkkey`.
- Các mốc M0 tới M8 đã xong, gồm engine, bộ gõ, app Cài đặt, onboarding, cài và gỡ, hiệu năng dưới tải, phát hành bản beta và trang web. Việc chuyển sang Developer ID cũng đã xong. Giao diện có tiếng Việt và tiếng Anh.
- Lynk Key đã kiểm trên macOS 27 với máy Apple silicon và macOS 15 với máy Intel.

## Tiếp theo

- M11 (Gõ đúng sau beta) bắt đầu ngày 01/12/2026. Mốc này sửa các lỗi gõ sai đã đo và đóng các việc mở còn lại về độ đúng khi gõ.
- M12 (Chuẩn bị bản chính thức) làm sau M11: dựng quy trình sửa gấp từ một nhánh và thử Lynk Key trên macOS 14 và macOS 26. Bản chính thức cần xong M11 và M12.
- M9 (Đa ngôn ngữ) làm nốt phần tiếng Anh sau M12. M10 (Học cách gõ) thêm phần học gõ trong app và trang so sánh các bộ gõ, sau bản chính thức. Lynk Key đo nốt các ứng dụng còn lại khi người thử báo lỗi.
- Google Docs còn gõ sai khi thay tại chỗ vì trang báo sai vị trí con trỏ. Đây là giới hạn đã biết.

## Quyết định chính

- [N1](Decisions.md#n1-không-làm-lại-việc-hệ-thống-đã-có): việc macOS đã làm thì Lynk Key không làm lại.
- [N2](Decisions.md#n2-bộ-gõ-không-có-quyền-mạng): bộ gõ không có quyền mạng.
- [N4](Decisions.md#n4-không-tự-đổi-cài-đặt-hệ-thống): Lynk Key chỉ đổi cài đặt hệ thống khi người dùng bấm nút làm việc đó.
- [N5](Decisions.md#n5-chỉ-hứa-điều-đã-kiểm-chứng): Lynk Key chỉ hứa điều đã kiểm chứng.
- [D1](Decisions.md#d1-nền-tảng): Lynk Key nhắm tới macOS 14 trở lên, là binary universal và chỉ hứa phiên bản macOS đã kiểm.
- [D2](Decisions.md#d2-chuyển-việtanh): Lynk Key gõ tiếng Việt. Chế độ tiếng Anh, tắt sẵn, cho phím đi thẳng và có phần viết cùng AI.
- [D3](Decisions.md#d3-không-macro-chỉ-unicode-dựng-sẵn): Lynk Key không có macro hay bảng mã cũ.
- [D4](Decisions.md#d4-từ-nước-ngoài): từ không phải tiếng Việt trở lại đúng các phím đã gõ, không cần từ điển.
- [D6](Decisions.md#d6-phát-hành): Lynk Key phát hành DMG trên GitHub và cask Homebrew, không lên App Store.
- [D7](Decisions.md#d7-cập-nhật-và-loại-bản-dựng): Sparkle cập nhật qua kênh Beta và kênh Chính thức.
- [D8](Decisions.md#d8-không-telemetry): Lynk Key không tự gửi gì đi.
- [D46](Decisions.md#d46-viết-cùng-ai): khi người dùng bật và bấm phím tắt, Lynk Key gửi đoạn đang viết cho công cụ AI họ chọn để sửa hay dịch.
- [D13](Decisions.md#d13-gạch-chân-là-đường-lui-cuối-cùng): Lynk Key thay chữ tại chỗ. Gạch chân chỉ có ở app mà người dùng tự bật.
- [D15](Decisions.md#d15-cài-đặt-mặc-định): mặc định là Telex và đặt dấu kiểu mới.
- [D30](Decisions.md#d30-kiểm-tra-chính-tả): từ đã sai chính tả thì Lynk Key ngừng biến đổi.
- [D39](Decisions.md#d39-ủng-hộ-dự-án): Lynk Key nhận ủng hộ tự nguyện và vẫn hoàn toàn miễn phí.

Danh sách đầy đủ nằm ở [mục lục của `Decisions.md`](Decisions.md#mục-lục).

## Đọc thêm

- [README](../README.md) giới thiệu Lynk Key và cách cài.
- [CONTRIBUTING](../CONTRIBUTING.md) ghi cách build và chạy test.
- [`Decisions.md`](Decisions.md) là sổ quyết định, nguồn chuẩn cho mọi quy tắc.
- [`internal/`](README.md#tài-liệu-làm-việc--docsinternal) là tài liệu cho người phát triển Lynk Key (người góp mã, người bảo trì và agent làm việc trên repo): tra cứu và nghiên cứu. Theo dõi dự án không cần đọc thư mục này.
