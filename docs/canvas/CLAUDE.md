---
paths:
  - "site/**"
  - "docs/canvas/**"
---
# Canvas và trang web

Trang này là luật cho agent và người góp mã khi sửa canvas (`docs/canvas/`) hay trang web (`site/`). Luật chung của giao diện, kể cả "canvas trước, mã sau", nằm ở [`Apps/LynkKey/CLAUDE.md`](../../Apps/LynkKey/CLAUDE.md).

## Canvas

- Với trang web, "canvas trước, mã sau" áp cho mọi thay đổi chữ hay hình, kể cả sửa một chữ. Agent nhận việc sửa `site/src` mà không có artboard đã duyệt đi kèm thì dừng và báo. Trang web chỉ có artboard tiếng Việt; bản tiếng Anh theo [`docs/internal/Website.md`](../internal/Website.md), mục quy tắc chung.
- Ô số liệu trên artboard (phiên bản, ngày, dung lượng, số đo) là ô mẫu; trang lấy số thật lúc build, nên khác số ở các ô đó không tính là lệch.
- Đối chiếu trang với artboard bằng `pnpm screenshots --section <mã mục>` trong `site/` (1280 và 390 px, `/` và `/en`; ảnh ở `build/`, không commit). Tự xem ảnh cạnh artboard, rồi gửi người bảo trì cả hai trước khi commit.
- Người bảo trì duyệt artboard xong thì lưu các file canvas bằng công cụ Artifact (`read` với `paths`; ảnh upload mà artboard dùng thì `read` với `path` là id của ảnh, lưu vào `<thư mục>/_blob/`) rồi chạy `scripts/design/render-canvas.sh --input <thư mục đã lưu>` để cập nhật bản chụp trong `docs/canvas/`, cùng commit với thay đổi. Script chụp artboard dạng trang (`"expand": "fill"`) theo chiều cao thật của nội dung. Khi chiều cao đó khác khung trên canvas, script ghi chiều cao mới vào `canvas.json` của thư mục đã lưu; agent điều phối publish file đó lên canvas ngay trong lượt, trước khi commit.
- Artboard chỉ vẽ giao diện, không mang ghi chú. Điều cần giải thích (hành vi, nguồn chữ, số đo) ghi ở `docs/internal/UI.md` hay `docs/internal/Website.md`, nơi dẫn tới artboard; ghi chú nằm trong artboard sẽ bị chép nhầm vào giao diện thật. Artboard nguồn của một mục trang web vẽ trạng thái mặc định của mục đó. Mỗi trạng thái khác là một artboard riêng chỉ nhúng lại mục kèm tham số, không có chú thích hay phần trang giả; tên trạng thái nằm ở tiêu đề artboard trên canvas.
- Giao việc giao diện thì đưa file nguồn artboard (`docs/canvas/src/`); artboard thắng bản giao việc. Artboard cỡ cố định đo chiều cao từ bản dựng, đệm đáy 40 px như đệm đầu, không ước; artboard dạng trang thì script chụp tự đo. Canvas cắt mọi artboard cao quá 8.000 px. Trang web vì vậy vẽ mỗi mục thành một artboard, là nguồn duy nhất của mục đó. Khung điện thoại (390 px) nhúng chính artboard đó bằng `<dc-import>` thay vì vẽ lại, nên hai bản không lệch nhau. Trên canvas, trục dọc là các mục theo thứ tự trang, trục ngang là các giao diện của cùng một mục (bản mặc định rồi các trạng thái khác); mỗi biến thể của cả trang (máy tính, điện thoại) là một vùng riêng, các vùng tách xa nhau.

## Trang web

- Công nghệ, chỗ đặt (`site/`) và ngôn ngữ theo D45 (Trang web); cấu hình, cấu trúc thư mục, nguồn dữ liệu và cách kiểm ở [`WebsiteStack.md`](../internal/research/WebsiteStack.md). Nội dung theo [`docs/internal/Website.md`](../internal/Website.md) và artboard. Tên viết theo D24 (Tên và định danh).
- Ô số liệu và lời hứa chỉ lấy từ kết quả đã ghi ở `Website.md`, [`Compatibility.md`](../internal/Compatibility.md) và `docs/internal/research/` (N5 (Chỉ hứa điều đã kiểm chứng)); chưa có thì để ô trống dạng `[...]`. Trang so sánh chỉ ghi khác biệt đã đo, kèm nguồn theo [`docs/internal/Roadmap.md`](../internal/Roadmap.md) mục M10.
- Kiểm bằng build và Lighthouse chạy headless từ dòng lệnh (không chiếm màn hình); ngưỡng đạt theo `Roadmap.md`.
