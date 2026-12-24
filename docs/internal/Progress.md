# Tiến độ

Người phát triển Lynk Key đọc file này đầu tiên để biết dự án đang ở đâu: mốc đang làm, việc chờ quyết định, việc tiếp theo và việc mở. Các mốc ở [`Roadmap.md`](Roadmap.md).

## Trạng thái hiện tại

M7 (Phát hành) và M8 (Website) đóng ngày 01/12/2026; tóm tắt ở [`Roadmap.md`](Roadmap.md) mục "Mốc đã đóng". Bản đã phát hành mới nhất ghi ở [`Overview.md`](../Overview.md) mục "Đang ở đâu". M11 (Gõ đúng sau beta) đang làm từ 01/12/2026, theo [`Roadmap.md`](Roadmap.md) mục M11. Chuyển sang Developer ID đóng ngày 12/12/2026 ([`Releasing.md`](Releasing.md) mục "Chuyển sang Developer ID"). M12 (Chuẩn bị bản chính thức) là mốc tiếp theo sau M11.

## Việc tiếp theo

- M11: bốn lỗi ở nhịp người gõ đã sửa và đo đúng trên app thật: Safari `arrow-edit` khi trang bận, WebStorm khôi phục ở Enter lần đầu, Zed Return và Sublime Tab ([`Compatibility.md`](Compatibility.md) mục 5.1, 5.9, 5.13). Ở Chrome, Lynk Key giữ chữ sau phím tắt ⌘ tới bản sao ⌘ nhả; lỗi còn lại của Chrome đều là mức 3. Tiếp theo là đo việc mở 1 và 5 để sửa hay xếp mức. Thứ tự các mốc sau M11 nằm ở [`Roadmap.md`](Roadmap.md) mục "Thứ tự các mốc còn lại".
- Lỗi gõ xếp mức theo D13 ý "Mức của lỗi gõ": M11 giữ lỗi mức 1 và 2; lỗi mức 3 (Chrome ở 1 và 10 ms, Chrome khi trang treo) nằm ở [`Compatibility.md`](Compatibility.md) mục 6.11. Nhịp 1 và 10 ms là phép thử phím dồn, không phải tốc độ gõ thật (người gõ tiếng Việt đã đo có p10 là 77 ms, mục 4 cùng file), nên lỗi ở đó không là lý do gắn nhãn gạch chân.
- M13 (Bản Windows) chạy song song, đã có bộ gõ, app cài đặt, bảng AI, báo lỗi và gợi ý khi viết, dịch ảnh, tự cập nhật và bộ cài, và đã có bản beta đầu tiên; GitHub Actions cài và gõ thử khi được chạy bằng tay hoặc khi gộp pull request vào `main`. Tiếp theo là sửa lỗi người dùng báo và gạch chân ở thanh địa chỉ ([`Roadmap.md`](Roadmap.md) mục M13).

## Việc mở

API IMK giúp được từng việc: [`IMKCapabilities.md`](research/IMKCapabilities.md) mục 4.

1. M11: ở Zed, khi mọi phím sau Return được chèn nguyên rồi từ kết thúc bằng mũi tên, click hay phím tắt thì không có lần đọc nào, nên từ trước Return giữ nguyên chữ đang hiện (suy luận từ mã, chưa đo). WebStorm đã sửa theo D4 ý "Ô chọn rồi gõ" ([`Compatibility.md`](Compatibility.md) mục 5.9, 5.13). Cursor còn ca "đeeuf" chưa rõ cơ chế (không gặp lại trong 10 lượt trên 3.32.10) và thế hoà ở đầu văn bản; ca vùng thay còn chọn đã sửa ([`MonacoInput.md`](research/MonacoInput.md) mục 6.7).
2. M11: "goossens␣⌫⌫sx⌫␣" ra "gôsens". Sau phím gõ lại chữ vừa xoá (D20), "x" rồi ⌫ đặt mốc khôi phục về chữ đang hiện là "gôsens", theo D4 ý "Mốc khôi phục". Engine gõ thẳng "goossensx⌫␣" cũng ra "gôsens". Sửa lỗi này cần xem lại ý đó của D4 cho ⌫ trên một từ đang gõ lại.
3. M11: `DictionarySweepTests.englishEditSweep` chưa là cổng chặn: đường sửa tiếng Anh ra sai chỉ thấy khi đọc TSV. Cần `#expect` để mỗi đường sai phải là từ đã gõ hoặc nằm trong danh sách chấp nhận rõ trong test (gõ lại phím dấu k=2 theo hệ quả đã chấp nhận của D20), mất chữ hay đổi lớp thì đỏ; kiểm là đỏ trên mã `72877a2` (16 + 1 đường) và xanh trên HEAD.
4. M11: D13 coi gõ sai ở một app là lỗi phải sửa, nhưng D11 (Terminal hiện lại chữ đã xoá) vẫn ghi lỗi đó là hệ quả đã chấp nhận; ca này cần đo cách sửa ở app thật rồi sửa, hoặc ghi số đo cạnh hệ quả đó trong `Decisions.md`.
5. M11: lúc Lynk Key giữ chữ sau phím tắt, phím khác ký tự tới khi Lynk Key đang gọi vào app thì đi trước chữ đang giữ (suy luận từ mã, chưa đo; [`ChromeShortcutOrder.md`](research/ChromeShortcutOrder.md) mục 4). Cần đo để sửa hay xếp mức.
6. `scripts/selftest/settings-window/` và [`UIChecks.md`](UIChecks.md) còn đo cửa sổ có sidebar; cửa sổ ba thẻ (D9) cần phép kiểm mới hoặc bỏ phép kiểm này. Ảnh `Settings*` trong [`docs/canvas`](../canvas/README.md) cũng là của cửa sổ đó.

Việc mở của các mốc sau và việc chưa gắn mốc nằm ở [`Roadmap.md`](Roadmap.md). Google Docs thay tại chỗ sai là giới hạn đã biết ([`Compatibility.md`](Compatibility.md) mục 5.10). Lỗi gõ mức 3 của D13 nằm ở [`Compatibility.md`](Compatibility.md) mục 6.11.
