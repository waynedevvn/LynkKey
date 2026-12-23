# Cài, bật, nâng cấp, gỡ bộ gõ; phát hiện bộ gõ cũ

Tài liệu này là nghiên cứu cho M5 (Onboarding, cài, gỡ) và D37 (Cài bộ gõ). Câu hỏi là macOS làm gì khi một app cài, bật, thay và gỡ một bộ gõ InputMethodKit bên thứ ba. Hai phần mã làm theo kết luận ở đây là `SystemInputMethodInstaller` (`Apps/LynkKey/Sources/InputMethodInstaller.swift`) và `InputMethodLifecycle` (`Packages/LynkKeyShared`). Người góp mã đọc tài liệu này trước khi đổi luồng cài, bật hoặc gỡ.

## Hiện trạng (20/12/2026, macOS 27.2 và macOS 15.8.1)

Apple không có tài liệu công khai cho các hành vi dưới đây, nên mọi kết luận có thể đổi theo bản macOS. Các phép đo chạy trên máy phát triển với macOS 27.2 (26B123), trên tài khoản đã từng cài Lynk Key. Riêng bước bật lần đầu còn thử thêm trên một máy Intel chạy macOS 15.8.1 (24H32), máy này chưa từng cài Lynk Key (mục 1.2). Chưa đo macOS 14, macOS 26, bản ký Developer ID và tài khoản macOS mới.

- **Bật lần đầu không cần đăng xuất** nếu làm theo D37 (Lynk Key thật, 04/11/2026; mục 1). Luồng D37 xoá bộ đệm danh sách nguồn của mọi app ngay trước khi đăng ký, thoát System Settings, bật mục cha, rồi người dùng bấm "Allow". Apple DTS (06/2026) nói không tránh được đăng xuất. Lời đó đúng khi không xoá bộ đệm.
- **Hộp thoại `Allow “Lynk Key” to enable “Lynk Key”?`** hiện khi System Settings phải dựng mới trang Keyboard và đọc được Lynk Key trong bộ đệm của nó. Nếu trang Keyboard đang mở sẵn thì System Settings lặng lẽ bỏ qua yêu cầu, còn `TISEnableInputSource` vẫn trả 0 (mục 2).
- **Mỗi app có sandbox giữ bộ đệm danh sách nguồn riêng** và dùng mãi, kể cả khi mở lại app. Bộ đệm dựng trước khi có Lynk Key làm app đó không chọn được Lynk Key, như ở Telegram. Xoá bộ đệm trước khi đăng ký sửa được lỗi này khi app đang chạy. Đăng xuất rồi đăng nhập cũng sửa được (mục 3).
- **"Đã bật" nghĩa là có mục trong `com.apple.inputsources` › `AppleEnabledThirdPartyInputSources`.** Cờ enabled của TIS không đáng tin (mục 4).
- **App không tự tắt được Lynk Key khi gỡ**, vì macOS chặn ghi `com.apple.inputsources` với mọi tiến trình trừ System Settings. Chỉ nút "–" của System Settings gỡ được. Nút này bấm được cả khi Lynk Key đang được chọn. macOS tự chuyển sang U.S. Xoá bộ gõ trước khi bấm "–" thì để lại mục ẩn. Cài lại cùng ID rồi bấm "–" thì dọn được mục đó (bản thử; mục 5).
- **Khi nâng cấp, app chủ thay bộ gõ cùng ID bằng một lần đổi chỗ**, nhờ bộ gõ cũ tự thoát. Bước này không đụng tiến trình hay bộ đệm hệ thống. App chủ chạy bộ gõ mới bằng `/usr/bin/open`, vì trên macOS 27, bộ gõ do app chủ mở qua `NSWorkspace` thành việc chạy nền của app chủ (01/12/2026, mục 6).
- **App chủ không sandbox** (D37), vì app có sandbox không gỡ được quarantine khỏi file nó chép và không dừng được app khác (mục 7).
- Mục 8 liệt kê bộ gõ tiếng Việt cũ cần phát hiện ở bước 1 của onboarding. Mục 9 tả cách bộ gõ khác cài và bật.
- **Khi một app giữ Secure Input, macOS chỉ cho chọn lại bộ gõ bên thứ ba nằm ở `/Library/Input Methods` do root sở hữu.** Lynk Key cài ở `~/Library`, nên không chọn lại được cho tới khi app đó nhả Secure Input (16/12/2026, mục 10.9).
- **Các câu hỏi còn mở nằm ở mục 10.** Đó là các bản macOS khác và bản Developer ID, vì sao System Settings có lúc không dựng lại được nguồn, luật `.inputmethod.` trong bundle ID, bộ gõ notarize mang quarantine, mục ẩn sau đăng xuất và vì sao một dự án khác ghi được `com.apple.inputsources`. Mục 10 còn hỏi về bộ đệm riêng của app sau khởi động lại máy, trong thư mục được bảo vệ và sau khi gỡ.

### Nhãn nguồn

Mỗi khẳng định ở thân bài mang một nhãn. Chỗ không có nguồn ghi "không tìm thấy nguồn".

| Nhãn | Nghĩa |
|---|---|
| **[Apple]** | tài liệu, header SDK, ghi chú phát hành, diễn đàn Apple (kể cả DTS) |
| **[Ngoài]** | dự án hoặc diễn đàn khác: báo cáo, PR, README, mã nguồn |
| **[Máy/hệ thống]** | đọc file hệ thống hoặc nhật ký trên máy phát triển |
| **[Máy/Lynk Key]** | đo bằng Lynk Key thật |
| **[Máy/bản thử]** | Đo bằng bản thử, **không phải Lynk Key**. Bản thử là bản sao bộ gõ của Lynk Key đổi bundle ID, tên `LynkKeyProbe…`. Nhãn này chỉ dùng khi chưa có phép đo bằng Lynk Key và không rút kết luận riêng về Lynk Key. |
| **[Diễn giải mã máy]** | Người nghiên cứu đọc mã máy và tự diễn giải. Không có tài liệu Apple xác nhận. |
| **[Suy luận, cần kiểm chứng]** | chưa ai đo |

Mọi lần tra hệ thống ở đây chỉ đọc (`strings`, `nm`, `otool`, `dyld_info`, `codesign -d`, `defaults read`, `/usr/bin/log show`, `launchctl print`). Công cụ đo bằng bản thử không nằm trong cây mã hiện tại. Muốn lấy thì dùng `git show 7877c92:scripts/probe/<file>`.

## 1. Bật lần đầu không đăng xuất

### 1.1 Kết quả

Trên macOS 27.2, nút "Bật Lynk Key" làm "+" của System Settings, menu nhập liệu và các app thấy Lynk Key mà không cần đăng xuất. [Máy/Lynk Key, 04/11/2026]

App làm theo các bước sau (`SystemInputMethodInstaller.enable()`, theo D37):
1. App xoá `com.apple.IntlDataCache.le*` trong mọi thư mục con của `$(getconf DARWIN_USER_CACHE_DIR)`, ngay trước khi đăng ký. Đây là bộ đệm của System Settings và của từng app (mục 3). Thư mục nào hệ thống không cho đọc thì app bỏ qua.
2. App gọi `TISRegisterInputSource` cho bộ gõ đã chép. Lời gọi này luôn chạy và vô hại.
3. Nếu `com.apple.inputsources` đã có Lynk Key thì xong. Nếu chưa, app yêu cầu System Settings thoát (không ép), rồi gọi `TISEnableInputSource` cho **mục cha** `com.waynedevvn.lynkkey.inputmethod.LynkKey`. App chỉ bật mục cha, còn macOS ghi cả mục cha lẫn hai mode. Khi còn mục ẩn của lần gỡ trước thì app hỏi mode tiếng Việt (mục 5.1).
4. App chờ mục của Lynk Key xuất hiện trong `com.apple.inputsources`. Người dùng cần thời gian đọc hộp thoại và bấm "Allow". Mã trả về của `TISEnableInputSource` không chứng minh gì (N5 (Chỉ hứa điều đã kiểm chứng)).
5. Khi Lynk Key đã bật, app quét lại một lượt. Bộ đệm nào vẫn không có `LynkKeyInputMethod.app` thì app xoá rồi đăng ký lại một lần, vì app sở hữu bộ đệm đó đã dựng lại nó trong khoảng giữa lúc xoá và lúc đăng ký.

Bật xong, app đóng System Settings và chọn Lynk Key làm nguồn đang dùng (D2). Bước bật không có Hoàn tác, vì app không tự tắt được Lynk Key (mục 5).

