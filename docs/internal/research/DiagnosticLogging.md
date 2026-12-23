# Nhật ký chẩn đoán trên máy: os_log, OSLogStore, MetricKit và báo cáo crash

Trang này ghi những gì macOS cho một app đọc và ghi khi chẩn đoán lỗi ngay trên máy người dùng, không gửi gì đi (D8 (Không telemetry), N2 (Bộ gõ không có quyền mạng)). Trang trả lời bốn câu hỏi: dữ liệu riêng tư trong unified log lộ ra với ai, log giữ bao lâu, app chủ đọc được log của bộ gõ không và MetricKit cùng báo cáo crash có dùng được cho bộ gõ không. Người góp mã đọc trang này trước khi thêm dòng log, đổi mức riêng tư hay xây tính năng đọc log trong app chủ.

Trang ghi loại của mỗi điều như sau. "Đo" là điều đã chạy trên máy ghi ở mục Hiện trạng. "Tài liệu" là điều Apple ghi, kèm liên kết ở mục Nguồn. "Bên thứ ba" là điều nguồn ngoài Apple ghi, chưa kiểm lại. "Suy luận, cần kiểm chứng" là ý của trang này. Phần lớn phép đo dùng chương trình thử viết riêng. Mục 3 đo trên LynkKey.app, còn mục 4.2 đo trên tiến trình bộ gõ của Lynk Key. Phép đo không đổi cấu hình log của hệ thống và không dùng `sudo`.

## Hiện trạng (11/12/2026)

Mọi phép đo chạy trên máy M1 Pro, macOS 27.2.1 (26B131), SDK macOS 27.2, với tài khoản thuộc nhóm admin. Lệnh chạy không có `sudo`. Máy chưa cài hồ sơ cấu hình log nào.

| Câu hỏi | Trả lời ngắn | Loại | Mục |
|---|---|---|---|
| Giá trị `.private` hiện ra thế nào khi đọc bằng `log show` và `log stream`? | Hiện `<private>` ở mọi mức. Chuỗi động không ghi mức riêng tư cũng hiện `<private>`. Chuỗi hằng trong mã hiện nguyên. | Đo | 1.1 |
| `log stream --level debug` có hiện dòng debug và info ngay lúc ghi không? | Có, không cần đổi cấu hình. | Đo | 1.1 |
| Lộ được giá trị riêng tư mà không cần quyền admin không? | Không có đường nào Apple ghi là không cần admin. `log config` cần root. Hồ sơ `SystemLogging` phải cài qua System Settings. Cài hồ sơ có cần mật khẩu admin không thì chưa rõ. | Tài liệu; chưa rõ một phần | 1.2 |
| Dòng notice, error, fault giữ bao lâu? | Apple không ghi số ngày, chỉ ghi giữ tới khi kho vượt dung lượng. Trên máy đo, dòng mức default còn khoảng 21 giờ, dòng error và fault còn khoảng 11 ngày. | Tài liệu và đo | 2 |
| Dòng info có được ghi xuống đĩa khi có fault không? | Apple ghi là có. Trên máy đo, dòng info ghi ngay trước một error và một fault trong cùng tiến trình đã mất sau 13 phút. | Tài liệu nói khác quan sát | 2 |
| App chủ đọc được log của bộ gõ qua `OSLogStore` không? | Được, qua `OSLogStore.local()`, khi chạy dưới tài khoản admin. Bản Debug của LynkKey.app mở bằng LaunchServices, không có entitlement về log, đọc được dòng của bộ gõ. `.currentProcessIdentifier` chỉ trả dòng của chính tiến trình đọc. | Đo trên LynkKey.app; tài liệu | 3 |
| MetricKit có giao chẩn đoán hang, crash, CPU trên macOS không? | Có, từ macOS 12. Chạy được trong tiến trình bộ gõ (IMK, `LSBackgroundOnly`) không thì Apple không ghi. | Tài liệu; chưa rõ | 4.1 |
| Báo cáo crash của bộ gõ nằm ở đâu, app chủ đọc được không? | Crash của bộ gõ ghi thành `~/Library/Logs/DiagnosticReports/LynkKeyInputMethod-<ngày giờ>.ips`, quyền `600`, chủ là tài khoản người dùng, có bundle ID, số build và loại lỗi. Đường dẫn trong file thay tên tài khoản bằng `USER`. Tiến trình không sandbox chạy dưới tài khoản đó đọc được. | Đo | 4.2 |

