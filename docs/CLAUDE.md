---
paths:
  - "docs/**"
  - "README.md"
  - "CONTRIBUTING.md"
  - ".claude/**"
---
# Viết tài liệu

Trang này là luật viết cho tài liệu của repo (`docs/`, README, CONTRIBUTING, `.claude/`), dành cho agent và người góp mã. Hai luật áp cho mọi thay đổi nằm ở [`CLAUDE.md`](../CLAUDE.md) gốc, mục "Viết tài liệu". Văn bản trong `.claude/` viết bằng tiếng Anh, nên luật về văn tiếng Việt không áp cho chúng.

- **Mỗi trang viết cho một người đọc.** Người đọc là người dùng Lynk Key, người góp mã, người bảo trì hoặc agent. Trang mở đầu bằng một, hai câu nói trang là gì và ai đọc. Lớp ngoài (`README.md`, [`Overview.md`](Overview.md), mục lục của [`Decisions.md`](Decisions.md)) viết cho người dùng và người mới tới; chi tiết cho người phát triển nằm trong `docs/internal/`.
- **Giọng của dự án.** Viết như dự án tự nói ("Lynk Key thay chữ tại chỗ…") hoặc thành câu luật trung tính. Không kể quá trình làm ra tài liệu (phiên, agent, ai chạy lệnh). Phép đo ghi điều kiện và kết quả ("Đo ngày 23/11/2026, máy M1 Pro, Chrome 158: đúng 3/3"). Ai quyết và quyết ngày nào chỉ ghi ở commit message.
- **Mỗi mục trong `Decisions.md` là luật cộng một, hai câu lý do.** Mục gồm luật, hệ quả đã chấp nhận nếu có, **Vì sao** và **Xem thêm**. Số đo và phương án đã so nằm ở tài liệu nghiên cứu.
- **Chỉ ghi điều mã không tự nói.** Quyết định, cấu trúc, cách dùng và kết luận nghiên cứu vào tài liệu; giá trị hằng số và các bước trong một hàm nằm trong mã. Tài liệu dẫn tên kiểu, hàm, script, không dẫn số dòng.
- **Ghi hiện trạng, ghi đè được.** Mọi tài liệu chỉ giữ điều đang đúng; kết luận đổi thì sửa thẳng chỗ cũ, số đo mới thay số đo cũ, điều hết đúng thì xoá. Không viết "trước đây", "bản cũ", không giữ mục lịch sử hay file chỉ thêm, không chép bản cũ sang file khác; người cần bản cũ đọc `git log -p`. Lỗi chập chờn chưa gặp lại ghi "chưa tái hiện sau N lượt". Tài liệu nghiên cứu có mục "Hiện trạng" ở đầu, ghi ngày.
- **Thứ tự theo người đọc.** Mở đầu bằng mục đích và kết luận; kết quả nằm cạnh câu hỏi nó trả lời.
- **Câu đủ ý** (D44 (Văn xuôi tiếng Việt)). Tài liệu viết bằng câu tiếng Việt tự nhiên, đủ chủ ngữ và vị ngữ; gạch đầu dòng là câu đủ ý, không phải cụm danh từ cộc lốc. Viết lại thì giữ nguyên sự kiện, số đo và thuật ngữ trong `Glossary.md`.
- **Văn tiếng Việt, không văn dịch** (D44). Các lỗi luôn sửa:
  1. Không có dấu phẩy trước "và", "hoặc", "hay" ở cuối chuỗi liệt kê.
  2. Hai vế chung chủ ngữ thì không đặt dấu phẩy trước "và"; hai vế có chủ ngữ riêng thì tách thành hai câu.
  3. Không viết "được/bị … bởi X"; viết chủ động.
  4. Tiêu đề chỉ viết hoa chữ đầu và tên riêng.
  5. Bỏ "được", "việc", "sự", "tiến hành", "thực hiện" thừa.
  Các lối khác và ví dụ trước/sau ở [`VietnameseProse.md`](internal/research/VietnameseProse.md).
- **Tên tài liệu** viết PascalCase (`docs/internal/UIChecks.md`); file chuẩn (`README.md`, `CLAUDE.md`, `CONTRIBUTING.md`) viết hoa toàn bộ. Đổi tên file thì sửa mọi chỗ dẫn trong cùng commit.
- **Viết cho GitHub.** File trong repo dẫn bằng liên kết bấm được; chú thích cuối trang dùng URL đầy đủ; thoát `|` trong bảng.

## `Progress.md` và số đo

- **`Progress.md` vừa một màn hình** (khoảng 400 từ): mốc đang làm, việc tiếp theo và việc mở, mỗi việc một dòng kèm chỗ chứa chi tiết.
- **Số đo nằm cạnh câu mà nó làm chứng**, trong tài liệu tra cứu hay nghiên cứu của vùng đó: ngày, máy, điều kiện, kết quả, commit. Lượt đo mới thay lượt cũ. Số đo không làm chứng cho câu nào trong tài liệu chỉ nằm ở commit message, cùng quyết định, thay đổi `.claude/` hay luật.
