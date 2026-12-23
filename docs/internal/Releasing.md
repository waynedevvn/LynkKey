# Phát hành

Tài liệu này cho người phát hành. Nó tả cách một bản Lynk Key ra đời, từ tag git tới DMG, bản cập nhật Sparkle và Homebrew. Các quyết định liên quan là D6 (Phát hành), D7 (Cập nhật và loại bản dựng) và D25 (Nhận diện).

Bản phát hành ký Developer ID và notarize (D6). Script `build-release.sh` có đúng hai chế độ, chọn theo secret có mặt: ký Developer ID và notarize khi đủ sáu biến, không ký khi không có biến nào (mục "Chế độ ký"). Hai chế độ dùng chung script và workflow.

```mermaid
flowchart TD
  tag["Tag v* đẩy lên"] --> wf["Workflow Release"]
  wf -- "vX.Y.Z-beta.N" --> build["build-release.sh:<br>archive, ký Developer ID,<br>notarize, DMG,<br>SHA-256, appcast"]
  wf -- "vX.Y.Z" --> promote["promote-release.sh:<br>sao DMG của beta cuối,<br>bỏ thẻ beta ở appcast,<br>kiểm checksums.json,<br>không dựng"]
  build --> draft["Bản nháp trên<br>GitHub Releases"]
  promote --> draft
  draft -- "Publish" --> pub["Bản đã công bố,<br>DMG trên GitHub"]
  pub -. "chép appcast.xml<br>và checksums.json" .-> site["site/ trên main:<br>appcast.xml, checksums.json"]
  site -- "Vercel dựng và xuất bản" --> feed["lynkkey.codefastlabs.com<br>/appcast.xml"]
  feed -. "check-site-appcast.sh:<br>so byte với main" .-> site
  feed --> sparkle["Sparkle trong<br>Lynk Key đã cài"]
  sparkle -. "tải DMG" .-> pub
  pub -. "D6" .-> cask["Cask lynkkey ở<br>codefastlabs/homebrew-tap"]
```

Không có khoá nào nằm trong repo. Chứng chỉ, khoá App Store Connect và khoá EdDSA chỉ nằm ở máy người phát hành và trong secret của GitHub. Mọi thứ trong repo chỉ là mã, mẫu cấu hình và tên secret.

## Kịch bản phát hành

Lynk Key đi theo một vòng: phát nhiều bản beta để người dùng thử sớm và góp ý, rồi chốt beta cuối thành bản chính thức, rồi lại phát beta cho phiên bản sau. Beta ra theo các điều kiện ở mục "Khi nào phát beta", không chờ một tính năng xong. Kênh và từ ngữ theo D7 (Cập nhật và loại bản dựng) và [`docs/internal/Glossary.md`](Glossary.md).

| Giai đoạn | Tag | Ai nhận |
|---|---|---|
| 1. Dùng thử sớm, chưa có bản chính thức | `v0.1.0-beta.1`, `beta.2`… | Mọi người đều nhận: kênh mặc định là Beta. Lựa chọn Chính thức hiện nhưng bị tắt. Cask và nút "Tải về" trỏ vào beta mới nhất (D6). |
| 2. Chốt bản chính thức | `v0.1.0` trên commit của beta cuối | Bỏ thẻ kênh `beta` khỏi mục của beta cuối để thành bản chính thức. Lựa chọn Chính thức bật lên. Người đã cài giữ kênh của mình. Người cài từ lúc này có kênh mặc định là Chính thức. Cask cùng nút "Tải về" trỏ vào bản chính thức. |
| 3. Phát triển tiếp, dùng thử sớm | `v0.2.0-beta.1`… | Chỉ kênh Beta nhận. Kênh Chính thức giữ `0.1.0`. |
| 4. Chốt bản kế tiếp | `v0.2.0` trên commit của beta cuối | Kênh Chính thức nhận bản này. Kênh Beta đã có đúng tệp đó nên không nhận gì. Vòng quay lại giai đoạn 3. |

Các kịch bản sau có thể chen vào vòng đó:

| Kịch bản | Cách làm |
|---|---|
| Beta bị lỗi | Phát ngay một beta sửa (mục "Khi một bản bị hỏng"). Chỉ kênh Beta bị ảnh hưởng. |
| Bản cập nhật không cài được | Gỡ mục của bản đó khỏi appcast trước, rồi mới đụng tới GitHub (mục "Thứ tự công bố và gỡ"). |
| Bản chính thức bị lỗi khi `main` đã có việc dở cho phiên bản sau | Sửa trên một nhánh tách từ commit của bản chính thức, phát beta `0.1.1-beta.1` trên nhánh đó, rồi quảng bá thành `0.1.1`. Số build lấy trong khoảng trống sau bản chính thức (đoạn "Số build"). Bản sửa cũng được đưa vào `main`. Hiện chưa làm được việc này, vì `check-release-gate.sh` chỉ nhận commit nằm trong `origin/main` và workflow Test chỉ chạy trên `main` (kế hoạch nằm ở [`docs/internal/Roadmap.md`](Roadmap.md)). |
| Người dùng đổi kênh | Người chuyển sang Beta nhận beta mới nhất ở lần kiểm tra sau. Người chuyển sang Chính thức giữ bản đang chạy cho tới khi có bản chính thức có số build cao hơn (D7). |
| Bản macOS mới | Thử Lynk Key trên bản beta của macOS, phát beta sửa và chốt bản chính thức trước ngày macOS ra bản chính thức. Chỉ ghi đã kiểm trên bản macOS nào sau khi đã đo (D1 (Nền tảng)). |
| Nâng bản macOS tối thiểu | Mục appcast phải mang `sparkle:minimumSystemVersion`, để máy chạy macOS cũ dừng ở bản cuối còn chạy được. Chưa kiểm xem `generate_appcast` có tự ghi khoá này không ([`docs/internal/Roadmap.md`](Roadmap.md)). |
| Thêm app vào danh sách tương thích | Danh sách đi kèm app (D7), nên thay đổi này đi qua beta rồi bản chính thức như mọi thay đổi khác. |
| Quay về bản trước | Việc này theo D19 (Quay về bản trước) và làm sau bản chính thức đầu tiên. |
| Tên miền, chứng chỉ, khoá hết hạn | Xem mục "Hết hạn và gia hạn". |

## Khi nào phát beta

Một beta mới ra ngay khi gặp một trong ba điều kiện dưới đây. Nhờ đó người dùng Beta nhận một bản sửa trong một khoảng thời gian biết trước, và lần phát nào cũng theo cùng một luật.

1. **Một mốc đóng.** Beta ra trên commit đóng mốc nếu `main` có thay đổi sản phẩm mà beta trước chưa có.
2. **Một thay đổi sản phẩm đã chờ 7 ngày.** Hạn tính từ ngày commit của thay đổi sản phẩm cũ nhất chưa có trong beta nào. Beta ra khi tới hạn, kể cả khi mốc đang làm chưa đóng.
3. **Một beta bị lỗi.** Beta sửa ra ngay, theo mục "Khi một bản bị hỏng".

Thay đổi sản phẩm là commit chạm thứ đi vào DMG. Đó là mã nguồn và tài nguyên của app chủ và bộ gõ (kể cả danh sách tương thích), mã nguồn của các package, `project.yml` và `scripts/build/`. Test, tài liệu, trang web và các script khác không tính. `scripts/release/pending.sh` liệt kê các commit này từ tag gần nhất, đếm số ngày đã chờ và báo khi tới hạn. Mỗi lần cập nhật `docs/internal/Progress.md` sau một việc, chạy script này. Khi tới hạn, `Progress.md` ghi việc phát beta ở đầu mục "Việc tiếp theo", kèm ngày tới hạn.

Beta tới hạn phát với những gì `main` đang có. Việc chưa xong không giữ beta lại mà đi vào beta sau. Các việc `Progress.md` ghi là "để sang beta sau" được xét lại ở mỗi lần phát: việc nào xong kịp thì vào beta đó, việc nào chưa xong thì chờ beta kế tiếp.

Hạn không lùi khi một điều kiện của đường beta chưa đạt, như bài tải nặng của D42 hay workflow Test. Beta không tag khi các điều kiện đó chưa đạt (mục "Đường beta"). Việc sửa cho chúng đạt đứng đầu hàng việc, và beta ra ngay khi chúng đạt.

## Thành phần