## 1. Mức riêng tư của unified log

### 1.1 Đo: đọc lại một dòng có giá trị công khai và riêng tư

Chương trình thử ghi cùng một câu ở năm mức debug, info, notice, error và fault qua `Logger` với một subsystem riêng. Mỗi câu có ba giá trị: một chuỗi ghi `privacy: .public`, một chuỗi ghi `privacy: .private` và một chuỗi không ghi mức riêng tư. Lệnh đọc lại là `log show --last 5m --predicate 'subsystem == "…"'` (thêm `--info --debug` ở lần thứ hai) và hai `log stream` chạy nền, một lần có `--level debug` và một lần không.

Trong zsh, `log` là lệnh có sẵn của shell, nên lệnh đọc log phải gọi bằng đường dẫn đầy đủ `/usr/bin/log`.

- Giá trị `.private` hiện `<private>` ở cả năm mức, ở cả `log show` lẫn `log stream`.
- Giá trị `.public` hiện nguyên.
- Giá trị không ghi mức riêng tư có hai kết quả. Chuỗi dựng lúc chạy (ghép từ tham số dòng lệnh) hiện `<private>`. Chuỗi hằng viết sẵn trong mã hiện nguyên, kể cả khi chương trình ký với hardened runtime. Kết quả này khớp với os_log(3): hệ thống coi chuỗi động là riêng tư và tự thu chuỗi tĩnh.
- `log stream` không có `--level` chỉ hiện notice, error và fault. `log stream --level debug` hiện thêm debug và info ngay lúc ghi, không cần `log config` hay hồ sơ cấu hình.
- `log show` không có cờ chỉ hiện notice, error và fault. `log show --info --debug` hiện thêm info. Dòng debug không có trong kho nên không hiện.
- Với `privacy: .private(mask: .hash)`, cùng một giá trị cho cùng một chuỗi băm trong một tiến trình. Hai tiến trình ghi cùng giá trị cho hai chuỗi băm khác nhau. Vì vậy chuỗi băm chỉ dùng để nối các dòng trong một tiến trình, không dò ngược được bằng cách băm một danh sách bundle ID ở tiến trình khác.

Tài khoản đo thuộc nhóm admin. Với tài khoản thường, phép đo chưa chạy. Thư mục kho log `/private/var/db/diagnostics` thuộc `root:admin`, quyền `drwxr-x---`, nên tiến trình của tài khoản không thuộc nhóm admin không đọc thẳng được kho (đo quyền thư mục). Bên thứ ba ghi rằng từ macOS 10.12.4, `log` và Console chạy dưới tài khoản thường trả về rỗng mà không báo lỗi[^ecl-normal].

### 1.2 Tài liệu: muốn thấy giá trị riêng tư thì cần gì

