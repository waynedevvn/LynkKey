# Ghi chú API InputMethodKit

Tài liệu này ghi những gì tài liệu và header chính thức của Apple nói về các API mà bộ gõ của Lynk Key dùng (`Apps/LynkKeyInputMethod`), cùng hệ quả của chúng cho các quyết định. Tài liệu chỉ ghi điều có nguồn. Chỗ nào là suy luận thì ghi rõ. Người góp mã đọc tài liệu này trước khi đổi chỗ gọi IMK trong bộ gõ.

## Hiện trạng (20/12/2026)

- Header đọc trong Xcode 27.1, SDK `MacOSX27.0.sdk`. Header chưa đọc lại trên SDK mới hơn.
- Các hệ quả chính như sau:
  - Tham số của IMK có thể nil. `NSEvent.characters` ném ngoại lệ trên sự kiện không phải phím. Hai điều này là cơ sở của D18 (Phòng thủ với IMK).
  - Ứng dụng không hỗ trợ TSMDocumentAccess bỏ qua `replacementRange` và trả `NSNotFound` cho `selectedRange()`. Ở các ứng dụng đó, thay chữ tại chỗ không thể đúng, nên cần marked text (D13 (Gạch chân là đường lui cuối cùng)).
  - Phạm vi tính theo UTF-16. Lynk Key tính đúng chữ dạng NFD đọc từ ứng dụng khi thay.
  - Bộ gõ có sandbox mà không có ngoại lệ `temporary-exception.mach-register.global-name` thì không đăng ký được tên kết nối (`InputMethodConnectionName`), nhưng vẫn đưa endpoint XPC cho `imklaunchagent`. Trên macOS 27.2, app nối vào Lynk Key qua endpoint đó. Lynk Key giữ ngoại lệ, vì bỏ nó không giúp notarize. Khi bỏ ngoại lệ thì có gõ được không vẫn chưa kiểm, nhất là trên macOS 14–26 (mục "Kết nối của IMKServer và sandbox").
- `overrideKeyboard(withKeyboardNamed:)` và bố cục không phải QWERTY chưa đo.
- Một ô nhập của app có thể không cho Lynk Key gõ vào bằng `NSTextInputContext.allowedInputSourceLocales` (mục "Ô nhập không qua Lynk Key"). Cái giá là nguồn trên thanh menu đổi khi con trỏ vào ô. App cũng phải tự chọn lại nguồn khi cửa sổ đóng hay app thoát. Vì vậy ô "Phím đã gõ" của cửa sổ báo lỗi không dùng cách này.

## API

- `IMKServerInput.handle(_:client:)` có tham số `NSEvent!` và `Any!`, tức kiểu tự mở có thể nil.
  - Hàm trả `true` nếu đã xử lý sự kiện và trả `false` để hệ thống xử lý.
  - Phương thức nhận cả sự kiện phím xuống lẫn chuột, nên chuột là tín hiệu reset (D11 (Kiểm tra ngữ cảnh)).
  - Tham số có thể nil cũng là cơ sở cho D18 (Phòng thủ với IMK).
  - Nguồn: https://developer.apple.com/documentation/objectivec/nsobject-swift.class/handle(_:client:) và https://developer.apple.com/documentation/inputmethodkit/imkserverinput
- `NSEvent.characters` **ném `NSInternalInconsistencyException`** nếu đọc trên sự kiện không phải phím.
  - Với phím chết (dead key, ví dụ ⌥e), thuộc tính này là chuỗi rỗng.
  - Phải kiểm tra loại sự kiện trước khi đọc (D18).
  - Nguồn: https://developer.apple.com/documentation/appkit/nsevent/characters