| Thành phần | Ở đâu |
|---|---|
| Script dựng một bản beta (archive, xuất Developer ID, notarize, staple, DMG, appcast, ghi chú bản phát hành) | `scripts/release/build-release.sh` |
| Mẫu ghi chú của bản nháp, song ngữ Anh và Việt: phần giới thiệu, phần "Lynk Key làm được gì", chỗ cho ghi chú của bản | `scripts/release/release-notes-template.md` |
| Ghi chú của từng bản, người phát hành viết tay, một file cho mỗi phiên bản (tên tag bỏ chữ `v`), mỗi thứ tiếng một mục toàn dòng `- ` | `scripts/release/notes/<phiên bản>.md` |
| Ghép ghi chú: kiểm file ghi chú có đủ hai thứ tiếng, cả ở phần giới hạn đã biết; in nội dung bản nháp GitHub (Markdown) và văn bản của hộp thoại cập nhật Sparkle (HTML) | `scripts/release/compose-notes.sh` |
| Script công bố: bản nháp thành công khai, chép appcast và `checksums.json` vào `site/`, commit, đẩy, chờ Vercel, kiểm trang, cập nhật cask | `scripts/release/publish.sh` |
| Script quảng bá beta cuối thành bản chính thức (sao tài sản, bỏ thẻ kênh beta khỏi appcast, không dựng) | `scripts/release/promote-release.sh` |
| Kiểm một bản build (biểu tượng, ký hiệu, khoá Sparkle, bộ gõ, chữ ký của app, bộ gõ và mã Sparkle) | `scripts/release/check-build.sh` |
| Kiểm điều kiện của một tag: commit nằm trong `origin/main`, workflow Test đã đạt (dùng chung cho dựng và quảng bá) | `scripts/release/check-release-gate.sh` |
| Kiểm appcast: nền có mục của beta mới nhất đã công bố; mục beta mới mang thẻ `beta`, có `sparkle:edSignature` và có `<description>` (ghi chú cập nhật); mục cũ còn lại giữ nguyên; một mục cũ chỉ mất khi mục mới hơn cùng nhánh còn lại; appcast quảng bá chỉ khác bản trước ở thẻ đó | `scripts/release/check-appcast.sh` |
| Tự kiểm offline phần đọc và sửa appcast (không mạng, không khoá Sparkle; kiểm cả dạng khoá công khai và việc kiểm chữ ký bằng một cặp khoá tạo trong lúc thử), dùng thư viện `scripts/lib/appcast.sh` và công cụ `scripts/lib/EdSignature.swift` | `scripts/tests/appcast-tests.sh` |
| Tự kiểm offline phần hợp nhất `checksums.json` (`scripts/lib/checksums.sh`) | `scripts/tests/checksums-tests.sh` |
| Báo `main` lệch tag gần nhất bao nhiêu thay đổi sản phẩm và beta đã tới hạn chưa (mục "Khi nào phát beta") | `scripts/release/pending.sh` |
| Sắp xếp cửa sổ DMG bằng Finder (chỉ CI) | `scripts/release/layout-dmg.sh` |
| Test ở mỗi lần đẩy mã | `.github/workflows/test.yml` |
| Tag `v*`: beta dựng bản nháp, bản chính thức quảng bá beta cuối, trên GitHub Releases | `.github/workflows/release.yml` |
| Thư mục gốc của project Vercel: trang web, `appcast.xml` và `src/data/checksums.json` (SHA-256 của từng DMG đã công bố) | `site/` |
| Hợp nhất SHA-256 của DMG vào `checksums.json` (thư viện dùng chung của hai script phát hành) | `scripts/lib/checksums.sh` |
| So appcast trên `lynkkey.codefastlabs.com` với `site/appcast.xml` của một commit rồi kiểm header `Cache-Control` (tác dụng phụ mạng) | `scripts/release/check-site-appcast.sh` |
| Build trang trước khi đẩy một commit có chạm `site/` | `.githooks/pre-push` |

Cách gọi và tuỳ chọn của từng script nằm ở đầu script đó.

## Việc của người phát hành (làm một lần)

Các bước dưới đây làm một lần cho đường ký Developer ID. Cách có chứng chỉ, khoá notarize và nạp secret notarize nằm ở mục "Chuyển sang Developer ID".

1. **Chứng chỉ Developer ID Application.** Chứng chỉ và khoá riêng nằm trong keychain đăng nhập của người bảo trì (mục "Chuyển sang Developer ID", bước 2). Lệnh `security find-identity -v -p codesigning` in dòng "Developer ID Application: …"; trường Organizational Unit của chứng chỉ là Team ID `5R3BP67QL8`. Xuất riêng danh tính Developer ID ra `.p12` ngoài repo bằng Keychain Access (login › My Certificates › Export). Không dùng `security export -t identities`, vì lệnh đó gom mọi danh tính trong keychain, kể cả chứng chỉ Apple Development của bản phát triển. macOS hỏi mật khẩu đặt cho file `.p12` và hỏi quyền dùng khoá riêng.
2. **Khoá EdDSA của Sparkle.** Công cụ tạo khoá nằm trong gói Sparkle mà Xcode đã tải. Chạy các lệnh sau từ gốc repo:

   ```sh
   xcodegen generate
   xcodebuild -resolvePackageDependencies -project LynkKey.xcodeproj -scheme LynkKey -derivedDataPath build/DerivedData-keys
   B=build/DerivedData-keys/SourcePackages/artifacts/sparkle/Sparkle/bin
   $B/generate_keys                      # tạo khoá, cất khoá riêng vào Keychain đăng nhập, in KHOÁ CÔNG KHAI
   $B/generate_keys -x ~/lynkkey-sparkle.key # xuất khoá riêng ra file (ngoài repo)
   ```

   Khoá công khai được in ra (một chuỗi base64 ngắn) là `LYNKKEY_SPARKLE_PUBLIC_KEY`. Nội dung file xuất ra là `LYNKKEY_SPARKLE_PRIVATE_KEY`. Xong việc, hãy cất một bản sao ở nơi an toàn (trình quản lý mật khẩu), rồi xoá file xuất. Nếu mất khoá riêng, mọi bản đã cài sẽ không cập nhật được nữa, vì chúng chỉ tin chữ ký của đúng khoá này. Sau đó dọn `build/DerivedData-keys`.
3. **Nạp secret vào môi trường `release` của GitHub** bằng `gh secret set TÊN --env release` (lệnh đọc giá trị từ stdin hoặc hỏi khi không có stdin). Secret nằm ở môi trường, không ở mức repo, vì lý do ghi ở mục "Bảo vệ khoá ký" bên dưới. Bảng dưới ghi tên chính xác mà workflow dùng:

   | Secret | Giá trị | Lệnh |
   |---|---|---|
   | `LYNKKEY_TEAM_ID` | `5R3BP67QL8` | `gh secret set LYNKKEY_TEAM_ID --env release --body 5R3BP67QL8` |
   | `LYNKKEY_SIGNING_P12` | file `.p12` mã base64 | `base64 -i ~/lynkkey-signing.p12 \| gh secret set LYNKKEY_SIGNING_P12 --env release` |
   | `LYNKKEY_SIGNING_P12_PASSWORD` | mật khẩu của `.p12` | `gh secret set LYNKKEY_SIGNING_P12_PASSWORD --env release` |
   | `LYNKKEY_SPARKLE_PUBLIC_KEY` | khoá công khai (bước 2) | `$B/generate_keys -p \| gh secret set LYNKKEY_SPARKLE_PUBLIC_KEY --env release` |
   | `LYNKKEY_SPARKLE_PRIVATE_KEY` | khoá riêng (bước 2) | `gh secret set LYNKKEY_SPARKLE_PRIVATE_KEY --env release < ~/lynkkey-sparkle.key` |
   | `LYNKKEY_NOTARY_KEY` | nội dung file `.p8` (mục "Chuyển sang Developer ID", bước 3) | `gh secret set LYNKKEY_NOTARY_KEY --env release < AuthKey_XXXX.p8` |
   | `LYNKKEY_NOTARY_KEY_ID` | Key ID của khoá đó | `gh secret set LYNKKEY_NOTARY_KEY_ID --env release` |
   | `LYNKKEY_NOTARY_ISSUER_ID` | Issuer ID | `gh secret set LYNKKEY_NOTARY_ISSUER_ID --env release` |

   Nạp xong thì xoá `~/lynkkey-signing.p12` và `~/lynkkey-sparkle.key` sau khi đã cất bản sao. Nếu cấu hình còn dở dang (chỉ có một phần trong sáu biến), script dừng trước khi dựng và báo tên các secret còn thiếu, thay vì âm thầm ra một bản ký khác kế hoạch. Nếu chưa có secret nào, script chạy ở chế độ không ký (xem bên dưới).
