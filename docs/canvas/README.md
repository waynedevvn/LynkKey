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
- [Ảnh chia sẻ Open Graph 1200×630](OgImage.png) · [nguồn](src/OgImage.dc.html)
- [Ảnh xem trước GitHub 1280×640](GithubPreview.png) · [nguồn](src/GithubPreview.dc.html)
- [Cửa sổ ảnh đĩa DMG (bản phát hành)](DmgWindow.png) · [nguồn](src/DmgWindow.dc.html)
- [Thanh điều hướng](WebsiteNav.png) · [nguồn](src/WebsiteNav.dc.html)
- [Đã cuộn · Thanh điều hướng](WebsiteNavScrolled.png) · [nguồn](src/WebsiteNavScrolled.dc.html)
- [Rê chuột khi đang xem Hỏi đáp · Thanh điều hướng](WebsiteNavHover.png) · [nguồn](src/WebsiteNavHover.dc.html)
- [Cửa sổ 768 px · Thanh điều hướng](WebsiteNavTablet.png) · [nguồn](src/WebsiteNavTablet.dc.html)
- [Thanh điều hướng · điện thoại](WebsiteNavMobile.png) · [nguồn](src/WebsiteNavMobile.dc.html)
- [Đã cuộn · Thanh điều hướng · điện thoại](WebsiteNavScrolledMobile.png) · [nguồn](src/WebsiteNavScrolledMobile.dc.html)
- [Menu mở · Thanh điều hướng · điện thoại](WebsiteNavMenuMobile.png) · [nguồn](src/WebsiteNavMenuMobile.dc.html)
- [Hero](WebsiteHero.png) · [nguồn](src/WebsiteHero.dc.html)
- [Hình động đã tạm dừng · Hero](WebsiteHeroPaused.png) · [nguồn](src/WebsiteHeroPaused.dc.html)
- [Buổi trưa · Hero](WebsiteHeroNoon.png) · [nguồn](src/WebsiteHeroNoon.dc.html)
- [Buổi chiều · Hero](WebsiteHeroAfternoon.png) · [nguồn](src/WebsiteHeroAfternoon.dc.html)
- [Buổi tối · Hero](WebsiteHeroEvening.png) · [nguồn](src/WebsiteHeroEvening.dc.html)
- [Đêm khuya · Hero](WebsiteHeroLate.png) · [nguồn](src/WebsiteHeroLate.dc.html)
- [Giáng sinh · Hero](WebsiteHeroChristmas.png) · [nguồn](src/WebsiteHeroChristmas.dc.html)
- [Tết Dương lịch · Hero](WebsiteHeroNewYear.png) · [nguồn](src/WebsiteHeroNewYear.dc.html)
- [Tết Nguyên đán · Hero](WebsiteHeroTet.png) · [nguồn](src/WebsiteHeroTet.dc.html)
- [Không có JS · Hero](WebsiteHeroNoScript.png) · [nguồn](src/WebsiteHeroNoScript.dc.html)
- [Hero · điện thoại](WebsiteHeroMobile.png) · [nguồn](src/WebsiteHeroMobile.dc.html)
- [Một ngày cùng Lynk Key](WebsiteDay.png) · [nguồn](src/WebsiteDay.dc.html)
- [Một ngày cùng Lynk Key · điện thoại](WebsiteDayMobile.png) · [nguồn](src/WebsiteDayMobile.dc.html)
- [Ứng dụng Lynk Key](WebsiteApp.png) · [nguồn](src/WebsiteApp.dc.html)
- [Ứng dụng Lynk Key · điện thoại](WebsiteAppMobile.png) · [nguồn](src/WebsiteAppMobile.dc.html)
- [Quyền riêng tư](WebsitePrivacy.png) · [nguồn](src/WebsitePrivacy.dc.html)
- [Quyền riêng tư · điện thoại](WebsitePrivacyMobile.png) · [nguồn](src/WebsitePrivacyMobile.dc.html)
- [Bắt đầu](WebsiteStart.png) · [nguồn](src/WebsiteStart.dc.html)
- [Bắt đầu · điện thoại](WebsiteStartMobile.png) · [nguồn](src/WebsiteStartMobile.dc.html)
- [Tải về](WebsiteDownload.png) · [nguồn](src/WebsiteDownload.dc.html)
- [Cửa sổ 820 px · Tải về](WebsiteDownloadTablet.png) · [nguồn](src/WebsiteDownloadTablet.dc.html)
- [Lệnh đã sao chép · Tải về](WebsiteDownloadCopied.png) · [nguồn](src/WebsiteDownloadCopied.dc.html)
- [Trình duyệt không cho sao chép · Tải về](WebsiteDownloadCopyManual.png) · [nguồn](src/WebsiteDownloadCopyManual.dc.html)
- [Lệnh SHA-256 đã sao chép · Tải về](WebsiteDownloadChecksumCopied.png) · [nguồn](src/WebsiteDownloadChecksumCopied.dc.html)
- [Tải về · điện thoại](WebsiteDownloadMobile.png) · [nguồn](src/WebsiteDownloadMobile.dc.html)
- [Bảng gõ](WebsiteTypingTable.png) · [nguồn](src/WebsiteTypingTable.dc.html)
- [VNI · Bảng gõ](WebsiteTypingTableVni.png) · [nguồn](src/WebsiteTypingTableVni.dc.html)
- [Bảng gõ · điện thoại](WebsiteTypingTableMobile.png) · [nguồn](src/WebsiteTypingTableMobile.dc.html)
- [Vì sao có Lynk Key](WebsiteWhy.png) · [nguồn](src/WebsiteWhy.dc.html)
- [Vì sao có Lynk Key · điện thoại](WebsiteWhyMobile.png) · [nguồn](src/WebsiteWhyMobile.dc.html)
- [Đo được](WebsiteMeasured.png) · [nguồn](src/WebsiteMeasured.dc.html)
- [Đo được · điện thoại](WebsiteMeasuredMobile.png) · [nguồn](src/WebsiteMeasuredMobile.dc.html)
- [Hỏi đáp](WebsiteFaq.png) · [nguồn](src/WebsiteFaq.dc.html)
- [Câu về quyền mở · Hỏi đáp](WebsiteFaqStates.png) · [nguồn](src/WebsiteFaqStates.dc.html)
- [Hỏi đáp · điện thoại](WebsiteFaqMobile.png) · [nguồn](src/WebsiteFaqMobile.dc.html)
- [Câu về quyền mở · Hỏi đáp · điện thoại](WebsiteFaqStatesMobile.png) · [nguồn](src/WebsiteFaqStatesMobile.dc.html)
- [Góp sức](WebsiteContribute.png) · [nguồn](src/WebsiteContribute.dc.html)
- [Giáng sinh · Góp sức](ContributeChristmas.png) · [nguồn](src/ContributeChristmas.dc.html)
- [Tết Dương lịch · Góp sức](ContributeNewYear.png) · [nguồn](src/ContributeNewYear.dc.html)
- [Tết Nguyên đán · Góp sức](ContributeTet.png) · [nguồn](src/ContributeTet.dc.html)
- [Góp sức · điện thoại](WebsiteContributeMobile.png) · [nguồn](src/WebsiteContributeMobile.dc.html)
- [Tết Nguyên đán · Góp sức · điện thoại](ContributeTetMobile.png) · [nguồn](src/ContributeTetMobile.dc.html)
- [Chân trang](WebsiteFooter.png) · [nguồn](src/WebsiteFooter.dc.html)
- [Chân trang · điện thoại](WebsiteFooterMobile.png) · [nguồn](src/WebsiteFooterMobile.dc.html)
- [Đường đi của một phím (N3, N2)](ModelKeyFlow.png) · [nguồn](src/ModelKeyFlow.dc.html)