- `NSEvent.keyCode` là mã phím ảo, không phụ thuộc phần cứng. Còn `characters` suy ra từ bảng ánh xạ bàn phím. Lynk Key dùng ký tự thay cho mã phím để tránh lỗi B17 của OpenKey ([`docs/internal/research/OpenKeyNotes.md`](OpenKeyNotes.md) mục 3). https://developer.apple.com/documentation/appkit/nsevent/keycode
- `IMKTextInput` khai trong header `HIToolbox.framework/Headers/IMKInputSession.h`. Trang tài liệu web của protocol này trả 404 khi tra. Các điểm đã đọc như sau:
  - `insertText(_:replacementRange:)`: `replacementRange` tính từ đầu tài liệu của client. Truyền `NSNotFound` thì chèn tại vùng chọn hiện tại.
    - **Nếu client không hỗ trợ TSMDocumentAccess thì `replacementRange` bị bỏ qua.** Header của SDK macOS 27.0 ghi trường hợp này là "cực kỳ hiếm".
    - Đây là dữ kiện trực tiếp cho câu hỏi vị trí thay chữ và cho D13. Câu hỏi vị trí là nên hỏi con trỏ ở mỗi phím hay tự cộng dồn vị trí. Câu hỏi đó đã chốt là hỏi ở mỗi phím (D11). Ở các ứng dụng như vậy, thay chữ tại chỗ không thể đúng, nên cần marked text.
  - `selectedRange()` trả `{NSNotFound, NSNotFound}` nếu client không hỗ trợ TSMDocumentAccess.
  - `attributedSubstring(from:)` có thể trả chuỗi dài hơn hoặc ngắn hơn phạm vi yêu cầu khi phạm vi cắt ngang một cặp surrogate. "Thêm dấu cho từ đã gõ" (D20 (Thêm dấu cho từ đã gõ)) phải kiểm tra độ dài.
  - Với `setMarkedText(_:selectionRange:replacementRange:)`, chuỗi thường có gạch chân mặc định (D13).
  - Với `overrideKeyboard(withKeyboardNamed:)`, input method có thể chỉ định bố cục bàn phím dùng để dịch phím. Header ghi hàm này "nên gọi mỗi lần được kích hoạt".
    - Chưa đo ký tự Lynk Key nhận được theo bố cục nào khi không gọi hàm này. Cũng chưa đo người dùng Dvorak gõ Telex ra sao.
- `IMKStateSetting.recognizedEvents(_:)` quyết định loại sự kiện bộ gõ nhận được. Nếu cần biết Shift/Caps riêng thì phải xét mask này (suy luận). https://developer.apple.com/documentation/inputmethodkit/imkstatesetting
- `NSTextInputClient.insertText(_:replacementRange:)` (phía ứng dụng): "chỉ phù hợp cho văn bản do người dùng gõ" và yêu cầu view cho phép sửa. https://developer.apple.com/documentation/appkit/nstextinputclient/inserttext(_:replacementrange:)
- Phạm vi `NSRange` tính theo đơn vị UTF-16.
  - Chữ Việt dựng sẵn (NFC) đều nằm trong BMP nên mỗi chữ là một đơn vị.
  - Nhưng nếu ứng dụng lưu chữ ở dạng tổ hợp (NFD) thì số đơn vị khác số chữ. `deleteCount` của engine phải đổi cho đúng. Lynk Key đã xử lý ca này: khi thay, Lynk Key tính đúng chữ dạng NFD đọc từ ứng dụng (test `SeedTests`).

## Kết nối của IMKServer và sandbox

Câu hỏi: bộ gõ có sandbox có cần ngoại lệ `com.apple.security.temporary-exception.mach-register.global-name` cho tên trong `InputMethodConnectionName` không. Đo ngày 17/11/2026 trên máy M1 (M1 Pro), macOS 27.2.

**Kết luận:**

