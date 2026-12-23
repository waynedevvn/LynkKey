---
paths:
  - "Apps/LynkKey/**"
---
# Giao diện

Trang này là luật cho agent và người góp mã khi đổi giao diện của app chủ (`Apps/LynkKey`) và luật chung cho mọi giao diện. Luật riêng của canvas (`docs/canvas/`) và trang web (`site/`) nằm ở [`docs/canvas/CLAUDE.md`](../../docs/canvas/CLAUDE.md).

- Canvas trước, mã sau. Sửa artboard trên canvas, cho người bảo trì xem và duyệt, rồi mới giao sửa mã; mã xong thì đối chiếu lại với artboard. Không sửa giao diện mà artboard chưa có. Cách lưu, chụp và vẽ artboard ở `docs/canvas/CLAUDE.md`.
- Giao diện không ghi lời hứa chưa kiểm chứng (N5 (Chỉ hứa điều đã kiểm chứng)). Chưa có kết quả đo thì để ô trống dạng `[Kết quả đo khi máy đang bận]`.
- Trước khi cho người bảo trì xem bản build giao diện, chạy `scripts/selftest/settings-window/run.sh` trên cửa sổ thật theo [`docs/internal/UIChecks.md`](../../docs/internal/UIChecks.md), tự xem ảnh.

## App chủ

- Nội dung theo [`docs/internal/UI.md`](../../docs/internal/UI.md) và artboard. Bố cục, khoảng cách và điều khiển theo System Settings với tham số mặc định (D9 (Giao diện); số đo ở [`SystemSettingsReference.md`](../../docs/internal/research/SystemSettingsReference.md)). Màu và nhận diện theo D25 (Nhận diện) và [`docs/internal/Brand.md`](../../docs/internal/Brand.md).
- Chuỗi giao diện theo D41 (Ngôn ngữ giao diện), thuật ngữ ở [`docs/internal/Glossary.md`](../../docs/internal/Glossary.md); đổi chuỗi thì chạy `scripts/check-l10n/check.sh`.
- Giao diện tối, VoiceOver và phím Tab có yêu cầu và cách kiểm ở `UI.md` và `UIChecks.md`.
