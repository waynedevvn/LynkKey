# Scripts

Công cụ dòng lệnh để build, cài, kiểm và đo Lynk Key. Trang này dành cho người góp mã và agent khi viết hay chạy script, gồm thư mục nào chứa gì, phần đầu của mỗi script, nghĩa của từng tác dụng phụ và cách script in ra terminal. Ai được chạy script nào: [CLAUDE.md](../CLAUDE.md), mục "Điều phối".

## Thư mục

Bảng này nói thư mục nào để làm gì. Từng script làm gì và gọi thế nào thì đọc ở phần đầu của nó: `<script> --help`, hoặc `head -3 scripts/<thư mục>/*.sh` để xem cả thư mục.

| Thư mục | Để làm gì |
|---|---|
| `dev/` | cài Lynk Key, xem bản đang cài, kiểm máy còn thiếu gì và gỡ sạch Lynk Key |
| `build/` | bước build do `project.yml` gọi |
| `check-*/` | kiểm tĩnh mã, comment, String Catalog và commit message; mỗi thư mục có một `check.sh` cùng dữ liệu của nó. `check-mutants/` kiểm chính các test Swift bằng bản đột biến |
| `tests/` | test offline của script, thư viện và công cụ Swift trong `scripts/` |
| `selftest/` | thử Lynk Key đang cài trên app thật: `typing/` gõ thử và bộ ca hồi quy, `load/` gõ khi máy bận, `settings-window/` cửa sổ của app chủ, `app-group.sh` đường cài đặt từ app chủ tới bộ gõ |
| `perf/` | đọc thời gian xử lý phím từ nhật ký của bộ gõ |
| `release/` | dựng, kiểm, quảng bá và công bố bản phát hành ([`Releasing.md`](../docs/internal/Releasing.md)); `notes/` giữ ghi chú của từng bản |
| `assets/` | sinh biểu tượng, nền cửa sổ DMG và ảnh xem trước GitHub |
| `design/` | chụp canvas thiết kế vào `docs/canvas/` |
| `research/` | phép đo cho tài liệu nghiên cứu; mỗi thư mục là một câu hỏi |
| `lib/` | phần từ hai script ở hai thư mục khác nhau trở lên cùng dùng, hoặc phần tách ra để có test |

Hook git ở `.githooks/`, ngoài `scripts/`: `pre-commit` và `commit-msg` gọi các `check-*`, `pre-push` build `site/` khi commit được đẩy chạm tới nó. Bật bằng `git config core.hooksPath .githooks`; `dev/doctor.sh` kiểm việc bật này.

**Phần dùng chung nằm ở đâu.** Đoạn mã mà script thứ hai cần thì chuyển tới chỗ chung, không chép. Các script trong cùng một thư mục dùng chung một file ở thư mục đó (`selftest/typing/typing-common.sh`, `selftest/load/perf-values.sh`); script ở hai thư mục khác nhau dùng chung một file ở `lib/`. Script không nạp file hay biên dịch công cụ Swift từ thư mục của một script khác; gọi trọn một script khác thì được.

## Đầu mỗi script

Mỗi script tự mô tả ở phần đầu file, và không nơi nào khác liệt kê từng script. `scripts/tests/script-conventions-tests.sh` kiểm các ý dưới đây cùng dòng `set` ở mục "Viết script zsh".

- Dòng chú thích đầu: script làm gì.
- `# Usage:`: cách gọi và mọi tuỳ chọn.
- `# Side effects:`: ngay sau dòng chú thích đầu, dùng đúng các từ trong bảng "Tác dụng phụ" dưới đây.