- Apple ghi rằng mặc định hệ thống không che số nguyên, số thực và giá trị Boolean, nhưng che nội dung chuỗi động và đối tượng động phức tạp[^gen-log]. os_log(3) trên máy đo ghi thêm rằng hệ thống không thu các giá trị đó (dynamic strings "are private, and does not collect them automatically")[^man].
- **`log config` cần root.** Trang log(1) ghi lệnh `config` "Requires root access". Tài liệu Apple cũng ghi lệnh chạy "while logged in as root"[^custom]. Danh sách chế độ của `log config --mode` trong log(1) trên macOS 27.2.1 không còn `private_data`. Bên thứ ba ghi chế độ này bị bỏ từ macOS 10.15[^forum-private-data].
- **Hồ sơ cấu hình `SystemLogging`** (payload `com.apple.system.logging`) có khoá `Enable-Private-Data`. Đặt khoá này là true thì bật ghi dữ liệu riêng tư cho toàn hệ thống. Apple ghi payload cài được qua kênh thiết bị lẫn kênh người dùng trên macOS và cho phép cài tay[^systemlogging]. Từ macOS 11, công cụ `profiles` không cài được hồ sơ cấu hình nữa. Hồ sơ phải thêm trong System Settings (trang profiles(1) trên máy đo)[^man]. Kỹ sư hỗ trợ của Apple khuyên chỉ bật trên máy thử có thể xoá trắng, vì dữ liệu gắn nhãn riêng tư là có lý do[^dts-private].
- **Thư mục cấu hình** `/Library/Preferences/Logging/Subsystems/` nhận hồ sơ cho từng subsystem[^custom]. Đây là thư mục hệ thống, nên ghi vào cần quyền admin (suy luận, cần kiểm chứng).
- **`OSLogPreferences` trong `Info.plist`** của chính app có thể chỉnh mức của subsystem của app đó (os_log(5))[^man]. Nếu người ngoài sửa `Info.plist` của Lynk Key thì chữ ký của Lynk Key hỏng. Đây là suy luận. Cần kiểm chứng app có còn chạy không và khoá `Enable-Private-Data` có được nhận ở đây không.
- os_log(5) gọi `Enable-Private-Data` là bật "capturing of private arguments", tức thu lúc ghi. Vì vậy bật về sau không làm lộ các dòng đã ghi trước đó. Đây là suy luận từ cách Apple dùng chữ, cần kiểm chứng bằng một lần bật hồ sơ trên máy thử.

**Chưa rõ hai điều.** Điều thứ nhất là tài khoản thường có tự cài được hồ sơ `SystemLogging` qua System Settings không. Điều thứ hai là hồ sơ cài ở kênh người dùng có bật dữ liệu riêng tư cho toàn hệ thống không. Cách rẻ nhất để biết là thử trên một máy ảo có một tài khoản thường, vì lời khuyên của Apple là không bật trên máy đang dùng.

### 1.3 Hệ quả cho D8

Phần này chỉ nêu sự kiện để đối chiếu với lý do của D8. Đổi D8 hay không là quyết định của người bảo trì.

- Dòng ghi `.public` thì mọi tiến trình chạy dưới một tài khoản admin đọc được, không cần `sudo`, không cần entitlement, không cần bật gì (đo ở mục 1.1 và 3). Lý do của D8 đúng với bundle ID ghi công khai.
- Với dòng ghi `.private`, hệ thống không thu giá trị. Muốn thấy giá trị thì phải cài hồ sơ `SystemLogging` qua System Settings hoặc có quyền root. Khi đó cũng chỉ thấy giá trị ở các dòng ghi sau lúc bật (mục 1.2; phần sau là suy luận).
- Thời điểm của mỗi dòng luôn hiện, bất kể mức riêng tư của giá trị trong dòng. Một dòng log mỗi lần kích hoạt vẫn cho biết người dùng gõ lúc nào, kể cả khi bundle ID là `<private>`. Mức riêng tư chỉ giải quyết phần "app nào" của D8, không giải quyết phần "lúc nào".
- Chuỗi băm của `.private(mask: .hash)` đổi theo tiến trình (đo ở mục 1.1), nên chuỗi băm chỉ nối các dòng trong một lần chạy của bộ gõ.

## 2. Log giữ bao lâu

**Tài liệu.** Theo bảng mức log của Apple, dòng debug không ghi xuống đĩa. Dòng info chỉ ghi xuống đĩa khi thu bằng công cụ `log`. Dòng notice, error và fault ghi xuống đĩa "up to a storage limit". Khi kho vượt dung lượng định sẵn, hệ thống xoá dòng cũ nhất[^gen-log]. Trang của `OSLogType.info` ghi thêm rằng dòng info nằm trong bộ đệm bộ nhớ và bị xoá dần khi bộ đệm đầy, nhưng hệ thống ghi chúng xuống kho khi có fault và, tuỳ cấu hình, khi có error[^info]. Apple không ghi số ngày giữ cho mức nào.

