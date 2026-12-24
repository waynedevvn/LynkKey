# Phát hành

Tài liệu này cho người phát hành: một bản Lynk Key đi từ tag git tới DMG và bản cập nhật Sparkle ra sao. Quyết định liên quan là D6 (Phát hành) và D7 (Cập nhật và loại bản dựng).

Mọi bước chạy trên máy của người phát hành. GitHub Actions chỉ chạy test, dựng bản không ký và không giữ khoá nào (D6), nên không bí mật nào rời khỏi máy.

```mermaid
flowchart LR
  tag["git tag<br>vX.Y.Z-beta.N"] --> mac["release-from-this-mac.sh"]
  mac --> draft["bản nháp ở<br>GitHub Releases"]
  draft --> pub["publish.sh"]
  pub --> main["updates/ trên main<br>và nhánh gh-pages"]
  main -- "GitHub Pages" --> feed["waynedevvn.github.io/LynkKey<br>/appcast.xml"]
  feed --> app["Sparkle trong Lynk Key"]
```

## Chuẩn bị một lần

1. **Xcode** đăng nhập đúng Team (Settings › Accounts). Xcode dùng tài khoản này để gửi app cho Apple notarize.
2. **Chứng chỉ Developer ID Application** trong một keychain nằm trong danh sách tìm và đang mở khoá.
3. **Khoá Sparkle:** `B=build/DerivedData.noindex/SourcePackages/artifacts/sparkle/Sparkle/bin`, rồi `$B/generate_keys --account lynkkey`. Khoá riêng nằm trong Keychain của máy này. Mất khoá thì bản đã cài không nhận được bản mới, nên giữ một bản sao an toàn (`$B/generate_keys --account lynkkey -x <file>`).
4. **GitHub Pages** lấy nguồn là nhánh `gh-pages`. Nhánh này chỉ chứa nội dung của `updates/`, do `publish.sh` đẩy lên.

## Phát hành một tag

1. Viết `scripts/release/notes/<phiên bản>.md` với hai mục `## Tiếng Việt` và `## English`; mục `## Giới hạn đã biết` và `## Known limits` không bắt buộc.
2. Chạy `scripts/dev/test-all.sh`, đẩy commit lên main, rồi kiểm bằng `scripts/release/readiness.sh --tag vX.Y.Z-beta.N`. Lượt gõ thật trước phát hành theo CONTRIBUTING.md mục "Chọn test theo thay đổi".
3. Đặt tag trên máy, chưa đẩy.
4. Chạy `scripts/release/release-from-this-mac.sh --tag vX.Y.Z-beta.N`. Script dựng, ký, để Xcode gửi app cho Apple notarize rồi đóng DMG. Xcode chỉ notarize app, nên DMG không có vé riêng; đo trên macOS 26.5 (23/12/2026), DMG mang dấu tải về vẫn mở không cảnh báo và app bên trong được chấp nhận.
5. Cài DMG ở `build/release/` và thử. Có lỗi thì sửa, dời tag sang commit mới rồi dựng lại, vì chưa có gì lên GitHub.
6. Khi người phát hành đồng ý: đẩy tag và chạy lại lệnh ở ý 4 với `--draft` để tạo **bản nháp**.
7. Công bố: `scripts/release/publish.sh --tag vX.Y.Z-beta.N` (thêm `--dry-run` để xem trước). Script mở bản nháp, chép `appcast.xml` và `checksums.json` vào `updates/`, đẩy lên main và `gh-pages` rồi chờ GitHub Pages phát đúng file. Thứ tự này để appcast không bao giờ trỏ vào DMG chưa có địa chỉ công khai.

**Bản chính thức** là tag `vX.Y.Z` đặt vào đúng commit của beta cuối. Bản này không dựng lại mà lấy nguyên DMG của beta đó và bỏ thẻ kênh `beta` khỏi mục của nó trong appcast (`promote-release.sh`).

## Bản Windows

Bản Windows dùng cùng khoá Sparkle và cùng dãy tag với bản macOS. Một tag có thể chỉ có bản Windows; khi đó `appcast.xml` của bản macOS giữ nguyên.

1. Đẩy tag, rồi cho GitHub Actions dựng và thử ở đúng tag đó: `gh workflow run test.yml --ref vX.Y.Z-beta.N -f what="windows tests" -f update_key=<khoá công khai>`. Khoá công khai là kết quả của `$B/generate_keys --account lynkkey -p`. Không có khoá thì ra bản phát triển, bản đó không tự cập nhật. Trên một máy Windows thì chạy `Apps/LynkKeyWindows/build.ps1 -UpdateKey <khoá công khai>` với đủ lịch sử git.
2. Lượt chạy đạt thì tải `LynkKey-X.Y.Z-windows-x64.exe` về máy Mac giữ khoá (`gh run download`), rồi chạy `scripts/release/windows-appcast.sh --tag vX.Y.Z-beta.N --installer <tệp>`. Script đọc số build trong bộ cài, ký bằng `sign_update` của Sparkle, kiểm lại chữ ký rồi ghi feed mới vào `build/release/windows-appcast.xml`.
3. Tải bộ cài lên bản phát hành của tag trên GitHub, giữ nguyên tên tệp.
4. Khi bộ cài đã có địa chỉ công khai, chép feed vào `updates/windows-appcast.xml`, commit, đẩy lên main rồi chạy lại `scripts/release/publish.sh` với tag macOS công bố gần nhất. Script đó đẩy cả thư mục `updates/` lên `gh-pages`.

Bản chính thức không dựng lại: `windows-appcast.sh --tag vX.Y.Z-beta.N --promote` bỏ thẻ kênh `beta` khỏi mục của beta cuối, rồi làm tiếp ý 4.

## Số build

`CFBundleVersion` là mười lần số commit của HEAD, và Sparkle so bản bằng số này. `build.ps1` tính số build của bản Windows theo cùng cách. Sửa gấp từ một nhánh cũ thì đặt `--build-number` vào khoảng trống giữa hai mốc.

## Khi một bản bị hỏng

- Không dựng lại một tag đã công bố. Sửa rồi phát hành beta mới trên commit mới.
- Cần dừng ngay thì bỏ mục của bản đó khỏi `updates/appcast.xml`, rồi đẩy lên main và `gh-pages`. Người đã cài giữ bản họ có, vì Sparkle không hạ bản.
