---
paths:
  - "docs/canvas/**"
---
# Canvas và trang web

Trang này là luật cho agent và người góp mã khi sửa canvas (`docs/canvas/`). Luật chung của giao diện, kể cả "canvas trước, mã sau", nằm ở [`Apps/LynkKey/CLAUDE.md`](../../Apps/LynkKey/CLAUDE.md).

## Canvas

- Ô số liệu trên artboard (phiên bản, ngày, dung lượng, số đo) là ô mẫu; trang lấy số thật lúc build, nên khác số ở các ô đó không tính là lệch.
- Người bảo trì duyệt artboard xong thì lưu các file canvas bằng công cụ Artifact (`read` với `paths`; ảnh upload mà artboard dùng thì `read` với `path` là id của ảnh, lưu vào `<thư mục>/_blob/`) rồi chạy `scripts/design/render-canvas.sh --input <thư mục đã lưu>` để cập nhật bản chụp trong `docs/canvas/`, cùng commit với thay đổi. Script chụp artboard dạng trang (`"expand": "fill"`) theo chiều cao thật của nội dung. Khi chiều cao đó khác khung trên canvas, script ghi chiều cao mới vào `canvas.json` của thư mục đã lưu; agent điều phối publish file đó lên canvas ngay trong lượt, trước khi commit.
- Artboard chỉ vẽ giao diện, không mang ghi chú. Điều cần giải thích (hành vi, nguồn chữ, số đo) ghi ở `docs/internal/UI.md`, nơi dẫn tới artboard; ghi chú nằm trong artboard sẽ bị chép nhầm vào giao diện thật. Artboard nguồn của một mục trang web vẽ trạng thái mặc định của mục đó. Mỗi trạng thái khác là một artboard riêng chỉ nhúng lại mục kèm tham số, không có chú thích hay phần trang giả; tên trạng thái nằm ở tiêu đề artboard trên canvas.
- Giao việc giao diện thì đưa file nguồn artboard (`docs/canvas/src/`); artboard thắng bản giao việc. Artboard cỡ cố định đo chiều cao từ bản dựng, đệm đáy 40 px như đệm đầu, không ước; artboard dạng trang thì script chụp tự đo. Canvas cắt mọi artboard cao quá 8.000 px. Trang web vì vậy vẽ mỗi mục thành một artboard, là nguồn duy nhất của mục đó. Khung điện thoại (390 px) nhúng chính artboard đó bằng `<dc-import>` thay vì vẽ lại, nên hai bản không lệch nhau. Trên canvas, trục dọc là các mục theo thứ tự trang, trục ngang là các giao diện của cùng một mục (bản mặc định rồi các trạng thái khác); mỗi biến thể của cả trang (máy tính, điện thoại) là một vùng riêng, các vùng tách xa nhau.