File `.swift` trong `scripts/` là công cụ do một script `.sh` biên dịch và chạy; nó hưởng tác dụng phụ của script gọi nó. File `.py` trong `scripts/research/external-tests/` (mục "Ngôn ngữ") cũng vậy: `compare.sh`, `extract.sh` và `fetch-word-lists.sh` gọi chúng. Script gọi một script khác hưởng mọi tác dụng phụ của script đó với đối số nó truyền. File `.sh` chỉ là một phần của script khác (nạp bằng `source`, không chạy riêng, không có bit thực thi) ghi `# Side effects: as <script>, which sources it`, vì các hàm của nó làm đúng những gì script nạp nó làm. Tìm script gọi một công cụ: `grep -rn <tên file> scripts`. Tên file `.swift` viết PascalCase như mọi mã Swift của repo (`InputSource.swift`); tên công cụ biên dịch ra là một lệnh nên viết chữ thường nối gạch như script (`lynkkey_swift_tool input-source …` ra `build/tools/input-source`).

## Tham số

Mọi script nhận tham số theo cùng một cách, để người và agent đoán được cách gọi mà không phải đọc mã, và để một lần gọi sai không bao giờ thành một lần chạy thật.

- **Đọc tham số bằng `scripts/lib/args.sh`.** Script đọc hết mọi tham số trong một vòng `while (( $# ))`, không chỉ `$1`. `-h` và `--help` in phần đầu file rồi thoát 0. Tham số lạ, cờ thiếu giá trị, giá trị là một cờ khác (bắt đầu bằng `--`) và hai cờ không đi cùng nhau đều dừng với mã 2 và một câu báo chỉ tới `--help`. Không dùng `${2:?}`: zsh thoát 1, mà ở script đo mã 1 nghĩa là chữ sai.
- **Chỉ có cờ dài, không có tham số vị trí.** Giá trị đặt sau dấu cách (`--runs 3`, không viết `--runs=3`). Danh sách ngăn bằng dấu phẩy (`--apps safari,notes`). Một cờ lặp lại được khi mỗi giá trị là một mục riêng có thể chứa dấu phẩy, như chuỗi phím.
- **Một khái niệm một tên.** Cờ ở bảng dưới mang đúng một nghĩa ở mọi script. Khái niệm mới mà nhiều script cần thì thêm một hàng vào bảng trước khi dùng.
- **Script nhiều chế độ chọn chế độ bằng cờ loại trừ nhau** (`compose-notes.sh --check`, `--markdown`, `--html`). Script kiểm việc loại trừ bằng `arg_mode`; cờ chỉ thuộc một chế độ mà đi với chế độ khác cũng là gọi sai.
- **Chạy không tham số thì không làm phiền ai.** Script có tác dụng phụ ngoài `none`, `builds`, `writes repo files` và `network` thì khi chạy không chỉ rõ đích chỉ in việc sẽ làm, như `--dry-run`, rồi thoát 2. Đích là cờ chọn đích (`--apps`, `--cases`, `--tag`) hoặc `--all`; script chỉ có một việc để làm nhận `--yes`. Ngoại lệ: `dev/install-app.sh` chạy không tham số là lần cài bản Release hằng ngày (`CONTRIBUTING.md`); bản Release luôn build trong worktree `.claude/worktrees/release` từ một commit (`lib/release-worktree.sh`), còn bản Debug và `--build-only` build cây làm việc.
- **Không có đầu vào ẩn đổi đích của lần chạy.** Biến môi trường làm đổi hành vi ghi ở đầu file. Đích (tag, app, thư mục) chỉ đến từ tham số, không lấy mặc định từ biến của CI như `GITHUB_REF_NAME`.
- **Đường dẫn tương đối tính từ thư mục đang đứng**, như mọi lệnh khác.