**Đo trên máy đo** (đếm số dòng, không đọc nội dung):

- Dòng mức default của mọi subsystem `com.apple.TextInput…` cũ nhất lúc 14:36 ngày 10/12/2026, tức khoảng 21 giờ trước lúc đo. Ngày 10/12 (từ 14:36) có 5515 dòng default và 22 dòng error. Ngày 11/12 (tới khoảng 11:50) có 6792 dòng default và 26 dòng error. Không có dòng info nào của các subsystem này trong 7 ngày.
- Dòng fault của toàn hệ thống cũ nhất lúc 14:40 ngày 30/11/2026, khoảng 11 ngày trước lúc đo. Dòng error cũng còn từ ngày 30/11, nhưng các ngày trước 10/12 chỉ còn khoảng 30 nghìn tới 270 nghìn dòng mỗi ngày, so với khoảng 2 triệu dòng mỗi ngày ở 10/12 và 11/12. Vậy phần lớn dòng error của các ngày cũ đã bị xoá, chỉ một phần còn lại.
- Cột TTL của `log show` ghi 14 ở dòng fault và 0 ở dòng default, error. Con số 14 có thể là số ngày giữ dòng fault (suy luận, cần kiểm chứng). Dòng error cũ còn lại nằm ở kho nào thì chưa rõ.
- Thư mục `Persist` của kho log chiếm 499 MB, còn thư mục `Special` chiếm 1,7 GB.
- Chương trình thử ghi một dòng info rồi ngay sau đó một dòng error và một dòng fault. `log show --info` thấy dòng info lúc vừa ghi, nhưng 13 phút sau dòng info không còn, còn dòng error và fault vẫn còn. Một chương trình thử khác chỉ ghi info và notice cũng mất dòng info sau 13 phút. Quan sát này trái với câu "ghi xuống kho khi có fault" của Apple. Nguyên nhân chưa rõ.

**`log show --last 7d` có phải cách kiểm công bằng không?** Lệnh cho biết kho còn giữ gì, nhưng khoảng thời gian thật của mỗi mức ngắn hơn 7 ngày rất nhiều trên một máy bận: trên máy đo, dòng mức default chỉ còn khoảng một ngày. Muốn biết kho giữ tới đâu thì xem dấu thời gian của dòng cũ nhất theo từng mức, như lệnh dưới đây. Lệnh này chỉ in thời điểm của dòng cũ nhất, không in nội dung.

```sh
/usr/bin/log show --last 14d --style compact --predicate 'messageType == default' | sed -n 2p | cut -c1-23
```

Hệ quả cho báo lỗi (suy luận, cần kiểm chứng): khi người dùng gặp lỗi rồi một hai ngày sau mới báo, dòng notice của Lynk Key có thể đã bị xoá, còn dòng error và fault giữ lâu hơn.

## 3. App chủ đọc log của bộ gõ qua OSLogStore

**Bối cảnh của Lynk Key.** App chủ LynkKey.app không có sandbox (D37), còn bộ gõ LynkKeyInputMethod có sandbox. Hai tiến trình có bundle ID khác nhau.

**Tài liệu.**

- `OSLogStore.local()` có từ macOS 10.15. Apple ghi tiến trình gọi phải chạy dưới tài khoản admin và có entitlement `com.apple.logging.local-store`[^local]. Header `Store.h` trong SDK macOS 27.2 chỉ ghi điều kiện tài khoản admin, không nhắc entitlement.
- `OSLogStore(scope:)` có từ macOS 12[^scope-init]. Header ghi `.system` là toàn bộ log (chỉ có trên macOS), còn `.currentProcessIdentifier` chỉ gồm dòng có cùng pid với tiến trình gọi[^scope].

