# Quảng bá beta cuối thành bản chính thức: tên DMG và mục appcast

File này phân tích bước quảng bá beta cuối thành bản chính thức (D7 (Cập nhật và loại bản dựng)) và lập kế hoạch sửa để bản chính thức mang tên `lynkkey-X.Y.Z.dmg` ở mọi nơi trỏ tới nó. Người phát hành và người góp mã đọc file này trước khi sửa `promote-release.sh`, `publish.sh`, các script kiểm appcast hay phần tải về của trang web. Quy trình phát hành hiện tại nằm ở [`Releasing.md`](../Releasing.md).

Mỗi khẳng định trong file này ghi nguồn. "Đo" là điều đã thấy khi chạy lệnh hay so dữ liệu thật trong repo. "Đọc mã" là điều đọc thấy trong mã của repo. "Tài liệu Sparkle" là điều trang [Publishing](https://sparkle-project.org/documentation/publishing/) hay header `SUAppcastItem.h` của Sparkle 2 nói. "Suy luận, cần kiểm chứng" là ý của file này.

## Hiện trạng (17/12/2026)

- **Tên DMG theo giai đoạn.** Beta mang tên `lynkkey-X.Y.Z-beta.N.dmg`. Bản chính thức mang tên `lynkkey-X.Y.Z.dmg`. `promote-release.sh` tải DMG của beta cuối về rồi đổi tên. Nội dung, chữ ký và vé notarize giữ nguyên (đọc mã).
- **Mục appcast của bản chính thức vẫn là mục của beta, chỉ bỏ thẻ kênh.** URL, ngày và ghi chú giữ như của beta (đọc mã, `appcast_untag`). Vì vậy Sparkle và nút "Tải về" trên trang đưa file `lynkkey-X.Y.Z-beta.N.dmg` của bản phát hành beta, còn cask đưa `lynkkey-X.Y.Z.dmg` của bản phát hành chính thức. Ba đường cho cùng nội dung.
- **Gốc nằm ở cách nhận ra một bản.** Script và trang nhận ra một bản bằng tag đọc từ URL của DMG (`…/releases/download/<tag>/…`; comment đầu `scripts/lib/appcast.sh`). Danh tính thật của tệp là `sparkle:version`. Sparkle so bản bằng trường này (tài liệu Sparkle), còn `checksums.json` dùng trường này làm khoá (đọc mã). Một tệp đi qua hai tag, nên cách nhận ra theo URL không còn đúng khi tệp lên bản chính thức.
- **Mã có sẵn hai lỗi mà chưa ai gặp, vì chưa có bản chính thức** (đọc mã).
  - Trang lấy số beta từ URL (`betaNumberIn(tagIn(url))` trong `site/src/data/appcast.ts`), nên phần tải về hiện "0.1.0 beta 3" cho bản chính thức.
  - Hộp thoại cập nhật của Sparkle hiện ghi chú của beta cuối, tức thay đổi so với beta trước nó, chứ không phải mọi thay đổi từ bản chính thức trước. `notes/X.Y.Z.md` chỉ vào ghi chú của bản phát hành trên GitHub.
- **Đường quảng bá đã chạy ở chế độ `--dry-run`** tới bước dựng appcast, với tag `v0.1.0` chỉ có ở máy (`Releasing.md`, mục "Còn phải thấy chạy thật"). Phần tạo bản nháp và `publish.sh` cho bản chính thức chưa chạy lần nào.
- **Kế hoạch sửa nằm ở mục 4.** Các quyết định ở mục 3 chờ người bảo trì chốt. Mã và `docs/Decisions.md` chưa có thay đổi nào.

## 1. Các trường của mục appcast khi lên bản chính thức

| Trường | Ai đọc | Bước quảng bá hiện tại | Cần |
|---|---|---|---|
| `sparkle:version` | Sparkle chọn bản (tài liệu Sparkle), các script, trang, `checksums.json` | giữ | giữ, dùng làm khoá để nhận ra mục |
| `title`, `sparkle:shortVersionString` | Sparkle, trang | giữ | giữ, vì đã là "X.Y.Z" |
| `length`, `sparkle:edSignature` của `<enclosure>` | Sparkle kiểm tệp | giữ | giữ |
| `sparkle:minimumSystemVersion` | Sparkle | giữ | giữ |
| `sparkle:channel` | Sparkle, app (lựa chọn "Chính thức"), trang | bỏ | bỏ |
| `url` của `<enclosure>` | Sparkle tải, nút "Tải về", lệnh `shasum` trên trang, nhãn beta trên trang, mọi script tìm mục theo tag | giữ URL beta | đổi sang `…/download/vX.Y.Z/lynkkey-X.Y.Z.dmg` |
| `description` | Hộp thoại cập nhật của Sparkle | giữ ghi chú của beta | đổi sang ghi chú dựng từ `notes/X.Y.Z.md` |
| `pubDate` | Sparkle chỉ dùng trường này cho phát hành theo đợt (tài liệu Sparkle), mà Lynk Key không dùng (D7). Trang hiện ngày này. | giữ ngày của beta | đổi theo Q2 |

Chữ ký EdDSA là chữ ký của tệp lưu trữ (tài liệu Sparkle). `sign_update` chỉ nhận đường dẫn tệp. Tài liệu Sparkle không nói thẳng rằng chữ ký không phủ URL. Lần quảng bá đầu tiên kiểm điều này khi Sparkle trên máy thử nhận mục đã viết lại (mục 6).

## 2. Nơi bị ảnh hưởng

| # | Nơi | Nếu chỉ đổi URL | Cần sửa |
|---|---|---|---|
| A | `scripts/lib/appcast.sh` | Các hàm `appcast_item_*` tìm mục theo tag trong URL. | Tìm mục theo `sparkle:version`. Thêm `appcast_promote` thay cho `appcast_untag` để đổi bốn trường ở mục 1. |
| B | `scripts/release/promote-release.sh` | — | Gọi `appcast_promote`. Dựng `description` bằng `compose-notes.sh --html` và ghi đúng dạng CDATA mà `generate_appcast` dùng. Chặn kịch bản K3. |
| C | `check-appcast.sh --promoted` (kiểm 3) | Kiểm này từ chối, vì nó đòi file giống hệt bản trước, chỉ khác dòng thẻ kênh. | Cho phép đúng bốn trường của đúng một mục khác đi. Mọi byte còn lại giữ nguyên. |
| D | `check-appcast.sh`, kiểm 1 (chạy khi dựng beta) | Beta tiếp theo không dựng được, vì kiểm này tìm `/download/<beta mới nhất đã công bố>/` trong appcast, mà URL đó đã đổi. | Đòi bản mới nhất đã công bố, dù là beta hay chính thức, có mặt trong appcast theo số build. |
| E | `check-appcast.sh --beta --base` (kiểm 2) | Kiểm này đòi các mục cũ giữ số build, kênh, URL và thứ tự. | Thêm `description` và `pubDate` vào phần phải giữ. |
| F | `publish.sh`, dòng "Đang ở đâu" của `docs/Overview.md` | Script dừng, vì nó chỉ viết lại được dòng của beta. | Viết theo Q4. |
| G | `publish.sh` bước 3, mục "Đo được" | Script dừng. Bước này chạy với mọi tag và đòi trang có `id="measured"`, mà trang chỉ hiện mục đó khi `heavyLoad.tag` bằng tag đọc từ URL của bản đang cho tải. | Sửa theo Q3. |
| H | `publish.sh`, kiểm mục mới nhất mang đúng tag | Bước này chỉ kiểm khi tag là beta. | Kiểm cả bản chính thức. |
| I | Trang: `appcast.ts`, `Download.tsx` | Khi URL đổi, nhãn "beta N" tự mất. Lệnh `shasum` cũng tự nêu `lynkkey-X.Y.Z.dmg`. | Thêm test cho bản chính thức. |
| J | Trang: `site-data.ts` so `heavyLoad.tag` với tag của bản đang cho tải | Như G. | Sửa theo Q3. |
| K | `check-site-appcast.sh`: tag của mục đầu appcast phải có trong `Overview.md` | Kiểm này đúng khi mục chính thức đứng đầu. | Không cần sửa mã nếu K3 bị chặn. |

Các nơi sau không cần sửa (đọc mã, trừ khi ghi khác):
- Trong app Lynk Key, `SparkleChannelDelegate` chỉ đọc `channel` của từng mục.
- Cask `lynkkey` ở `codefastlabs/homebrew-tap` có `url` là `…/download/v#{version}/lynkkey-#{version}.dmg` (đọc file cask).
- `.github/workflows/release.yml` chỉ gọi script.
- README, CONTRIBUTING, `docs/Overview.md` và trang không có liên kết DMG nào khác và không dùng `releases/latest` (đo bằng `git grep`).
- `generate_appcast` giữ nguyên từng byte các mục cũ khi dựng beta mới. Mục của beta 3 giữ nguyên qua lần dựng beta 4 và beta 5. Mục của beta 4 giữ nguyên qua lần dựng beta 5 và beta 6, còn mục của beta 5 giữ nguyên qua lần dựng beta 6. Ở lần dựng beta 6, mục của beta 3 rời appcast theo `--maximum-versions 3` (đo, so `site/appcast.xml` ở các commit công bố).

## 3. Quyết định chờ chốt

- **Q1. Quảng bá viết lại mục của beta cuối.** D7 hiện viết "Quảng bá beta cuối là bỏ thẻ kênh khỏi mục của nó". Đề xuất sửa thành: quảng bá viết lại mục của beta cuối thành mục chính thức. Bước này gồm bỏ thẻ kênh, trỏ URL vào DMG của bản chính thức, thay ghi chú và thay ngày. Số build, tệp và chữ ký giữ nguyên.
- **Q2. `pubDate` của bản chính thức.** Đề xuất dùng ngày quảng bá, do `promote-release.sh` đặt. Nhờ vậy `appcast.xml` đính kèm bản phát hành trên GitHub luôn giống `site/appcast.xml`, điều mà `publish.sh` dựa vào. Bản nháp nằm qua đêm thì ngày này lệch một ngày so với ngày công bố ghi ở `Overview.md`. Phương án khác là giữ ngày của beta và coi đó là ngày của tệp.
- **Q3. Mục "Đo được" trên trang.**
  - (a) Đề xuất rằng khi công bố bản chính thức, `publish.sh` đặt `heavyLoad.tag` thành `vX.Y.Z` và ghi tag beta đã đo vào trường mới `measuredTag`. Trang vẫn so theo tag. Hình dạng dữ liệu đổi, nên `WebsiteStack.md` mục "Dữ liệu lúc build" phải sửa theo. Chữ trên trang không đổi.
  - (b) Trang hiện số đo khi bản đang cho tải là bản chính thức cùng X.Y.Z với tag đã đo. Dữ liệu không đổi, nhưng trang dựa vào một suy luận mà nó không tự kiểm được.
- **Q4. Dòng "Đang ở đâu" của `docs/Overview.md`.** Đề xuất hai dòng riêng: "Bản chính thức mới nhất là `vX.Y.Z`, ra ngày …" và dòng beta đang có. `publish.sh` viết lại đúng dòng theo loại tag. Trước bản chính thức đầu tiên thì không có dòng chính thức. Nếu chỉ có một dòng và dòng đó đổi sang dạng chính thức thì lần công bố beta sau dừng, vì dòng không còn theo dạng của beta (đọc mã).
- **Q5. Cấm quảng bá khi appcast đã có beta của phiên bản cao hơn** (K3). Đề xuất cấm. Khi đó `promote-release.sh` dừng và nêu lý do. D7 coi bản chính thức là bước chốt một vòng trước khi phát beta của phiên bản sau.
- **Ghi chú của bản chính thức.** Đề xuất rằng `notes/X.Y.Z.md` kể mọi thay đổi từ bản chính thức trước. Ghi chú của bản chính thức đầu tiên giới thiệu bản đầu. Luật này ghi vào `Releasing.md`.

## 4. Kế hoạch sửa

Các bước dưới đây làm sau khi Q1–Q5 đã chốt.

1. Trong `scripts/lib/appcast.sh`, các hàm tìm mục theo `sparkle:version` và có thêm `appcast_promote`.
2. Trong `check-appcast.sh`, kiểm 1 theo bản mới nhất đã công bố, kiểm 2 giữ cả `description` và `pubDate`, còn kiểm 3 cho phép đúng bốn trường.
3. `promote-release.sh` dùng `appcast_promote`, dựng `description`, đặt `pubDate` theo Q2 và chặn K3.
4. `publish.sh` viết dòng `Overview.md` theo Q4, viết `measurements.json` theo Q3 và kiểm mục mới nhất cho cả bản chính thức. Phần viết lại file tách thành hàm để test offline được.
5. Trên trang, `site-data.ts` sửa theo Q3 và có test cho bản chính thức.
6. Tài liệu cần sửa gồm D7, `Releasing.md`, `WebsiteStack.md`, `docs/Overview.md` và comment đầu các script đã sửa. Ở `Releasing.md`, phần sửa gồm đường chính thức, sơ đồ vòng đời, ghi chú, kiểm trang và mục "Còn phải thấy chạy thật".
7. Script phát hành đi cùng D7 và `Releasing.md` trong một commit. Trang đi cùng `WebsiteStack.md` trong một commit khác.

## 5. Kịch bản phải đúng sau khi sửa

| | Kịch bản | Kết quả cần |
|---|---|---|
| K1 | Bản chính thức đầu tiên `v0.1.0`, mọi người đang ở kênh Beta | Máy đã có beta cuối không tải lại, vì cùng số build (tài liệu Sparkle). Người tải mới nhận `lynkkey-0.1.0.dmg`. |
| K2 | Bản chính thức sau, `v0.2.0`, người dùng đang ở `0.1.0` | Sparkle tải từ URL của `v0.2.0`. Hộp thoại hiện ghi chú của `0.2.0`. |
| K3 | Quảng bá `v0.1.0` khi `v0.2.0-beta.1` đã công bố | Kết quả theo Q5. |
| K4 | Chạy lại `publish.sh` sau một lần dừng giữa chừng | Script nhận ra phần đã xong (appcast, `checksums.json`, `Overview.md`, `measurements.json`) và đi tiếp từ chỗ dừng. |
| K5 | `--dry-run` của `promote-release.sh` và `publish.sh` | Hai script in diff của appcast và các file sẽ đổi, không tạo gì. |
| K6 | Gỡ một bản chính thức hỏng khỏi appcast | Mục cần gỡ tìm theo số build. File beta vẫn ở bản phát hành beta. Thứ tự gỡ của `Releasing.md` không đổi. |
| K7 | Bản sửa gấp `X.Y.Z+1` từ một nhánh (M12) | Bản sửa gấp đi qua cùng bước quảng bá. |
| K8 | Quay về bản trước (D19 (Quay về bản trước)) | Mục chính thức cũ trỏ vào DMG của chính bản đó. |
| K9 | Người dùng đã bấm bỏ qua bản beta cuối trong cửa sổ Sparkle | Bản chính thức cũng bị bỏ qua, vì cùng số build và cùng tệp. Ý này là suy luận, cần kiểm chứng, vì tài liệu Sparkle không nói Sparkle nhớ bản bỏ qua theo trường nào. |
| K10 | Người dùng Homebrew | Cask lên `X.Y.Z` và tải `lynkkey-X.Y.Z.dmg`. |

## 6. Cách kiểm

- `scripts/tests/appcast-tests.sh` kiểm các điều sau:
  - `appcast_promote` đổi đúng bốn trường của một mục;
  - kiểm 3 bắt mọi thay đổi khác;
  - kiểm 1 thấy bản chính thức sau khi quảng bá;
  - kiểm 2 bắt mọi lần ghi đè `description` hay `pubDate`;
  - các hàm tìm mục theo số build.
- Phần thuần dữ liệu của `promote-release.sh` và `publish.sh` cần test offline mới, gồm K3, K4, dòng `Overview.md` và `measurements.json`. Hai script này hiện chưa có test offline nào.
- Ở `site/`, chạy `pnpm test` và `pnpm build`. Test mới kiểm rằng bản chính thức không có nhãn beta, lệnh `shasum` nêu `lynkkey-X.Y.Z.dmg` và mục "Đo được" hiện ra.
- Chạy lại `promote-release.sh --tag v0.1.0 --dry-run` với tag chỉ có ở máy, như lần ghi ở `Releasing.md`, rồi đọc diff của appcast.
- Workflow Test đạt trên commit đó.

Ba phần chưa kiểm được trước lần quảng bá thật là tạo bản nháp chính thức, chạy `publish.sh` cho tag chính thức và cách Sparkle trên máy người dùng nhận mục đã viết lại. Lần ra `v0.1.0` chạy `--dry-run` của cả hai script và đọc diff trước khi công bố.

## 7. Ngoài phạm vi

- `livecheck` của cask đọc mọi bản không phải bản nháp trên GitHub, kể cả beta. Khi đã có bản chính thức mà còn beta mới hơn, `brew livecheck` báo cask cũ, trái với D6 (Phát hành) là cask chỉ theo bản chính thức. Chỗ sửa nằm ở repo tap. Khi đã có bản không phải pre-release, `livecheck` nên bỏ qua các bản pre-release.