| Cờ | Nghĩa |
|---|---|
| `--all` | đích là mọi app, mọi ca hay mọi ô của script; đầu file ghi rõ khi `--all` chỉ là một bộ mặc định (`selftest/typing/run.sh --all` là bốn app không cần đăng nhập và không phải chạy một mình) |
| `--app PATH` | bản `.app` mà script kiểm, thay cho bản build của cây làm việc |
| `--apps A,B` | app để gõ thử, theo tên mà `selftest/typing/run.sh --help` liệt kê |
| `--build-dir DIR` | thư mục của một bản build đã xong |
| `--cases A,B` | ca hay ô theo mã của script (mẫu glob được ở script ghi rõ) |
| `--commit SHA` | commit mà script kiểm hay ghi |
| `--delay MS` | nhịp giữa hai phím, mili giây |
| `--dry-run` | in việc sẽ làm, không làm gì ngoài đọc |
| `--file FILE` | file văn bản mà script kiểm, như một commit message |
| `--input PATH` | file hay thư mục dữ liệu mà script đọc thay cho nguồn mặc định |
| `--input-method PATH` | bộ gõ (`.app`) mà script đo, thay cho bản ở `~/Library/Input Methods` |
| `--keys KEYS`, `--expect TEXT` | chuỗi phím gõ thử và chữ đáp án |
| `--out PATH` | thư mục hay file mà script ghi kết quả vào |
| `--ref REF` | commit, nhánh hay tag git để đọc |
| `--runs N` | số lượt lặp |
| `--source ID` | nguồn đầu vào: `lynkkey`, `apple` (Telex của Apple) hoặc một ID nguồn đầu vào; đầu file ghi các giá trị script nhận |
| `--tag vX.Y.Z[-beta.N]` | tag phát hành |
| `--yes` | xác nhận việc làm phiền người dùng hay xoá dữ liệu của script chỉ có một việc |

Cờ riêng của một script (như `install-app.sh --debug`) ghi ở đầu file của nó.

## Tác dụng phụ

| Từ | Nghĩa |
|---|---|
| `none` | chỉ đọc; không ghi gì ngoài file tạm |
| `builds` | ghi vào `build/` hoặc thư mục tạm (biên dịch bằng xcodegen, xcodebuild, swiftc; xuất ảnh; tải file), không đổi file git theo dõi |
| `writes repo files` | ghi đè file git theo dõi trong repo (xem bằng `git diff`) |
| `installs input method` | thay bộ gõ trong `~/Library/Input Methods` (script không tự chép: LynkKey.app vừa cài thay nó, D37 (Cài bộ gõ)) |
| `installs app` | chép LynkKey.app vào `/Applications` và đăng ký với LaunchServices |
| `kills processes` | dừng tiến trình đang chạy (bộ gõ, LynkKey.app, app do script tự mở) |
| `takes the screen` | mở app, gõ phím hoặc bấm chuột tự động: người đang dùng máy không dùng được máy trong lúc chạy |
| `changes input source` | chọn lại nguồn đầu vào hoặc bỏ Lynk Key khỏi nguồn đầu vào |
| `changes user settings` | ghi `defaults`, cài đặt App Group của người dùng hoặc tệp cài đặt của app khác (script tự trả lại khi xong, trừ khi ghi khác; ví dụ `typing/run.sh` với `webstorm`: WebStorm ghi dự án tạm của lượt chạy vào cài đặt của nó, và `typing/webstorm-cleanup.sh` chỉ gỡ được các mục đó khi WebStorm không chạy) |
| `deletes data` | xoá hoặc chuyển vào Thùng rác dữ liệu, bộ cài của Lynk Key |
| `network` | gọi tới máy chủ ngoài (tải một trang, một file) và không đổi gì ở đó; chỉ ghi file tạm |
| `changes GitHub` | tạo hoặc đổi thứ trên GitHub (bản nháp phát hành) bằng tài khoản đang đăng nhập `gh` |
| `changes online accounts` | tạo hoặc đổi tài liệu trong tài khoản trực tuyến đang đăng nhập ngoài GitHub (Google Docs, Word trên web, Notion, ghi chú đồng bộ iCloud) |

Script có tác dụng phụ làm phiền người đang dùng máy hay đổi thứ ở ngoài máy (mọi từ ngoài `none`, `builds`, `writes repo files`, `network`) chỉ do agent điều phối chạy; subagent không chạy chúng. Lần chạy chiếm màn hình chỉ chạy khi người bảo trì đã đồng ý trong chat, ở mọi chế độ quyền (`CLAUDE.md`, mục "Điều phối").