**Đo** với một chương trình không có sandbox, ký ad hoc, chạy từ shell dưới tài khoản admin và không có entitlement nào. Chương trình chạy cả khi có lẫn khi không có hardened runtime.

- `OSLogStore.local()` và `OSLogStore(scope: .system)` mở được và trả đủ các dòng notice, error, fault mà một tiến trình khác vừa ghi. Giá trị `.private` vẫn là `<private>` khi đọc qua API này.
- `OSLogStore(scope: .currentProcessIdentifier)` chỉ trả dòng chính chương trình đọc đã ghi, không trả dòng của tiến trình khác.
- Entitlement `com.apple.logging.local-store` không cần cho chương trình này, khác với điều tài liệu ghi. Trang ghi cả tài liệu lẫn quan sát, vì chưa đo với tài khoản thường. App mở qua LaunchServices đo ở đoạn dưới.

**Đo trên LynkKey.app** (11/12/2026, máy M1 Pro, macOS 27.2.1, tài khoản admin). Bản Debug của LynkKey.app ký Apple Development của team `5R3BP67QL8`, không có entitlement nào về log, mở bằng `open -n` (LaunchServices, không qua shell) với cờ `--write-fault-log` (`FaultLogReader`). `OSLogStore.local()` mở được và trả về 12 dòng notice của bộ gõ `com.waynedevvn.lynkkey.inputmethod.LynkKey`, cùng 18 dòng notice và 5 dòng error của app chủ trong 7 ngày. Vì vậy app chủ mở từ LaunchServices đọc được log của tiến trình bộ gõ mà không cần entitlement.

**Trả lời.** App chủ của Lynk Key có thể đọc log của bộ gõ bằng `.local()` hay `.system` khi người dùng là admin. Với tài khoản thường, theo tài liệu, lời gọi thất bại. `.currentProcessIdentifier` không dùng được cho mục đích này, vì app chủ và bộ gõ là hai tiến trình.

**Chưa rõ** hai trường hợp: bản ký Developer ID và tài khoản không phải admin. Bản phát hành chạy cùng mã đọc (`FaultLogReader`), nên lần đo đầu trên một beta sẽ trả lời câu thứ nhất. Với tài khoản thường, theo tài liệu, lời gọi thất bại, nên tính năng đọc log phải có đường lui khi không mở được kho log.

## 4. MetricKit và báo cáo crash

### 4.1 MetricKit

**Tài liệu.**

- `MXMetricManager` có trên macOS 12 trở lên. Báo cáo chẩn đoán (`MXDiagnosticPayload`) tới ngay khi có trên macOS 12 trở lên. Báo cáo chỉ số hằng ngày chỉ có trên macOS 26 trở lên[^mxmanager].
- `MXHangDiagnostic` (app quá bận, không đáp lại người dùng kịp), `MXCrashDiagnostic` và `MXCPUExceptionDiagnostic` (dùng quá nhiều thời gian CPU trong thời gian ngắn) đều có từ macOS 12[^mxhang][^mxcrash][^mxcpu].
- Từ macOS 27 có API mới `MetricManager`, giao báo cáo qua chuỗi bất đồng bộ. `HangDiagnostic` và `CrashDiagnostic` của API này chỉ có từ macOS 27[^metricmanager][^monitoring].
- Báo cáo chỉ giao cho chính app trên máy. App tự quyết lưu hay gửi đi[^monitoring]. Lynk Key đọc báo cáo trên máy thì không trái D8, miễn không gửi đi (suy luận theo chữ của D8).
- Lynk Key hỗ trợ từ macOS 14 (D1 (Nền tảng)), nên `MXMetricManager` phủ hết các bản Lynk Key chạy, còn `MetricManager` thì chỉ phủ macOS 27.