- Không có ngoại lệ thì `IMKServer` không đăng ký được tên kết nối, vì ngoại lệ là đường duy nhất mà sandbox cho phép tên `<bundle ID>_Connection` (mục 1, 2 bên dưới).
- Trên macOS 27.2, app không nối vào Lynk Key qua tên đó mà qua endpoint XPC mà `IMKServer` gửi cho `imklaunchagent` (mục 5). `IMKServer` vẫn gửi endpoint khi đăng ký tên hỏng (mục 4). Vì vậy bỏ ngoại lệ có thể vẫn gõ được trên 27.2. [Suy luận]
- Chưa biết hệ thống còn tra tên ở bước nào khác không, như lúc chạy bộ gõ hay lúc nối lại sau khi bộ gõ thoát. Cũng chưa biết macOS 14–26 (D1 (Nền tảng)) có đi đường XPC không. Chỉ gõ thật mới trả lời được hai câu này, trước hết trên 27.2, rồi trên các bản cũ hơn khi có máy.
- Không tìm thấy tài liệu Apple nói IMK cần hay không cần ngoại lệ này. Trang Temporary Exception Entitlements chỉ nói rằng với App Sandbox, đăng ký động một dịch vụ Mach toàn cục thất bại trừ khi khai ngoại lệ này. Trang không nhắc bộ gõ. Chỉ App Store đòi giải trình ngoại lệ, còn notarize không xét ([`docs/internal/research/InputMethodInstall.md`](InputMethodInstall.md) mục 7). [Apple]
- Bỏ ngoại lệ không giúp notarize, chỉ bớt một tên Mach mà bộ gõ được phép đăng ký. Đổi lại, mỗi lần bộ gõ khởi chạy có một lần sandbox từ chối và một dòng log "*Failed* to register NSConnection name" của IMK.
- **Lynk Key giữ ngoại lệ.** Bỏ ngoại lệ không được gì, nhưng có rủi ro trên các bản macOS chưa kiểm được. Mọi bộ gõ mã nguồn mở có sandbox đã gặp đều giữ ngoại lệ này.

**Bằng chứng:**

1. Luật sandbox của hệ thống [Máy/hệ thống]: `/System/Library/Sandbox/Profiles/application.sb` cho app có sandbox đăng ký tên Mach toàn cục khi tên đúng bằng bundle ID hoặc `<bundle ID>.ServiceProvider`, khi tên bắt đầu bằng `<App Group>.`, khi là app của Apple (`com.apple.`) hoặc khi tên nằm trong ngoại lệ. `<bundle ID>_Connection` chỉ thuộc trường hợp cuối. Cũng profile đó cho mọi app có sandbox tra `com.apple.inputmethodkit.setxpcendpoint` và `com.apple.inputmethodkit.getxpcendpoint`.
2. Lần đo hỏi sandbox của bộ gõ Lynk Key đang chạy (bản Release, có ngoại lệ) bằng `sandbox_check`, một hàm chỉ hỏi kernel và không tác động lên tiến trình [Máy/Lynk Key]:
   - Với `mach-register`, sandbox cho phép `…inputmethod.LynkKey_Connection` (nhờ ngoại lệ), `…inputmethod.LynkKey`, `…inputmethod.LynkKey.ServiceProvider` và một tên dưới App Group. Sandbox chặn `…inputmethod.LynkKey_Probe1c` và tên lạ.
   - Với `mach-lookup`, sandbox cho phép `com.apple.inputmethodkit.setxpcendpoint` và chặn `com.apple.tsm.portname`, khớp lần đo 30/10/2026 ([`docs/internal/research/InputMethodInstall.md`](InputMethodInstall.md) mục 7).
   - Tra từ một tiến trình không sandbox thấy tên `…inputmethod.LynkKey_Connection` đã đăng ký.
3. Mã IMK [Máy/hệ thống: chuỗi trong dyld shared cache và trong `imklaunchagent`; suy luận từ tên hàm và câu log]:
   - Bộ gõ bên thứ ba chạy lớp `_IMKServerLegacy` (bản thử ở mục 4 in ra lớp này).
   - Lúc tạo, lớp này đăng ký tên kết nối với bootstrap (`NSMachBootstrapServer`). Khi app khởi chạy xong, lớp này gửi endpoint của một listener XPC ẩn danh cho `imklaunchagent` (`setIMKXPCEndpoint:forBundleIdentifier:`).
   - `imklaunchagent` giữ endpoint theo bundle ID, từ chối bên gửi có signing ID không khớp và trả endpoint cho app hỏi theo bundle ID (`getIMKXPCEndpointForBundle`).