4. **Vercel.** Nối repo `waynedevvn/LynkKey` với project của `lynkkey.codefastlabs.com`. Thư mục `site/` là trang web TanStack Start dựng thành HTML tĩnh ([`docs/internal/research/WebsiteStack.md`](research/WebsiteStack.md), mục 3), nên project cần build. Cấu hình build (`framework`, lệnh build, lệnh bỏ qua bản dựng khi đầu vào của trang không đổi, thư mục đầu ra, header) nằm trong `site/vercel.json`; trong bảng điều khiển cần sáu việc sau:
   1. Đặt Root Directory là `site` và giữ bật "Include files outside the root directory in the Build Step" (mặc định bật).
   2. Không cần biến môi trường để chọn pnpm: `installCommand` trong `site/vercel.json` chạy đúng bản pnpm ghi trong `packageManager` của `site/package.json` bằng `npx`, không qua Corepack (lý do ở [`docs/internal/research/WebsiteStack.md`](research/WebsiteStack.md), mục "Ghim Node và pnpm"). Project không đặt `ENABLE_EXPERIMENTAL_COREPACK`; nếu biến này còn trong Settings › Environment Variables thì xoá đi.
   3. Xem gói tài khoản có Deployment Checks không. Nếu có, chọn job của `site.yml` làm check bắt buộc.
   4. Bật Web Analytics cho project trong mục Analytics (D45). Script và điểm nhận số liệu chỉ có sau lần triển khai kế tiếp. Sự kiện tuỳ chỉnh chỉ ghi được ở gói Pro trở lên; ở gói Hobby chỉ có số lượt xem.
   5. Thêm tên miền `lynkkey.codefastlabs.com` trong Settings › Domains của project, rồi tạo bản ghi DNS mà trang đó yêu cầu ở nhà cung cấp DNS của `codefastlabs.com` (nhãn và giá trị bản ghi do Vercel hiện cho từng project, chưa kiểm trên máy).
   6. Bật việc tạo GitHub Deployment cho mỗi lần triển khai (`gitProviderOptions.createDeployments`, bật bằng `vercel api /v9/projects/lynkkey -X PATCH`). Không có nó thì job `deployment_status` của `site.yml` không bao giờ chạy. Project tạo qua API có tuỳ chọn này tắt sẵn.

   Sau lần triển khai đầu, kiểm bằng `scripts/release/check-site-appcast.sh` rằng `https://lynkkey.codefastlabs.com/appcast.xml` trả về đúng file `site/appcast.xml` của `origin/main` với header `Cache-Control` không cache lâu. Workflow `site.yml` cũng chạy script này sau mỗi lần triển khai production (bước 7 của đường beta nói thêm).

   Bật hook build trang ở mỗi bản clone bằng `git config core.hooksPath .githooks` (`scripts/dev/doctor.sh` kiểm). Hook `.githooks/pre-push` build `site/` trước khi đẩy một commit có chạm thư mục này và chặn lần đẩy khi build hỏng. Ruleset của `main` chỉ cấm force-push và xoá nhánh, không đòi CI xanh, còn bước "Công bố" đẩy thẳng lên `main`.
5. **Nền DMG.** Ảnh nền là `Resources/Brand/dmg-background.png` (640×400 pt, theo artboard "Cửa sổ ảnh đĩa DMG" trong `docs/canvas/src/DmgWindow.dc.html`) và có thể thêm `dmg-background@2x.png` (1280×800, cho màn hình Retina). Script ghép hai file thành một TIFF. Nếu thiếu `dmg-background.png` thì DMG không có nền.

## Bảo vệ khoá ký

Ai có khoá riêng của Sparkle và đẩy được `appcast.xml` lên `main` thì phát được một bản cập nhật mà mọi bản Lynk Key đã cài đều tin. Vì vậy repo giữ bốn lớp bảo vệ dưới đây trên GitHub. Lệnh `gh api repos/waynedevvn/LynkKey/rulesets` và `gh api repos/waynedevvn/LynkKey/environments/release` in cấu hình đang có.

- **Môi trường `release`.** Các secret ký nằm trong môi trường này. Chỉ job `release` của `release.yml` khai báo môi trường đó, nên một workflow khác, kể cả workflow mới trên một nhánh bất kỳ, không đọc được khoá. Môi trường chỉ nhận tag `v*` và chờ người bảo trì duyệt mỗi lần chạy trên trang của lần chạy đó. Job khai `deployment: false`, nên GitHub không tạo Deployment cho mỗi lần chạy; khoá và bước duyệt vẫn giữ nguyên, còn `site.yml` không bị gọi theo `deployment_status` của môi trường này.
- **Ruleset "Release tags: admins only".** Chỉ người có vai trò admin của repo tạo, đổi hay xoá được tag `v*`. Người bảo trì vẫn xoá và tag lại được khi điều kiện chung ở mục dưới chưa đạt.
- **Ruleset "main: no force-push or deletion".** Không ai, kể cả admin, force-push hay xoá được `main`. Ruleset này không đòi CI xanh, nên bước "Công bố" vẫn đẩy thẳng lên `main`.
- **Secret scanning và push protection** bật cho repo. GitHub chặn lần đẩy có chứa khoá theo các mẫu mà GitHub nhận ra.

Các lớp này không chặn được một người cầm token có quyền admin của người bảo trì. Token đó phải được giữ như chính khoá ký.

## Phát hành một tag

Có hai đường tuỳ theo tag. Mọi tag đều bắt đầu bằng `v` và theo một trong các dạng dưới đây; dạng khác bị từ chối.

| Tag | Số hiển thị (`CFBundleShortVersionString`) | Workflow làm gì |
|---|---|---|
| `v0.1.0-beta.1` | 0.1.0 | Dựng một bản beta (đường beta, bên dưới). |
| `v0.1.0-beta.2` | 0.1.0 | Dựng một bản beta, trên commit mới. |
| `v0.1.0` | 0.1.0 (cùng tệp với beta cuối) | Quảng bá beta cuối và không dựng (đường chính thức, bên dưới). |

Số hiển thị luôn là ba số nguyên `X.Y.Z`. Chữ "beta N" chỉ nằm ngoài tệp nhị phân, tức là ở tên tag và ở tiêu đề bản phát hành trên GitHub (D7). Bản phát triển dựng bằng `scripts/dev/install-app.sh` mang số `X.Y.Z` của tag `v*` gần nhất trên HEAD; nếu không có tag thì dùng số trong `project.yml`. Bản build bằng Xcode cũng giữ số trong `project.yml`.

Sơ đồ dưới tả vòng đời của một bản, từ tag tới lúc thôi phát:

```mermaid
stateDiagram-v2
  state "Bản nháp" as Nhap
  state "Beta đã công bố" as Beta
  state "Bản chính thức đã công bố, cùng tệp với beta cuối" as OnDinh
  state "Bị hỏng" as Hong
  state "Gỡ khỏi appcast, vẫn còn trên GitHub" as Go
  [*] --> Nhap: đẩy tag beta, CI dựng
  Nhap --> [*]: CI hỏng, xoá bản nháp và tag
  Nhap --> Beta: Publish, chép appcast
  Beta --> OnDinh: tag chính thức cùng commit, quảng bá, Publish
  Beta --> Hong: phát hiện lỗi
  OnDinh --> Hong: phát hiện lỗi
  Hong --> Go: không cài được
  note right of Hong
    Luôn phát ngay một beta sửa trên commit mới.
    Không xoá bản hỏng khỏi GitHub.
  end note
```

**Điều kiện chung** (`scripts/release/check-release-gate.sh`, chạy được trên máy): workflow chỉ dựng bản ký hay quảng bá khi commit có tag nằm trong `origin/main` và workflow Test đã đạt trên đúng commit đó. Nếu thiếu một trong hai điều kiện, workflow dừng và báo lý do. Nếu đã tag lên một commit chưa lên `main` hay chưa xanh, hãy xoá tag, sửa, rồi tag lại.

### Đường beta

Sơ đồ dưới liệt kê các điểm kiểm trước khi dựng, theo đúng thứ tự mà `scripts/release/build-release.sh` chạy chúng:

```mermaid
flowchart TD
  tag["Đẩy tag vX.Y.Z-beta.N"] --> fmt{"Tag đúng dạng,<br>commit chưa<br>có beta khác?"}
  fmt -- không --> stop1["Dừng"]
  fmt -- có --> sec{"Secret?"}
  sec -- "không có cái nào" --> uns["Bản không ký, là bản phát triển:<br>DMG chỉ là artifact của lần chạy, 7 ngày"]
  sec -- "thiếu một phần" --> stop2["Dừng, báo secret còn thiếu"]
  sec -- đủ --> key{"LYNKKEY_SPARKLE_PUBLIC_KEY<br>là khoá Ed25519<br>32 byte?"}
  key -- không --> stopk["Dừng: nạp lại secret"]
  key -- có --> nt{"compose-notes.sh --check:<br>có notes/<phiên bản>.md,<br>đủ hai thứ tiếng?"}
  nt -- không --> stopn["Dừng: viết ghi chú, tag lại"]
  nt -- có --> gate{"check-release-gate.sh:<br>commit trên main,<br>Test đã đạt?"}
  gate -- không --> stopg["Dừng: xoá tag, sửa, tag lại"]
  gate -- có --> meas{"check-measurements.sh:<br>số đo mang tag này,<br>đo trên mã sản phẩm<br>của commit được tag?"}
  meas -- không --> stopm["Dừng: chạy lại bài tải nặng,<br>xoá tag, tag lại"]
  meas -- có --> exist{"Tag đã có<br>bản phát hành?"}
  exist -- "đã công bố" --> stope["Dừng: phát một beta mới"]
  exist -- "bản nháp" --> stopd["Dừng: xoá bản nháp và tag,<br>tag lên commit mới"]
  exist -- chưa --> ac{"check-appcast.sh:<br>appcast có beta<br>mới nhất đã công bố?"}
  ac -- không --> stopa["Dừng: công bố xong bản trước"]
  ac -- có --> b["Archive, xuất Developer ID,<br>notarize, staple, DMG"]
  b --> cb["check-build.sh trên archive và DMG"]
  cb --> appc["Appcast của origin/main<br>thêm mục bản mới kèm ghi chú, ký EdDSA;<br>chữ ký phải khớp DMG<br>theo khoá công khai"]
  appc --> sums["checksums.json: của origin/main<br>cộng SHA-256 của DMG"]
  sums --> draft["Bản nháp pre-release:<br>DMG, dSYM, checksums.json,<br>appcast.xml"]
```

1. Bảo đảm `main` đang xanh (workflow Test) và mọi thứ của bản này đã được commit.
2. Viết ghi chú của bản trong `scripts/release/notes/<phiên bản>.md` (phiên bản là tên tag bỏ chữ `v`), từ các commit sản phẩm mà `scripts/release/pending.sh` liệt kê. Mỗi thay đổi mà người dùng nhận ra được là một dòng `- ` bằng lời của người dùng, viết thành một câu và có đủ hai thứ tiếng, tiếng Việt dưới `## Tiếng Việt` trước rồi tiếng Anh dưới `## English` (D41). Sau hai mục đó là giới hạn đã biết của bản, tiếng Việt dưới `## Giới hạn đã biết` và tiếng Anh dưới `## Known limits`. Nguồn của chúng là `Apps/LynkKey/Resources/CompatibilityList.json` ở commit sẽ được tag: mỗi ứng dụng chưa thay tại chỗ đúng và mỗi lỗi của Lynk Key mà `note` ghi là một dòng, viết theo điều mà người dùng gặp, kèm cách tránh khi có. Dòng chỉ là chữ thường, không dùng định dạng Markdown, vì cùng nội dung này vào cả ghi chú GitHub và hộp thoại cập nhật của Sparkle. `scripts/release/compose-notes.sh --tag <tag> --check` kiểm file có, cả hai thứ tiếng có dòng và giới hạn đã biết có ở cả hai thứ tiếng hoặc không có ở thứ tiếng nào; `build-release.sh` chạy lại kiểm này ngay đầu, nên thiếu file thì lần dựng dừng trong vài giây. Commit file này cùng các thay đổi của bản.
3. Đo trên mã sẽ được tag và kiểm số đo trước khi commit.
   - Cài bộ gõ bản Debug của HEAD (`scripts/dev/install-app.sh --debug`, khi các đường dẫn sản phẩm trong cây làm việc không có thay đổi chưa commit), rồi chạy bài tải nặng của D42 (Ngưỡng hiệu năng): `scripts/selftest/load/heavy.sh --record --tag <tag>`. Đây là lần chạy chiếm màn hình (`CLAUDE.md`, mục "Điều phối"). Khi chữ đúng ở mọi ô và p50, p99 cùng bộ nhớ nằm trong ngưỡng D42, script tự ghi trường `heavyLoad` của `site/src/data/measurements.json` từ đầu ra của lượt chạy (`scripts/release/record-measurements.sh`). Trường đó gồm tag, p99 gộp mọi phím có thay chữ của các ô dưới tải cùng số phím đó, RSS, bản dựng, máy, phiên bản macOS, ngày, commit của bộ gõ đã đo và tên ngắn của các ứng dụng đã gõ thử. Lượt chạy không đạt thì script không ghi gì, và bản này không tag cho tới khi rõ nguyên nhân.
   - Số ca test engine (`swift test --package-path Packages/LynkKeyEngine`) ghi vào trường `engineTests`, kèm commit đã chạy test. Số ca là tổng các ca của test có tham số (dòng `with N test cases`) cộng số test không tham số đã chạy và đạt; test bị bỏ qua không tính.
   - Trước khi commit, chạy `scripts/release/check-measurements.sh --tag <tag>`. Script đọc file trong cây làm việc và kiểm ba điều: `heavyLoad.tag` là tag sắp đặt, từ commit đã đo (của `heavyLoad` và của `engineTests`) tới HEAD không có thay đổi sản phẩm nào, và cây làm việc không có thay đổi sản phẩm chưa commit. Thay đổi sản phẩm theo nghĩa ở mục "Khi nào phát beta". Commit ghi chú và số đo trong một commit.
   - Sau khi commit và trước khi đẩy, chạy lại `check-measurements.sh --tag <tag> --commit HEAD` thành một lệnh riêng, không nối với lệnh đẩy. Lúc này commit chưa lên `main`, nên sửa được bằng `git commit --amend`; sau khi đẩy thì phải thêm commit sửa.
   - Đẩy lên `main` và đợi workflow Test đạt trên đúng SHA đó (`gh run list --workflow test.yml --commit <SHA đầy đủ>`, mỗi lần chờ có thời hạn và số lần hỏi tối đa).

   Trang tải về chỉ hiện mục "Đo được" khi `heavyLoad.tag` trùng tag của mục appcast mà trang đang cho tải, nên số đo của bản này không hiện cho bản khác. Số đo gắn với tên tag chứ không gắn với vị trí của commit. Vì vậy, khi tag phải đặt lại lên commit mới (mục "Tag đã công bố không bao giờ được dựng lại" ở bước 4), file không cần sửa. Riêng khi giữa commit đã đo và commit mới có thay đổi sản phẩm, bài tải nặng phải chạy lại trên mã mới. Bản dựng ký chạy lại `check-measurements.sh` trên commit được tag và dừng nếu không đạt. Hình dạng file: `docs/internal/research/WebsiteStack.md`, mục "Dữ liệu lúc build".
4. Tag và đẩy tag. Việc này dẫn tới công bố, nên cần người phát hành đồng ý trước mỗi lần tag. Ngay trước khi hỏi, chạy `scripts/release/readiness.sh --tag <tag> --commit <SHA>`. Script chạy một lượt mọi bước kiểm không cần build: beta đã tới hạn chưa (`pending.sh`), ghi chú (`compose-notes.sh --check`), số đo (`check-measurements.sh`), commit trên `main` và workflow Test (`check-release-gate.sh`) và appcast (`check-appcast.sh`). Script không kiểm được lượt L3 và lời đồng ý tag. Sau đó đưa người phát hành một bảng gồm tag, SHA, khối tóm tắt của script và các số đo sẽ hiện trên trang.

   ```sh
   git tag v0.1.0-beta.1
   git push origin v0.1.0-beta.1
   ```

   Job `release` chờ người bảo trì duyệt môi trường `release` trên trang của lần chạy rồi mới chạy (mục "Bảo vệ khoá ký").

   Mỗi beta cần một commit mới. Script từ chối tag beta đặt lên commit đã có tag beta khác, vì cùng commit thì cùng số build.

   **Tag đã công bố không bao giờ được dựng lại:** bản ký từ chối một tag đã có bản phát hành không phải bản nháp. Nếu CI hỏng trước khi công bố, hãy xoá bản nháp (và tag) trên GitHub rồi tag lên một commit mới. Tag còn bản nháp cũng bị từ chối, để không dựng đè lên bản nháp đó.