## Gỡ cài đặt

- [Gỡ cài đặt – bỏ Lynk Key khỏi nguồn đầu vào](UninstallRemoveSource.png) · [nguồn](src/UninstallRemoveSource.dc.html)
- [Gỡ cài đặt – xong (trái: gỡ trọn; phải: không chuyển được ứng dụng)](UninstallDone.png) · [nguồn](src/UninstallDone.dc.html)

## Nhận diện

- [Nhận diện – hướng dẫn thương hiệu](BrandGuide.png) · [nguồn](src/BrandGuide.dc.html)
- [Nhận diện – biểu tượng ứng dụng](AppIcon.png) · [nguồn](src/AppIcon.dc.html)
- [Nhận diện – nơi hình đại diện xuất hiện](BrandInUse.png) · [nguồn](src/BrandInUse.dc.html)
- [Nhận diện – biểu tượng trong hệ thống](MenuBarIcons.png) · [nguồn](src/MenuBarIcons.dc.html)
- [Nhận diện – biểu tượng bản phát triển](AppIconDev.png) · [nguồn](src/AppIconDev.dc.html)

## Trang 404

- [Trang 404 – hai ngôn ngữ cùng lúc (Website, quy tắc chung)](NotFound.png) · [nguồn](src/NotFound.dc.html)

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

