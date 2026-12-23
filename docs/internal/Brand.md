# Nhận diện thương hiệu

Quyết định gốc về tên là D24 (Tên và định danh), về nhận diện là D25 (Nhận diện). File này ghi chi tiết.

## Biểu tượng app

- Nguồn duy nhất là file Icon Composer `Apps/LynkKey/Resources/AppIcon.icon`, dùng chung cho app chủ và bộ gõ. File có một lớp `key.svg`: một phím trắng khoét chữ L và dấu sắc, để nền lộ qua. Nền là màu của file, từ xanh trời `#33ADFF` xuống tím `#7338FA`; kiểu Tối dùng hai màu sẫm hơn.
- macOS 26 tự vẽ chất kính, viền và các kiểu Tối, Trong suốt, Phủ màu từ file này. `actool` sinh `.icns` cho macOS 14 và 15.
- Xem trước mọi kiểu: `scripts/assets/preview-app-icon.sh`.
- Bản phẳng cho README là `Resources/Brand/AppIcon.svg`; đổi biểu tượng thì đổi cả hai.

## Biểu tượng trong app

- `LynkGlyph` là bộ biểu tượng của Lynk Key: một nét tròn đều trong ô 24 đơn vị, một điểm nhấn theo màu nhấn của macOS. Biểu tượng vẽ bằng path nên sắc ở mọi cỡ, và dùng chung cho cửa sổ, bảng trên thanh menu và bảng chọn việc.
- Dịch vụ AI không dùng logo của các công ty.

## Biểu tượng thanh menu

- Ảnh template đơn sắc: ô bo tròn tô đặc, chữ "V" hay "E" khoét rỗng, cùng cỡ với ô "A" của U.S. (22 × 16 pt). `scripts/assets/make-mode-icons.sh` sinh `ModeVietnamese.tiff` và `ModeEnglish.tiff`. Cách khai trong Info.plist ở [`Architecture.md`](Architecture.md).

## Nền DMG

- `Resources/Brand/dmg-background.png` và `@2x`, do `scripts/assets/make-dmg-background.sh` vẽ. Ảnh không có chữ và không có biểu tượng, vì Finder tự vẽ những thứ đó.

## Ảnh chụp cửa sổ

- `LynkKey --capture-settings <thư mục>` (bản Debug) chụp mọi thẻ của cửa sổ chính, sáng và tối, không đọc hay đổi cài đặt của người dùng.