5. Workflow Release dựng bản ký, rồi tạo một **bản nháp** pre-release trên GitHub Releases (tiêu đề "Lynk Key 0.1.0 beta 1") kèm DMG, dSYM, `checksums.json` và `appcast.xml`, với ghi chú song ngữ do `compose-notes.sh` ghép từ `notes/<phiên bản>.md` và mẫu `release-notes-template.md`. Cùng ghi chú đó nằm trong mục mới của appcast, làm văn bản của hộp thoại cập nhật Sparkle. `checksums.json` là file `site/src/data/checksums.json` của `origin/main` cộng một dòng `"<sparkle:version>": "<SHA-256 của DMG>"` cho bản mới; trang web đọc file này để hiện SHA-256 của DMG, vì appcast chỉ có chữ ký EdDSA. Appcast là appcast của `origin/main` cộng mục của bản mới; nó không lấy file ở commit có tag, vì mục của bản trước chỉ đưa vào file trên `main` ở bước Công bố. `generate_appcast` chạy với `--maximum-versions 3`: mỗi nhánh (cùng kênh, cùng macOS tối thiểu và các yêu cầu cập nhật khác) chỉ giữ ba mục mới nhất, nên appcast mà mọi bản Lynk Key tải ở mỗi lần kiểm bản mới không dài thêm theo số bản đã phát hành. Mục bị gỡ chỉ mất khỏi appcast; DMG và ghi chú của nó vẫn ở GitHub Releases. Bản ký từ chối dựng nếu appcast đó thiếu beta mới nhất đã công bố trên GitHub (`check-appcast.sh`), nên phải công bố xong bản trước (bước 7) rồi mới tag bản sau. Ở bước này chưa công bố gì, nên người dùng chưa thấy gì. Nếu thiếu secret, workflow dựng bản không ký (xem bên dưới) và chỉ lưu DMG cùng `checksums.json` thành artifact của lần chạy (7 ngày), không tạo bản nháp.
6. Kiểm bản nháp. Log của workflow in từng bước đã làm hay bị bỏ qua, kèm `summary.txt`. Hãy thử mở DMG đã tải về.
7. **Công bố.** Chạy `scripts/release/publish.sh --tag v0.1.0-beta.1`; chạy với `--dry-run` trước thì script chỉ nói mỗi bước sẽ làm gì. Chạy script không kèm `--dry-run` là người phát hành đồng ý công bố. Script công bố bản nháp (giữ cờ pre-release), chép `appcast.xml` và `checksums.json` của bản đó vào `site/appcast.xml` và `site/src/data/checksums.json`, đổi tag và ngày ở dòng đầu mục "Đang ở đâu" của `docs/Overview.md`, commit ba file đó và đẩy lên `main` để Vercel dựng và xuất bản (hook `pre-push` build trang trước khi lần đẩy đi). Thứ tự này không đổi, vì nếu appcast lên trước thì Sparkle sẽ trỏ vào một địa chỉ DMG chưa có. Script kiểm trước khi đổi gì: đang ở `main`, cây sạch, HEAD bằng `origin/main`, `gh` đã đăng nhập, bản phát hành có đủ `appcast.xml`, `checksums.json` và DMG. Dòng "Đang ở đâu" phải đúng dạng "Bản beta mới nhất là `vX.Y.Z-beta.N`, ra ngày dd/mm/yyyy trên GitHub Releases;" hoặc đã nêu sẵn tag của mục mới nhất; dòng khác dạng đó (bản chính thức chẳng hạn) thì script dừng trước khi commit và nói cần sửa tay gì, người phát hành sửa rồi chạy lại. Mỗi bước tự kiểm đã xong chưa và bỏ qua nếu rồi, nên chạy lại sau một lỗi thì tiếp tục từ chỗ dừng, còn chạy trên bản đã công bố đủ thì không đổi gì. Cask Homebrew là bước cuối của cùng script (mục "Cask Homebrew").
8. **Kiểm trang đã phát appcast.** Là bước thứ ba của `publish.sh`: sau khi đẩy, script đợi triển khai Production của commit vừa đẩy trên Vercel (GitHub deployments API, tối đa 15 phút) báo xong, rồi chạy `scripts/release/check-site-appcast.sh` và dừng nếu nó không đạt. Script đó tải `https://lynkkey.codefastlabs.com/appcast.xml`, so từng byte với `site/appcast.xml`, kiểm header `Cache-Control` có `max-age=0` và `must-revalidate`, và kiểm `docs/Overview.md` ở cùng commit nêu, trong dấu huyền, tag của mục mới nhất trong appcast. Script lỗi thì Sparkle chưa thấy bản mới hoặc bản dựng đã đổi appcast: xem log triển khai trên Vercel, đừng báo bản đã ra. Lệnh `gh` hỏi trạng thái triển khai mà lỗi thì `publish.sh` dừng ngay và in lỗi đó, không coi là triển khai còn đang chạy. Sau appcast, script kiểm trang chủ có mục "Đo được" (`id="measured"`); thiếu mục đó nghĩa là `heavyLoad.tag` trên `main` không trùng tag vừa công bố. Job `deployment_status` của `site.yml` chạy cùng script này sau mỗi lần triển khai production, kể cả những lần không do bước Công bố, nên một commit làm trang lệch appcast cũng bị báo.
9. **Ghi lại bản đã phát.** Commit `chore(release): publish …` mà `publish.sh` tạo ở bước 7 đã ghi bản vừa phát: dòng đầu mục "Đang ở đâu" của `docs/Overview.md` nêu tag và ngày ra bản, còn commit message nêu bản mà Sparkle và trang tải về đang đưa, kèm bằng chứng SHA-256 của DMG. Số đo của bản nằm ở `site/src/data/measurements.json` từ bước 3. Kết quả của lượt phát không ghi thêm vào tài liệu nào khác. Sau đó một commit sửa `docs/internal/Progress.md`: bỏ dòng phát beta khỏi mục "Việc tiếp theo" (mục "Khi nào phát beta") và, chỉ khi lượt phát còn để lại việc chưa xong, thêm việc đó vào mục "Việc mở". Một beta vì vậy có ba commit: commit chuẩn bị ở bước 3, commit mà `publish.sh` tạo ở bước 7 và commit sửa `Progress.md`.

### Đường chính thức (quảng bá beta cuối)

Bản chính thức là tệp nhị phân của bản beta cuối, giữ nguyên và không dựng lại (như bản ứng viên của Apple): cùng DMG, cùng chữ ký, cùng vé notarize và cùng `CFBundleVersion`. Nếu muốn sửa gì sau beta cuối, hãy phát thêm một beta, chứ không sửa rồi tag bản chính thức. Chỉ beta ký Developer ID và đã notarize mới quảng bá được (D6): `promote-release.sh` từ chối beta mà LynkKey.app không ký bằng Developer ID, kể cả khi chạy `--dry-run`.

Đường này hiện giữ nguyên URL, ghi chú và ngày của beta trong mục appcast. Vì vậy Sparkle và nút "Tải về" đưa file tên beta, trang hiện nhãn beta cho bản chính thức và hộp thoại cập nhật hiện ghi chú của beta cuối. Phân tích và kế hoạch sửa trước bản chính thức đầu tiên nằm ở [`research/StablePromotion.md`](research/StablePromotion.md).

