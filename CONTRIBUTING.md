# Đóng góp cho Lynk Key

Cảm ơn bạn muốn góp sức cho Lynk Key. Lynk Key là phần mềm tự do theo giấy phép GPLv3 ([LICENSE](LICENSE)). Mọi đóng góp gửi vào repo cũng theo giấy phép này.

## Trước khi bắt đầu

- Bạn hãy đọc [`docs/Decisions.md`](docs/Decisions.md) trước. Sổ này là nguồn chuẩn duy nhất cho các nguyên tắc (N) và quyết định (D). Lynk Key không nhận thay đổi trái với một mục trong sổ. Muốn đổi một quyết định thì bạn mở issue nêu lý do trước khi viết mã.
- Việc lớn như thêm tính năng, đổi hành vi gõ hay đổi giao diện cần một issue để thống nhất hướng làm trước. Lỗi nhỏ thì bạn gửi PR thẳng.
- [`docs/Overview.md`](docs/Overview.md) tóm tắt dự án. Kiến trúc và đường đi của một phím nằm ở [`docs/internal/Architecture.md`](docs/internal/Architecture.md).

## Chuẩn bị máy

- Bạn cần XcodeGen (`brew install xcodegen`) và Xcode bản ghi trong [`.xcode-version`](.xcode-version) hoặc mới hơn. Chỉ có Command Line Tools thì không đủ, vì `swift test` hỏng khi build sạch do thiếu plugin `TestingMacros`.
- `.xcode-version` là bản Xcode mà CI và bản phát hành dùng. Mã phải build được trên bản đó, kể cả khi máy bạn chạy bản mới hơn. Bản ghim chỉ tăng khi image runner của GitHub đã có đúng bản build đó, trong một commit riêng. `scripts/dev/doctor.sh` tra image và báo khi tăng được.
- Mọi lệnh và script dùng bản Xcode mà `xcode-select` chọn. Nếu `xcode-select -p` trỏ tới Command Line Tools, bạn chọn Xcode một lần bằng `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.
- Bạn nên chạy `scripts/dev/doctor.sh` trước tiên. Script liệt kê những gì máy còn thiếu kèm lệnh sửa và không đổi gì trên hệ thống.
- Bạn bật các hook của repo một lần bằng `git config core.hooksPath .githooks`. Hook `commit-msg` kiểm commit message, còn hook `pre-push` build trang trước mỗi lần đẩy có commit chạm `site/`.

## Chạy test

Không bộ test nào cần Apple ID.

| Phần | Lệnh |
|---|---|
| Engine: quy tắc gõ, đặt dấu, chính tả, khôi phục từ (`Packages/LynkKeyEngine`) | `swift test --package-path Packages/LynkKeyEngine` |
| Phần dùng chung (`Packages/LynkKeyShared`) | `swift test --package-path Packages/LynkKeyShared` |
| Logic của bộ gõ không cần InputMethodKit: phiên gõ, định tuyến phím, theo dõi con trỏ, hai chế độ thay chữ (`Packages/LynkKeyInputMethodCore`) | `swift test --package-path Packages/LynkKeyInputMethodCore` |
| Kiểm lỗi, viết lại và dịch bằng AI: yêu cầu gửi đi, danh sách chỗ sửa, cách chạy Claude và Codex với công cụ giả (`Packages/LynkKeyRefine`) | `swift test --package-path Packages/LynkKeyRefine` |
| Bảng sửa lỗi và dịch (`Apps/LynkKeyRefine`): trạng thái của bảng, chỗ đặt bảng trên màn hình | `swift test --package-path Apps/LynkKeyRefine/Tests` |
| App chủ (`Apps/LynkKey`): cài bộ gõ, onboarding, cửa sổ Cài đặt dựng trong test và không hiện lên màn hình | `swift test --package-path Apps/LynkKey/Tests` |
| Biên dịch project Xcode không ký: bộ gõ (`Apps/LynkKeyInputMethod`, lớp InputMethodKit chưa có test offline) và app chủ, ở bản Debug và ở bản Release với cờ của bản phát hành (`LYNKKEY_OFFICIAL=YES`, D7). Workflow Test chạy bước này song song với các bộ test | `xcodegen generate`, rồi lệnh `xcodebuild build … CODE_SIGNING_ALLOWED=NO` ở job `build` của `.github/workflows/test.yml` |
| Script (`scripts/`): quy ước của mọi script, đọc và sửa appcast, khoá và chữ ký Ed25519, hợp nhất `checksums.json`, cắt log chẩn đoán theo ô, báo cáo thời gian xử lý phím (`perf-report.sh`), dọn cài đặt WebStorm sau lượt gõ thử, các cờ của `install-app.sh`, worktree bản Release, phím tắt chuyển nguồn đầu vào, lưu và trả khoá `defaults`, khung của các trang gõ thử, hàng tiến độ của `log.sh` | mọi file `scripts/tests/*-tests.sh`, mỗi file chạy riêng (ví dụ `scripts/tests/appcast-tests.sh`) |
| Trang web (`site/`): kiểu, lint, định dạng, test chuỗi, build và kiểm đầu ra | `pnpm --dir site install --frozen-lockfile`, rồi `pnpm --dir site typecheck`, `lint`, `format:check`, `test`, `build`. Bản Node và pnpm theo `site/package.json`. |

Test hiệu năng chạy trong mọi lần `swift test` với ngưỡng lỏng. Mọi khẳng định về hiệu năng cần số đo của bản Release, lấy bằng `swift test -c release --package-path Packages/LynkKeyEngine --filter Performance`.

### Chọn test theo thay đổi

Mỗi lần chạy test trả lời một câu hỏi: thay đổi vừa làm có làm hỏng hành vi nào không. Vì vậy test được chọn theo đường thực thi mà thay đổi chạm tới, không theo tên file hay theo thói quen chạy hết. Test chia bốn tầng, mỗi tầng chạy thêm khi tầng dưới không trả lời đủ câu hỏi:

| Tầng | Gồm | Thời gian |
|---|---|---|
| L0, kiểm tĩnh | hook của commit (`check-comments`, `check-format`, `check-commit-msg`), `zsh -n` cho script đã sửa, `scripts/check-l10n/check.sh` khi đổi chuỗi giao diện; workflow Test chạy lại `check-comments`, `check-format` và `check-l10n` trên cả repo | vài giây |
| L1, offline | bộ `swift test` của gói đã sửa và của mọi gói phụ thuộc vào nó, test của script đã sửa trong `scripts/tests/` | khoảng 70 giây cho cả bốn gói Swift (đo trên máy M3 Max, build đã có cache) |
| L1, đột biến | `scripts/check-mutants/check.sh`: mỗi bản đột biến trong danh mục đưa lại một lỗi đã sửa, và test của gói phải bắt được nó | khoảng 6 phút cho 107 bản của cả hai gói khi chia ba nhóm chạy song song, mỗi nhóm một `--only` và một `--out` riêng (đo ngày 22/12/2026 trên máy M1 Pro, 25 bản của engine là nhóm lâu nhất) |
| L2, app thật có chủ đích | các ô của `scripts/selftest/typing/run.sh` mà thay đổi chạm tới, mỗi ô một lượt | vài phút |
| L3, lượt đầy đủ | `scripts/selftest/typing/regression.sh --all` (trước phát hành: `--all --changed`, đoạn "Chỉ gõ lại ô đã đổi"), các app còn lại và bài tải nặng `scripts/selftest/load/heavy.sh` (D42) | đo trên máy M3 Max ngày 20/12/2026: `regression.sh --all` với 13 ca trên 9 app mất 18 phút với bộ gõ bản Debug bật log; ngay sau đó `--all --changed` mất 11 giây, vì chỉ một ô cần gõ lại; `heavy.sh` mất 6 phút với bản Debug (đo trước khi script đọc log bằng `log stream`); các app còn lại chưa đo |

**Tìm tầng cần chạy:**

- Thay đổi chỉ ở tài liệu hay comment cần L0.
- Thay đổi mã cần L1. Các gói phụ thuộc nhau theo `Package.swift` và `project.yml`: `LynkKeyShared` dùng `LynkKeyEngine`; `LynkKeyInputMethodCore` dùng cả hai; app chủ dùng `LynkKeyShared`; bộ gõ dùng cả ba. Sửa `LynkKeyEngine` vì thế cần cả bốn bộ test.
- Thay đổi trong `Packages/LynkKeyEngine/Sources` hay `Packages/LynkKeyInputMethodCore/Sources` cần thêm bước đột biến của gói đó. Mỗi bản sửa lỗi ở hai gói này thêm vào danh mục (`scripts/check-mutants/*.tsv`) một bản đột biến đưa lỗi đó quay lại, ngay ở commit sau commit sửa vì cột `fix` ghi mã của commit sửa, và bản đó phải bị test bắt. Một bản sống sót nghĩa là test chưa phủ lỗi đó: thêm test trong commit của bản đột biến, không gộp vào commit sửa, vì gộp làm đổi mã mà cột `fix` đã ghi.
- Thay đổi cần thêm L2 khi kết quả của nó phụ thuộc vào cách app đích trả lời bộ gõ. Đó là các trường hợp sau:
  - Lớp nối InputMethodKit (`Apps/LynkKeyInputMethod`): lớp này chưa có test offline.
  - Đường thay chữ và theo dõi vị trí trong `LynkKeyInputMethodCore` (`TypingSession`, `InPlaceComposer`, `CursorTracker`, `ClientRange`, `FieldReplacement`, `HeldText`, `MarkedComposer`, `KeyRouter`).
  - Thay đổi engine làm đổi số ký tự bộ gõ xoá hay chèn: ⌫, khôi phục từ (D4), thêm dấu cho từ đã gõ (D20).
  - Script gõ thử.
- Thay đổi cần L3 trong các trường hợp sau:
  - Trước mỗi bản phát hành, cùng bài tải nặng.
  - Khi macOS hay một app trong danh sách tương thích lên phiên bản chính mới: app đổi hành vi mà mã của Lynk Key không đổi.

**Chỉ gõ lại ô đã đổi.** Lượt L3 trước phát hành chạy `regression.sh --all --changed`. Mỗi ô gõ bằng một bản Lynk Key dựng từ commit sạch được ghi vào sổ `build/regression/ledger.tsv` của máy đó, kèm khoá của ô. Khoá gồm bản macOS, chip, cài đặt của Lynk Key, cài đặt sửa chữ và các nguồn đầu vào đang bật của macOS, nhịp gõ, app và phiên bản của nó, chuỗi phím và đáp án của ca. Với `--changed`, script bỏ qua một ô khi lần gõ mới nhất của khoá đó đã đạt trên một bản có cùng mã sản phẩm với bản đang cài. Mã sản phẩm là các đường dẫn đi vào DMG (`scripts/lib/product-paths.sh`), cùng định nghĩa mà `scripts/release/pending.sh` và `check-measurements.sh` dùng. Vì vậy, một app tự cập nhật chỉ làm gõ lại các ô của app đó, còn một commit chỉ đổi tài liệu, test hay script thì không làm gõ lại ô nào. Cấu hình Debug hay Release được ghi nhưng không nằm trong khoá: ở thang nhịp ngày 13/12/2026, bản Release, bản Debug tắt log và bản Debug bật log cho cùng chữ ([`docs/internal/Compatibility.md`](docs/internal/Compatibility.md) đầu mục 5). Mức tải của máy không nằm trong khoá, nên lượt L3 chạy khi máy rảnh. Khi so một ô trượt với bản gốc, luật trùng điều kiện ở đoạn "Đáp án và bản gốc" vẫn áp.

Đổi `InPlaceComposer`, `CursorTracker`, ngưỡng `settleInterval` hay đường xử lý câu trả lời muộn cần L1, bước đột biến và các ô L2 có chủ đích, không cần L3. Đổi `LynkKeyInputController` hay `TypingSession` cần L1 và các ô L2 có chủ đích. Phép thử bằng bản đột biến ([`docs/internal/research/TypingTestAppReuse.md`](docs/internal/research/TypingTestAppReuse.md) mục 4) cho thấy test offline bắt cả ba bản đột biến, còn các ô trên app thật chỉ bắt hai bản, và chỉ ở nhịp phím dồn.

**Chọn ô ở L2.** Lần ngược từ hàm hay kiểu vừa sửa tới chỗ gọi nó (`git grep <tên>`), rồi chạy các ô có đường đi qua chỗ đó.
- Với mã sản phẩm, chọn một app cho mỗi công nghệ giao diện mà hành vi bị chạm có nghĩa ở đó. Các công nghệ giao diện nằm ở [`docs/internal/Compatibility.md`](docs/internal/Compatibility.md) mục 3. Một app đại diện chỉ bắt được lỗi chung của công nghệ đó; lỗi riêng của từng app chỉ L3 bắt được.
- Với script gõ thử, chạy các app có ô chạy qua hàm đã sửa. Hàm dùng chung (chọn nguồn đầu vào, gửi phím, đọc lại chữ) chạy trong mọi ô. Sửa hàm đó cần một ô cho mỗi cách mở và đọc ô khác nhau, như trang thử trên trình duyệt, tài liệu mới của trình soạn thảo, cửa sổ terminal.

**Nâng thêm một tầng khi không lần được phụ thuộc.** Có ba loại phụ thuộc mà `git grep` không chỉ ra:
- Biến dùng chung giữa các file script.
- Logic mà test chép lại thay vì gọi mã thật: `ExternalCasesTests.seedTypedWord`, `ImkField`, các bước của controller chép trong `FakeSessionHost`. Sửa `InPlaceComposer` thì đọc lại cả các bản chép này.
- Cài đặt của macOS: tự sửa chính tả, tự viết hoa, tự chuyển nguồn theo tài liệu.

**Đáp án và bản gốc.** Mỗi ô so chữ đọc lại với chữ mong đợi, viết theo chính tả và [`docs/Decisions.md`](docs/Decisions.md). Bản gốc, tức mã trước thay đổi, chỉ chạy khi một ô trượt mà chưa rõ lỗi do thay đổi hay do app. Khi đó hai bản chạy xen kẽ nhau trong cùng một phiên, mỗi bản ít nhất ba lượt.

Kết quả của một lần chạy cũ chỉ thay được lần chạy bản gốc khi hai lần chạy trùng mọi điều kiện sau:
- máy và bản macOS;
- phiên bản app;
- commit và cấu hình (Debug hay Release) của Lynk Key;
- cách gõ;
- các cài đặt nguồn đầu vào;
- mức tải của máy;
- nhịp gõ.

`regression.sh` ghi vào `environment.txt` bản macOS, commit, bản Lynk Key đã cài, cài đặt của Lynk Key, nhịp gõ và phiên bản từng app. Máy, mức tải và cài đặt nguồn đầu vào của macOS không có trong file đó, nên người chạy ghi kèm khi định dùng lại kết quả. Thiếu một điều kiện thì không so hai lần chạy với nhau.

**Chứng minh tương đương thay cho bản gốc.** Thay đổi chỉ di chuyển mã mà không sửa nội dung thì chứng minh bằng văn bản. Ví dụ là tách một script thành các file nạp bằng `source`. Ghép các phần trở lại vào chỗ dòng nạp phải cho ra đúng từng byte của bản cũ. Công cụ ghép phải báo trượt khi cố ý đổi chỗ, xoá, nhân đôi hay sửa một dòng. Khi phép ghép đạt, L2 chỉ còn mỗi file mới một ô để chứng minh file nạp và chạy được, không cần bản gốc. Thay đổi có sửa nội dung, kể cả đổi tên, không dùng cách này.

## Build và cài bằng Team của bạn

Bộ gõ và app chủ dùng chung cài đặt qua một App Group. macOS chỉ chấp nhận App Group khi bản dựng ký bằng một Team ID thật, nên bản ký ad-hoc không chạy được. Personal Team miễn phí là đủ.

1. Bạn mở Xcode, vào Settings › Accounts và đăng nhập Apple ID. Xcode tạo Personal Team và chứng chỉ "Apple Development" khi cần.
2. Bạn chép file mẫu rồi điền Team ID vào. Team ID có ở Settings › Accounts hoặc ở trường `OU=` của chứng chỉ "Apple Development" trong Keychain Access.

   ```sh
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```

   Git bỏ qua file này. Bạn đừng sửa Team trong `project.yml` hay `Config/Signing.xcconfig`.
3. Bạn build và cài LynkKey.app vào `/Applications`:

   ```sh
   scripts/dev/install-app.sh
   ```

   Script sinh project, build bản Release (bộ gõ nằm trong app), kiểm bản build rồi đặt app vào `/Applications`. Bản LynkKey.app cũ ở đó chuyển vào Thùng rác. Chỉ LynkKey.app trong thư mục Applications mới cài và thay bộ gõ (D37 (Cài bộ gõ)), nên bản mở từ thư mục build không cài được.
4. Lần đầu trên một máy, bạn mở Lynk Key trong `/Applications`, bấm "Bật Lynk Key" rồi bấm Allow trong hộp thoại của macOS. Bạn không cần đăng xuất. Nếu không bật được, bạn làm theo màn "Chưa bật được Lynk Key" của app. Script không cài bộ gõ lần đầu và không bật gì (N4 (Không tự đổi cài đặt hệ thống)).
5. Những lần sau, bạn chỉ cần chạy lại `scripts/dev/install-app.sh`. LynkKey.app vừa cài tự thay bộ gõ đã cài và giữ nguyên danh sách nguồn đầu vào bạn đã bật.

Script build bản Release trong worktree `.claude/worktrees/release` từ đúng một commit, nên bản cài vẫn là bản của một commit dù cây làm việc còn thay đổi chưa commit. Commit mặc định là HEAD. `--ref <commit>` chọn một commit khác, còn `--main` fetch rồi lấy `origin/main`. Với `--debug`, script cài bản Debug của cây làm việc, kể cả thay đổi chưa commit. Bản Debug là bản duy nhất ghi nhật ký theo từng phím để đo (D8 (Không telemetry)); cách đo nằm ở [`docs/internal/Compatibility.md`](docs/internal/Compatibility.md) mục 4. Với `--no-build`, script cài lại bản Release đã build trong worktree mà không build lại. Để gõ hằng ngày, bạn hãy dùng bản Release.

Bản bạn tự dựng là bản phát triển (D7 (Cập nhật và loại bản dựng)). Sparkle không chạy trong bản này. Bản phát hành chỉ do quy trình phát hành trên CI tạo ra (`scripts/release/`, `.github/workflows/release.yml`, [`docs/internal/Releasing.md`](docs/internal/Releasing.md)).

Lỗi ký, lỗi App Group hay chứng chỉ bị thu hồi có cách xử lý ở [`docs/internal/Troubleshooting.md`](docs/internal/Troubleshooting.md).

## Gỡ và quay về bản phát hành

- Trên một máy chỉ có một bản Lynk Key, vì bản phát triển và bản phát hành có cùng Bundle ID (D37). Bản bạn dựng thay bản Lynk Key đang cài.
- Muốn quay về bản phát hành, bạn cài lại từ DMG trên [lynkkey.codefastlabs.com](https://lynkkey.codefastlabs.com) hoặc bằng `brew install --cask codefastlabs/tap/lynkkey`. Nếu Lynk Key hiện banner "Cài lại", bạn bấm nút đó, vì bộ gõ đã cài mang Team ID của bạn.
- Muốn gỡ, bạn dùng "Gỡ cài đặt" trong Lynk Key (D16 (Bảo trì và gỡ cài đặt)).
- `scripts/dev/clean-lynkkey.sh --dry-run` chỉ liệt kê mọi dấu vết của Lynk Key trên máy (chạy không tham số cũng liệt kê rồi thoát 2).

## Quy ước

- Quy ước mã nguồn nằm ở [`docs/internal/CodeConventions.md`](docs/internal/CodeConventions.md), cách viết comment ở [`docs/internal/CodeComments.md`](docs/internal/CodeComments.md). Trước khi commit, bạn chạy `scripts/check-comments/check.sh` để kiểm comment trong diff đang stage. Mã Swift định dạng bằng `swift-format`: `scripts/check-format/check.sh --fix` định dạng lại, còn hook `pre-commit` và workflow Test kiểm định dạng. Để `git blame` bỏ qua các commit chỉ đổi định dạng, bạn chạy `git config blame.ignoreRevsFile .git-blame-ignore-revs` một lần cho mỗi bản clone. Mã, comment và commit viết bằng tiếng Anh. Engine không chép mã từ OpenKey hay UniKey.
- Mỗi việc là một commit, theo [Conventional Commits](https://www.conventionalcommits.org/), ví dụ `feat:`, `fix:`, `docs:`. Tiêu đề dài không quá 72 ký tự. Thân ngắn, nói vì sao đổi và đã kiểm bằng gì, không liệt kê file đã sửa.
- `LynkKey.xcodeproj` sinh từ `project.yml`. Bạn sửa `project.yml` và không sửa hay commit `.xcodeproj`.
- Giao diện dùng thành phần của macOS và bố cục theo System Settings (D9 (Giao diện)). Nội dung từng màn hình nằm ở [`docs/internal/UI.md`](docs/internal/UI.md). Muốn đổi giao diện thì bạn mở issue kèm ảnh chụp hoặc bản phác thảo trước.
- Chuỗi giao diện nằm trong String Catalog, khoá là câu tiếng Anh và có bản tiếng Việt (D41 (Ngôn ngữ giao diện)). Thuật ngữ nằm ở [`docs/internal/Glossary.md`](docs/internal/Glossary.md). Chuỗi không hứa điều chưa kiểm chứng (N5 (Chỉ hứa điều đã kiểm chứng)). `scripts/check-l10n/check.sh` kiểm các chuỗi này.
- Tài liệu viết theo [`docs/CLAUDE.md`](docs/CLAUDE.md) và D44 (Văn xuôi tiếng Việt). Cách đo độ đúng khi gõ nằm ở [`scripts/CLAUDE.md`](scripts/CLAUDE.md), cách viết script ở [`scripts/README.md`](scripts/README.md).

## Gửi PR

- Mọi test liên quan phải xanh.
- Phần mô tả PR nói bạn đã thử gì và thử ở đâu: ứng dụng nào, bản macOS nào, kiểu gõ nào.

## Báo lỗi gõ

Bạn mở issue và ghi tên ứng dụng, bản macOS, kiểu gõ (Telex, VNI hay Telex đơn giản) cùng chuỗi phím đã gõ. Đừng dán nội dung riêng tư vào issue.
