---
paths:
  - "**/*.swift"
  - "**/*.sh"
  - "**/*.{ts,tsx,js,mjs,css}"
  - "**/*.{yml,yaml,xcconfig}"
  - "**/*.{plist,entitlements,json}"
---
# Quy ước mã nguồn

Trang này là luật cho agent và người góp mã khi viết hay sửa mã, script và cấu hình build, kể cả khi đặt tên cho một file mới. Các quy ước áp cho mọi việc (giấy phép, OpenKey, ngôn ngữ của mã, bí mật) nằm ở [`CLAUDE.md`](../../CLAUDE.md) gốc, mục "Quy ước mã nguồn". Cách viết comment ở [`CodeComments.md`](CodeComments.md).

- Swift 6, strict concurrency.
- **Mã Swift định dạng bằng `swift-format`**, công cụ của dự án Swift có sẵn trong toolchain của Xcode (`xcrun swift format`). Cấu hình ở `.swift-format` là cấu hình mặc định của công cụ, chỉ đổi thụt lề thành 4 dấu cách theo mặc định của Xcode. `scripts/check-format/check.sh --fix` định dạng lại mọi file. Hook `pre-commit` kiểm các file Swift của commit, còn `scripts/dev/test-all.sh` kiểm mọi file. Luật mà công cụ không tự sửa được (tên không theo lowerCamelCase, `forEach` thay cho vòng `for`) thì sửa tay, không tắt luật.
- **Đổi định dạng hàng loạt là một commit riêng**, không lẫn thay đổi hành vi. Commit đó được ghi vào `.git-blame-ignore-revs` để `git blame` bỏ qua nó. Đổi văn bản của mã trong `Packages/*/Sources` thì sửa luôn cột `old` của các bản đột biến trong `scripts/check-mutants/*.tsv` ở cùng commit, rồi chạy `scripts/check-mutants/check.sh --list`.
- Dự án Xcode sinh từ `project.yml` bằng XcodeGen; không commit tay thay đổi trong `.xcodeproj`.
- **API của Apple trước, vá vòng sau.** Trước mọi app thử hay lần chạy thật, đọc tài liệu Apple và HIG rồi ghi lại API mà Apple thiết kế cho việc đó. Trang tài liệu của Apple dựng bằng JavaScript, nên đọc bản JSON ở `https://developer.apple.com/tutorials/data/documentation/<framework>/<symbol>.json`. Phiên bản hệ điều hành hỗ trợ API đọc ở `.swiftinterface` và header dưới `xcrun --show-sdk-path`. Chỉ vá vòng (duyệt cây view, thử lại có hẹn giờ, số cố định bù bố cục) khi tài liệu cho thấy không có API, và ghi kèm lý do.
- **Mã và test theo cấu trúc của Apple** (`swift package init`, mẫu file của Xcode). Test viết bằng Swift Testing. Test mang tên thứ được kiểm cộng đuôi "Tests": test Swift ở `Tests/<Target>Tests/<Kiểu>Tests.swift`, test script ở `scripts/tests/<thứ được kiểm>-tests.sh`.
- Script trong `scripts/` viết bằng zsh, dòng đầu `#!/bin/zsh`. Phần cần API Apple hay có logic đáng kể viết bằng Swift, không dùng Python hay Perl. Script in ra bằng tiếng Việt qua `scripts/lib/log.sh`. Chi tiết và ngoại lệ ở [`scripts/README.md`](../../scripts/README.md) mục "Ngôn ngữ" và "Viết script zsh".

## Tên file

Tên file theo thứ gọi tới nó. Xét lần lượt từng ý dưới đây, gặp ý đúng thì dừng:

1. Tên do công cụ, chuẩn hay URL quy định thì giữ nguyên (`package.json`, `project.yml`, `main.swift`, tệp route, file trong `site/public/`). File lấy từ dự án khác giữ tên gốc.
2. File mang tên một thứ có tên trong dự án thì viết PascalCase đúng tên đó: thành phần React (`DownloadButton.tsx`), entitlements của một target, bản phẳng của biểu tượng Xcode (`AppIcon.svg`), artboard và ảnh chụp của nó.
3. File là một lệnh thì viết kebab-case: script zsh (`build-release.sh`), agent, lệnh, rule và hook trong `.claude/`, bước build của trang web (`subset-fonts.ts`).
4. Còn lại theo quy ước của ngôn ngữ hay công cụ. Swift và file của Xcode viết PascalCase (file Swift đặt theo kiểu chính; `Info.plist`, `Signing.xcconfig`, mọi file ở cấp đầu của `Apps/*/Resources/`). Module TypeScript, CSS, JSON của trang web, YAML mà công cụ không quy định tên, dữ liệu và ảnh do script đọc hay ghi (kể cả Markdown làm dữ liệu) viết kebab-case. Python viết snake_case.

Tên tài liệu theo [`docs/CLAUDE.md`](../CLAUDE.md).
