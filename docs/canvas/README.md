# Bản chụp canvas thiết kế

Ảnh chụp các artboard trên mọi trang của canvas mockup, để xem thiết kế đã duyệt mà không cần mở canvas trên claude.ai. Canvas vẫn là nơi sửa thiết kế (`Apps/LynkKey/CLAUDE.md`); thư mục này chỉ là bản chụp, sinh bằng `scripts/design/render-canvas.sh`, không sửa tay.

- `*.png`: ảnh chụp từng artboard.
- `src/*.dc.html`: nguồn của artboard (nội dung, câu chữ chính xác); đọc file này thay cho canvas.
- `canvas.json`: vị trí, kích thước và tiêu đề các artboard.

## Thiết lập Lynk Key

- [Thiết lập Lynk Key – bước 1: tắt bộ gõ cũ](OnboardingConflict.png) · [nguồn](src/OnboardingConflict.dc.html)
- [Thiết lập Lynk Key – trước bước 1: chuyển Lynk Key vào Applications (bản không phải bản chủ, bộ gõ chưa cài)](OnboardingMoveToApplications.png) · [nguồn](src/OnboardingMoveToApplications.dc.html)
- [Thiết lập Lynk Key – bước 2: bật Lynk Key](OnboardingEnable.png) · [nguồn](src/OnboardingEnable.dc.html)
- [Thiết lập Lynk Key – bước 2: không đọc được phím tắt, có nguồn tiếng Việt khác](OnboardingEnableNotes.png) · [nguồn](src/OnboardingEnableNotes.dc.html)
- [Thiết lập Lynk Key – bước 2: chưa cài được](OnboardingEnableError.png) · [nguồn](src/OnboardingEnableError.dc.html)
- [Thiết lập Lynk Key – bước 2: chờ bấm Allow](OnboardingEnableWaiting.png) · [nguồn](src/OnboardingEnableWaiting.dc.html)
- [Thiết lập Lynk Key – bước 2: chưa bật được](OnboardingEnableFailed.png) · [nguồn](src/OnboardingEnableFailed.dc.html)
- [Thiết lập Lynk Key – bước 2: đã bật](OnboardingEnableDone.png) · [nguồn](src/OnboardingEnableDone.dc.html)
- [Thiết lập Lynk Key – bước 2: đã bật, chưa có phím tắt](OnboardingEnableDoneNoShortcut.png) · [nguồn](src/OnboardingEnableDoneNoShortcut.dc.html)
- [Thiết lập Lynk Key – bước 3: chọn kiểu gõ](Onboarding.png) · [nguồn](src/Onboarding.dc.html)
- [Thiết lập Lynk Key – bước 3: Lynk Key chưa là nguồn đang dùng](OnboardingNotSelected.png) · [nguồn](src/OnboardingNotSelected.dc.html)

## Cài đặt

- [Cài đặt – Gõ phím](SettingsTyping.png) · [nguồn](src/SettingsTyping.dc.html)
- [Cài đặt – Thông minh](SettingsSmart.png) · [nguồn](src/SettingsSmart.dc.html)
- [Cài đặt – Ứng dụng](SettingsApps.png) · [nguồn](src/SettingsApps.dc.html)
- [Cài đặt – Cập nhật & hỗ trợ](SettingsAbout.png) · [nguồn](src/SettingsAbout.dc.html)
- [Cài đặt – Cập nhật & hỗ trợ (bản phát triển)](SettingsAboutDev.png) · [nguồn](src/SettingsAboutDev.dc.html)
- [Cài đặt – tìm không có kết quả](SettingsSearchEmpty.png) · [nguồn](src/SettingsSearchEmpty.dc.html)
- [Cài đặt – Gõ phím, chưa đặt phím tắt](SettingsTypingNoShortcut.png) · [nguồn](src/SettingsTypingNoShortcut.dc.html)
- [Cài đặt – Gõ phím, không đọc được phím tắt](SettingsTypingShortcutUnknown.png) · [nguồn](src/SettingsTypingShortcutUnknown.dc.html)

## Thông minh

- [Thông minh – mở “Nâng cao”](SettingsSmartAdvanced.png) · [nguồn](src/SettingsSmartAdvanced.dc.html)

## Ứng dụng