## Ngôn ngữ

Lynk Key viết bằng Swift, nên script chỉ dùng thứ có sẵn khi đã cài Xcode:

- **zsh** cho phần điều phối: gọi lệnh, đọc tham số, in kết quả.
- **Swift** cho phần cần API của Apple (Accessibility, nguồn đầu vào, pasteboard, vẽ ảnh) hoặc có logic đáng kể (đọc JSON, plist, so văn bản tiếng Việt). Script gọi bản đã biên dịch qua `lynkkey_swift_tool` (`scripts/lib/swift-tool.sh`), không chạy `swift file.swift`: chạy kiểu thông dịch thì mỗi lần mất khoảng một giây để biên dịch lại.
- **Công cụ có sẵn của macOS**: `defaults`, `plutil`, `PlistBuddy`, `awk`, `sed`, `osascript`. AppleScript là cách duy nhất để điều khiển app khác.

Không dùng Python, Perl hay Ruby: bản `python3` trên máy là của Command Line Tools, cũ và không được hứa giữ lâu dài, còn người đóng góp cho một dự án Swift không cần đọc thêm ngôn ngữ khác. Ngoại lệ duy nhất là `scripts/research/external-tests/`: công cụ đọc file test của dự án khác cho tài liệu nghiên cứu, không chạm vào máy hay sản phẩm, giữ nguyên bằng Python.

## Viết script zsh

- Dòng đầu `#!/bin/zsh` (bash có sẵn trên macOS là bản 3.2).
- Mỗi script chạy riêng, tức không phải file nạp bằng `source` trong `scripts/lib/`, có dòng `set` với `-u` và `-o pipefail`. Cờ `-u` coi biến chưa đặt là lỗi. Cờ `-o pipefail` làm cả pipeline hỏng khi một lệnh giữa pipeline hỏng.
- `-e` chỉ bật ở script dừng ngay khi có lỗi. Script gom lỗi rồi báo một lượt (ví dụ `clean-lynkkey.sh`, `typing/run.sh`) để `-e` tắt và tự kiểm mã thoát.
- Dưới `pipefail`, `grep -q` ở cuối pipeline có thể làm lệnh trước nó hỏng vì SIGPIPE: so trong shell (`[[ $(lệnh) == *mẫu* ]]`) hoặc dùng `grep -c`.
- Script dùng bản Xcode mà `xcode-select` chọn, không đặt `DEVELOPER_DIR` và không viết cứng đường dẫn Xcode. Công cụ nằm trong Xcode thì tìm bằng `xcrun --find`, hoặc từ `xcode-select -p` khi `xcrun` không thấy nó (như `ictool` của Icon Composer). `dev/doctor.sh` báo khi `xcode-select` chưa trỏ tới Xcode.
- Chờ một trạng thái bằng `scripts/lib/wait.sh`, không bằng `sleep` cố định. `sleep` chỉ dùng ở chỗ không có gì để đọc, kèm chú thích lý do.
- ShellCheck không đọc zsh nên không có chú thích `# shellcheck`.

## Test offline của script

- Test offline của một script, thư viện hay công cụ Swift trong `scripts/` nằm ở `scripts/tests/` và tên là `<thứ được kiểm>-tests.sh`, theo cách Apple đặt tên test ([`docs/internal/CodeConventions.md`](../docs/internal/CodeConventions.md)). Thứ được kiểm viết kebab-case, như `cell-log-tests.sh` cho `CellLog.swift`. Tiền tố `check-` dành cho công cụ kiểm thứ thật: bản build, appcast đang phục vụ, commit message, lần gửi phím thật.
- Test chạy trên dữ liệu dựng tay trong thư mục tạm, không mạng, không hiện cửa sổ, nên tác dụng phụ chỉ là `none` hoặc `builds`.
- Mỗi ca đi qua `scripts/lib/test.sh`: `expect_eq`, `expect_status`, `expect_same_file`, rồi `test_done` in số ca và dòng cuối. Tên ca bằng tiếng Việt, nói hành vi được kiểm.
- Mã thoát: 0 mọi ca đạt; 1 có ca không đạt; 2 không chạy được ca nào (công cụ không biên dịch được).
- Workflow Test chạy mọi file `scripts/tests/*-tests.sh`, nên test mới không cần thêm vào workflow. Lệnh chạy ở `CONTRIBUTING.md`, mục "Chạy test".