1. Beta cuối đã được công bố (bước 7 ở trên), nên item của nó đã nằm trong `site/appcast.xml` cho mọi người. Vì vậy bản chính thức **không thêm item** vào appcast (cùng `sparkle:version`), mà chỉ bỏ thẻ kênh `beta` khỏi item đó (D7). Mọi item beta mang `<sparkle:channel>beta</sparkle:channel>`; `build-release.sh` gắn thẻ này bằng tuỳ chọn `--channel beta` của `generate_appcast`. Item không có thẻ là bản chính thức. Kênh nào cũng thấy nó. Chữ ký EdDSA (`sparkle:edSignature` trên `<enclosure>`) phủ DMG chứ không phủ thẻ kênh, nên bỏ thẻ thì không cần ký lại.
2. Tag **đúng commit của tag beta cuối** rồi đẩy tag:

   ```sh
   git tag v0.1.0 v0.1.0-beta.2
   git push origin v0.1.0
   ```

   Workflow Release chạy `scripts/release/promote-release.sh`. Script làm các việc sau:
   - Script này tìm tag `v0.1.0-beta.N` cùng commit (lấy N lớn nhất), tải DMG và dSYM của bản phát hành đó và đổi tên chúng thành `lynkkey-0.1.0.dmg` và `lynkkey-0.1.0.dSYMs.zip`. Đổi tên không làm đổi chữ ký hay vé notarize, vì cả hai nằm trên nội dung DMG; script kiểm lại bằng `codesign`, `stapler validate`, `spctl` và số hiển thị của LynkKey.app trong DMG.
   - Script này lấy `site/appcast.xml` của `origin/main`, bỏ đúng thẻ `beta` khỏi item của beta cuối (không đổi byte nào khác và không thêm item), rồi kiểm bằng `check-appcast.sh --promoted`.
   - Script này kiểm `checksums.json` của `origin/main` ghi đúng SHA-256 của DMG đã đổi tên cho `sparkle:version` của beta (thiếu dòng thì thêm từ DMG đã tải).
   - Script này tạo một **bản nháp** không pre-release kèm DMG, dSYM, `checksums.json` và `appcast.xml` đã quảng bá, như đường beta.

   Script từ chối khi tag không trỏ vào commit của tag beta nào, khi beta chưa được công bố, khi item của beta không có trong appcast của `origin/main` hay đã không còn thẻ `beta` hoặc khi đã có bản phát hành cùng tag. Có thể chạy thử trên máy mà không tạo gì bằng `scripts/release/promote-release.sh --tag v0.1.0 --dry-run`.
3. **Công bố.** Chạy `scripts/release/publish.sh --tag v0.1.0` (cùng cách làm và cùng các bước tự kiểm như bước 7 của đường beta). `checksums.json` của bản chính thức là của `origin/main` với dòng của beta cuối đã có sẵn; `promote-release.sh` dừng nếu dòng đó khác SHA-256 của DMG đã đổi tên. Mục mới nhất của appcast vẫn mang tag của beta cuối nên `docs/Overview.md` thường đã nêu nó; nếu dòng "Đang ở đâu" cần nêu bản chính thức thì người phát hành sửa tay, vì script chỉ viết lại dòng của beta. Cask chuyển sang bản chính thức ở bước cuối của script (mục "Cask Homebrew").
4. **Kiểm trang đã phát appcast.** Là bước thứ ba của `publish.sh`, như bước 8 của đường beta.

**Số build.** `CFBundleVersion` mặc định bằng mười lần số commit của HEAD (`git rev-list --count`), nên nó tăng theo lịch sử. Mỗi bản dựng có một số. Số này, ghi trong ngoặc sau số hiển thị (D25), phân biệt các beta của cùng một phiên bản (vì chúng cùng số hiển thị). Bản chính thức không có số riêng mà mang số của beta cuối. `build-release.sh` (bản ký) từ chối một số build đã công bố, báo lỗi và bảo dùng `--build-number`. Số đã công bố là `sparkle:version` của mọi item trong appcast của `origin/main` cùng mọi khoá của `site/src/data/checksums.json` trên `origin/main`. File này giữ mọi bản đã công bố, còn appcast chỉ giữ các mục mới nhất. Cờ `--build-number` đặt một số khác khi cần. Bản sửa gấp trên nhánh phải dùng cờ này. Lý do là nhánh tách từ commit thứ N có số mặc định 10(N+1), trùng với beta có thể đã phát từ commit thứ N+1 trên `main`, mà Sparkle coi hai bản cùng số là một. Bản sửa gấp lấy số trong khoảng trống giữa hai mốc (10N+1…10N+9). Cũng vì vậy, `main` đã push không bao giờ bị viết lại (force push, rebase): lịch sử ngắn lại thì số build sẽ lùi.

### Thứ tự công bố và gỡ

Sơ đồ dưới tả luật thứ tự mà `publish.sh` giữ ở bước 7 của đường beta và ở bước 3 của mục "Khi một bản bị hỏng": appcast chỉ trỏ vào DMG đã có địa chỉ công khai trên GitHub.

```mermaid
sequenceDiagram
  participant R as Người phát hành
  participant GH as GitHub Releases
  participant M as main, site/appcast.xml
  participant V as Vercel
  participant S as Sparkle trong Lynk Key đã cài
  Note over R,S: Công bố một beta
  R->>GH: publish.sh công bố bản nháp, DMG có địa chỉ công khai
  R->>M: publish.sh chép appcast.xml và checksums.json của bản đó, commit, đẩy
  M->>V: Xuất bản appcast
  S->>V: Đọc appcast, thấy bản mới
  S->>GH: Tải DMG
  Note over R,S: Gỡ một bản không cài được
  R->>M: Gỡ mục của bản đó khỏi appcast, đẩy
  M->>V: Xuất bản appcast
  R->>GH: Rồi mới xoá hay đổi bản đó
```

### Cask Homebrew