**Chưa rõ** MetricKit có giao chẩn đoán cho tiến trình bộ gõ không. Bộ gõ là app IMK do hệ thống mở, có `LSBackgroundOnly`, không có cửa sổ. Tài liệu Apple viết cho "app" và không nhắc tiến trình nền hay bộ gõ. "Hang" của MetricKit đo luồng chính không đáp lại người dùng. Luồng chính của bộ gõ xử lý phím, nhưng hệ thống có tính bộ gõ là app có tương tác hay không thì chưa rõ. Cách rẻ nhất để biết là cho bản Debug của bộ gõ đăng ký `MXMetricManager`, cố ý gây một lần crash bằng một khoá Debug, rồi xem `pastDiagnosticPayloads` ở lần chạy sau.

### 4.2 Báo cáo crash và hang

**Tài liệu.** Hướng dẫn Console của Apple ghi báo cáo crash có đuôi `.ips`, còn báo cáo spin có đuôi `.spin`. Báo cáo người dùng là của app mà người dùng hiện tại dùng, còn báo cáo hệ thống là của thành phần của hệ điều hành. Tài khoản admin xem được mọi báo cáo, còn tài khoản thường chỉ xem được báo cáo người dùng[^console]. Báo cáo crash trên macOS thay các phần của đường dẫn có thể nhận ra người dùng bằng chỗ giữ chỗ[^crash-fields]. Hướng dẫn Console không ghi đường dẫn thư mục.

**Đo trên máy đo.**

- Hai thư mục báo cáo là `~/Library/Logs/DiagnosticReports` (chủ là người dùng, nhóm `_analyticsusers`, quyền `drwxrwx---`) và `/Library/Logs/DiagnosticReports` (chủ `root`, nhóm `_analyticsusers`, quyền `drwxrwx---`). Tài khoản đo thuộc cả nhóm `admin` lẫn `_analyticsusers`.
- Khi một chương trình thử chạy dưới tài khoản người dùng bị crash, báo cáo `.ips` của nó nằm trong `~/Library/Logs/DiagnosticReports`, với tên bắt đầu bằng tên tiến trình.
- Báo cáo cũ nhất trong cả hai thư mục là của ngày 04/12/2026, tức khoảng 7 ngày, trừ một file ngày 18/11 ở thư mục hệ thống. Apple không ghi thời hạn giữ báo cáo trong các nguồn đã đọc.
- Gửi `SIGSEGV` cho tiến trình bộ gõ đang chạy (11/12/2026, bản `0.1.0 (9800)`) tạo ngay file `~/Library/Logs/DiagnosticReports/LynkKeyInputMethod-<ngày giờ>.ips`, quyền `600`, chủ là tài khoản người dùng. Dòng đầu của file có `bundleID`, `app_version`, `build_version`, `os_version`. Khối `exception` ghi `EXC_CRASH` và `SIGSEGV`. Đường dẫn tới bộ gõ trong file là `/Users/USER/Library/Input Methods/…`. Tên tài khoản không xuất hiện lần nào trong file.
- Một chương trình không sandbox chạy dưới tài khoản người dùng liệt kê được cả hai thư mục.

**Trả lời.** App chủ của Lynk Key không có sandbox (D37), nên app chủ đọc được báo cáo `.ips` của bộ gõ trong `~/Library/Logs/DiagnosticReports`. Với thư mục hệ thống, đọc được hay không tuỳ tài khoản có thuộc nhóm `_analyticsusers` không. Tài khoản thường có thuộc nhóm này không thì chưa rõ.

**Chưa rõ** khi bộ gõ treo thì macOS ghi báo cáo gì (`.spin`, `.hang` hay không ghi gì) và ghi vào thư mục nào. Cách rẻ nhất để biết là gây một lần treo có chủ đích ở bản Debug của bộ gõ, rồi liệt kê hai thư mục. Báo cáo crash của bộ gõ nằm ở thư mục người dùng (đo ở trên).

## 5. Quan sát trên chương trình thử có sandbox