## Đầu ra

Mọi script in ra terminal bằng tiếng Việt, qua các hàm của `scripts/lib/log.sh` (nạp bằng `source`), để mọi script trông như nhau:

```
==> Build Release universal (scheme LynkKey)
    kiến trúc: arm64 x86_64
✓ Chữ ký hợp lệ, không có quyền mạng (N2)
! Bộ gõ đã cài (fa954b8) khác repo (416eddd)
    cài lại bằng scripts/dev/install-app.sh
✗ Bản build không phải universal (D1)
==> Xong · 2 phút 14 giây
```

| Hàm | Lynk Key | Luồng | Dùng khi |
|---|---|---|---|
| `log_step` | `==>` | stdout | bắt đầu một bước |
| `log_detail` | 4 dấu cách | stdout | chi tiết của bước đang chạy |
| `log_ok` | `✓` | stdout | một điều kiện đạt |
| `log_warn` | `!` | stderr | có điều cần xem, script chạy tiếp |
| `log_error` | `✗` | stderr | lỗi; script gọi tự quyết dừng hay không |
| `log_hint` | 4 dấu cách | stderr | cách xử lý cảnh báo hay lỗi ngay trên |
| `log_die` | `✗` | stderr | lỗi rồi thoát (mã mặc định 1) |
| `log_done` | `==>` | stdout | dòng cuối của script chạy xong, kèm thời gian từ lúc bắt đầu |

- Mã thoát: 0 đạt; 1 lỗi hoặc kiểm không đạt; 2 gọi sai (tham số lạ, hai cờ không đi cùng nhau). Script có mã riêng thì ghi ở đầu file. Script đo độ đúng khi gõ (`selftest/typing/run.sh` và các script gọi nó) giữ mỗi mã một nghĩa: 1 là đọc lại được chữ mà chữ khác đáp án, 2 là không chạy được (lỗi chuẩn bị hay gọi sai), 3 và 4 là lượt chạy dừng (kiểm tra trước khi gõ, nguồn đầu vào), 5 là không có kết quả (không đọc lại được chữ), 6 là lượt chạy chưa dọn xong thứ nó đã tạo (tài liệu, ghi chú, app nó mở, tiến trình gửi phím). Mã 6 thắng mọi mã khác và đi kèm tên từng thứ còn sót. Khi các ô của một lần chạy cho nhiều mã, script trả mã theo thứ tự 6, rồi 2, 3 hay 4, rồi 1, rồi 5.
- Màu chỉ có khi luồng đó là terminal; `NO_COLOR=1` tắt màu. Ghi ra file thì còn dấu, không có mã màu, nên vẫn grep được.
- Tên kỹ thuật (đường dẫn, lệnh, cờ, khoá, bundle ID, số D/N) giữ nguyên trong câu tiếng Việt.
- Không đi qua `log.sh`: dữ liệu cho máy đọc hay để so (TSV, JSON, bảng số, các dòng in theo cột); đầu ra của công cụ Swift mà script đọc lại; đầu ra của lệnh khác (`xcodebuild`, `git`, `codesign`).
- Đầu ra của `xcodebuild` ghi vào `build/logs/`, không ra terminal. Khi build lỗi, `scripts/lib/build.sh` in các dòng lỗi và đường dẫn tới log.
- Chỉ `log.sh` in mã màu ANSI và dấu `==>`.