Cask `lynkkey` nằm ở repo công khai [`codefastlabs/homebrew-tap`](https://github.com/codefastlabs/homebrew-tap), file `Casks/lynkkey.rb`. `scripts/release/publish.sh` cập nhật nó ở bước cuối, sau khi trang đã phát appcast, vì cask tải DMG từ GitHub Releases. Cask không có CI và không tự cập nhật; `brew livecheck --cask codefastlabs/tap/lynkkey` cho biết bản công bố mới nhất.

- **Trỏ vào bản nào (D6):** khi chưa có bản chính thức, vào beta mới nhất đã công bố. Khi đã có, chỉ vào bản chính thức; vì vậy khi đã có bản chính thức, script bỏ qua bước cask cho tag beta và ghi lý do. Cask chỉ quyết định bản cài lần đầu, vì `auto_updates true` làm `brew upgrade` không nâng bản; Sparkle nâng.
- **Script làm gì:** clone tap vào thư mục tạm, đặt `version` (tên tag bỏ chữ `v`; `url` dựng từ `version`) và `sha256`, rồi commit `feat(lynkkey): update to <phiên bản>` và đẩy. `sha256` là dòng của mục mới nhất trong `checksums.json` (khoá là số build), và script đòi nó bằng `shasum -a 256` của DMG tải từ bản phát hành. Mọi trường khác giữ nguyên; `url` có dạng `…/lynkkey-#{version}.dmg` (D24). Cask đã ở đúng phiên bản thì bước này bỏ qua.
- **Kiểm trước khi đẩy:** `brew style` và `brew audit --cask` trên một tap tạm dựng từ bản clone (`brew tap codefastlabs/tap <thư mục clone>` rồi `brew trust --cask`). Script trả lại `brew untrust`, `brew untap` và `~/.homebrew/trust.json` (hay `$XDG_CONFIG_HOME/homebrew/trust.json`) đúng từng byte, kể cả khi dừng giữa chừng. Nếu máy đã tap `codefastlabs/tap`, script không tap lại: nó cảnh báo, chỉ chạy `brew style` và bỏ `brew audit --cask`. Không dùng `--new`: nó đòi ngưỡng nổi bật và bản không phải pre-release của `homebrew/cask`, không áp cho tap riêng.
- **`caveats`:** chỉ có dòng về gỡ cài đặt (bên dưới). Cask không cần hướng dẫn Gatekeeper, vì bản phát hành đã notarize.
- **Gỡ:** cask chỉ khai `app` (D37), nên `brew uninstall` không gỡ bộ gõ ở `~/Library/Input Methods`; `caveats` bảo người dùng chọn "Uninstall…" trong Lynk Key trước. Cask không có `zap`, vì cài đặt của người dùng thuộc luồng gỡ của app (D16).

## Khi một bản bị hỏng

Có hai kênh (D7): beta chỉ tới kênh Beta, còn bản chính thức tới cả hai kênh.

1. **Phát ngay một beta sửa** (theo đường beta, trên commit mới). Beta sửa có số build cao hơn, nên Sparkle đẩy nó tới kênh Beta, kể cả tới người đã cài bản hỏng. Nếu bản hỏng là bản chính thức thì quảng bá beta sửa đó thành bản chính thức mới. Nếu `main` đã có việc dở thì làm theo kịch bản "Bản chính thức bị lỗi" ở mục "Kịch bản phát hành".
2. **Không xoá bản hỏng khỏi GitHub**, vì mục appcast của nó trỏ vào DMG ở đó và máy đã tải appcast cũ vẫn cần địa chỉ ấy.
3. **Chỉ gỡ mục của bản hỏng khỏi appcast khi bản đó không cài được** (người dùng không cập nhật qua nó được). Hãy gỡ khỏi `site/appcast.xml` trước, đợi Vercel xuất bản (`scripts/release/check-site-appcast.sh` báo trang đã phục vụ file mới), rồi mới xoá hay đổi gì trên GitHub. Nếu làm ngược lại, appcast sẽ trỏ vào một địa chỉ không còn.
4. Quay về bản trước (D19) làm sau bản chính thức đầu tiên.

## Chuyển sang Developer ID

Lynk Key ký Developer ID và notarize từ `v0.1.0-beta.4` (D6 (Phát hành)). Mục này ghi cách có tài khoản, chứng chỉ, khoá notarize và secret của đường ký Developer ID; làm lại các bước này khi đổi chứng chỉ hay khoá. Khoá EdDSA của Sparkle không đổi theo chứng chỉ ký.

1. **Apple Developer Program** (99 USD/năm). Người bảo trì đăng ký dưới dạng cá nhân (D6), nên chữ ký mang họ tên người bảo trì, không mang tên codefastlabs, và không cần mã D-U-N-S. Tài khoản mang Team ID `5R3BP67QL8` (developer.apple.com › Account › Membership details), trùng Personal Team, nên App Group, `DEVELOPMENT_TEAM` của bản phát triển và secret `LYNKKEY_TEAM_ID` giữ nguyên (D24).
2. **Chứng chỉ Developer ID Application.** Chứng chỉ tạo ở trang Certificates của developer.apple.com: chọn Developer ID Application, gửi một CSR tạo bằng `openssl req` từ một khoá RSA 2048 bit, tải file `.cer` về rồi nạp cả khoá riêng lẫn chứng chỉ vào keychain đăng nhập bằng `security import`. Xcode (Settings › Accounts › Manage Certificates) cũng tạo được chứng chỉ này. Chứng chỉ Apple Development của bản phát triển nằm cùng keychain: không thu hồi nó (`docs/internal/Troubleshooting.md`, mục "Chữ ký bị thu hồi khi dùng một Apple ID trên hai máy Mac").
3. **Khoá App Store Connect API cho notarize.** Trong App Store Connect, vào Users and Access › Integrations › App Store Connect API › Team Keys và tạo một khoá (vai trò Developer là đủ). Tải file `.p8` về. File này chỉ tải được một lần. Sau đó ghi lại **Key ID** và **Issuer ID** (hiện ở đầu trang).
4. **Secret của môi trường `release`:** `LYNKKEY_SIGNING_P12` và `LYNKKEY_SIGNING_P12_PASSWORD` mang `.p12` của danh tính Developer ID và mật khẩu của nó. `LYNKKEY_NOTARY_KEY` (nội dung file `.p8`, cả dòng BEGIN/END), `LYNKKEY_NOTARY_KEY_ID` và `LYNKKEY_NOTARY_ISSUER_ID` mang khoá notarize ở bước 3. Có đủ sáu biến thì script đi đường Developer ID; thiếu một biến thì script dừng. `gh secret list --env release` in tên các secret đã có để kiểm.

Archive của đường này ký bằng chứng chỉ Developer ID, rồi `-exportArchive` ký lại mọi mã lồng mà không đòi provisioning profile, kể cả `Autoupdate` mang entitlement `com.apple.application-identifier` ([`ReleaseSigning.md`](research/ReleaseSigning.md) mục 5). Đo ngày 10/12/2026 với Xcode 27B52: bản xuất giữ entitlement của app và bộ gõ. `-exportArchive` chỉ nhận archive có đúng một app trong `Products`, nên bộ gõ mang `SKIP_INSTALL: YES` trong `project.yml`. Mục "Kiểm bản build" ghi phần kiểm `spctl` và `stapler validate` của đường này.

Máy đã cài bản ký Personal Team nhận bản ký Developer ID qua Sparkle mà giữ cài đặt, giữ bộ gõ đã bật và đã chọn, không hiện banner "Cài lại" hay hộp thoại App Group (D7, ý "Đổi chứng chỉ ký"). Đo ngày 10/12/2026 trên máy M3 Max, macOS 27.2.1, từ `v0.1.0-beta.3` lên `v0.1.0-beta.4` (build 9800).

## Hết hạn và gia hạn

Lynk Key đã cài chạy không cần mạng (N2, D8) và không có bản quyền hay tài khoản (D6), nên không có hạn nào làm bộ gõ ngừng chạy. Những thứ hết hạn chỉ chặn việc phát bản mới hay việc nhận cập nhật. Riêng một chứng chỉ bị **thu hồi** thì làm bản đã cài không mở được nữa.

| Thứ có hạn | Hết hạn hay mất thì | Bản đã cài | Cách tránh, cách cứu |
|---|---|---|---|
| Tên miền `codefastlabs.com` | Sparkle không đọc được appcast (`SUFeedURL` cố định trong app). | Bản đã cài vẫn chạy nhưng không nhận cập nhật. | Bật tự gia hạn ở nhà đăng ký. Nếu đã mất tên miền thì không có đường nào báo bản mới cho máy đã cài: phải phát bản mới với địa chỉ appcast mới qua GitHub Releases và Homebrew. Người dùng cài tay một lần. |
| Chứng chỉ HTTPS của `lynkkey.codefastlabs.com` | Hậu quả như dòng trên. | Bản đã cài vẫn chạy nhưng không nhận cập nhật. | Vercel tự cấp và gia hạn chứng chỉ khi tên miền còn trỏ đúng. Kiểm bằng `curl -sI https://lynkkey.codefastlabs.com/appcast.xml`. |
| Apple Developer Program (gia hạn hằng năm) | Không lấy được chứng chỉ Developer ID mới, nên không ký hay notarize được bản mới. | Theo Apple, bản đã cài vẫn chạy[^devid]. | Gia hạn trước hạn. Nếu đã quá hạn thì gia hạn lại, rồi ký bản sau như thường. |
| Chứng chỉ Developer ID Application (hạn ghi trên chứng chỉ; chứng chỉ đang dùng hết hạn ngày 09/01/2028) | Không ký được bản mới. | Bản đã cài vẫn chạy, vì Gatekeeper xét chứng chỉ còn hạn vào lúc ký[^devid]. Bản ký có dấu thời gian (`--timestamp` trong `build-release.sh`) và không dùng provisioning profile (`project.yml`), nên không có profile nào hết hạn mỗi lần mở. | Tạo chứng chỉ mới, rồi thay secret `LYNKKEY_SIGNING_P12` và `LYNKKEY_SIGNING_P12_PASSWORD`. |
| Chứng chỉ Developer ID **bị thu hồi** (khoá lộ, Apple thu hồi) | Mọi bản ký bằng chứng chỉ đó không cài được và không mở được nữa[^devid]. | Bản đã cài **không mở được**. | Giữ `.p12` ngoài repo, chỉ trong secret của GitHub và trình quản lý mật khẩu. Nếu đã bị thu hồi thì tạo chứng chỉ mới và phát ngay một bản mới; người dùng tải lại DMG hay chạy `brew reinstall`, vì bản cũ không tự cập nhật được nữa. |
| Khoá EdDSA của Sparkle (không có hạn) | Nếu mất khoá riêng, bản đã cài vẫn chỉ tin chữ ký của đúng khoá này. | Bản đã cài vẫn chạy nhưng kẹt ở bản đó. | Cất bản sao trong trình quản lý mật khẩu ("Việc của người phát hành", bước 2). Nếu đã mất thì xử lý như mất tên miền: người dùng cài tay bản mới một lần. |
| Khoá App Store Connect API (notarize), bị thu hồi hay mất | Không notarize được. | Bản đã cài không bị ảnh hưởng. | Tạo khoá mới, rồi thay `LYNKKEY_NOTARY_KEY`, `LYNKKEY_NOTARY_KEY_ID`, `LYNKKEY_NOTARY_ISSUER_ID`. |

[^devid]: Apple, Developer ID: https://developer.apple.com/support/developer-id/

## Chế độ ký

`build-release.sh` chọn chế độ theo các biến môi trường (biến rỗng tính là không đặt):

| Chế độ | Biến cần có | Việc làm khác nhau |
|---|---|---|
| Không ký | không biến nào, hoặc `--unsigned` | Bản phát triển (mục dưới). |
| Ký Developer ID | `LYNKKEY_TEAM_ID`, `LYNKKEY_SPARKLE_PUBLIC_KEY`, `LYNKKEY_SPARKLE_PRIVATE_KEY`, `LYNKKEY_NOTARY_KEY`, `LYNKKEY_NOTARY_KEY_ID`, `LYNKKEY_NOTARY_ISSUER_ID` | Archive ký thủ công bằng chứng chỉ Developer ID Application của Team (script tìm danh tính theo SHA-1, khớp Team ID, bỏ chứng chỉ đã thu hồi). Xuất archive bằng `-exportArchive` phương thức `developer-id`, notarize và staple app, ký, notarize và staple DMG, kiểm thêm `spctl` và `stapler validate`. |

Chế độ ký đặt `LYNKKEY_OFFICIAL=YES`, `SUFeedURL` và `SUPublicEDKey`, chạy các điều kiện trước khi dựng, ký appcast bằng EdDSA và ghi `checksums.json`. Chỉ có hai chế độ: có một phần của sáu biến (ví dụ chỉ `LYNKKEY_TEAM_ID`) thì script dừng trước khi dựng và nêu biến còn thiếu. Bản nháp trên GitHub có ghi chú song ngữ làm từ `notes/<phiên bản>.md` và `release-notes-template.md`, không có đoạn hướng dẫn mở qua Gatekeeper vì bản đã notarize.

## Chế độ không ký

Khi không có secret nào (hoặc khi dùng `--unsigned`), script vẫn chạy trọn từ archive tới DMG và báo bước nào bị bỏ qua: ký app, xuất Developer ID, notarize, staple, ký DMG, ký bản cập nhật và appcast. Bản này dựng như bản phát triển (D7, D25) và dùng để kiểm quy trình, không phát cho người dùng:

- `LYNKKEY_OFFICIAL=NO`, nên bản này dùng biểu tượng bản phát triển và không có `SUFeedURL`, `SUPublicEDKey`; vì vậy Sparkle không khởi động.
- App ký tạm (ad hoc) và không có Team ID, nên App Group bị từ chối (D24).
- DMG có tên `lynkkey-<phiên bản>-dev-unsigned.dmg` (nếu không có tag thì là `lynkkey-dev-unsigned.dmg`) và không có appcast. Script vẫn ra `checksums.json` (khoá là số build, giá trị là SHA-256 của DMG không ký) để kiểm phần hợp nhất; đừng chép file này vào `site/`.

Lệnh dưới chạy trên máy phát triển và không cần chứng chỉ; nó mất khoảng một phút và ghi vào `build/release/`:

```sh
scripts/release/build-release.sh --tag v0.1.0-beta.1 --unsigned
```

Nếu không có cờ `--layout` thì script không mở Finder. Khi đó DMG có LynkKey.app và liên kết Applications, nhưng cửa sổ dùng bố cục mặc định và không có nền.

## Bố cục cửa sổ DMG

Bố cục (kích thước cửa sổ, vị trí biểu tượng, nền) nằm trong `.DS_Store` của ảnh đĩa và do Finder ghi; macOS không có API công khai nào khác để làm việc này. `--layout` gọi `scripts/release/layout-dmg.sh`, script này dùng AppleScript điều khiển Finder trong vài giây và hiện một cửa sổ Finder. Vì vậy nó chỉ chạy trên CI (workflow Release đã bật cờ này) hoặc trên máy như một lần chạy chiếm màn hình, khi người bảo trì đã đồng ý trong chat ([`CLAUDE.md`](../../CLAUDE.md), mục "Điều phối"). Nếu bước này lỗi, script cảnh báo và vẫn ra DMG không có bố cục; hãy đọc dòng "Bố cục cửa sổ DMG" ở `summary.txt`.

## Kiểm bản build

`scripts/release/check-build.sh` chạy trong script phát hành, trên cả bản trong archive lẫn bản trong DMG đã mở.
- Với bản chính thức (`--signed`, tức Developer ID và notarize), `CFBundleIconName` của LynkKey.app và của bộ gõ phải là `AppIcon` (D25). App chủ phải có `SUFeedURL` cùng `SUPublicEDKey`, và `SUPublicEDKey` phải là base64 của đúng 32 byte (khoá công khai Ed25519): `generate_appcast` không ký mục mới, cũng không báo lỗi, khi khoá sai dạng.
- Với bản không ký, biểu tượng phải là `AppIconDev`. App không có hai khoá đó.
- Ở cả hai loại, hai binary phải là universal và đã lược ký hiệu cục bộ (`nm`), dSYM của cả hai phải có trong archive, bộ gõ không có khoá `SU…`, `SUEnableSystemProfiling` là false (D8) và bộ gõ không link Sparkle và không có quyền mạng (N2).
- Bản ký (`--signed --team <Team ID>`) còn kiểm bằng `codesign` trên LynkKey.app, bộ gõ và mọi mã lồng trong Sparkle.framework (Updater.app, Downloader.xpc, Installer.xpc, Autoupdate): chữ ký hợp lệ ở từng kiến trúc (`--deep --strict`), chứng chỉ lá thuộc Team ID đã cho, hardened runtime bật, có dấu thời gian bảo mật và không có `get-task-allow` (D8). Chữ ký của app phải là Developer ID Application.
- Bản ký kiểm thêm bằng `spctl` và `stapler validate` trên app. `build-release.sh` kiểm riêng chữ ký, `spctl` và vé notarize của DMG. Script quảng bá đọc chữ ký từ LynkKey.app trong DMG và từ chối beta không ký Developer ID (mục "Đường chính thức").
- Xcode không đưa `get-task-allow` vào archive Release của Lynk Key khi ký bằng chứng chỉ, nhờ `CODE_SIGN_INJECT_BASE_ENTITLEMENTS: NO` trong `project.yml` (đã đo trên archive của LynkKey.app và bộ gõ). Nếu có lần nào nó quay lại, `check-build.sh` báo lỗi.

## Còn phải thấy chạy thật

Đã chạy thật:
- Đường Developer ID trên CI, lần gần nhất ở `v0.1.0-beta.6` (build 12260, 21/12/2026): nhập `.p12` vào keychain tạm của runner, `build-release.sh --layout` ở chế độ ký cùng các điều kiện (`check-release-gate.sh`, `check-appcast.sh`, kiểm tag đã có bản phát hành), `layout-dmg.sh`, xuất bằng `-exportArchive`, notarize và staple app rồi DMG (`spctl` báo `Notarized Developer ID`), `generate_appcast` ký bằng khoá thật với ghi chú của bản, `checksums.json`, bản nháp kèm ghi chú song ngữ có phần giới hạn đã biết.
- Sparkle trong bản phát hành đọc appcast, ghi kênh Beta, cập nhật và mã Sparkle đã ký lại chạy được; bản chủ thay bộ gõ sau khi Sparkle mở lại Lynk Key (28/11/2026, hai bản thử `v0.0.1-beta.1` và `v0.0.1-beta.2`, máy M3 Max, macOS 27.2.1). Sparkle cập nhật `v0.1.0-beta.3` ký Personal Team lên `v0.1.0-beta.4` ký Developer ID (10/12/2026, máy M3 Max, macOS 27.2.1; mục "Chuyển sang Developer ID").
- `check-site-appcast.sh` với trang thật trên `lynkkey.codefastlabs.com`.
- Đường DMG không ký trên CI, chạy ở `v0.1.0-beta.1` (build 7610).
- Đường quảng bá ở chế độ `--dry-run`, chạy trên máy với tag `v0.1.0` chỉ có ở máy, đặt lên commit của `v0.1.0-beta.5` (build 10150), cùng một file ghi chú tạm (17/12/2026, máy M1 Pro, macOS 27.2.1). Script đạt mọi bước: `check-release-gate.sh`, tải và đổi tên DMG cùng dSYM. Sau khi đổi tên, `codesign`, `stapler` và `spctl` vẫn nhận DMG là bản Developer ID đã notarize, và LynkKey.app bên trong hiện số 0.1.0. Appcast quảng bá chỉ khác bản trước ở thẻ kênh của `beta.5`, còn `checksums.json` khớp DMG đã đổi tên.

Chưa chạy thật:
- Phần tạo bản nháp của đường quảng bá (`promote-release.sh` không có `--dry-run`) và ghi chú của bản nháp chính thức (`--notes-file` do `compose-notes.sh` ghép từ `notes/<phiên bản chính thức>.md`). Lần đầu thấy chúng chạy sẽ là lúc quảng bá beta cuối. Script dừng trước khi tải gì nếu thiếu file ghi chú đó, nên file này phải viết và commit trước khi tag bản chính thức.