4. Bản thử [Bản thử, không phải Lynk Key] là một app nhỏ không sandbox, có `LSBackgroundOnly`, bundle ID không chứa `.inputmethod.` và không nằm trong thư mục Input Methods. App chỉ tạo `IMKServer` như `main.swift` của Lynk Key rồi chạy `NSApplication` 5 giây.
   - Ở lượt đối chứng, tên đã đăng ký. `imklaunchagent` log "Received setIMKXPCEndpoint:forBundleIdentifier: from InputMethod".
   - Khi một tiến trình khác giữ tên trước, IMK log "could not register" và "*Failed* to register NSConnection name". `IMKServer` vẫn trả đối tượng. `imklaunchagent` cũng vẫn nhận endpoint.
   - Bản thử chứng minh được rằng đăng ký tên hỏng không chặn bước gửi endpoint. Bản thử không chứng minh được hai điều. Điều thứ nhất là hỏng vì sandbox chặn có đi cùng nhánh với hỏng vì trùng tên không. Suy luận là có, vì cùng một lời gọi đăng ký trả về thất bại. Điều thứ hai là app có gõ được qua bộ gõ đó không, vì bản thử không phải nguồn đầu vào.
   - Lần đo không chạy bản thử có sandbox, vì hai lý do. App có sandbox tạo container trong `~/Library/Containers` mà shell không xoá được. Ngày 04/11/2026, macOS chặn shell xoá file metadata và `Data` của 13 vỏ container các bản thử, nên phải xoá bằng Finder. Ngoài ra, bản thử mang bundle ID của Lynk Key sẽ đè endpoint của bộ gõ đang chạy.
5. Với Lynk Key thật đang chạy (bản Release có ngoại lệ) [Máy/Lynk Key, log hệ thống, chỉ đọc], lúc khởi chạy Lynk Key gửi endpoint cho `imklaunchagent`. Trong 1 giờ 40 phút sau đó, 54 kết nối từ 15 tiến trình (Claude, VS Code, Chrome, Telegram, Finder, Sublime Text, System Settings, Control Center…) đều vào cùng một listener XPC ẩn danh. Đó là listener Lynk Key tạo đầu tiên, lúc khởi tạo `IMKServer`. Ý cho rằng listener đó chính là endpoint đã gửi cho `imklaunchagent` là suy luận, vì log không ghi endpoint nào thuộc listener nào.
6. Dự án khác [Ngoài]:
   - Các bộ gõ mã nguồn mở có sandbox gặp khi tìm mã trên GitHub (vChewing, macSKK, azooKey, Jyutping, TypeDuck…) đều khai ngoại lệ với `$(PRODUCT_BUNDLE_IDENTIFIER)_Connection`. Không gặp dự án có sandbox nào bỏ ngoại lệ này.
   - Hướng dẫn 2026 của tác giả vChewing ghi tên kết nối phải là `$(PRODUCT_BUNDLE_IDENTIFIER)_Connection` và khai trong ngoại lệ. Nếu sai, bộ gõ có sandbox có thể không nạp được. Khi đó Console có log về NSConnection. Bài không nói đã thử bỏ ngoại lệ.
   - Bản thử của OctoDot (`spikes/01-ime-host/sandbox-test.sh`) có đối chứng âm: khi chỉ có sandbox mà không có ngoại lệ, tên không được đăng ký. Bản thử đó không kiểm gõ.