### Bảng các bước

Script người bảo trì tự chạy trong Terminal, chạy lâu và qua vài bước dài, chia lần chạy thành các bước bằng `log_plan` và `log_phase`. Hiện có `dev/install-app.sh`, `dev/doctor.sh`, `dev/clean-lynkkey.sh` và `release/build-release.sh`; `dev/lynkkey-version.sh` chạy dưới một giây nhưng ở terminal cũng in theo các hàng, khung và danh sách việc này; ở chế độ dòng thường nó in bảng. Ở `doctor.sh`, mỗi khu vực kiểm là một bước. Ở `clean-lynkkey.sh`, mỗi nhóm dấu vết là một bước (`log_phase_info`) với số mục tìm thấy và việc `--yes` sẽ làm; `--list` in từng đường dẫn cả khi chạy trong terminal. Mỗi bước kết thúc bằng một dòng kết quả kèm thời gian, và lần chạy kết thúc bằng `log_receipt`:

```
 Lynk Key  0.1.0  e84e60a · Release · universal → /Applications
────────────────────────────────────────────────────────────
✓ Build        LynkKey.app Release, commit e84e60a        22 giây
✓ Kiểm         chữ ký hợp lệ · universal (D1) · …      1 giây
✓ Cài          bản cũ → Thùng rác, bản mới đã đăng…    0 giây
✓ Bộ gõ        đã thay bộ gõ đã cài bằng bản nằm…      2 giây
```

- Khi stdout là terminal có màu và không có biến `CI`, hàng của bước đang chạy có biểu tượng xoay và được vẽ lại tại chỗ. Lần chạy kết thúc bằng một thanh thời gian chia theo bước và một khung tóm tắt. Script do agent chạy in đầu ra cho agent (mục dưới). Script do CI chạy, hoặc chạy với `NO_COLOR=1` hay qua pipe, in các dòng `==>`, `✓`, `!` như mọi script khác, nên vẫn grep được.
- Trên GitHub Actions (`GITHUB_ACTIONS=true`), mỗi bước là một nhóm `::group::` gập lại được, dòng kết quả nằm ngay sau nhóm, và `log_phase_fail` thêm một dòng `::error::`. `release/build-release.sh` còn ghi bảng sản phẩm vào `GITHUB_STEP_SUMMARY`, hiện ở trang của lần chạy.
- Trong lúc một bước chạy, chỉ `log.sh` được ghi ra terminal. Script bắt đầu ra của mọi lệnh mà bước đó gọi, và chỉ in nó khi lệnh lỗi; nếu không, dòng của lệnh đó chen vào giữa hàng đang vẽ. Các dòng cảnh báo, lỗi và gợi ý mà script in trong lúc bước chạy hiện dưới hàng của bước khi bước kết thúc, sau rãnh `│`.
- Việc người dùng phải làm tay (lệnh sửa của `doctor.sh`, phần `clean-lynkkey.sh` không xoá được) in bằng `log_todo` dưới khung, không nằm trong khung: mỗi việc có số thứ tự và lý do, lệnh in đậm nằm riêng một dòng, nên chép lệnh không dính viền khung và không bị cắt ở terminal hẹp. Khi có điều cần xem, `install-app.sh` chỉ tới `dev/lynkkey-version.sh` theo cách này thay vì in cả bảng; chế độ dòng thường vẫn in bảng.
- `log_die` và `log_phase_fail` kết thúc hàng của bước bằng `✗`. Khi script thoát lúc một bước còn mở, kể cả khi `set -e` dừng script, `log.sh` cũng kết thúc hàng đó bằng `✗ … dừng` kèm các dòng bước đó đã in, nên không còn biểu tượng xoay nào sót lại.

### Đầu ra cho agent