- [Ứng dụng – đang chọn một quy tắc](SettingsAppsSelected.png) · [nguồn](src/SettingsAppsSelected.dc.html)
- [Ứng dụng – chưa có quy tắc riêng](SettingsAppsEmpty.png) · [nguồn](src/SettingsAppsEmpty.dc.html)
- [Ứng dụng – thêm quy tắc](SettingsAppsAdd.png) · [nguồn](src/SettingsAppsAdd.dc.html)
- [Ứng dụng – thêm quy tắc, chưa chọn](SettingsAppsAddEmpty.png) · [nguồn](src/SettingsAppsAddEmpty.dc.html)

## Cập nhật & hỗ trợ

- [Cập nhật & hỗ trợ – cuộn xuống: Người ủng hộ](SettingsAboutSupporters.png) · [nguồn](src/SettingsAboutSupporters.dc.html)

## Trạng thái

- [Trạng thái – Lynk Key chưa được bật](SettingsNotEnabled.png) · [nguồn](src/SettingsNotEnabled.dc.html)
- [Trạng thái – bộ gõ trên máy đã bị thay](SettingsTampered.png) · [nguồn](src/SettingsTampered.dc.html)
- [Trạng thái – chế độ tối](SettingsDark.png) · [nguồn](src/SettingsDark.dc.html)

## Banner “Lynk Key chưa được bật”

- [Banner “Lynk Key chưa được bật” – sau khi bấm Bật lại](SettingsBannerStates.png) · [nguồn](src/SettingsBannerStates.dc.html)

## Khác

- [Xác nhận quay về / gỡ cài đặt](ConfirmDialogs.png) · [nguồn](src/ConfirmDialogs.dc.html)
- [Menu nguồn đầu vào (hệ thống vẽ)](Main.png) · [nguồn](src/Main.dc.html)
- [Khi gõ trong ứng dụng](TypingStates.png) · [nguồn](src/TypingStates.dc.html)
- [Cửa sổ ảnh đĩa DMG (bản phát hành)](DmgWindow.png) · [nguồn](src/DmgWindow.dc.html)
- [Đường đi của một phím (N3, N2)](ModelKeyFlow.png) · [nguồn](src/ModelKeyFlow.dc.html)

## Gỡ cài đặt

- [Gỡ cài đặt – bỏ Lynk Key khỏi nguồn đầu vào](UninstallRemoveSource.png) · [nguồn](src/UninstallRemoveSource.dc.html)
- [Gỡ cài đặt – xong (trái: gỡ trọn; phải: không chuyển được ứng dụng)](UninstallDone.png) · [nguồn](src/UninstallDone.dc.html)

## Nhận diện

- [Nhận diện – biểu tượng trong hệ thống](MenuBarIcons.png) · [nguồn](src/MenuBarIcons.dc.html)

## Trang 404


## Báo ứng dụng gõ lỗi

- [Báo ứng dụng gõ lỗi – cửa sổ](ReportWindow.png) · [nguồn](src/ReportWindow.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, đang đọc lỗi](ReportWindowLoading.png) · [nguồn](src/ReportWindowLoading.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, đọc nhật ký quá lâu](ReportWindowTimeout.png) · [nguồn](src/ReportWindowTimeout.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, không có lỗi](ReportWindowEmpty.png) · [nguồn](src/ReportWindowEmpty.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, không đọc được nhật ký](ReportWindowUnreadable.png) · [nguồn](src/ReportWindowUnreadable.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, báo lỗi dài](ReportWindowLong.png) · [nguồn](src/ReportWindowLong.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, đã mở GitHub](ReportWindowOpened.png) · [nguồn](src/ReportWindowOpened.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, đóng khi chưa mở GitHub](ReportWindowDiscard.png) · [nguồn](src/ReportWindowDiscard.dc.html)
- [Báo ứng dụng gõ lỗi – cửa sổ, quá dài kể cả khi bỏ nhật ký](ReportWindowTooLong.png) · [nguồn](src/ReportWindowTooLong.dc.html)

## Thanh menu

- [Thanh menu – menu Lynk Key (bản phát hành)](AppMenu.png) · [nguồn](src/AppMenu.dc.html)
- [Thanh menu – menu Trợ giúp](AppMenuHelp.png) · [nguồn](src/AppMenuHelp.dc.html)

## Bảng About

- [Bảng About – bản phát hành](AboutPanel.png) · [nguồn](src/AboutPanel.dc.html)
- [Bảng About – bản phát triển](AboutPanelDev.png) · [nguồn](src/AboutPanelDev.dc.html)

