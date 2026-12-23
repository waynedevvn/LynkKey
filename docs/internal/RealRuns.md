---
paths:
  - "scripts/selftest/**"
  - "scripts/research/**"
  - "scripts/dev/**"
  - "scripts/design/**"
  - "scripts/release/**"
  - "build/**"
---
# Chạy thật, đo và chẩn đoán

Trang này là quy trình cho agent và người góp mã khi chạy thật (script, app, bộ gõ đã cài), khi đo và khi chẩn đoán lỗi. Ai được chạy lần chạy chiếm màn hình ghi ở [`CLAUDE.md`](../../CLAUDE.md) gốc, mục "Điều phối". Luật đo độ đúng khi gõ nằm ở [`scripts/CLAUDE.md`](../../scripts/CLAUDE.md).

## Trước lần chạy

- Build và kiểm offline xong trước. Máy bận thì vẫn chạy và ghi điều kiện cạnh số đo.
- Ghi bản đang đo bằng `scripts/dev/lynkkey-version.sh`; commit của bản đã cài phải chứa thay đổi đang kiểm.
- Ghi cách gõ trước và sau mỗi lượt (`typing_method`, `typing_method_mtime` trong `scripts/selftest/typing/typing-common.sh`); kết quả tách theo cách gõ.
- `caffeinate -d -i` chạy nền suốt việc. Máy khoá thì dừng và nhờ người bảo trì mở.
- Script không mở cửa sổ ở chỗ người đang dùng máy không thấy.

## Dọn sau mỗi lần chạy

Kể cả khi dừng giữa chừng: thoát app bình thường (không Force Quit), đóng tab và server localhost, trả clipboard, xoá file tạm không phải bằng chứng, rồi báo đã dọn gì.

- App lượt chạy mở thì thoát; app đã chạy sẵn thì giữ chạy, chỉ đóng cửa sổ hay tab lượt chạy mở; app đang ở trước lúc bắt đầu thì đưa lại lên trước. `scripts/selftest/typing/run.sh` tự làm việc này (`typing/app-state.sh`). Lần chạy không qua script đó thì ghi danh sách app đang chạy trước khi bắt đầu và dọn theo danh sách đó.
- Bằng chứng (log, chữ đọc lại, ảnh chụp trong `build/`) giữ lại; chỉ xoá khi người bảo trì yêu cầu. Báo cáo nêu đường dẫn thư mục bằng chứng.
- Khoá `defaults` có chữ `LynkKey` trả về giá trị đã ghi trước lần chạy; `LynkKeyPerfLog` có sẵn từ trước là của người bảo trì.
- Đổi bản cài chỉ bằng `scripts/dev/install-app.sh`. Lượt chạy đã cài bản Debug thì cài lại bản Release đã ghi trước lượt chạy (`--ref <commit>`). Cuối phiên báo bản đang cài và commit của nó. Không xoá worktree `.claude/worktrees/release`.

## Nhánh thử

Khi tầng test là gõ thật, bản sửa commit trên nhánh thử (`git switch -c try/<tên>`), cài bằng `scripts/dev/install-app.sh --ref try/<tên>` và gõ thật. Đạt thì đưa `main` tới commit đó bằng fast-forward; sai thì sửa tiếp trên nhánh thử, `main` không nhận bản hỏng rồi revert.

## Tính offline trước

- Câu hỏi trả lời được bằng test đơn vị hay số đã có thì không chạy app thật. Kiểm từ rẻ tới đắt: kiểm tĩnh, test đơn vị, rồi một lần chạy thật gộp mọi ô cần đo.
- Test đơn vị kiểm logic của Lynk Key từ trạng thái của Lynk Key; đồ giả chỉ ghi lời gọi và trả lời ngay. Không dựng mô hình bên trong của app (bộ đệm trình duyệt, độ trễ của trang): mô hình lệch khi app đổi bản mà không test nào báo. Hành vi của app đọc từ mã nguồn và tài liệu của app, rồi đo trên app thật.
- Lỗi chỉ lộ ra khi chạy thật mà test đơn vị bắt được thì thêm test đó trong lượt sửa.
- Khẳng định về hiệu năng phải có số đo (os_signpost, Instruments, test hiệu năng).

## Bản thử không phải kết luận

Bản thử (bundle đổi ID, app thử) phải tái hiện một hành vi đã biết của Lynk Key trước khi tin kết quả; quan sát trên bản thử ghi riêng một mục có nhãn. Đọc trạng thái ở chỗ người dùng nhìn thấy, không chỉ qua TIS.

## Tái hiện trên mã mới nhất

- Lỗi lấy từ tài liệu hay lượt đo cũ thì chạy lại ô đó với mã và app hiện tại trước khi sửa; test đơn vị tái hiện được thì thay cho lần chạy lại.
- Chạy lại không gặp thì ghi "chưa tái hiện sau N lượt". Lỗi gặp 1 lần trong k lượt cần khoảng 3k lượt sạch mới nói được là đã hết (độ tin 95%).
- Lỗi hiếm chưa tái hiện vẫn sửa được khi: cơ chế đã đọc ra từ mã nguồn hay tài liệu của app, có test đơn vị dựng đúng trạng thái đó, và bản Debug ghi một trường log khi đường sửa chạy.

## Bằng chứng

- Kết luận về một lần chạy dựa trên đầu ra còn đọc được. Log rỗng hay đọc lại hỏng thì ghi "không đo được" kèm lý do.
- Câu phủ định ("không có lỗi") cần đếm trên toàn bộ đầu ra (`grep -c` cả file), không trên đầu ra đã cắt.
- Dòng `==> ok` không thay cho việc đọc khối `--- tóm tắt`.
- Chỉ ghi là lỗi hay giới hạn những gì đã thấy ở app thật.

## Chẩn đoán

Nêu hai, ba giả thuyết và mỗi giả thuyết dự đoán gì cho từng quan sát; bước tiếp là bước rẻ nhất loại được một giả thuyết, bắt đầu từ mã nguồn và tài liệu của app. Chạy thẳng ô phân biệt được các giả thuyết, kèm đối chứng, thay vì cả ma trận. Chạy lại một bước đã hỏng chỉ khi đã đổi thứ giúp phân biệt giả thuyết (bản sửa, log, điều kiện đối chứng). Lỗi chập chờn cần ít nhất ba lượt có đối chứng; không đổ cho người đang dùng máy.

## Gốc trước, sửa sau

Không sửa một lỗi khi chưa biết cơ chế gốc: ở lỗi gõ là app đưa cho bộ gõ chữ gì, theo hệ vị trí nào, đổi khi nào và vì sao. Dấu hiệu đang vá ngọn là bản sửa thứ hai cho cùng một luồng vẫn còn ca sai, hoặc bản sửa chỉ khớp đúng các trường log vừa thấy. Khi đó dừng sửa và tìm gốc; gốc chạm tới một quyết định thì xem lại quyết định đó.