`log.sh` chọn chế độ một lần: `LYNKKEY_OUTPUT=live|agent|plain` nếu có đặt; nếu không, shell có `CLAUDECODE` hoặc `AI_AGENT` (shell mà Claude Code hay agent khác chạy lệnh) nhận đầu ra cho agent, terminal có màu nhận bảng, còn lại (CI, pipe, file) nhận dòng thường. Đầu ra cho agent nhằm một điều: agent đọc ít mà đủ để làm tiếp và dọn dẹp theo [`docs/internal/RealRuns.md`](../docs/internal/RealRuns.md), ý "Dọn sau mỗi lần chạy".

```
✓ Build: LynkKey.app Release, commit 6be15e1 · 31 giây
✓ Kiểm: chữ ký hợp lệ · universal (D1) · không quyền mạng (N2) · không get-task-allow
--- tóm tắt
before: 9aa2bff · Release
after: 6be15e1 · Release
restore: scripts/dev/install-app.sh --no-build   (bản Release trong worktree là bản trước)
==> ok · Đã cài LynkKey.app · 34 giây
```

- Mỗi bước là một dòng `<dấu> <tên bước>: <kết quả>`, không có dòng `==>` mở đầu. Các dòng `✓` của bước được đếm thành "(N điều kiện đạt)"; dòng chi tiết chỉ hiện khi bước kết thúc bằng `!` hay `✗`. Cảnh báo, lỗi và gợi ý in ngay lúc xảy ra, nên script dừng giữa chừng vẫn để lại chúng.
- Khối `--- tóm tắt` (`log_facts`) ghi dữ kiện agent cần dưới dạng `khoá: giá trị`, khoá viết bằng ASCII để grep: trạng thái trước và sau, thứ đã đổi, cách trả lại kèm điều kiện, đường dẫn log, lệnh sửa (`fix:`). `dev/lynkkey-version.sh` ở chế độ này in toàn dữ kiện thay cho bảng: bộ gõ đã cài, LynkKey.app, bản Release trong worktree `.claude/worktrees/release` và bản Debug trong `build/` (thứ `--no-build` sẽ cài), tiến trình, chứng chỉ, các khoá `defaults` `LynkKey*`, kết luận.
- Dòng cuối luôn là `==> ok|warn|fail · …`: `warn` khi lần chạy có cảnh báo, `fail` khi có lỗi. Mức tệ nhất nằm trong một tệp gắn với `$$` của tiến trình đã nạp `log.sh` (`${TMPDIR}/lynkkey-log-worst.<pid>`), nên cảnh báo hay lỗi in trong subshell (`got="$(hàm)"`) vẫn đổi được dòng cuối; một script con chạy riêng có tệp và mức của riêng nó. Script thoát với mã khác 0 mà chưa in dòng đó thì `log.sh` in `==> fail · dừng, mã thoát N`. Với `set -e`, zsh không chạy `zshexit_functions` nên `log.sh` làm việc đó trong `TRAPZERR`, chạy ngay trước khi zsh dừng script; lệnh `trap … EXIT` của script (dọn dẹp) chạy sau dòng đó, nên chữ nó in ra nằm sau dòng `==>`.
- Script đo (`selftest/typing/run.sh`, `selftest/load/*`, `research/compare-ims`, `research/terminal-underline`, `research/terminal-unseen-keys`, `research/safari-first-keys`, `selftest/typing/typed-word-docs.sh`) ghi vào khối tóm tắt `evidence:` (thư mục giữ chữ đọc lại và log, không xoá khi lượt chạy dừng, trượt hay không có kết quả) và ba số `pass:`, `wrong:`, `no_result:`. Ô không có kết quả không tính vào hai số kia. `research/compare-ims` chấm điểm từng từ chứ không xét đạt hay trượt theo ô, nên nó ghi `scored:` (số ô đã chấm) thay cho `pass:` và `wrong:`.
- Không có mã màu và không vẽ lại. Lệnh con (xcodebuild, codesign, hdiutil) ghi vào log hoặc chỉ hiện khi lỗi, như ở terminal. Danh sách dài in số đếm; `clean-lynkkey.sh --list` in từng đường dẫn.