### 1.2 Giới hạn

- Các bước trên đo trên macOS 27.2 với bản Debug, trên tài khoản đã từng cài Lynk Key.
- Trên một máy Intel chạy macOS 15.8.1 (23/11/2026), bản Release ký Apple Development cài lần đầu từ DMG cũng cho kết quả như vậy. Onboarding hiện hộp thoại xin phép, Lynk Key bật không cần đăng xuất và gõ được ngay. File DMG trên máy đó không mang quarantine, nên lần thử này không cho biết gì về Gatekeeper.
- Chưa đo macOS 14, macOS 26 và bản ký Developer ID đã notarize.
- Hành vi bộ đệm không có tài liệu Apple. Theo đường lui của D37, khi đọc lại mà không thấy Lynk Key, app hướng dẫn người dùng tự thêm bằng "+". Nếu "+" không có Lynk Key thì người dùng đăng xuất một lần.

### 1.3 Bằng chứng bằng Lynk Key thật [Máy/Lynk Key]

- **04/11/2026, luồng D37.** Luồng này xoá bộ đệm của mọi app trước khi đăng ký và quét lại sau khi bật. Ca Telegram nằm ở mục 3. Hộp thoại `Allow “Lynk Key” to enable “Lynk Key”?` hiện và người dùng bấm "Allow". macOS ghi mục cha và mode sau 3 s. Lượt quét lại không thấy bộ đệm nào thiếu Lynk Key. Máy không đăng xuất.
- **02/11/2026, không xoá bộ đệm** (Release `22948d9`). Nút "Bật Lynk Key" chép, đăng ký (trả 0) và bật mục cha (trả 0). "+" và menu không có Lynk Key. System Settings ghi "Invalid value on inputSourceToBeEnabled" 0,8 s sau lệnh bật (mục 2.2). Sau một lần đăng xuất, Lynk Key có sẵn. Máy lúc đó còn hai mục Lynk Key từ 30/10 trong `com.apple.inputsources`, nên lần này chỉ phù hợp với "phải đăng xuất khi không xoá bộ đệm", không phải phép đo trên máy sạch.

### 1.4 Bằng chứng bằng bản thử [Máy/bản thử, 04/11/2026]

Mỗi bản thử mang một bundle ID mới và chép vào `~/Library/Input Methods`. Trạng thái đọc bằng TIS từ một tiến trình mới. Người dùng tự xem "+".
- Khi chỉ đăng ký hoặc khi đăng ký rồi bật trong một tiến trình hay ba tiến trình như Squirrel, TIS liệt kê ngay. Nhưng "+" không có bản thử và `com.apple.inputsources` rỗng.
- Khi thoát System Settings mà không xoá bộ đệm, bộ đệm không dựng lại và "+" không có bản thử.
- Khi xoá `IntlDataCache.le*` của System Settings, dù System Settings đang mở hay không, mở lại Keyboard thì bộ đệm dựng lại và "+" có mọi bản thử đã đăng ký.
- Khi xoá bộ đệm rồi bật mục cha từ một app có tên, hộp thoại hiện. Bấm "Allow" thì `com.apple.inputsources` có cả mục cha và mode.

### 1.5 Nguồn ngoài