Mục này ghi quan sát trên chương trình dòng lệnh thử, ký ad hoc với entitlement `com.apple.security.app-sandbox` và một bundle ID nhúng. Chương trình đó không phải Lynk Key, nên mục này không rút kết luận cho Lynk Key.

- `OSLogStore.local()` và `OSLogStore(scope: .system)` báo lỗi "Connection to logd failed".
- `OSLogStore(scope: .currentProcessIdentifier)` vẫn trả dòng do chính chương trình ghi.
- Đọc `~/Library/Logs/DiagnosticReports` và `/Library/Logs/DiagnosticReports` đều báo lỗi không có quyền đọc (mã 257).
- Bộ gõ của Lynk Key có sandbox, nên nếu quan sát này đúng với Lynk Key thì bộ gõ chỉ đọc được log của chính nó và không đọc được báo cáo crash (suy luận, cần kiểm chứng trên bản Debug của bộ gõ).

## Nguồn

[^gen-log]: Apple, "Generating Log Messages from Your Code": bảng mức log, giới hạn dung lượng, mức riêng tư mặc định. https://developer.apple.com/documentation/os/generating-log-messages-from-your-code
[^info]: Apple, `OSLogType.info`. https://developer.apple.com/documentation/os/oslogtype/info
[^custom]: Apple, "Customizing Logging Behavior While Debugging": `log config` chạy dưới root, thư mục `/Library/Preferences/Logging/Subsystems/`. https://developer.apple.com/documentation/os/customizing-logging-behavior-while-debugging
[^systemlogging]: Apple Device Management, payload `SystemLogging`. https://developer.apple.com/documentation/devicemanagement/systemlogging
[^dts-private]: Apple Developer Forums, kỹ sư hỗ trợ của Apple, "Recording Private Data in the System Log". https://developer.apple.com/forums/thread/705810
[^forum-private-data]: Bên thứ ba, Apple Developer Forums, "'log config --mode "private_data:on"': Was removed on Beta2". https://developer.apple.com/forums/thread/118530
[^ecl-normal]: Bên thứ ba, The Eclectic Light Company, "How to read Sierra's unified log as a normal user". https://eclecticlight.co/2017/07/11/how-to-read-sierras-unified-log-as-a-normal-user/
[^man]: Trang man trên macOS 27.2.1: log(1), os_log(3), os_log(5), profiles(1). Đọc bằng `man 1 log`, `man 3 os_log`, `man 5 os_log`, `man profiles`.
[^local]: Apple, `OSLogStore.local()`. https://developer.apple.com/documentation/oslog/oslogstore/local()
[^scope-init]: Apple, `OSLogStore.init(scope:)`. https://developer.apple.com/documentation/oslog/oslogstore/init(scope:)
[^scope]: Apple, `OSLogStore.Scope` và header `OSLog.framework/Headers/Store.h` trong SDK macOS 27.2. https://developer.apple.com/documentation/oslog/oslogstore/scope
[^mxmanager]: Apple, `MXMetricManager`. https://developer.apple.com/documentation/metrickit/mxmetricmanager
[^mxhang]: Apple, `MXHangDiagnostic`. https://developer.apple.com/documentation/metrickit/mxhangdiagnostic
[^mxcrash]: Apple, `MXCrashDiagnostic`. https://developer.apple.com/documentation/metrickit/mxcrashdiagnostic
[^mxcpu]: Apple, `MXCPUExceptionDiagnostic`. https://developer.apple.com/documentation/metrickit/mxcpuexceptiondiagnostic
[^metricmanager]: Apple, `MetricManager`. https://developer.apple.com/documentation/metrickit/metricmanager
[^monitoring]: Apple, "Monitoring app performance with MetricKit". https://developer.apple.com/documentation/metrickit/monitoring-app-performance-with-metrickit
[^console]: Apple, Console User Guide, các loại báo cáo. https://support.apple.com/guide/console/cnsl664be99a/mac
[^crash-fields]: Apple, "Examining the fields in a crash report". https://developer.apple.com/documentation/xcode/examining-the-fields-in-a-crash-report
