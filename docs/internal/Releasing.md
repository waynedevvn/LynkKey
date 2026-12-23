# Phát hành

Tài liệu này cho người phát hành: một bản Lynk Key đi từ tag git tới DMG và bản cập nhật Sparkle ra sao. Quyết định liên quan là D6 (Phát hành) và D7 (Cập nhật và loại bản dựng).

```mermaid
flowchart LR
  tag["git tag<br>vX.Y.Z-beta.N"] --> ci["workflow Release"]
  ci --> draft["bản nháp ở<br>GitHub Releases"]
  draft --> pub["publish.sh"]
  pub --> main["updates/ trên main"]
  main -- "workflow Updates" --> feed["waynedevvn.github.io/LynkKey<br>/appcast.xml"]
  feed --> app["Sparkle trong Lynk Key"]
```

## Phát hành từ máy của người phát hành

Đây là cách đang dùng: không bí mật nào rời khỏi máy. Máy cần Xcode đã đăng nhập đúng Team, chứng chỉ Developer ID trong một keychain đang mở khoá và khoá Sparkle (mục dưới, ý 3).

1. Viết ghi chú, tag và đẩy tag như mục "Phát hành một tag".
2. Chạy `scripts/release/release-from-this-mac.sh --tag vX.Y.Z-beta.N`. Script dựng, ký, để Xcode gửi app cho Apple notarize, đóng DMG rồi tạo bản nháp. Xcode chỉ notarize app, nên DMG không có vé riêng; đo trên macOS 26.5 (23/12/2026), DMG mang dấu tải về vẫn mở không cảnh báo và app bên trong được chấp nhận.
3. Công bố bằng `publish.sh`.

## Chuẩn bị một lần

Ý 1, 2 và 4 chỉ cần khi dựng trên GitHub Actions.

1. **Chứng chỉ Developer ID Application** của tài khoản Apple Developer Program, xuất ra `.p12` kèm khoá riêng.
2. **Khoá App Store Connect** cho notarytool: file `.p8`, Key ID và Issuer ID.
3. **Khoá Sparkle:** `B=build/DerivedData.noindex/SourcePackages/artifacts/sparkle/Sparkle/bin`, rồi `$B/generate_keys --account lynkkey`. Khoá riêng nằm trong Keychain của máy này. Mất khoá thì bản đã cài không nhận được bản mới, nên giữ một bản sao an toàn.
4. **Environment `release`** trên GitHub, chỉ nhận tag `v*` và cần người phát hành duyệt. Đặt các secret sau trong environment đó, không đặt ở cấp repo:

| Secret | Nội dung |
|---|---|
| `LYNKKEY_TEAM_ID` | Team ID của chứng chỉ |
| `LYNKKEY_SIGNING_P12`, `LYNKKEY_SIGNING_P12_PASSWORD` | file `.p12` dạng base64 và mật khẩu của nó |
| `LYNKKEY_NOTARY_KEY`, `LYNKKEY_NOTARY_KEY_ID`, `LYNKKEY_NOTARY_ISSUER_ID` | khoá App Store Connect |
| `LYNKKEY_SPARKLE_PUBLIC_KEY`, `LYNKKEY_SPARKLE_PRIVATE_KEY` | `generate_keys --account lynkkey -p` và `-x <file>` |

5. **GitHub Pages** với nguồn là GitHub Actions. Workflow Updates phát thư mục `updates/`.

Thiếu secret thì workflow Release vẫn chạy nhưng chỉ dựng bản không ký, để ở phần artifact và không tạo bản phát hành.

## Phát hành một tag

1. Viết `scripts/release/notes/<phiên bản>.md` với hai mục `## Tiếng Việt` và `## English`; mục `## Giới hạn đã biết` và `## Known limits` không bắt buộc.
2. Kiểm: `scripts/release/readiness.sh --tag vX.Y.Z-beta.N`. Lượt gõ thật trước phát hành theo CONTRIBUTING.md mục "Chọn test theo thay đổi".
3. Tag và đẩy tag, khi người phát hành đồng ý. Workflow Release dựng, ký, notarize và tạo **bản nháp**.
4. Tải DMG của bản nháp về, cài và thử.
5. Công bố: `scripts/release/publish.sh --tag vX.Y.Z-beta.N` (thêm `--dry-run` để xem trước). Script mở bản nháp, chép `appcast.xml` và `checksums.json` vào `updates/`, đẩy lên main rồi chờ GitHub Pages phát đúng file. Thứ tự này để appcast không bao giờ trỏ vào DMG chưa có địa chỉ công khai.

**Bản chính thức** là tag `vX.Y.Z` đặt vào đúng commit của beta cuối. Workflow không dựng lại mà lấy nguyên DMG của beta đó và bỏ thẻ kênh `beta` khỏi mục của nó trong appcast (`promote-release.sh`).

## Số build

`CFBundleVersion` là mười lần số commit của HEAD, và Sparkle so bản bằng số này. Sửa gấp từ một nhánh cũ thì đặt `--build-number` vào khoảng trống giữa hai mốc.

## Khi một bản bị hỏng

- Không dựng lại một tag đã công bố. Sửa rồi phát hành beta mới trên commit mới.
- Cần dừng ngay thì bỏ mục của bản đó khỏi `updates/appcast.xml` và đẩy lên main. Người đã cài giữ bản họ có, vì Sparkle không hạ bản.