Các nguồn nói phải đăng xuất:
- Apple DTS (06/2026, FB23026482) viết: "without the user logging off the system, System Settings doesn't pick up a new input source any more. I don't see anything that can avoid the logoff." Thread không nêu hàm TIS, hộp thoại hay cách thay thế. [Apple, diễn đàn 775526]
- msime (macOS 27.0, 27.0.1) thấy ID chưa có lúc bắt đầu phiên đăng nhập thì không vào danh sách trong phiên đó. Khởi động lại `imklaunchagent`, `TextInputMenuAgent`, `TextInputSwitcher`, `keyboardservicesd` hay `lsregister` cũng không giúp. Xoá bộ đệm `IntlDataCache` của System Settings chỉ giúp **mode mới của ID đã biết**. Dự án đó giữ thông báo đăng xuất cho ID mới. [Ngoài; PR #2492, #3738]
- Với low-talker (macOS 15.0.1), bundle chép giữa phiên đăng ký được nhưng chỉ bật được sau lần đăng nhập sau. [Ngoài]
- README hoặc trình cài của Squirrel (`RequireLogout`), macSKK, Gureum, fcitx5-macos (lần cài đầu), XKey và AquaSKK bảo đăng xuất. Trên tracker của Squirrel (macOS 15.6–26.2) và XKey (macOS 26.1, #75), người bảo trì bảo thêm tay bằng "+" hoặc đăng xuất. [Ngoài]

Các nguồn thấy nguồn mới hiện ngay:
- marinaMoji cài `.pkg` vào `/Library/Input Methods` trên máy ảo sạch macOS 27.0.1. `TISRegisterInputSource` trả 0 và `TISEnableInputSource` trả 0, nhưng mục cha vẫn `enabled=0`. Nguồn **hiện ngay trong "+"**. Người dùng tự thêm mà không đăng xuất. [Ngoài, issue #66]
- Header nói đăng ký là "so that a TISInputSourceRef can immediately be obtained" (tài liệu 2006–2008). [Apple]
- McBopomofo không đòi đăng xuất ở lần cài đầu. vChewing dừng `TextInputMenuAgent` rồi chờ 0,5 s để khỏi đăng xuất. Cả hai không có số đo trên macOS 27. msime đo thấy cách của vChewing không giúp ID mới trên 27.0. [Ngoài, mã]

Chưa tách được vì sao marinaMoji hiện ngay trong khi Squirrel, macSKK, fcitx5 và Gureum cùng cài ở `/Library/Input Methods` vẫn bảo đăng xuất. [Suy luận, cần kiểm chứng]

### 1.6 Cơ chế (giả thuyết)

- "+" và bước dựng hộp thoại đọc danh sách nguồn từ bộ đệm `IntlDataCache` của System Settings. Bộ đệm này không làm mới khi có nguồn mới đăng ký, chỉ làm mới khi đăng nhập hoặc khi file bị xoá. Lời của DTS phù hợp với giả thuyết này. [Suy luận, cần kiểm chứng]
- Một quan sát ngày 02/11/2026 phù hợp với giả thuyết. Bộ đệm của System Settings có giờ ghi 17 s sau khi `TextInputMenuAgent` khởi động lúc đăng nhập. `TextInputMenuAgent`, `TextInputSwitcher` và `imklaunchagent` là LaunchAgent của phiên. [Máy/hệ thống]
- `HIToolbox` có nhật ký "InputSourceFSEventCallback -> TISUpdateIntlFileCache" và danh sách thư mục mà thư viện theo dõi (`~/Library/Input Methods/`, `/Library/Input Methods/`…). Vậy thư viện tự dựng lại danh mục khi các thư mục này đổi. Không tìm thấy nguồn cho biết lần dựng lại đó có tới tiến trình System Settings không; DTS nói không. [Diễn giải mã máy]

### 1.7 Header và tài liệu Apple

Apple không có trang web cho họ hàm TIS (các URL đoán trả 404 ngày 03/11/2026). Nguồn chính thức duy nhất là `TextInputSources.h` trong SDK Xcode 27 [Apple]:
- `TISRegisterInputSource` chỉ đăng ký bundle trong `/Library/Input Methods/` hoặc `~/Library/Input Methods/`. Sau đó hệ thống "perform any necessary cache rebuilds so that the installer can immediately call `TISCreateInputSourceList`". Header không nhắc đăng xuất và không bảo đảm giao diện hiện nguồn.
- `TISEnableInputSource` "is mainly intended for input methods, or for applications that supply their own input sources". Nguồn phải `IsEnableCapable`. Muốn bật mode thì mục cha phải bật trước. Hàm trả `paramErr` nếu không bật được. Header không nhắc hộp thoại.
- `TISSelectInputSource` cần nguồn đã bật và chọn được. `TISDisableInputSource` gỡ nguồn khỏi giao diện hệ thống.
- Danh sách nguồn là "a snapshot ... at the time the call was made". Bật hay tắt nguồn phát thông báo `kTISNotifyEnabledKeyboardInputSourcesChanged`.
- Header không có API làm mới giao diện hay báo hệ thống quét lại thư mục. `HIToolbox.tbd` xuất `_TISEnableInputSourceWithOptions`, hàm này không có trong header.

Tra ngày 03/11/2026, các nguồn sau không có gì về cài, bật hay gỡ bộ gõ: ghi chú phát hành macOS 26, 26.1–26.6, 27 và 27.2, trang InputMethodKit và WWDC 2025–2026. Ghi chú phát hành macOS 27.1 chưa đọc được. QA1810 chỉ nói về bộ gõ kiểu palette, không áp cho Lynk Key. Hướng dẫn người dùng macOS 26 "Add or remove input sources" mới đọc qua tóm tắt tìm kiếm.

## 2. Hộp thoại "Allow … to enable …?"

### 2.1 Kết quả

- Với nguồn không thuộc hệ thống, `TISEnableInputSource` không bật trực tiếp. Hàm gửi Apple event mở System Settings kèm yêu cầu, rồi trả 0. [Diễn giải mã máy]
- System Settings hiện hộp thoại `Allow “%1$@” to enable “%2$@”?`, bản tiếng Việt là "Cho phép “%1$@” bật “%2$@”?". %1 là tên app gọi, còn %2 là tên mục cha ("Lynk Key", không phải "Lynk – Tiếng Việt"). Thân hộp thoại viết "The developer of the input source will be able to access anything you type with this input source…". Hai nút là "Don’t Allow" và "Allow". Bản tiếng Việt của thân và hai nút nằm trong chính macOS, ở `KeyboardSettings.appex/Contents/Resources/Localizable.loctable`, đọc bằng `plutil -convert json` trên macOS 27.2.1 ngày 14/12/2026. Thân là "Nhà phát triển của nguồn đầu vào sẽ có thể truy cập mọi thứ bạn nhập với nguồn đầu vào này. Dữ liệu này có thể bao gồm thông tin nhạy cảm như số thẻ tín dụng hoặc địa chỉ nhà của bạn.", còn hai nút là "Không cho phép" và "Cho phép". [Máy/hệ thống; Máy/Lynk Key]
- System Settings chỉ xử lý yêu cầu khi dựng mới extension Keyboard. Khi trang Keyboard đang mở sẵn, yêu cầu không để lại dòng nhật ký nào và không có hộp thoại. Vì vậy D37 thoát System Settings trước khi bật. [Máy/bản thử, 04/11/2026] Bốn lần thành công đều đi cùng một tiến trình extension mới. Ba lần bị bỏ qua đều rơi vào lúc trang Keyboard đang mở.
- Bấm "Don’t Allow" không để lại dấu vết nào, app chỉ thấy "chưa bật". Gửi lại yêu cầu sau khi thoát System Settings thì hộp thoại hiện lại. macOS không nhớ lần từ chối. [Máy/bản thử, 04/11/2026]
- `NSRunningApplication.terminate()` thoát được System Settings cả khi sheet Input Sources đang mở. [Máy/bản thử]
- Hình dạng hộp thoại, đo để vẽ artboard onboarding, nằm ở [`docs/internal/research/SystemSettingsReference.md`](SystemSettingsReference.md), mục "Hộp thoại xin phép bật bộ gõ".

### 2.2 Phía gọi và phía nhận [Diễn giải mã máy]

Phía gọi (`HIToolbox` trong dyld cache 27.2, `dyld_info -disassemble`):
- `TISEnableInputSource` gọi `TSMEnableInputSourceWithOptions(nguồn, 0)`. Nếu tuỳ chọn có bit giá trị 2 hoặc nguồn có `kTISPropertyInputSourceIsFromSystem`, hàm đó bật thật (`_TSMSetInputSourceEnabled`).
- Ngược lại, hàm dựng từ điển gồm `tabID` (`com.apple.IntlKeyboard`), `inputSourceToBeEnabled` (nguồn đã "flatten") và `localizedSenderName` (tên app gọi). Sau đó hàm mở System Settings qua LaunchServices kèm sự kiện, rồi trả 0.
- `IsFromSystem` có thể nghĩa "đường dẫn bundle bắt đầu bằng `/System/`". [Suy luận, cần kiểm chứng]

Phía nhận (`KeyboardSettings.appex`, `com.apple.Keyboard-Settings.extension`, hàm `handleOpenParameter(aeDesc:)`):
1. Extension giải plist của sự kiện. Nếu có `inputSourceToBeEnabled` thì nó dựng lại nguồn từ danh sách nguồn **của chính System Settings**. Không thấy nguồn thì nó ghi "Invalid value on inputSourceToBeEnabled" và dừng, không hiện hộp thoại.
2. Có nguồn thì extension ghép tiêu đề từ tên nguồn và `localizedSenderName`.
3. Một hàm của lớp này gọi `TISEnableInputSourceWithOptions(nguồn, 2)`. Hàm đó gần như chắc là nút "Allow". [Suy luận, cần kiểm chứng]
- Extension chỉ nhận khoá `inputSourceToBeEnabled`, nên không có đường nhận yêu cầu tắt hay bỏ nguồn.
- Extension có entitlement `com.apple.private.security.storage.inputsources`, sandbox và `shared-preference.read-write` gồm `com.apple.inputsources` và `com.apple.HIToolbox`.

Lệnh đọc nhật ký là `/usr/bin/log show --predicate 'process == "KeyboardSettings" AND eventMessage CONTAINS "inputSourceToBeEnabled"'`.

### 2.3 Dự án khác [Ngoài]

- McBopomofo (11/2025) ghi: "System Settings now asks the user whether to activate the IME". vChewing (macOS 12) cũng thấy hộp thoại.
- Ở low-talker (macOS 15.0.1, PR #96), hộp thoại hiện lại sau khi bấm "Không".
- Shanjie thấy hộp thoại `Allow "<caller>" to enable "Shanjie"?` trên máy ảo macOS 26.6.2.
- Ở msime (macOS 27.0), `TISEnableInputSource` cho mode trả noErr mà mode vẫn tắt, nên dự án bỏ nút "Bật". Ở marinaMoji (27.0.1), lệnh bật mục cha trả 0 ba lần mà mục cha vẫn `enabled=0`. Cả hai phù hợp với trường hợp System Settings bỏ qua yêu cầu khi nó không dựng lại được nguồn.

## 3. Bộ đệm `IntlDataCache` của từng app

### 3.1 Kết quả

- Mỗi app có sandbox (kể cả extension Keyboard của System Settings) giữ `com.apple.IntlDataCache.le*` trong `$(getconf DARWIN_USER_CACHE_DIR)<bundle ID>/` và dùng nguyên bộ đệm có sẵn, không kiểm lại. Mở lại app hay thông báo đổi nguồn đều không làm app dựng lại bộ đệm. Tiến trình không sandbox dùng bộ đệm chung ở gốc thư mục đó. Bộ đệm chung tự dựng lại. [Máy/bản thử, 04/11/2026]
- Bộ đệm bị xoá thì app dựng lại. App đã thoát dựng lại ở lần mở sau, còn app đang chạy dựng lại ở lần `TISRegisterInputSource` kế tiếp. Vì vậy thứ tự "xoá bộ đệm của mọi app → đăng ký → bật" làm app đang chạy dùng được nguồn mới mà không cần mở lại. [Máy/bản thử; Máy/Lynk Key]
- Sau một lần đăng nhập mới, mỗi app có sandbox dựng lại bộ đệm ở lần đầu đọc nguồn đầu vào, kể cả khi bộ đệm cũ không có Lynk Key. Đăng xuất không xoá các file đó. [Máy/Lynk Key, 05/11/2026]
- D37 dựa vào hai điều này. Xoá bộ đệm trước khi đăng ký là đường chính, còn đăng xuất là đường lui cho app còn lại.
- Đổi chỗ bộ gõ (giữa `~/Library/Input Methods` và `/Library/Input Methods`) cũng làm bộ đệm của app đang chạy lỗi thời như khi cài mới. Nếu chưa xoá bộ đệm thì app đang chạy không dùng được Lynk Key tới khi đăng xuất. [Máy/Lynk Key, 16/12/2026] Khi đăng ký bằng tay, dùng `scripts/research/secure-input/probe.sh --register`. Công cụ này xoá bộ đệm như D37 trước khi đăng ký.

### 3.2 Bằng chứng bằng Lynk Key thật [Máy/Lynk Key]

- **Triệu chứng (04/11/2026).** Telegram 13.1 (sandbox) không chọn được "Lynk – Tiếng Việt" từ menu nhập liệu. Vòng ⌃⌥Space cũng bỏ qua Lynk Key. Thoát rồi mở lại Telegram không đổi gì. Bộ đệm riêng của Telegram dựng lúc `~/Library/Input Methods` chỉ có bản thử, không có `LynkKeyInputMethod.app`. Chuyển hai file đó đi rồi mở lại Telegram thì Lynk Key chạy. Các nguyên nhân đã loại là sandbox nói chung, Secure Event Input và `allowedInputSourceLocales`.
- **Luồng D37 (04/11/2026).** Lượt thử đặt lại bộ đệm cũ cho Telegram, để Telegram chạy suốt rồi bấm "Bật Lynk Key". App xoá 107 file bộ đệm. Năm thư mục không liệt kê được, gồm ba của WebKit và hai của Shortcuts. Nhật ký kernel ghi `System Policy: LynkKey deny file-read-metadata`, không có yêu cầu TCC hay hộp thoại. Bộ đệm của Telegram dựng lại có Lynk Key. Chọn Lynk Key từ menu được và gõ ra "việt".
- **Đăng xuất (05/11/2026).** Một app thử có sandbox dùng bộ đệm cũ không có Lynk Key. Sau khi đăng xuất và đăng nhập, bộ đệm chung và bộ đệm của 12 tiến trình chạy lúc đăng nhập được ghi mới. Bộ đệm của app thử và của Telegram (chưa chạy) còn nguyên. Khi mở lên, cả hai app dựng lại bộ đệm ngay và thấy Lynk Key. Máy chưa khởi động lại từ 29/10.

### 3.3 Bằng chứng bằng bản thử [Máy/bản thử, 04/11/2026]

| Thao tác | Kết quả |
|---|---|
| Bật bản thử mới khi app thử có sandbox đang chạy | App nhận thông báo đổi nguồn nhưng không thấy nguồn mới. Mở lại vẫn không thấy. App mới chạy lần đầu thì thấy. |
| Xoá bộ đệm của app đang chạy (nguồn đã bật) | App không dựng lại bộ đệm và vẫn không thấy nguồn. |
| Xoá bộ đệm của app đã thoát rồi mở lại | App thấy nguồn. |
| App mới chạy với bộ đệm cũ chép từ app khác | App dùng bộ đệm đó và không thấy nguồn đã cài. |
| Xoá bộ đệm của app đang chạy, rồi `TISRegisterInputSource` | App dựng lại từ đĩa và thấy nguồn khi vẫn đang chạy. |
| Hai app có ô nhập, chỉ xoá bộ đệm của một app, rồi đăng ký và bật | App bị xoá bộ đệm chọn được nguồn và gõ ra "việt". App giữ bộ đệm cũ không chọn được, gõ ra "vieetj" như Telegram. |

Ngoài ra, một app gọi TIS lúc bất kỳ có thể dựng lại bộ đệm (vẫn cũ) giữa lúc xoá và lúc đăng ký, nên khoảng đó phải ngắn nhất có thể. Vì lý do này, D37 thêm lượt quét lại sau khi bật.

## 4. Trạng thái "đã bật"

- Nguồn bên thứ ba đã bật nằm ở `com.apple.inputsources` › `AppleEnabledThirdPartyInputSources`. Lynk Key có hai mục ở đó là mục cha và mode `….LynkKey.vi`. `com.apple.HIToolbox` › `AppleEnabledInputSources` chỉ có nguồn của Apple. [Máy/hệ thống, 02/11/2026]
- Mọi tiến trình đọc được miền này. Chỉ System Settings ghi được (mục 5.2).
- Cờ `kTISPropertyInputSourceIsEnabled` không đáng tin:
  - ngay sau `TISRegisterInputSource`, TIS báo mode đã bật trong khi danh sách lưu còn rỗng [Máy/bản thử];
  - sau khi System Settings gỡ Lynk Key bằng "–", TIS trong tiến trình mới vẫn báo `enabled=true` [Máy/Lynk Key, 02/11/2026];
  - mode Telex của Apple báo enabled=1 trong khi mục cha báo 0 [Máy/hệ thống, 30/10/2026];
  - McBopomofo, vChewing (từ macOS 12) và marinaMoji ghi cờ này có thể báo sai. msime thấy danh sách TIS không ổn định vài phút sau khi thay bundle. [Ngoài]
- Vì vậy app tính "đã bật" bằng mục lưu trong `com.apple.inputsources` (D37), còn "đang chọn" tính bằng nguồn hiện hành của TIS. `scripts/lib/InputSource.swift` của các script thử cũng đọc theo cách này.

## 5. Gỡ

### 5.1 Kết quả và cách app làm

Theo D16 (Bảo trì và gỡ cài đặt), `SystemInputMethodInstaller` gỡ theo các bước sau:
1. Sau khi người dùng xác nhận, app mở thẳng danh sách Input Sources của System Settings (`prepareUninstall()`). App không tự chuyển bàn phím và không gọi `TISDisableInputSource`.
2. App chờ tới khi `com.apple.inputsources` không còn mục cha của Lynk Key (`waitUntilRemovedFromInputSources()`), tức là khi người dùng đã bỏ "Lynk – Tiếng Việt" bằng "–".
3. Sau đó `finishUninstall` chuyển `~/Library/Input Methods/LynkKeyInputMethod.app` vào Thùng rác và yêu cầu bộ gõ thoát. Bộ gõ chỉ thoát khi bundle của nó đã rời chỗ cũ (`InputMethodLifecycle`). Bước này cũng xoá bộ đệm `IntlDataCache.le*` của System Settings để "+" không còn dòng không tên. Nếu người dùng chọn, bước này xoá cả dữ liệu App Group.
4. Nếu Lynk Key đã cài mà không có trong nguồn đầu vào thì app gỡ luôn, không mở System Settings.

Các bước trên dựa vào những điều sau:
- Nút "–" bấm được cả khi Lynk Key đang được chọn. Sau khi bỏ, macOS tự chuyển sang U.S. [Máy/Lynk Key, 04/11/2026, qua trợ năng] Vì vậy app không chọn trước một bàn phím khác. Sheet chỉ nhắc chọn bàn phím khác khi nút "–" bị mờ, để phòng bản macOS chưa đo (D16).
- Bundle phải còn tới khi mục cha hết khỏi `com.apple.inputsources`. Nếu xoá bundle trước thì mục thành ẩn. Mục ẩn không hiện ở menu, "+", danh sách bên trái hay ⌃Space, nên người dùng không bỏ được. [Máy/bản thử, 04/11/2026]
- Bấm "–" ở "Lynk – Tiếng Việt" khi "Lynk – English" cũng đang bật thì mục cha và mode tiếng Việt biến mất, còn mục của mode tiếng Anh ở lại mà System Settings không hiện. [Máy/Lynk Key, 23/12/2026, macOS 26.5] Vì vậy app chỉ coi một mode là đang bật khi mục cha còn đó (`enabledIDs(of:in:)`). Cài lại khi còn mục ẩn đó thì bấm Allow cho mục cha chỉ bật lại tiếng Anh; gọi tiếp `TISEnableInputSource` cho mode tiếng Việt sau khi thoát System Settings thì mode đó bật sau 1,8 tới 2,7 giây mà không cần bấm Allow lần nữa. [Máy/Lynk Key, 23/12/2026] Mỗi lời gọi mở System Settings một lần, nên khi còn mục ẩn thì `enable()` hỏi mode tiếng Việt trước, và chỉ hỏi mục cha khi mục đó chưa được ghi cùng. Hỏi mode trước có ghi luôn mục cha hay không thì chưa đo.
- Mục ẩn dọn được. Cài lại đúng bundle ID thì nguồn bật ngay, không hỏi. Bấm "–" khi đó thì cả mục cha và mode biến mất, không cần tiến trình bộ gõ đang chạy. [Máy/bản thử, 04/11/2026] msime thấy "–" không có tác dụng khi tiến trình bộ gõ bị chặn khởi động (PR #3775). [Ngoài]
- Bỏ bundle rồi xoá bộ đệm của System Settings thì TIS thôi liệt kê và "+" sạch. Chỉ bỏ bundle thì "+" còn một dòng không tên. [Máy/bản thử, 04/11/2026] Gỡ bằng Lynk Key thật mà không xoá bộ đệm (02/11/2026) thì "+" còn một dòng trống tới lần đăng xuất. [Máy/Lynk Key]
- Bộ đệm riêng của các app khác vẫn nhớ bộ gõ đã gỡ; hậu quả chưa đo (mục 10.7).
- Cách gỡ tự động không cần "–" đã cân nhắc và bị loại. Với cách đó, mọi chỗ người dùng thấy đều sạch nhưng mục "đã bật" còn ẩn. Cài lại thì macOS bật Lynk Key ngay không hỏi (D16).

### 5.2 Vì sao app không tự bỏ được mục

- `TISDisableInputSource` từ Lynk Key trả 0 cho mode và mục cha, nhưng nhật ký ghi `System Policy: LynkKey deny(1) user-preference-write com.apple.inputsources`. cfprefsd từ chối ghi, nên hai mục còn nguyên. [Máy/Lynk Key, 02/11/2026] `defaults import` từ một script cũng bị từ chối dù trả 0.
- Câu nhật ký của cfprefsd nói ghi miền này cần "user-preference-write or file-write-data sandbox access". Chính sách sandbox nền tảng chặn cả tiến trình không sandbox. Quyền Unix của file cho người dùng ghi. Chỗ chặn là chính sách, không phải quyền file. [Máy/hệ thống]
- Trên máy phát triển, chỉ `KeyboardSettings.appex` có entitlement `com.apple.private.security.storage.inputsources` (quét `/System`, `/usr`, cryptex OS, 04/11/2026). Luật của System Policy biên dịch trong kernel, nên không loại trừ được tiến trình hệ thống khác. Bên thứ ba không xin được entitlement `com.apple.private.*` (Quinn, DTS, thread 756747; TN3125). [Máy/hệ thống; Apple]
- `TISDisableInputSource` và `TSMDisableInputSource` là một đường và ghi thẳng qua CFPreferences trong tiến trình. Đường này không có nhánh nhờ System Settings như Enable. [Diễn giải mã máy]
- Dự án khác cũng đo thấy như vậy. Arion (macOS 26.6.2) và msime (macOS 27) chuyển sang bắt người dùng bấm "–" trước khi xoá bundle. Shanjie (26.6.2) thấy mục còn sau khi xoá bundle. Trong các cask Homebrew của bộ gõ (squirrel-app, macskk, mcbopomofo, gureumkim, aquaskk, xkey, keyman…), không cask nào đụng `com.apple.inputsources`. [Ngoài]

Các hướng đã xét (04/11/2026, chỉ đọc):

| Hướng | Trên 27.2 | Vì sao không dùng |
|---|---|---|
| `TISDisableInputSource`/`TSMDisableInputSource` từ app, tiến trình con hay chính bộ gõ | không có tác dụng | Hàm trả 0 mà không làm gì (Lynk Key; Arion; msime). |
| `defaults`/CFPreferences, kể cả chạy root | Bị từ chối với tài khoản người dùng. Root chưa đo. | N4 (Không tự đổi cài đặt hệ thống). Lynk Key không xin quyền quản trị (D6 (Phát hành), D37). |
| Sửa thẳng file plist | nhiều khả năng bị chặn | cfprefsd có thể ghi đè. Hỏng file là mất cả danh sách nguồn. |
| Nhờ System Settings (Apple event, URL, AppleScript, App Intents) | không có | Chỉ có đường xin **bật**. |
| Dịch vụ XPC `com.apple.hiservices-xpcservice` | không thử | Đây là API riêng không tài liệu và vượt một lớp bảo vệ. |
| Hồ sơ cấu hình | không | Hồ sơ phải cài trong System Settings, nhiều bước hơn "–". Hồ sơ cũng không có khoá nguồn đầu vào. |
| Tự động bấm "–" bằng trợ năng | làm được | Cách này cần quyền Accessibility (Lynk Key không xin, N4) và vỡ theo bản macOS. |
| Full Disk Access | chưa biết | Quyền này quá tay khi chỉ dọn một mục (mục 10.6). |
| **Người dùng bấm "–"** rồi app mới xoá bundle | **có** | Đây là đường hiện hành (D16). |
| Mục đã ẩn: cài lại cùng ID, bấm "–", rồi xoá | **có** (bản thử) | Đây là đường cứu khi bundle đã bị xoá trước. |

## 6. Nâng cấp

App nâng cấp bộ gõ như sau (D7 (Cập nhật và loại bản dựng), D37; `SystemInputMethodInstaller.reconcile()`):
- Mỗi lần mở, bản chủ so mã băm chữ ký của bộ gõ đã cài với bản nhúng. Khác nhau thì bản chủ thay. Bản chủ không so số phiên bản.
- Bản chủ chép bản mới vào chỗ tạm trong cùng thư mục, gỡ quarantine, kiểm chữ ký, rồi đổi chỗ bằng một lần đổi tên. Bản chủ không ghi đè từng file lên bundle đang chạy, vì tiến trình cũ còn ánh xạ mã của nó. [Suy luận, cần kiểm chứng; vChewing cũng chép tạm rồi đổi chỗ]
- Bộ gõ cũ nhận yêu cầu thoát qua thông báo Darwin (`InputMethodLifecycle`). Quá hạn thì app dừng tiến trình bộ gõ của chính Lynk Key, không đụng tiến trình nào khác. Khi bộ gõ cũ đang chạy lúc thay, app chạy bản mới ngay sau khi bản cũ thoát. Cách chạy nằm ở [`docs/internal/Architecture.md`](../Architecture.md) mục "Khởi chạy bộ gõ", còn lý do nằm ở [`IMKCapabilities.md`](IMKCapabilities.md) mục 4.5.
- **App chủ chạy bộ gõ mới bằng `/usr/bin/open -g -j`, không bằng `NSWorkspace.openApplication`.** Trên macOS 27, một app nền do một app khác mở qua LaunchServices bị tính là việc chạy nền của app đã mở nó. Apple không có tài liệu về luật gán này. Diễn đàn nhà phát triển chỉ có báo cáo của người dùng và lời khuyên dùng `SMAppService` cho helper ([thread 835214](https://developer.apple.com/forums/thread/835214), [thread 848726](https://developer.apple.com/forums/thread/848726)). [Máy/Lynk Key]
  - Đo ngày 01/12/2026, máy M1 Pro, macOS 27.2.1, bản Debug của Lynk Key, 3 lượt mỗi cách. Sau mỗi lần thay, LynkKey.app mở 3 giây rồi thoát.
  - Với `NSWorkspace`, `backgroundtaskmanagementd` ghi `itemWithAppURL: …/LynkKey.app/, type=background tasks`. Login Items & Extensions có mục "Lynk Key - background tasks" (`sfltool dumpbtm`). macOS cũng hiện thông báo chạy nền một lần. Sau khi LynkKey.app thoát, LaunchServices giữ mục của nó ở trạng thái `exited-with-subordinates` với bộ gõ là app con (`lsappinfo`). Dock vì thế vẫn hiện Lynk Key với mục "Stop Running in Background" (3/3 lượt).
  - Với `open`, macOS không ghi mục chạy nền nào và không giữ mục của LynkKey.app (0/3 lượt). Thời gian từ lúc bộ gõ cũ thoát tới lúc bộ gõ mới sẵn sàng là 0,74–0,98 giây, so với 0,72–0,94 giây với `NSWorkspace`.
  - Một app thử có bundle ID riêng mở bộ gõ đã cài theo ba cách và cho cùng kết quả. `NSWorkspace` tạo mục chạy nền cho app thử, `open` không tạo mục nào, còn chạy thẳng file thực thi thì macOS ghi mục chạy nền cho chính bộ gõ. Ở cả ba cách, bộ gõ ghi `origin=system` và không mở app chủ.
  - `open` thoát ngay khi LaunchServices nhận yêu cầu, trước khi tiến trình bộ gõ chạy (0,39–0,66 giây trước, khi bundle vừa được thay). Vì vậy app chủ chờ tới khi bộ gõ có trong `NSWorkspace.runningApplications` rồi mới báo đã chạy.
- Bản chủ gọi lại `TISRegisterInputSource`, lời gọi này vô hại. Bản chủ không đổi trạng thái bật hay chọn. ID giữ nguyên thì lựa chọn của người dùng còn nguyên.
- Theo D37, các định danh không được đổi giữa các bản. Đổi bundle ID tại chỗ (30/10/2026, Lynk Key thật) làm bộ đệm TIS lệch. ID nguồn mới nhưng `kTISPropertyBundleID` vẫn cũ. Thêm nguồn thì nguồn không kích hoạt được tới khi đăng xuất. [Máy/Lynk Key]

App không làm hai việc sau:
- App không dừng `imklaunchagent`, vì dừng tiến trình này làm app đang gõ mất kết nối với mọi bộ gõ tới khi mở lại app (ghi chú trong mã vChewing). [Ngoài]
- App không dừng `TextInputMenuAgent`, `CursorUIViewService` và `TextInputSwitcher`, dù msime và vChewing có dừng. Hai tiến trình đầu giữ ảnh biểu tượng cũ tới khi khởi động lại hoặc đăng xuất [Máy/Lynk Key, 30/10/2026], nên biểu tượng và tên giữ nguyên giữa các bản. Bản nào đổi thì ghi chú phát hành nói "đăng xuất để thấy biểu tượng mới".

## 7. Vì sao app chủ không sandbox

D37 chọn app chủ không sandbox. Bộ gõ vẫn sandbox và không có mạng (N2 (Bộ gõ không có quyền mạng)). App Group giữ nguyên: `scripts/selftest/app-group.sh` đạt với app chủ không sandbox ngày 30/10/2026.

- **Quarantine.** Sandbox luôn gắn quarantine lên file app tạo ra (kể cả `move`). App có sandbox không gỡ được quarantine. Theo Quinn (DTS, thread 811450, 701687), một tiến trình sandbox "không thể tạo file thực thi không bị quarantine". Bộ gõ chép vào sẽ mang quarantine và có thể bị App Translocation. Trình cài McBopomofo có mã chờ hết translocation, còn vChewing gỡ quarantine sau khi chép. [Apple; Ngoài]
- **Dừng app khác.** Tài liệu của `NSRunningApplication.terminate()` và `forceTerminate()` ghi: "Sandboxed applications can't use this method to terminate other applications". [Apple]
- Ngoại lệ thư mục `com.apple.security.temporary-exception.files.home-relative-path.read-write` cho `/Library/Input Methods/` vẫn để lại hai vướng trên. Notarize không phải App Review. Notarize yêu cầu Developer ID, Hardened Runtime, secure timestamp và không có `get-task-allow`. [Apple]
- Bộ gõ có sandbox gọi `TISSelectInputSource` thì TIS báo nguồn đã đổi. Nhật ký sandbox có `deny mach-lookup com.apple.tsm.portname`, nhưng lượt đó không kiểm ô gõ có đổi bộ gõ hay không. Khi gọi từ tiến trình khác, ô gõ giữ bộ gõ cũ (`0bf8d3f`), nên chưa chứng minh được lời từ chối đó là nguyên nhân. [Máy/Lynk Key, 30/10/2026; 10/11/2026]

| Phương án | Vướng |
|---|---|
| App chủ sandbox + ngoại lệ thư mục | Quarantine không gỡ được. App không dừng được tiến trình cũ. |
| Người dùng chọn thư mục bằng `NSOpenPanel` | `~/Library` bị ẩn. File vẫn mang quarantine. App vẫn không dừng được tiến trình. |
| App chủ sandbox + XPC service không sandbox lo cài (như Sparkle) | Phải thêm tiến trình, giao thức và ký riêng. Đây là phương án dự phòng nếu sau này muốn app chủ sandbox. |
| **App chủ không sandbox** (D37) | App có mạng (Sparkle, danh sách tương thích) mất lớp sandbox. |
| `.pkg` (Squirrel, macSKK, Gureum, fcitx5) | Cách này cần mật khẩu quản trị, trái D6 và D16. |
| Cask `input_method` | Bộ gõ nằm trong `LynkKey.app`, nên rút ra làm hỏng chữ ký app chủ [Suy luận]. Cách này cũng trùng việc với Sparkle. |

XKey, McBopomofo và vChewing đều có trình cài không sandbox. Không thấy dự án nào dùng app chủ sandbox kèm ngoại lệ thư mục. [Ngoài]

**Homebrew.** Cask chỉ khai `app` (D37) và không dùng stanza `input_method`. `zap` xoá Group Container, các container và tuỳ chọn. Stanza `uninstall quit:` gửi Apple event thoát. `zap` chỉ chạy với `--zap`. [Ngoài, Homebrew Cask Cookbook]

## 8. Bộ gõ tiếng Việt cũ cần phát hiện

Mục này phục vụ bước 1 của D14 (Onboarding). Bundle ID lấy từ `Info.plist` của bản phát hành tải từ URL trong cask Homebrew. Bản tải về chỉ giải nén hoặc mount chỉ đọc, không chạy. [Ngoài, 30/10/2026]

| Bộ gõ | Bundle ID app chính | Tiến trình | Bản | Thoát | Tự chạy khi đăng nhập |
|---|---|---|---|---|---|
| OpenKey | `com.tuyenmai.openkey` | `OpenKey` | 2.0.5 | biểu tượng trên thanh menu › "Thoát" (⌘Q) | tuỳ chọn "Khởi động cùng macOS" trong "Bảng điều khiển…"; helper `com.tuyenmai.OpenKeyHelper`, thêm `com.tuyenmai.OpenKeyUpdate` |
| EVKey | `com.lamquangminh.evkey` (file `EVKeyMac.app`) | `EVKey` | 3.3.10 | có chuỗi "Quit EVKey" | helper `com.lamquangminh.evkeyhelper` |
| GoTiengViet | `com.trankynam.GoTiengViet` | `GoTiengViet` | 2.4 (có sandbox) | có chuỗi "Quit GoTiengViet" | chưa rõ |
| XKey | `com.codetay.XKey`; kèm bộ gõ IMK `com.codetay.inputmethod.XKey` (tiến trình `XKeyIM`) | `XKey` | 1.2.25 | "Thoát XKey" | tuỳ chọn "Khởi động cùng hệ thống" |
| PHTV | `com.phamhungtien.phtv` | `PHTV` | 3.7.1 | có chuỗi "Quit PHTV" | tuỳ chọn "Khởi động cùng macOS" (`SMAppService`) |
| Gõ Nhanh | `org.gonhanh.GoNhanh` | `GoNhanh` | 1.0.165 | chưa rõ nhãn | có "Launch at login" |
| GoKey (goxkey) | `com.goxkey.app` (theo `Cargo.toml`, chưa kiểm bản build) | — | 0.3.1 | — | — |
| Bộ gõ tiếng Việt của Apple | `com.apple.inputmethod.VietnameseIM`; mode `….VietnameseTelex`, `….VietnameseSimpleTelex`, `….VietnameseVNI`, `….VietnameseVIQR`; bàn phím `com.apple.keylayout.Vietnamese` | nguồn đầu vào, không chạy nền | — | — | — |

- UniKey không có app macOS (engine của UniKey nằm trong bộ gõ tiếng Việt của macOS, unikey.org). VietKey không có bản macOS. Laban Key chỉ có bản Android, iOS và ChromeOS. Cask `openkey` và `evkey` đã disabled trên Homebrew nhưng người dùng cũ còn cài.
- Bộ gõ chặn phím bằng event tap (mọi bộ gõ trong bảng trừ của Apple) biến đổi phím bất kể nguồn nào đang chọn, nên gõ chồng với Lynk Key. App tìm các bộ gõ này bằng `NSWorkspace.shared.runningApplications` và so `bundleIdentifier` chứ không so tên tiến trình. App chỉ xét tiến trình của người dùng hiện tại.
- Bộ gõ IMK khác (Telex của Apple, `XKeyIM`) chỉ xử lý phím khi chính nó được chọn, nên không gõ chồng. App tìm chúng bằng TIS, tức nguồn đang bật có ngôn ngữ `vi` khác Lynk Key. Với loại này, app chỉ nhắc nhẹ.
- Mục đăng nhập của app khác không có API công khai để đọc. Hướng dẫn tắt theo N4 như sau. Người dùng tắt "Khởi động cùng macOS" trong app đó trước, vì helper sẽ mở lại app, rồi mới bấm "Thoát". Nếu app còn tự chạy thì tắt trong General › Login Items & Extensions. App không tự thoát app khác.

## 9. Bộ gõ khác làm gì [Ngoài, mã nguồn]

| Dự án | Cách cài và bật |
|---|---|
| Squirrel | Cài `.pkg` vào `/Library/Input Methods`. `postinstall` dừng bản cũ, đăng ký khi chưa mode nào bật, rồi bằng tiến trình mới dưới tên người dùng bật **mode** và chọn mode đó. Gói đặt `RequireLogout`. |
| McBopomofo | Trình cài chép vào `~/Library/Input Methods`, đăng ký nếu TIS chưa thấy và **luôn** bật **mục cha**. Trình cài không chọn nguồn. |
| vChewing | Trình cài chép, gỡ quarantine, dừng bản cũ, dừng `TextInputMenuAgent` và chờ 0,5 s, đăng ký, rồi bật **từng mode**. Trình cài không dừng `imklaunchagent`. |
| XKey (tiếng Việt, IMK) | Trình cài chép `XKeyIM.app`, đăng ký, **không bật**, rồi mở System Settings › Keyboard để người dùng tự thêm. |
| macSKK, Gureum, fcitx5-macos | Trình cài cài bộ gõ nhưng không gọi TIS lúc cài. Người dùng tự thêm. |
| msime | Dự án không có nút "Bật", vì nút đó không có tác dụng trên macOS 27. Thay vào đó, msime hướng dẫn người dùng, mở System Settings và kiểm lại định kỳ. |
| marinaMoji (Mozc) | Cài `.pkg` vào `/Library/Input Methods`. `postinstall` chạy dưới tên người dùng (mục 1.5). |
| tabulador | Đăng ký rồi tra `TISCreateInputSourceList` ngay trong tiến trình chạy lâu thì nhận NULL. Dự án sửa bằng cách thử lại. Khoá `ComponentInvisibleInSystemUI = true` làm nguồn biến khỏi "+". Lynk Key không đặt khoá này. |

- Không dự án nào chờ `kTISNotifyEnabledKeyboardInputSourcesChanged` khi cài hay dừng `imklaunchagent`.
- Lynk Key chỉ bật khi người dùng bấm "Bật Lynk Key" (N4) và không chọn Lynk Key sau khi bật. Cách này thận trọng hơn Squirrel, McBopomofo và vChewing, ngang với XKey và msime.

**Mở đúng màn hình System Settings.** Hai URL là `x-apple.systempreferences:com.apple.Keyboard-Settings.extension` (thêm `?InputSources` để mở thẳng danh sách) và `…:com.apple.LoginItems-Settings.extension`. `KeyboardSettings.appex` trên 27.2 khai báo `allowsXAppleSystemPreferencesURLScheme = true`. Apple không công bố danh sách URL, nên phải thử lại trên từng bản macOS. [Máy/hệ thống; Suy luận]

## 10. Câu hỏi còn mở

### 10.1 Các bản macOS khác và bản ký Developer ID
Bật không đăng xuất và hộp thoại "Allow" mới đo trên macOS 27.2 với bản Debug và trên macOS 15.8.1 (máy Intel) với bản Release ký Apple Development (mục 1.2). Cần đo macOS 14, macOS 26 và bản ký Developer ID đã notarize (`docs/internal/Roadmap.md`, mục M12).

### 10.2 Vì sao System Settings không dựng lại được nguồn
Nhật ký "Invalid value on inputSourceToBeEnabled" xuất hiện ở Lynk Key ngày 02/11/2026 khi không xoá bộ đệm và ở bản thử ngày 03/11/2026. Nhật ký này phù hợp với giả thuyết bộ đệm của System Settings chưa có nguồn (mục 1.6). Không tìm thấy nguồn Apple.

### 10.3 Luật `.inputmethod.` trong bundle ID
TIS không liệt kê bản thử có ID không chứa `.inputmethod.`, cả trước lẫn sau một lần đăng nhập. ID có chuỗi đó thì TIS liệt kê ngay. [Máy/bản thử, 03/11/2026] Chuỗi có trong `HIToolbox` cạnh nhật ký `TISFileInterrogator`, nhưng không xác định được chỗ dùng. Mẫu IMKit của ensan-hcl dặn đặt ID có `.inputmethod.`. Mọi ID IMK đã gặp đều có chuỗi này. Không tìm thấy nguồn Apple. Lynk Key giữ `com.waynedevvn.lynkkey.inputmethod.LynkKey` (D24 (Tên và định danh)).

### 10.4 Bộ gõ notarize mang quarantine
Chưa rõ bộ gõ đã notarize mà mang quarantine có chạy không và có bị translocate không. Câu hỏi này chỉ liên quan tới phương án app chủ sandbox (mục 7). App chủ của Lynk Key gỡ quarantine trước khi đặt bộ gõ vào chỗ.

### 10.5 Mục ẩn sau đăng xuất
Chưa rõ mục ẩn (bundle đã xoá, mục còn trong `com.apple.inputsources`) có hiện lại ở đâu sau một lần đăng nhập không. msime và Shanjie cho thấy mục không tự mất. Muốn đo thì cần tạo một mục ẩn mới.

### 10.6 Vì sao ml-ime ghi được `com.apple.inputsources`
ml-ime (macOS 26.5.2, 26.6.2) ghi miền này bằng `defaults write` trong khi Arion (26.6.2) và máy phát triển (27.2) bị chặn. Có thể Terminal của họ có Full Disk Access hoặc lệnh chặn mới có ở 27 [Suy luận, cần kiểm chứng]. Full Disk Access của Terminal trên máy phát triển đang bật (04/11/2026), nhưng không biết lần `defaults import` bị từ chối chạy trong app nào. Vì vậy hướng này chưa đóng được. Câu hỏi này chỉ để chẩn đoán, không vào sản phẩm.

### 10.7 Bộ đệm riêng của từng app: phần chưa đo
- Khởi động lại máy có làm như đăng xuất không.
- Tiến trình dùng năm thư mục được bảo vệ (WebKit, Shortcuts) có giữ bộ đệm cũ không, có ô nhập chữ nào bị ảnh hưởng không.
- Sau khi gỡ, bộ đệm của các app còn nhắc `LynkKeyInputMethod.app` có hậu quả gì.

### 10.8 Ghi chú phát hành và tracker chưa đọc được
Chưa đọc được ghi chú phát hành macOS 27.1 và ghi chú bản beta. Tracker của fcitx5-macos và AquaSKK cũng chưa đọc được.

### 10.9 Secure Input và chỗ cài bộ gõ

Khi một app giữ Secure Input, macOS chỉ cho chọn nguồn của Apple, bàn phím (keyboard layout) và bộ gõ nằm ở `/Library/Input Methods` do root sở hữu. Lynk Key cài ở `~/Library/Input Methods` theo D37 (Cài bộ gõ), nên xám trong menu nguồn ở mọi app. Lynk Key đang được chọn sẵn vẫn gõ được. Thao tác bị chặn là chọn lại Lynk Key. Ca hay gặp là ô mật khẩu chuyển nguồn về U.S., rồi người dùng không chọn lại được Lynk Key cho tới khi app nhả Secure Input ([`Troubleshooting.md`](../Troubleshooting.md) mục "Lynk – Tiếng Việt" bị xám). D37 chấp nhận hệ quả này, vì cài cho cả máy cần quyền quản trị mỗi lần cài, cập nhật và gỡ.

**Đo trên Lynk Key thật** (16/12/2026, máy M3 Max, macOS 27.2, bản Release `a8f9234`, TextEdit). [Máy/Lynk Key] Câu thử là "Daaus gox tieengs Vieetj raats toots " → "Lynk Key gõ tiếng Việt rất tốt ". Lượt đo gõ câu này sau khi chuyển sang U.S. rồi chọn lại nguồn bằng phím tắt "Select next source in Input menu", trong lúc `scripts/research/secure-input/probe.sh --hold` giữ Secure Input. Cột thứ hai là danh sách nguồn mà HIToolbox cho chọn khi Secure Input bật (`probe.sh --list`).

| Chỗ cài | Có trong `--list` | Menu cho chọn khi Secure Input bật | Chọn lại rồi gõ khi Secure Input bật |
|---|---|---|---|
| `~/Library/Input Methods` (D37) | không | không | trượt 1/1, chữ ra thô |
| `/Library/Input Methods`, chủ sở hữu là người dùng | có | không | Chưa có số dùng được, vì lượt đo bản này chuyển chỗ giữa phiên khi chưa xoá bộ đệm. |
| `/Library/Input Methods`, chủ sở hữu root | có | có | Đạt 4/4. Chọn trong menu đạt 3/3. |
| Telex của Apple (đối chứng) | có | có | đạt 2/2 |

- Số đo của bản ở `/Library` do root sở hữu lấy sau một lần đăng nhập mới. Bộ gõ chuyển chỗ giữa phiên mà chưa xoá bộ đệm nguồn của từng app thì app không chọn được bản ở chỗ mới (mục 3). Vì vậy các lệnh đo lại dưới đây đăng ký bằng `probe.sh --register`. Công cụ này xoá bộ đệm như D37 trước khi đăng ký.
- Theo dự án Yahoo KeyKey 2, hàm quyết định là `_islGetInputSourceIsSecureCandidate` (macOS 27.0). Cũng theo dự án đó, chữ ký, entitlement, khoá Info.plist và mode ASCII không đổi kết quả. Dự án đó chỉ nói tới đường dẫn, còn phép đo ở trên cho thấy chủ sở hữu root cũng cần. [Ngoài] Info.plist và entitlement của Telex Apple (`VIM_Extension.appex`) không có khoá nào về Secure Input. [Máy/hệ thống]

Lệnh để đo lại:
- Để chuyển bộ gõ sang chỗ mới, chạy AppleScript với quyền quản trị: `do shell script "/bin/mv '<~/Library/Input Methods/LynkKeyInputMethod.app>' '/Library/Input Methods/' && /usr/sbin/chown -R root:wheel '/Library/Input Methods/LynkKeyInputMethod.app'" with administrator privileges`. Sau đó chạy `notifyutil -p com.waynedevvn.lynkkey.inputmethod.LynkKey.quitRequested`, `probe.sh --register '/Library/Input Methods/LynkKeyInputMethod.app'` và `open '/Library/Input Methods/LynkKeyInputMethod.app'`, vì macOS không tự chạy bản ở chỗ mới. Không mở LynkKey.app trong lúc đo, vì bản chủ chép lại bộ gõ vào `~/Library`.
- Để gõ thử, chạy `probe.sh --hold 150 &` và chờ dòng "Đang giữ Secure Input", rồi chạy `scripts/selftest/typing/run.sh --apps textedit --input-method '/Library/Input Methods/LynkKeyInputMethod.app' --keys "{source:us}Good {source:lynkkey}Daaus gox tieengs Vieetj raats toots " --expect "Good Lynk Key gõ tiếng Việt rất tốt " --delay 80`. Xong thì dừng `--hold` bằng `kill` lên pid của script.
- Để trả bộ gõ về chỗ cũ, chạy `chown -R <uid>:<gid>` và `mv` về `~/Library/Input Methods` với quyền quản trị, gửi lại thông báo thoát, rồi chạy `probe.sh --register` và `open` với đường dẫn cũ. Kiểm bằng một app đang chạy từ trước, không chỉ app vừa mở.

## Nguồn

Mã nguồn tham khảo đọc ngoài repo. Lynk Key không chép mã nào từ đó. Các commit đọc ngày 02/11/2026 là Squirrel d220b92, McBopomofo 257da53, vChewing-macOS 8c1bb72, macSKK c812585, Gureum 46c62e5, fcitx5-macos 3466612 và XKey 398e78e. goxkey b197c57 và OpenKey 89c2fd3 đọc ngày 30/10/2026.

**Apple**
- Header SDK: `/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/TextInputSources.h` và `HIToolbox.tbd` cùng SDK.
- Apple Developer Forums, thread 775526 "Avoiding logoff when installing new/modified InputMethodKit input source" (DTS, 06/2026): https://developer.apple.com/forums/thread/775526
- Apple Developer Forums, sandbox và quarantine (Quinn): https://developer.apple.com/forums/thread/811450 , https://developer.apple.com/forums/thread/701687
- Apple, App Sandbox Temporary Exception Entitlements: https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/AppSandboxTemporaryExceptionEntitlements.html
- Apple, Notarizing macOS software before distribution: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution
- Apple, `NSRunningApplication.terminate()` / `forceTerminate()`: https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate() ; https://developer.apple.com/documentation/appkit/nsrunningapplication/forceterminate()
- Apple, `NSWorkspace.runningApplications`: https://developer.apple.com/documentation/appkit/nsworkspace/runningapplications
- Apple, `LSFileQuarantineEnabled`: https://developer.apple.com/documentation/bundleresources/information-property-list/lsfilequarantineenabled
- Ghi chú phát hành macOS: https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes ; `…/macos-27_2-release-notes` ; `…/macos-26-release-notes` ; `…/macos-26_1-release-notes` đến `…/macos-26_6-release-notes` (bản `.json` dưới `https://developer.apple.com/tutorials/data/documentation/macos-release-notes/`)
- Apple, trang InputMethodKit: https://developer.apple.com/documentation/inputmethodkit
- Apple, QA1810: https://developer.apple.com/library/archive/qa/qa1810/_index.html
- Apple, hướng dẫn macOS 26 về nguồn đầu vào (chỉ qua tóm tắt tìm kiếm): https://support.apple.com/en-kz/guide/mac-help/mchl84525d76/26/mac/26
- Apple Developer Forums, entitlement riêng của Apple (Quinn, DTS, 06/2024): https://developer.apple.com/forums/thread/756747 ; TN3125: https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles
- Apple, Apple Events Entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.automation.apple-events ; `NSAppleEventsUsageDescription`: https://developer.apple.com/documentation/bundleresources/information-property-list/nsappleeventsusagedescription ; `AXIsProcessTrustedWithOptions(_:)`: https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions
- Apple Support, Accessibility: https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac ; hồ sơ cấu hình: https://support.apple.com/guide/mac-help/mh35561/mac ; `man profiles` (macOS 27.2)
- Apple, device-management, khai báo Keyboard Settings: https://github.com/apple/device-management/blob/release/declarative/declarations/configurations/keyboard.settings.yaml
- Apple Developer Forums (người dùng, 2020), GUI scripting nhạy với thay đổi giao diện: https://developer.apple.com/forums/thread/131014

**Hệ thống macOS 27.2 (đọc trên máy)**
- `/System/Library/ExtensionKit/Extensions/KeyboardSettings.appex` (`Localizable.loctable`, binary, entitlement); `LoginItems.appex`, `GeneralSettings.appex` (`.loctable`).
- `HIToolbox` trong dyld cache `/System/Volumes/Preboot/Cryptexes/OS/System/Library/dyld/dyld_shared_cache_arm64e*`.
- `com.apple.hiservices-xpcservice.xpc` trong `HIServices.framework`; `/System/Library/CoreServices/UAUPlugins/TextInputSourceUAU.bundle`; `/System/Applications/System Settings.app/Contents/Resources/SettingsAppleScript.sdef`; nhật ký cfprefsd 02/11/2026.

**Ngoài**
- Homebrew Cask Cookbook: https://docs.brew.sh/Cask-Cookbook ; cask JSON: https://formulae.brew.sh/api/cask/{openkey,evkey,gotiengviet,xkey,phtv,gonhanh}.json ; https://formulae.brew.sh/api/cask/{squirrel-app,macskk,mcbopomofo,gureumkim,aquaskk,xkey,keyman,google-japanese-ime,sogouinput,wetype,openkey,evkey}.json (04/11/2026)
- Sparkle, Sandboxing: https://sparkle-project.org/documentation/sandboxing/
- Squirrel: https://github.com/rime/squirrel ; issue #1083, #1082, #1169
- McBopomofo: https://github.com/openvanilla/McBopomofo
- vChewing: https://github.com/vChewing/vChewing-macOS
- macSKK: https://github.com/mtgto/macSKK
- fcitx5-macos: https://github.com/fcitx-contrib/fcitx5-macos
- Gureum: https://github.com/gureum/gureum
- XKey: https://github.com/xmannv/xkey ; issue #75 https://github.com/xmannv/xkey/issues/75
- AquaSKK: https://github.com/codefirst/aquaskk
- msime: https://github.com/metasequoiaime/msime — PR #2492, #2481, #3738, #3765, #3775
- marinaMoji, issue #66: https://github.com/marinaMoji/marinaMoji/issues/66
- tabulador, PR #9: https://github.com/glrodasz/tabulador/pull/9
- low-talker, PR #96: https://github.com/brandon-fryslie/low-talker/pull/96
- Mẫu IMKit của ensan-hcl: https://github.com/ensan-hcl/macOS_IMKitSample_2021
- logcg (Mojave): https://www.logcg.com/en/archives/3263.html
- OpenKey: https://github.com/tuyenvm/OpenKey ; goxkey: https://github.com/huytd/goxkey
- UniKey trên macOS: https://www.unikey.org/en/apple.html
- Arion: https://github.com/AstraFoundry/Arion
- ml-ime, PR #90: https://github.com/lexoliu/ml-ime/pull/90
- qingjian, issue #209: https://github.com/qingjian-team/qingjian/issues/209
- tisutil (Divvun): https://github.com/divvun/tisutil
- Shanjie: https://github.com/Nanako0129/shanjie
- Late Night Software, AppleScript và System Settings trên Ventura: https://forum.latenightsw.com/t/applescripts-not-working-on-new-system-settings-on-macos-ventura/3986
- Yahoo KeyKey 2, PR #144 "install for all users, so secure input can't grey KeyKey out" (27/09/2026) và issue #134: https://github.com/teddychan/yahoo-keykey-2/pull/144, https://github.com/teddychan/yahoo-keykey-2/issues/134