Nguồn:
- Apple, App Sandbox Temporary Exception Entitlements: https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/AppSandboxTemporaryExceptionEntitlements.html
- vChewing, macOS Input Method Development Guidelines 2026: https://github.com/ShikiSuen/ShikiSuen/blob/main/TechNotes/macOS_Input_Method_Development_Guidelines_2026/macOS_Input_Method_Development_Guidelines_2026-ENU.md
- OctoDot, `sandbox-test.sh`: https://github.com/n19htfall/OctoDot/blob/main/spikes/01-ime-host/sandbox-test.sh
- Để dựng lại các phép đo, hỏi sandbox bằng `sandbox_check(pid, "mach-register", SANDBOX_FILTER_GLOBAL_NAME | SANDBOX_CHECK_NO_REPORT, tên)`, tra tên bằng `bootstrap_look_up` và xem endpoint bằng `log stream --predicate 'process == "imklaunchagent"'`.

## Ô nhập không qua Lynk Key

Câu hỏi: một ô nhập trong app chủ có giữ được phím thô khi Lynk Key đang là nguồn đầu vào không. Ô "Phím đã gõ" của cửa sổ báo lỗi cần điều này ([`UI.md`](../UI.md) mục "Báo ứng dụng gõ lỗi").

- [Tài liệu] [`NSTextInputContext.allowedInputSourceLocales`](https://developer.apple.com/documentation/appkit/nstextinputcontext/allowedinputsourcelocales) giới hạn các nguồn bàn phím dùng được khi input context đó đang hoạt động. Lynk Key khai `TISIntendedLanguage` là `vi`, nên danh sách `["en"]` loại Lynk Key.
- Đo ngày 11/12/2026, máy M1 Pro, macOS 27.2.1, bộ gõ Lynk Key bản Release `6e7d616` đang chọn, app chủ bản Debug. Giá trị gắn vào input context của field editor đang sửa ô. Lượt đo gõ `tieengs vieetj` bằng sự kiện phím.
  - Ô có `["en"]` nhận `tieengs vieetj`, 3/3 lượt. Nguồn đang chọn đổi sang U.S. khi con trỏ vào ô.
  - Ở ô kế bên, sau khi bấm Tab hay bấm vào, Lynk Key gõ ra `tiếng`, 3/3 lượt. macOS trả lại Lynk Key khi con trỏ rời ô, kể cả khi chuyển sang app khác (Finder) rồi quay lại.
  - Giá trị phải nằm trên input context của field editor đang sửa ô, gắn lúc bắt đầu sửa. Gắn vào một field editor riêng lúc tạo nó, trước khi nó vào cửa sổ, thì field editor đang dùng vẫn có giá trị nil và Lynk Key vẫn gõ vào ô (3/3 lượt).
- Đo ngày 11/12/2026, bản Debug của app chủ, Lynk Key đang chọn, con trỏ trong ô có `["en"]` (nguồn đang chọn là U.S.):
  - Khi đóng cửa sổ (⌘W, cửa sổ Cài đặt vẫn mở, app vẫn đang dùng) hay thoát app (⌘Q), nguồn vẫn là U.S., 3/3 lượt mỗi cách. Gọi `makeFirstResponder(nil)` trước khi đóng cũng không đổi kết quả.
  - Trên input context của field editor (đo bằng lldb), các thao tác sau đều để nguồn ở U.S.: đặt `allowedInputSourceLocales` về nil, gọi `deactivate`, gọi `deactivate` rồi `activate` hay gọi `makeFirstResponder(nil)`.
  - Đặt [`selectedKeyboardInputSource`](https://developer.apple.com/documentation/appkit/nstextinputcontext/selectedkeyboardinputsource) của chính input context đó về ID nguồn của Lynk Key thì nguồn trở lại Lynk Key ngay, 2/2 lượt, dù đã bỏ `allowedInputSourceLocales` trước hay chưa.
  - Kết luận: macOS chỉ tự trả lại nguồn của người dùng khi một input context khác nhận phím (ô khác, app khác). Khi cửa sổ đóng hay app thoát, app phải tự chọn lại nguồn.
