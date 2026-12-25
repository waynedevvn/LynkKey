# Sổ quyết định

Sổ này là nguồn chuẩn duy nhất cho mọi nguyên tắc (N) và quyết định (D) đang có hiệu lực. Người dùng và người góp mã đọc sổ để biết Lynk Key theo luật nào và vì sao. Mỗi mục có số và tên ngắn. Tài liệu khác dẫn tới mục theo dạng "D4 (Từ nước ngoài)". Lần dẫn đầu tiên trong mỗi file kèm tên.

- **Cách đọc:** tra số ở mục lục. Mỗi mục gồm luật, hệ quả đã chấp nhận (nếu có), một hai câu **Vì sao** và **Xem thêm**. Số đo, ví dụ thêm và phương án đã so nằm ở tài liệu nghiên cứu (`docs/internal/research/`) và ở [`Compatibility.md`](internal/Compatibility.md). Cách mã làm nằm ở [`docs/internal/Architecture.md`](internal/Architecture.md).
- **Cách đổi:** sửa thẳng luật và lý do ở đây. Ngày và số đo dẫn tới thay đổi ghi ở commit message; người cần bản cũ đọc `git log -p docs/Decisions.md`. Thay đổi trong sổ nằm cùng commit với thay đổi mã.

## Mục lục

| Số | Tên | Luật |
|---|---|---|
| [N1](#n1-không-làm-lại-việc-hệ-thống-đã-có) | Không làm lại việc hệ thống đã có | Hệ thống đã có thì Lynk Key không làm lại, trừ khi có lý do đo được. |
| [N2](#n2-bộ-gõ-không-có-quyền-mạng) | Bộ gõ không có quyền mạng | Tiến trình bộ gõ không có quyền mạng. Mọi kết nối nằm ở app chủ. |
| [N3](#n3-ít-lời-gọi-vào-ứng-dụng-đích) | Ít lời gọi vào ứng dụng đích | Mỗi phím gọi `insertText` tối đa một lần, trừ phím kết thúc lần giữ chữ sau phím tắt. Lynk Key chỉ hỏi vị trí hay đọc chữ trong các trường hợp được nêu. |
| [N4](#n4-không-tự-đổi-cài-đặt-hệ-thống) | Không tự đổi cài đặt hệ thống | Lynk Key chỉ đổi cài đặt hệ thống khi người dùng bấm đúng nút làm việc đó. |
| [N5](#n5-chỉ-hứa-điều-đã-kiểm-chứng) | Chỉ hứa điều đã kiểm chứng | Mọi chữ hiển thị cho người dùng phải là lời hứa đã kiểm chứng. |
| [D1](#d1-nền-tảng) | Nền tảng | Lynk Key chạy trên macOS 14 trở lên và Windows 10, 11 bản 64-bit, chung một lõi Swift, vỏ riêng cho từng hệ điều hành. |
| [D2](#d2-chuyển-việtanh) | Chuyển Việt/Anh | Lynk Key có chế độ tiếng Việt, và chế độ tiếng Anh cho phím đi thẳng để dùng được phần viết cùng AI. |
| [D3](#d3-không-macro-chỉ-unicode-dựng-sẵn) | Không macro, chỉ Unicode dựng sẵn | Lynk Key không làm macro, bảng mã cũ hay công cụ chuyển mã và chỉ xuất NFC. |
| [D4](#d4-từ-nước-ngoài) | Từ nước ngoài | Từ không phải âm tiết hợp lệ được khôi phục khi kết thúc từ. Lynk Key không dùng từ điển. |
| [D5](#d5-quy-tắc-theo-ứng-dụng) | Quy tắc theo ứng dụng | Quy tắc riêng của một app chỉ quy định có gạch chân hay không. |
| [D6](#d6-phát-hành) | Phát hành | Lynk Key phát hành theo GPLv3 dưới dạng DMG ký Developer ID và notarize. Homebrew cask nằm trong tap riêng từ beta đầu tiên. Lynk Key không lên App Store. |
| [D7](#d7-cập-nhật-và-loại-bản-dựng) | Cập nhật và loại bản dựng | Sparkle 2 cập nhật qua kênh Beta và kênh Chính thức, kênh mặc định theo giai đoạn lúc cài. Bản dựng chia thành bản phát hành và bản phát triển. |
| [D8](#d8-không-telemetry) | Không telemetry | Lynk Key không gửi gì đi. Bản Release không ghi gì theo từng phím. Ngoại lệ duy nhất là chữ gửi cho AI khi người dùng yêu cầu, hoặc trong app họ đã bật (D46). |
| [D9](#d9-giao-diện) | Giao diện | Giao diện dùng control hệ thống, theo System Settings và chỉ dùng màu hệ thống. |
| [D10](#d10-engine-tự-viết) | Engine tự viết | Engine viết bằng Swift thuần. OpenKey chỉ là tài liệu tham khảo. |
| [D11](#d11-kiểm-tra-ngữ-cảnh) | Kiểm tra ngữ cảnh | Lynk Key hỏi vị trí con trỏ ở mỗi phím có thay chữ. Khi vị trí lệch, Lynk Key dựng lại bộ đệm, chứng minh app chậm hoặc reset. |
| [D12](#d12-ưu-tiên-tiến-trình) | Ưu tiên tiến trình | Lynk Key không bật ưu tiên tiến trình khi chưa đo thấy cần. |
| [D13](#d13-gạch-chân-là-đường-lui-cuối-cùng) | Gạch chân là đường lui cuối cùng | Lynk Key thay chữ tại chỗ. Gạch chân chỉ có khi người dùng tự bật. Nhãn "Đề xuất" gắn theo số đo. Lỗi gõ xếp ba mức theo điều kiện đã đo; mức 3 không chặn phát hành. |
| [D14](#d14-onboarding) | Onboarding | Onboarding có ba bước. Bước 1 chỉ hiện khi một bộ gõ chặn phím đang chạy. |
| [D15](#d15-cài-đặt-mặc-định) | Cài đặt mặc định | Mặc định là Telex và đặt dấu kiểu mới, với đặt dấu tự do, tự khôi phục và thêm dấu cho từ đã gõ đều bật. |
| [D16](#d16-bảo-trì-và-gỡ-cài-đặt) | Bảo trì và gỡ cài đặt | Một nút gỡ hết: bộ gõ và app vào Thùng rác, người dùng không phải bỏ nguồn đầu vào bằng tay. |
| [D17](#d17-trợ-năng) | Trợ năng | Hệ thống để VoiceOver đọc tên nguồn. Lynk Key không thông báo thêm. |
| [D18](#d18-phòng-thủ-với-imk) | Phòng thủ với IMK | Lynk Key coi mọi đầu vào là có thể bất thường và không crash vì chúng. |
| [D19](#d19-quay-về-bản-trước) | Quay về bản trước | Khi quay về bản trước, tự cập nhật tạm tắt tới khi có bản mới hơn bản lỗi. |
| [D20](#d20-thêm-dấu-cho-từ-đã-gõ) | Thêm dấu cho từ đã gõ | Phím dấu áp lên chữ đang hiện trước con trỏ khi kết quả là âm tiết hợp lệ. |
| [D21](#d21-gõ-tắt-phụ-âm) | Gõ tắt phụ âm | Gõ tắt phụ âm là tuỳ chọn Nâng cao, chỉ chạy khi kết thúc từ và khi kết quả hợp lệ. |
| [D22](#d22-gõ-tắt-loại-trừ-z-f-w-j) | Gõ tắt loại trừ z, f, w, j | Hai tuỳ chọn gõ tắt phụ âm và cho phép z, f, w, j loại trừ nhau. |
| [D23](#d23-w--qu-chỉ-ở-vni) | w → qu chỉ ở VNI | Với Telex, w đầu từ luôn là ư. |
| [D24](#d24-tên-và-định-danh) | Tên và định danh | Trước người dùng, "Lynk Key" luôn viết có dấu. Định danh kỹ thuật theo tên miền đảo, tên file tải về bắt đầu bằng `lynkkey-`. |
| [D25](#d25-nhận-diện) | Nhận diện | Chỉ bản phát hành mang biểu tượng chuẩn. |
| [D26](#d26-gõ-đúp-phím-dấu) | Gõ đúp phím dấu | Gõ đúp phím dấu xoá dấu và khoá phím dấu tới hết từ hoặc tới khi ⌫ xoá chữ của phím gõ đúp. |
| [D27](#d27-không-có-phím-gõ-nhanh-ơ-ư) | Không có phím gõ nhanh ơ, ư | `[` và `]` luôn là dấu câu. |
| [D28](#d28-đặt-dấu-tự-do) | Đặt dấu tự do | Phím dấu gõ ở đâu trong từ cũng được. Lynk Key tự vào đúng chỗ. |
| [D29](#d29-telex-đơn-giản) | Telex đơn giản | Telex đơn giản là Telex, trừ w chỉ biến đổi khi trong từ có a, o, u. |
| [D30](#d30-kiểm-tra-chính-tả) | Kiểm tra chính tả | Khi từ không còn là tiền tố hợp lệ thì engine ngừng biến đổi. |
| [D31](#d31-âm-tiết-tiếng-việt-hợp-lệ) | Âm tiết tiếng Việt hợp lệ | Âm tiết hợp lệ định nghĩa theo chính tả chuẩn, có nới cho địa danh. |
| [D32](#d32-backspace) | Backspace | Backspace bỏ chữ cuối đang hiện cùng mọi dấu trên chữ đó. |
| [D33](#d33-độ-dài-từ) | Độ dài từ | Từ dài hơn 7 chữ cái được khôi phục ngay. Phần còn lại của từ để nguyên. |
| [D34](#d34-chữ-hoa-với-phím-biến-đổi) | Chữ hoa với phím biến đổi | Chữ hoa hay thường theo chữ cái gõ đầu tiên. |
| [D35](#d35-uơ-và-ươ) | "uơ" và "ươ" | Cặp u-o có móc là "uơ" ở cuối từ và thành "ươ" khi gõ thêm. |
| [D36](#d36-vni-chữ-số-thành-dấu) | VNI: chữ số thành dấu | Với VNI, chữ số sau âm tiết hợp lệ thành dấu. |
| [D37](#d37-cài-bộ-gõ) | Cài bộ gõ | App chủ không chạy sandbox, bản chủ giữ bộ gõ đã cài trùng với bản nhúng và app kiểm chữ ký bộ gõ. |
| [D38](#d38-chữ-trên-giao-diện) | Chữ trên giao diện | Tên giao diện của macOS hiện đúng như macOS của người dùng đang hiện. |
| [D39](#d39-ủng-hộ-dự-án) | Ủng hộ dự án | Lynk Key nhận ủng hộ tự nguyện cho người làm Lynk Key, vẫn hoàn toàn miễn phí và ghi công người ủng hộ khi họ đồng ý. |
| [D40](#d40-chữ-dựng-sẵn-và-phím-z) | Chữ dựng sẵn và phím z | Chữ dựng sẵn là chữ cái của từ. Phím z không bỏ mũ hay móc. |
| [D41](#d41-ngôn-ngữ-giao-diện) | Ngôn ngữ giao diện | Giao diện có tiếng Việt và tiếng Anh, chọn theo ngôn ngữ ưu tiên của macOS. Nội dung song ngữ đặt tiếng Việt trước. |
| [D42](#d42-ngưỡng-hiệu-năng) | Ngưỡng hiệu năng | Trước mỗi bản phát hành phải chạy bài tải nặng. Vượt ngưỡng thì không phát hành. |
| [D43](#d43-ô-bỏ-qua-vùng-thay-chữ) | Ô bỏ qua vùng thay chữ | Trong terminal đã biết (Rex, Ghostty), Lynk Key xoá chữ cũ bằng ký tự xoá, không gạch chân. Ở ô khác bỏ qua vùng thay chữ, người dùng tự bật gạch chân. |
| [D44](#d44-văn-xuôi-tiếng-việt) | Văn xuôi tiếng Việt | Tài liệu viết thành câu tiếng Việt tự nhiên, rõ ràng, đủ ý và giữ tối đa ý nghĩa gốc, không theo khuôn câu tiếng Anh; chữ trên trang web viết giọng trong sáng, trang nhã; văn bản trong `.claude/` viết bằng tiếng Anh. |
| [D45](#d45-trang-web) | Trang web | Trang chủ tĩnh ở lynkkey.e18.us, có ô gõ thử Telex và nút tải luôn trỏ vào bản mới nhất. |
| [D46](#d46-viết-cùng-ai) | Viết cùng AI | Sửa lỗi, viết lại, dịch và soạn thảo tại chỗ. Mặc định dùng AI của máy này; người dùng thêm dịch vụ bằng khoá API. Tắt mặc định |
| [D47](#d47-đọc-cùng-ai) | Đọc cùng AI | Bôi đen chữ ở bất kỳ app nào rồi nhấn ⌃⇧D: Lynk Key dịch, giải thích theo loại nội dung và viết giúp câu trả lời. |
| [D48](#d48-xem-ứng-dụng-khác) | Xem ứng dụng khác | Khi chat, gợi ý vài cách viết câu đang gõ theo cuộc trò chuyện; nút dịch cạnh chữ bôi đen ở mọi app. Cần quyền Trợ năng, chỉ app phụ có, từ chối vẫn gõ bình thường. |

Cuối sổ: [Đã biết nhưng không làm](#đã-biết-nhưng-không-làm), [Đã cân nhắc và loại bỏ](#đã-cân-nhắc-và-loại-bỏ), [Câu hỏi mở](#câu-hỏi-mở).

## Nguyên tắc

### N1. Không làm lại việc hệ thống đã có

Hệ thống đã có thì Lynk Key không tự làm lại. Ngoại lệ phải có lý do đo được (ví dụ D4 (Từ nước ngoài)).

### N2. Bộ gõ không có quyền mạng

Tiến trình bộ gõ không có quyền mạng. Mọi kết nối mạng nằm ở app chủ, cụ thể là phần cập nhật.

### N3. Ít lời gọi vào ứng dụng đích

Khi đang gõ, Lynk Key gọi vào ứng dụng đích ít nhất có thể.

- Mỗi phím gọi `insertText` tối đa một lần. Phím khác ký tự kết thúc lần giữ chữ sau phím tắt (D11, ý "Bản sao phím bổ trợ") gọi thêm một lần cho chữ đang giữ.
- Ở mọi app, ký tự mà engine để nguyên (chữ, số, dấu câu, dấu cách, phím không kèm ⌘, ⌃, ⌥) do Lynk Key chèn bằng `insertText` tại con trỏ (`NSNotFound`), không để phím đi thẳng. Phím đi thẳng chỉ gồm ⌫ (D32 (Backspace)), Return, Tab, Esc, mũi tên, phím chức năng, phím có ⌘, ⌃, ⌥, phím gõ đè vùng chọn (ý dưới), phím chết (phím không cho ký tự, như dấu ´ của bàn phím quốc tế), sự kiện mang nhiều ký tự một lúc và phím đến khi Lynk Key còn đang xử lý phím trước. Ký tự đến khi Lynk Key còn đang xử lý phím trước mà Lynk Key đang giữ chữ sau phím tắt thì vào hàng đang giữ. Với loại cuối, từ đang gõ kết thúc khi phím trước xong (D18 (Phòng thủ với IMK)). Không có ngoại lệ theo app (D5 (Quy tắc theo ứng dụng)).
- Lynk Key hỏi vị trí con trỏ (`selectedRange`) ở mỗi phím có thay chữ, không tự cộng dồn từ một vị trí gốc. Chế độ gạch chân là ngoại lệ (D13 (Gạch chân là đường lui cuối cùng)). Ở ô chỉ giữ từ trước con trỏ (D11, ý "Ô chỉ giữ từ trước con trỏ"), Lynk Key tự tính vị trí từ chữ nó đã gửi và chỉ dùng câu trả lời để kiểm. Phím Lynk Key tự chèn và phím đi thẳng không hỏi, trừ lần đọc của D20 (Thêm dấu cho từ đã gõ), lần đọc của D11 (Kiểm tra ngữ cảnh) ở từ đã hết hợp lệ, lần hỏi ở ký tự Lynk Key tự chèn đầu tiên sau phím tắt và lần hỏi khi ⌘ nhả ra mà không phím hay cú bấm kèm ⌘ nào tới bộ gõ kể từ lần nhả ⌘ trước (cả hai ở D11, ý "Sau phím tắt"), cùng phím của ý "Ngoại lệ dò loại ô" dưới đây. Ngay sau `insertText` có vùng thay, Lynk Key hỏi thêm một lần để biết ô áp chữ ngay hay chọn vùng rồi mới gõ (D4, ý "Ô chọn rồi gõ"), tối đa ba lần mỗi lần kích hoạt, và thôi hỏi khi đã biết. Ký tự Lynk Key giữ lại sau phím tắt ở Chrome (D11, ý "Bản sao phím bổ trợ") không gọi gì vào app; khi Lynk Key thôi giữ, mọi ký tự đó đi trong một `insertText`, và phím khác ký tự kết thúc lần giữ có thêm lời gọi của chính nó.
- Lynk Key chỉ đọc chữ trước con trỏ khi một quyết định cho phép, mỗi trường hợp một lần. Đó là lệch vị trí, từ đã hết hợp lệ (D11), phím đầu khi chưa biết chữ trước con trỏ (D20) và lời đòi chốt từ của app khi con trỏ đã qua khoảng trắng sau từ (D4 (Từ nước ngoài), ý "Khi app đòi chốt từ").
- Khi app đòi chốt từ mà từ đang gõ sẽ được khôi phục (D4, ý "Khi app đòi chốt từ"), Lynk Key hỏi `selectedRange` một lần, đọc chữ tối đa một lần và gọi `insertText` tối đa một lần, dù lời đòi đó không phải một phím. Lời đòi chốt từ khi từ không đổi hay khi không có từ không gọi gì vào app.
- **Ngoại lệ sau ⌫ chưa áp:** phím đến trong hạn chờ ngay sau một ⌫ đi thẳng mà Lynk Key biết chữ bị xoá thì hỏi `selectedRange`, kể cả phím Lynk Key tự chèn. Nếu câu trả lời đầu là vị trí con trỏ trước khi ⌫ áp (theo hệ vị trí đang dùng, D11), Lynk Key hỏi lại tới khi app áp xong ⌫ hoặc hết hạn 20 ms, rồi xử lý phím như thường, kể cả một lần đọc chữ nếu đường đó cần. Hết hạn thì Lynk Key xử lý như khi không chờ. Không có ngoại lệ theo app.
- **Ngoại lệ gõ đè vùng chọn:** khi lần hỏi của D20 cho thấy ô có vùng chọn (độ dài lớn hơn 0) và engine để nguyên phím, phím đó đi thẳng để app tự thay vùng chọn. Phím kế tiếp đến trong hạn chờ thì hỏi `selectedRange` và chờ app áp phím đó, như sau ⌫. Khi D20 tắt, Lynk Key không hỏi nên không biết có vùng chọn. Phím đầu mà engine đổi chữ vẫn do Lynk Key chèn. Không có ngoại lệ theo app.
- **Ngoại lệ sau phím di chuyển chưa áp:** phím đến trong hạn chờ ngay sau một loạt phím di chuyển con trỏ hay vùng chọn liền nhau (mũi tên, Home, End, Page Up, Page Down, kèm mọi phím bổ trợ) thì hỏi `selectedRange` và chờ như sau ⌫, nếu Lynk Key biết vị trí con trỏ trước phím đầu của loạt. Loạt chỉ có một phím thì mọi câu trả lời khác vị trí ấy là app đã áp phím, vì Lynk Key không biết trước phím đó đưa con trỏ tới đâu. Loạt nhiều phím mà mọi phím là ← hay → không kèm ⇧, ⌘, ⌃, ⌥ thì app đã áp cả loạt khi câu trả lời là vị trí ấy dời đúng số ký tự của loạt. Loạt khác chờ như loạt một phím, vì Lynk Key không biết loạt đó đưa con trỏ tới đâu nên không phân biệt được câu trả lời có vài phím đầu với câu trả lời có cả loạt. Hết hạn thì Lynk Key xử lý phím với câu trả lời cuối cùng, như khi không chờ. Không có ngoại lệ theo app.
- **Ngoại lệ dò loại ô:** khi chưa biết loại ô (D4, ý "Ô chọn rồi gõ"), phím chỉ thêm chữ tại con trỏ vào từ đang gõ, mà sau phím đó từ sẽ đổi nếu kết thúc ngay (D4 khôi phục hay D21 gõ tắt), thì Lynk Key không chèn chữ tại con trỏ. Lynk Key gửi phím đó thành lần thay đơn vị cuối của từ bằng chính đơn vị ấy cộng chữ mới ("windows": phím "n" thay "i" bằng "in"), mỗi lần kích hoạt một lần. Phím đó hỏi `selectedRange` như mọi phím có thay chữ, rồi hỏi thêm một lần như sau mọi lần thay. Câu trả lời không cho thay (không có vị trí hay lệch vị trí) thì Lynk Key chèn chữ tại con trỏ như thường. Không có ngoại lệ theo app.
- **Chỉ chờ khi có ích:** khi một lần chờ ⌫ hay chờ phím gõ đè vùng chọn hết hạn mà câu trả lời không đổi lần nào, Lynk Key thôi chờ ở client đó tới lần kích hoạt sau, ở cả ba ngoại lệ chờ trên. Lần chờ sau phím hay loạt phím di chuyển không tính, vì phím di chuyển có thể không dời con trỏ.

**Vì sao:** `insertText(_:replacementRange:)` cần vị trí của từ trong chữ ô nhận đang giữ (tài liệu Apple của `NSTextInputClient`), mà cộng dồn vị trí thì không biết lúc app tự sửa chữ hay con trỏ đi chỗ khác.

**Vì sao Lynk Key tự chèn ký tự:** WebKit giữ phím đi thẳng trong một hàng riêng, còn lời gọi của bộ gõ tới trang ngay, nên chỉ khi mọi ký tự đều do bộ gõ gửi thì thứ tự mới đúng ở mọi app. ⌫ vẫn đi thẳng vì ứng dụng Chromium tự xoá cho ⌫ (D32).

**Vì sao ngoại lệ sau ⌫ chưa áp:** WebKit giữ cả ⌫ trong hàng đó, nên khi trang bận, phím ngay sau ⌫ có thể tới trước lúc ⌫ áp. Hạn chờ bằng ngưỡng p99 của D42, vì ở Chrome mọi lần chờ đều hết hạn.

**Vì sao ngoại lệ gõ đè vùng chọn:** Google Docs trên Safari áp sai ký tự bộ gõ chèn khi có vùng chọn, còn phím đi thẳng thì đúng.

**Vì sao ngoại lệ sau phím di chuyển chưa áp:** WebKit giữ cả phím di chuyển trong hàng phím. Khi trang bận, ký tự Lynk Key chèn ngay sau ⇧⌥← tới trang trước lúc trang tạo vùng chọn, nên ký tự đó nằm sau chữ thay vì thay chữ đã chọn. Hàng đó gửi trang mỗi lần một phím, nên sau một loạt phím, câu trả lời đầu có thể chỉ có vài phím đầu của loạt: sau "Ha Nooij←←←←f", câu trả lời 13 hay 12 thay cho 10 làm dấu rơi vào "Nội" hoặc chữ "f" bị chèn nguyên. Với ← và → không kèm phím bổ trợ, mỗi phím dời con trỏ một ký tự, nên Lynk Key biết loạt kết thúc ở đâu.

**Vì sao ngoại lệ dò loại ô:** loại ô chỉ lộ ra ở lần hỏi ngay sau một lần thay. Khi từ đầu tiên từ lúc kích hoạt chỉ đổi tại con trỏ, lần thay đầu tiên là lần khôi phục ở Enter hay Tab, mà ở ô chọn rồi gõ lần đó đã xoá từ (D4). Từ không đổi khi kết thúc thì Enter không thay gì, nên Lynk Key không dò ở từ đó.

**Vì sao chỉ chờ khi có ích:** Chrome trả lời từ bộ đệm không cập nhật trong lúc bộ gõ chặn phím. Vì vậy mọi lần chờ ở Chrome đều hết hạn và chỉ cộng 20 ms vào phím, bằng đúng ngưỡng p99 của D42.

**Xem thêm:** bảng phím nào hỏi gì ở [`Architecture.md`](internal/Architecture.md) mục "Vị trí thay chữ"; số đo ở [`Compatibility.md`](internal/Compatibility.md) mục 5.1, 5.10, còn chi phí `selectedRange` theo app ở mục 5 cùng file.

### N4. Không tự đổi cài đặt hệ thống

Lynk Key không tự ý đổi cài đặt hệ thống của người dùng.

- Lynk Key chỉ đổi cài đặt hệ thống khi người dùng bấm đúng nút làm việc đó ("Bật Lynk", "Gỡ cài đặt"). Việc đổi luôn có Hoàn tác hoặc xác nhận. Việc bật vẫn do người dùng xác nhận trong hộp thoại của macOS.
- Với mọi thứ khác, Lynk Key chỉ hướng dẫn hoặc mở đúng màn hình Cài đặt.
- Trên Windows, bước cài là lúc người dùng yêu cầu: bộ cài thêm Lynk Key vào danh sách bàn phím, và Lynk Key gỡ bàn phím thừa mà Windows nạp kèm (D2). Việc ẩn ENG và VIE có công tắc và được trả lại khi Lynk Key thoát.
- Sau khi bật, Lynk Key đọc lại trạng thái thật trước khi báo thành công (N5 (Chỉ hứa điều đã kiểm chứng)).
- Việc đi kèm hai nút đó do quyết định nêu: "Bật Lynk" và "Bật lại" xoá bộ đệm danh sách nguồn và thoát System Settings (D37 (Cài bộ gõ)), còn "Gỡ cài đặt" chuyển sang bàn phím của người dùng nếu Lynk Key đang được chọn và xoá bộ đệm của System Settings (D16 (Bảo trì và gỡ cài đặt)).
- Phần gõ chữ không xin quyền Trợ năng (Accessibility), vì thay tại chỗ không cần quyền đó, kể cả ở Chrome, VS Code, Terminal. Chỉ app phụ xin, cho nút dịch và phần gợi ý khi chat (D48 (Xem ứng dụng khác)). Có quyền đó thì app phụ còn cho bộ gõ biết trang nào phải gạch chân (D13). Gõ chữ vẫn chạy đủ khi người dùng từ chối.

### N5. Chỉ hứa điều đã kiểm chứng

Chữ hiển thị cho người dùng phải là lời hứa đã kiểm chứng được.

## Quyết định

### D1. Nền tảng

Lynk Key chạy trên macOS và Windows từ một repo và một lõi Swift chung. Lynk Key không làm bản cho Linux hay web.

- **Lõi chung** gồm luật gõ (`LynkKeyEngine`), cài đặt (`LynkKeyShared`) và phần hỏi AI (`LynkKeyRefine`). Mã cần framework của Apple nằm trong thư mục `Mac` của từng gói và chỉ build trên macOS. Test của lõi chạy trên cả hai hệ điều hành.
- **Vỏ riêng** gồm lớp nối với hệ điều hành và giao diện. Trên macOS là InputMethodKit và SwiftUI. Trên Windows là Text Services Framework và WPF, không dùng hook bàn phím kèm Backspace giả. Từ đang gõ là một composition không gạch chân, nằm ngay trong chữ của app. Riêng thanh địa chỉ của Edge và Chrome gạch chân mọi composition, nên ở đó Lynk Key đặt chữ thẳng vào ô (`applyPlainly`) và nhường chỗ cho phần trình duyệt tự điền: phím vừa gõ thay phần đó trước, phần trình duyệt điền lại ngay sau phím được bỏ đi, rồi từ mới được sửa. Hai bản dùng chung chuỗi giao diện (D41).
- **Ô kiểu cũ của Windows** nhận chữ của bộ gõ dưới dạng thông điệp đến sau phím. Ở các ô đó, phím kết thúc từ mà không phải ký tự (Enter, Tab, mũi tên) được giữ lại, rồi gửi lại đúng một lần sau khi từ đã chốt.
- **Dấu câu và chữ số trên Windows** theo bàn phím US, vì bố cục tiếng Việt của Windows đặt ă, â, ê, đ và dấu thanh ở hàng số.
- **Bản Windows nhẹ như bản Mac.** App chạy trên .NET Framework 4.7.2, có sẵn từ Windows 10 1809, nên bộ cài không mang theo .NET. Lõi Swift trên Windows chỉ dùng `FoundationEssentials`, vì Foundation đầy đủ kéo theo khoảng 40 MB dữ liệu ngôn ngữ mà Lynk Key không cần. Phần thiếu được viết bù trong repo (`Compat.cs`, `SmallFoundation.swift`).
- Hai bản cùng một số phiên bản. Tính năng nào hệ điều hành không có thì bản đó nói rõ là không có (N5).
- Bản macOS cần macOS 14 trở lên và là binary universal (Apple silicon và Intel).
- Lynk Key mới được kiểm trên macOS 27 với máy Apple silicon và trên macOS 15 với máy Intel (cài từ DMG, bật, gõ thử). Beta đầu tiên nói rõ điều đó và không hứa macOS 14 hay macOS 26 tới khi kiểm (N5). Bản Windows được kiểm trên máy của GitHub Actions chạy Windows Server 2022 và 2025, cùng nền với Windows 10 và 11.

**Hệ quả đã chấp nhận:** đổi giao diện hay lớp nối với hệ điều hành phải làm ở từng bản. AI của máy (D46) dựa vào Apple Intelligence nên bản Windows không có; gợi ý từ tiếp theo trên Windows vì vậy chỉ chạy trong app người dùng đã cho dịch vụ AI đọc. Bản Windows chỉ có cho máy x64 và không gõ được trong app 32-bit.

**Vì sao:** một luật gõ hay một câu lệnh AI chỉ sửa một lần thì hai bản không lệch nhau. Giao diện và cách nhận phím khác nhau ở từng hệ điều hành, nên dùng API riêng của mỗi bên để Lynk Key hoạt động như bàn phím của máy.

### D2. Chuyển Việt/Anh

- Lynk Key có hai input mode: "Tiếng Việt", và "Tiếng Anh" cho mọi phím đi thẳng tới app như bàn phím U.S. Bật Lynk Key là bật cả hai; người dùng bỏ được từng chế độ trong System Settings.
- Chế độ tiếng Anh có mặt vì phần viết cùng AI (D46 (Viết cùng AI)): macOS chỉ gọi Lynk Key khi một nguồn của Lynk Key đang được chọn. Dùng U.S. hay ABC thì không có phần đó. Cách duy nhất để chạy ở nguồn khác là quyền Trợ năng, mà Lynk Key không xin (N4).
- Người dùng chuyển nguồn bằng phím tắt nguồn đầu vào của macOS.
- Chỉ báo dưới con trỏ do hệ thống hiển thị (N1 (Không làm lại việc hệ thống đã có)).
- **Chỉ một biểu tượng trên thanh menu.** macOS vẽ menu nguồn đầu vào và không cho bộ gõ đặt bảng riêng ở đó. Lynk Key chạy thì ẩn menu đó và đặt biểu tượng cùng bảng của mình vào chỗ ấy, không cần người dùng bật. Menu của macOS trở lại khi Lynk Key thoát, bị gỡ hay lúc đăng xuất, và khi người dùng chuyển sang bộ gõ khác có lệnh riêng trong menu đó. Vì vậy thanh menu không bao giờ thiếu cả hai. Công tắc ở thẻ "Nâng cao", hay việc người dùng tự bật lại menu trong System Settings, giữ menu của macOS (N4).
- **Chỉ một chỗ báo ngôn ngữ trên Windows.** Windows đã có ENG và VIE cạnh đồng hồ. Trên Windows 11, khi biểu tượng Lynk hiện ra ngoài thì nó mang chữ V, E hay mã của ngôn ngữ khác ("FR"), và Lynk Key ẩn ENG và VIE (`SystemIndicator`), kể cả khi máy còn bàn phím khác. Chúng trở lại khi Lynk Key thoát, bị gỡ hay khi người dùng cất biểu tượng Lynk sau mũi tên. Máy có bộ gõ của ngôn ngữ khác như tiếng Nhật thì chúng ở lại, vì chỉ chúng báo chế độ của bộ gõ đó. Người dùng bật lại chúng trong Settings thì Lynk Key không ẩn nữa; thẻ "Nâng cao" cũng có công tắc. Lynk Key tự đưa biểu tượng của mình ra ngoài đúng một lần, vì Windows 11 cất mọi biểu tượng mới. Windows 10 không cho biết biểu tượng nào đang hiện, nên ở đó ENG và VIE giữ nguyên và biểu tượng là hình của app.
- **Trên Windows chỉ có hai trạng thái: tiếng Anh và tiếng Việt của Lynk Key.** Máy có thể còn bàn phím tiếng Việt khác, như Telex của Microsoft. Win + Space dừng ở đó thì Lynk Key đi tiếp tới trạng thái người dùng đang hướng tới: từ tiếng Anh thì tới Lynk Key, từ Lynk Key thì về tiếng Anh (`LanguageIcon.Follow`). Lynk Key không xoá bàn phím nào của người dùng và không bắt họ xoá. Windows không cho app chạy nền đổi bàn phím của app khác, nên Lynk Key đi tiếp bằng chính phím Win + Space; phần gõ trong từng app tự báo mình đang bật hay tắt (`tell` trong `TextService.cpp`). Bàn phím thừa mà Windows tự nạp và không hiện trong Settings thì Lynk Key gỡ (`Keyboards.RemoveSpares`).
- **Mở Lynk Key thì Lynk Key được chọn.** Khi bàn phím khác đang được chọn, mở app hay bảng trên thanh menu sẽ chọn nguồn Lynk dùng gần nhất, lần đầu là Tiếng Việt. Không có bước này thì mọi công tắc trông như hỏng.
- **Bảng của biểu tượng chỉ có Telex và VNI.** Telex đơn giản (D29) ít người dùng nên chọn ở trang chính của cửa sổ cài đặt. Ai đang dùng nó thì bảng có thêm nút đó, để bảng luôn cho biết kiểu gõ đang bật.
- **Nút thoát ở bảng của biểu tượng** có trên cả hai bản. Trên macOS, thoát cũng chọn bàn phím thường của người dùng, vì macOS chạy lại bộ gõ khi nguồn Lynk còn được chọn. Chọn lại nguồn Lynk hay mở app thì Lynk Key chạy lại. Trên Windows, bộ gõ nằm trong từng app nên vẫn gõ được sau khi thoát; phím tắt, gợi ý và biểu tượng thì không còn.
- **Mở khi khởi động máy** là công tắc ở thẻ "Nâng cao", kèm công tắc hiện cửa sổ lúc đó, mặc định tắt. Trên macOS, công tắc chọn sẵn nguồn Lynk khi đăng nhập và tắt mặc định, vì macOS tự chạy bộ gõ khi nguồn Lynk được chọn. Trên Windows, bộ cài hỏi việc này và đánh dấu sẵn, vì phím tắt và gợi ý chỉ có khi app chạy; cập nhật không đổi lựa chọn của người dùng.
- Lynk Key không có phím chuyển riêng, không có thông báo nổi và không phát âm thanh.
- Từ tiếng Anh lẫn trong câu tiếng Việt do D4 xử lý.

**Hệ quả đã chấp nhận:** Caps Lock không chuyển được sang chế độ tiếng Anh của Lynk Key như với bàn phím tiếng Anh của macOS.

**Vì sao:** một chế độ tiếng Anh chỉ cho phím đi thẳng thì trùng bàn phím của macOS (N1). Chế độ này đáng có khi nó mang thứ bàn phím của macOS không có, tức phần viết cùng AI.

### D3. Không macro, chỉ Unicode dựng sẵn

Lynk Key không làm macro (macOS đã có Thay thế văn bản), viết hoa đầu câu, bảng mã cũ (TCVN3, VNI-Windows…) hay công cụ chuyển mã (N1). Lynk Key chỉ xuất Unicode dựng sẵn (NFC).

### D4. Từ nước ngoài

- **Chữ viết tắt bắt đầu bằng dd:** hai phím đầu của từ là "dd" (VNI: `d9`) và từ không có nguyên âm thì từ đó không khôi phục: `ddc` → "đc", `ddkm` → "đkm", `DDHQG` → "ĐHQG". Không có từ tiếng Anh nào viết như vậy, nên không cần danh sách chữ viết tắt. Từ có nguyên âm theo ý "Chữ đọc được", nên gõ lại phần đuôi của "address" không ra "ađress". Vài từ tin học ("ddr", "ddl") muốn giữ chữ gốc thì gõ đúp (`dddr` → "ddr").
Lynk Key dùng một quy tắc duy nhất cho từ nước ngoài.

- Khi kết thúc từ, từ không phải âm tiết tiếng Việt hợp lệ (D31 (Âm tiết tiếng Việt hợp lệ)) được khôi phục đúng như phím đã gõ ("windows"), trừ các ý dưới.
- **Chữ đọc được:** từ ngoài chính tả chuẩn vẫn giữ dấu khi kết thúc từ nếu có đủ hai điều: phím cho thấy người gõ cố ý bỏ dấu, và từ đọc được như một âm tiết. Nhờ vậy cách viết khi chat ("vưn", "thưn", "nhưg", "đếk"), tên riêng ("Đăk") và từ quên dấu thanh ("viêt", "nươc") không mất dấu; quay lại thêm dấu thanh thì từ đúng ngay (`vieet␣⌫j` → "việt").
  - **Phím cố ý (Telex):** `dd` ở đầu từ; `w` đổi một chữ thành ư, ơ hay ă khi từ còn đủ các nguyên âm đã gõ ("macaw" và "toprow" thì không); `aa`; `ee` sau i, y; `oo` sau u. Chữ ư từ một phím w đứng riêng (D23) chỉ tính khi đứng trước m, n hay trước chữ ơ có phím w của nó (`vwn` → "vưn", `nwowc` → "nươc"), vì "wp", "wc", "twist" muốn chữ w.
  - **Phím cố ý (VNI):** `d9` ở đầu từ, hay 6, 7, 8 ngay sau nguyên âm; số đứng sau phụ âm ("top6", "map8") là mã.
  - Dấu đã có ở mốc khôi phục (sau ⌫, hay từ đọc từ ứng dụng) cũng là dấu cố ý.
  - **Đọc được:** có phụ âm đầu của D31, có cụm nguyên âm trong bảng vần và âm cuối c, ch, g, h, m, n, ng, nh, p, t, ghép tự do và mang dấu thanh nào cũng được. k chỉ làm âm cuối khi từ bắt đầu bằng `dd`; sau ă thì g và h cũng vậy ("dawg"). Cụm nguyên âm mà bảng không cho âm cuối ("ơi") thì ở đây cũng không ("owing"); cụm mà bảng đòi âm cuối (ă, â, iê) vẫn cần ("law").
  - Phím dấu thanh, `ee` hay `oo` đứng một mình và nguyên âm lặp lại cách quãng không đủ là cố ý, vì tiếng Anh đầy các phím đó ("next", "meet", "root", "data"). Vì vậy "môt" và "hòc" vẫn được khôi phục thành "moot" và "hocf".
  - Khi chữ cuối đã làm từ hết là tiền tố hợp lệ thì phím dấu gõ sau đó là chữ cái (D30), nên dấu thanh của các từ này phải gõ trước chữ cuối (`ddeesk` → "đếk").
  - Khi gõ tắt phụ âm (D21) mở từ ra một âm tiết không hợp lệ thì từ chưa mở được xét theo ý này (`ddawk` → "đăk").
- **Phím giống tiếng Việt:** mỗi từ được chấm điểm theo từng ba phím liền nhau: ba phím đó hay gặp trong tiếng Việt gõ Telex hơn hay trong tiếng Anh hơn. Điểm quyết định hai việc khi kết thúc từ.
  - **Gõ nhầm tiếng Việt:** từ không phải âm tiết mà phím giống tiếng Việt hơn hẳn thì giữ nguyên chữ đang hiện (`lieetjk` → "liệtk", `luowgn` → "lươgn", `ddungsg` → "đúngg"). Người gõ thấy gần đúng từ mình muốn và chỉ cần sửa chữ thừa, thay vì nhận lại cả chuỗi phím. Từ bắt đầu bằng `dd` chỉ cần không nghiêng về tiếng Anh. Từ bắt đầu bằng một phím w đứng riêng thì không xét, vì w đó thường là chữ w. Từ quá 7 chữ cái (D33) cần điểm cao hơn, vì chưa biết phần sau. Hai âm tiết không dấu viết liền ("danhsach", "hocsinh", như trong tên file) thì trả về phím đã gõ, vì đó là cách viết có chủ ý.
  - **Tiếng Anh trùng âm tiết:** từ là âm tiết hợp lệ mà phím giống tiếng Anh hơn hẳn thì trả về phím đã gõ ("here", "per", "parts", "meters"). Từ bắt đầu bằng một phím w duy nhất cần ít hơn ("was", "wrong", "worst"). Từ có đ ở đầu và VNI không xét, vì đó luôn là ý người gõ.
  - Điểm lấy từ bảng do `scripts/research/key-likeness/make.sh` lập từ danh sách từ tiếng Việt trong repo và chữ tiếng Anh có sẵn trên macOS. Đây là thống kê ba phím liền nhau, không phải từ điển. Ở VNI, phím số tính như phím Telex cùng việc; ở Telex, từ có chữ số không được xét ("ISO27001").
  - **Đo:** gõ nhầm một phím trên 1.500 âm tiết hay gặp (đảo, thiếu, đúp, dính hay nhầm phím bên cạnh), dấu cách làm chữ xa từ muốn gõ hơn ở 7,1% số lần, so với 22,9% khi chỉ có luật âm tiết. Mọi cách gõ chuẩn của từ điển tiếng Việt vẫn đúng, trừ 12 chuỗi phím như `per`, `par`, `pose`, `ore` của các âm tiết gần như không ai viết ("pẻ", "pả"). Trong 97.592 từ tiếng Anh thường gặp, 22 từ hiếm giữ dấu dù không phải âm tiết ("haifa", "leeuwen", "pwn") và 101 từ trùng âm tiết được trả lại.
  - **Hệ quả đã chấp nhận:** vài thứ tự đặt dấu tự do (D28) rất lạ của âm tiết trùng tiếng Anh ra chữ gốc (`nesep` cho "nếp", `reste` cho "rết"). "ứa" gõ `uwas`, không gõ `was`. Phần đuôi "dding" gõ riêng ở ứng dụng không cho đọc chữ trước con trỏ ra "đing".
- **Chữ kéo dài:** một âm tiết hợp lệ hay một từ của ý "Chữ đọc được" có dấu mà phím của chữ cuối được nhấn lặp lại thì giữ nguyên dấu, dài bao nhiêu cũng được: "choiwfiii" ra "chờiiii", "khoongggg" ra "khôngggg". Phải lặp ít nhất hai phím, hoặc ba phím với a, e, o, vì tiếng Anh cũng viết đôi các chữ đó ("referee"). Luật tính theo phím đã nhấn, không theo chữ hiện ra, nên "cheese" vẫn ra "cheese", và a, e, o lặp lại không gỡ dấu như gõ đúp (D26): "treexeee" ra "trễeee". Còn có thể thành âm tiết khác thì chưa tính ("dduuw" ra "đưu"). Sau chữ lặp còn chữ khác thì đó không phải chữ kéo dài, và từ được xét như mọi từ ("roommate", "khônngg"). Từ bắt đầu bằng "w" thành "ư" mà không có dấu thanh thì không tính ("Wii"). ⌫ bớt từng chữ lặp, hết thì từ lại thêm dấu được. Đo trên gần 300 nghìn từ tiếng Anh: 5 từ hiếm bị đổi ("torii").
- Từ vừa là tiếng Anh vừa là tiếng Việt hợp lệ thì tiếng Việt thắng ("car" → "cả"), trừ khi phím giống tiếng Anh hơn hẳn (ý "Phím giống tiếng Việt"). Muốn giữ chữ gốc thì gõ đúp phím dấu theo chuẩn Telex ("carr" → "car").
- Lynk Key không dùng từ điển tiếng Anh.
- **Ranh giới từ:** mọi ký tự kết thúc từ có in ra (Space, Enter, Tab và **mọi** dấu câu, ký hiệu, kể cả `! ? ( ) "`) kích hoạt kiểm tra và khôi phục như nhau, trừ Enter và Tab ở ô chọn rồi gõ (ý dưới).
- **Ranh giới từ không tới bộ gõ:** có app tự chạy Return hay Tab mà không đưa phím cho bộ gõ, như Zed, và Discord với ⇧Return. Khi một lần đọc chữ mà Lynk Key vốn làm ở phím hiện tại (lần đọc khi lệch vị trí hay khi từ đã hết hợp lệ, D11 (Kiểm tra ngữ cảnh)) cho thấy ngay sau chữ Lynk Key đang giữ là khoảng trắng hay xuống dòng mà Lynk Key không gõ, rồi tới đúng các chữ Lynk Key đã gõ tại con trỏ từ lần app trả lời trước, Lynk Key kết thúc từ đó như khi nhận được phím ấy, kể cả khôi phục. Sau đó Lynk Key xử lý các phím sau ranh giới cùng phím hiện tại như một từ mới ("Sunrise↩tooi" ra "Sunrise", xuống dòng, "tôi"). Cả hai việc đi chung một lần `insertText` (N3 (Ít lời gọi vào ứng dụng đích)) và không thêm lời hỏi hay lần đọc nào. Ký tự khác khoảng trắng và xuống dòng không tính là ranh giới bị lỡ, vì chúng tới bộ gõ như phím thường.
- **Ô chọn rồi gõ:** ở ô áp chữ thay bằng cách chọn vùng thay rồi mới gõ chữ mới, Enter (cả Return lẫn Enter của bàn phím số) và Tab không khôi phục. Từ giữ nguyên chữ đang hiện và phím tới ứng dụng như thường. Dấu cách và dấu câu vẫn khôi phục. Lynk Key nhận ra ô này khi `selectedRange` ngay sau lần thay trả đúng vùng vừa thay (N3), không theo tên ứng dụng (D5 (Quy tắc theo ứng dụng)). Ô chưa nhận ra thì khôi phục như mọi ô. Để lần hỏi đó có trước Enter hay Tab cả khi từ chỉ đổi tại con trỏ, như "w" đầu từ thành "ư" ở Telex, Lynk Key gửi phím chữ đầu tiên sau đó mà từ sẽ đổi nếu kết thúc ngay thành một lần thay (N3, ý "Ngoại lệ dò loại ô"). Vì vậy "windows" gõ ngay sau lúc kích hoạt vẫn giữ "ưindows" ở ô chọn rồi gõ. Hệ quả đã chấp nhận: từ một chữ cái mà gõ tắt (D21) đổi khi kết thúc ("j" thành "gi") không có đơn vị nào trước phím để thay. Khi đó là từ đầu tiên từ lúc kích hoạt, ô chọn rồi gõ vẫn xoá từ ở Enter hay Tab.
- **Khi app đòi chốt từ:** có app giữ một phím cho mình, không đưa phím đó cho bộ gõ mà đòi bộ gõ chốt từ đang gõ (`commitComposition`), như Sublime Text với Tab. Khi con trỏ còn ngay sau từ hay chỉ cách từ bằng khoảng trắng (dấu cách, Tab, xuống dòng), Lynk Key kết thúc từ như ở dấu cách; ngoài ra Lynk Key chỉ reset. Lynk Key chờ 30 ms trước khi xét, vì app cũng đòi chốt từ khi đổi ô nhập, ứng dụng hay nguồn đầu vào, và khi đó `deactivateServer` tới trong lúc chờ và reset từ. Phím hay cú bấm tới trong lúc chờ cũng chỉ reset. Ở ô chọn rồi gõ, ở ô chỉ giữ từ trước con trỏ (D11 (Kiểm tra ngữ cảnh)) và ở chế độ gạch chân (D13 (Gạch chân là đường lui cuối cùng)), lời đòi chốt từ chỉ reset. Nếu `deactivateServer` tới sau 30 ms thì từ được khôi phục như ở dấu cách, và vì con trỏ đã được kiểm nên chữ không bị thay sai chỗ.
- Mũi tên, Esc, click chuột, tổ hợp có ⌘, ⌃ hoặc ⌥, cùng việc đổi cài đặt, nguồn đầu vào, ô nhập hay ứng dụng giữa chừng một từ chỉ reset bộ đệm, **không** khôi phục, trừ trường hợp ở ý "Khi app đòi chốt từ".
- **Mốc khôi phục:** "đúng như phím đã gõ" tính từ mốc gần nhất. Mặc định mốc là đầu từ. Sau gõ đúp (D26 (Gõ đúp phím dấu)), sau Backspace (D32) hoặc khi từ được đọc từ ứng dụng (D20), mốc là chữ đang hiển thị lúc đó, cộng các phím gõ sau ("tesst␣" → "test␣"). Ngoại lệ: chữ đã nhớ của từ vừa khôi phục sau gõ đúp, và từ để nguyên như đã gõ khi ⌫ lùi vào rồi gõ lại chữ vừa xoá, tính lại từ phím của từ đó (D20, ý "Từ D4 vừa khôi phục sau gõ đúp" và ý "Gõ lại chữ vừa xoá").
  - Khi chữ khôi phục từ mốc do gõ đúp vẫn còn dấu tiếng Việt (dấu thanh, mũ, móc, trăng hay đ), lần gõ đúp đó không đưa được chữ gốc ra. Khi từ được khôi phục, Lynk Key bỏ mốc đó và khôi phục từ mốc trước nó ("monsoon␣" → "monsoon␣", "worry␣" → "worry␣"; "tesst␣" vẫn ra "test␣"). Mốc do Backspace hay do đọc từ ứng dụng không bị bỏ.

**Giới hạn đã biết — tự sửa chính tả của macOS:** trên macOS 27.2 (bản đã đo), ở app bật tự sửa chính tả, hệ thống có thể sửa chữ vừa gõ sau dấu cách, với mọi bộ gõ, kể cả chữ Lynk Key đã trả đúng và chữ cái đứng một mình ("carr" → "car" rồi thành "cả"). Lynk Key không tắt tự sửa (N4 (Không tự đổi cài đặt hệ thống)), không chặn hệ thống thêm dấu cho từ gõ không dấu và không đoán từ người gõ định viết. Người gõ quay lại thêm dấu thì tính trên chữ đang hiện (D20, ý "Từ hệ thống vừa sửa"). Người dùng hoàn tác bằng ⌘Z hoặc bấm vào chữ bị sửa.

**Vì sao:** từ điển tiếng Anh chỉ có tác dụng ở nhóm từ trùng, mà ở đó lại làm hỏng các từ tiếng Việt rất phổ biến như "cả", "sẽ". Mũi tên, click và tổ hợp phím không khôi phục vì con trỏ có thể đã đi chỗ khác, nên khôi phục theo bộ đệm dễ thay sai vùng. Ở ô chọn rồi gõ, Enter hay Tab tới ứng dụng sau lúc vùng thay được chọn và trước chữ thay, nên lệnh của phím chạy trên vùng chọn và xoá từ; không khôi phục thì không mất chữ. Không lời gọi nào trong chính phím Enter cứu được từ ở ô chưa nhận ra: JetBrains Runtime biến chữ thay thành ký tự của chính phím Enter, lệnh Enter chạy trên vùng chọn trước, rồi IntelliJ bỏ các ký tự đó. Vì thế Lynk Key phải biết loại ô trước Enter. Zed đưa phím mang ký tự điều khiển (Return, Tab) cho bảng phím tắt của nó trước bộ gõ khi ô không có chữ đánh dấu, nên Lynk Key chỉ thấy ranh giới đó qua chữ đọc được. Khi app đòi chốt từ, con trỏ lúc đổi ô hay đổi nguồn vẫn ngay sau từ như lúc app giữ phím Tab, nên chỉ việc `deactivateServer` có tới hay không mới tách được hai trường hợp. Trong 166 lần đòi chốt từ có `deactivateServer` theo sau mà log đã ghi, lâu nhất là 13,7 ms, nên 30 ms đủ chờ mà vẫn ngắn hơn khoảng cách giữa hai phím ở nhịp người gõ ([`Compatibility.md`](internal/Compatibility.md) mục 5.13).

**Xem thêm:** các ca tự sửa ở [`Compatibility.md`](internal/Compatibility.md) mục 6.1; Return và Tab không tới bộ gõ ở mục 5.13 cùng file.

### D5. Quy tắc theo ứng dụng

- Quy tắc riêng của một app chỉ quy định có hay không gạch chân khi gõ trong app đó (D13). Quy tắc này luôn áp dụng.
- Lynk Key **không** tự đổi Việt/Anh theo app và không có "Nhớ chế độ theo từng ứng dụng".
- Nhớ nguồn đầu vào theo từng cửa sổ thuộc về tuỳ chọn "Tự động chuyển sang nguồn đầu vào của tài liệu" của macOS (N1). Cài đặt của Lynk Key không hiện tuỳ chọn đó.

**Vì sao:** Lynk Key chỉ có một input mode (D2 (Chuyển Việt/Anh)), nên đổi sang U.S. cần `TISSelectInputSource` mà chưa chứng minh được là đổi bộ gõ của ô đang gõ. Khi U.S. đang bật, Lynk Key cũng không nhận sự kiện nào để đổi lại.

### D6. Phát hành

- Phát hành ở GitHub Releases của repo, dạng DMG cho Mac và bộ cài `.exe` cho Windows. Không lên Mac App Store (D37), không có cask Homebrew.
- **Ký:** bản phát hành ký Developer ID và app được notarize, trên máy của người phát hành; GitHub Actions chỉ chạy test và dựng bản không ký của cả macOS lẫn Windows, không giữ khoá và không phát hành. Bộ cài Windows của bản phát hành dựng ở đó, từ đúng commit của tag; máy của người phát hành ký feed của nó bằng khoá Sparkle. Bản Windows chưa có chứng chỉ ký mã, nên Windows cảnh báo ở lần mở đầu; trang tải nói rõ điều đó. Thiếu khoá ký thì quy trình chỉ dựng bản không ký để kiểm, không tạo bản phát hành.
- DMG có file `checksums.json` ghi SHA-256 của mọi bản đã công bố.

**Vì sao:** bản chưa notarize bị Gatekeeper chặn ở lần mở đầu.

### D7. Cập nhật và loại bản dựng

- Sparkle 2 nằm trong app chủ, appcast ký EdDSA ở `https://waynedevvn.github.io/LynkKey/appcast.xml` (GitHub Pages, từ thư mục `updates/`), với hai kênh Beta và Chính thức. Phát hành theo đợt làm sau bản chính thức đầu tiên.
- Chỉ bản phát hành có URL appcast và khoá công khai EdDSA, nên chỉ bản phát hành kiểm tra và cài bản mới. Sparkle không chạy trong bản phát triển, nên không bao giờ thay bản phát triển bằng bản phát hành.
- **Kênh:** người dùng chọn kênh ở trang Cập nhật & hỗ trợ.
  - Kênh mặc định theo giai đoạn lúc cài, là Beta khi appcast chưa có bản chính thức và Chính thức khi đã có. App ghi kênh ở lần tải appcast thành công đầu tiên, sau đó chỉ người dùng đổi được. Bản chính thức ra đời không chuyển kênh của ai.
  - Khi appcast chưa có bản chính thức, lựa chọn Chính thức hiện nhưng bị tắt, kèm dòng giải thích. App biết điều đó bằng cách đọc appcast lúc chạy, không bằng cờ build.
  - Trong appcast, mục beta gắn kênh `beta` của Sparkle; mục không gắn kênh là bản chính thức, kênh nào cũng thấy. Quảng bá beta cuối là bỏ thẻ kênh khỏi mục của nó.
  - Người rời kênh Beta giữ bản đang chạy tới khi có bản chính thức với số build cao hơn, vì Sparkle không hạ bản.
- Danh sách ứng dụng tương thích đi kèm app, đổi theo bản cập nhật app và không tải riêng.
- **Cửa sổ của Sparkle:** thông báo, tải và cài bản mới dùng cửa sổ chuẩn của Sparkle, có tiếng Việt và tiếng Anh (D41 (Ngôn ngữ giao diện)). Trang Cập nhật & hỗ trợ chỉ có nút "Kiểm tra bản mới…", giờ kiểm tra lần cuối và công tắc "Tự động kiểm tra bản mới". Menu Lynk Key của app cũng có mục "Kiểm tra bản mới…".
- **Khi nào kiểm tra:** Sparkle kiểm tra khi mở Lynk Key, tối đa mỗi ngày một lần. LynkKey.app thoát khi đóng cửa sổ cuối và ít người mở lại nó, nên app phụ cũng đọc appcast mỗi ngày một lần (`UpdateLook`), theo đúng kênh, công tắc và bản đã bỏ qua mà người dùng chọn trong app. Không có mạng thì một giờ sau thử lại. Yêu cầu chỉ tải tệp appcast, không mang thông tin nào về người dùng hay máy (D8).
- **Báo bản mới:** biểu tượng trên thanh menu có thêm một chấm và bảng của nó có thêm hàng "Có bản mới" ở cuối. Khi người dùng giữ menu nguồn đầu vào của macOS thì menu đó có mục "Có bản mới…". Lynk Key không gửi thông báo và không mở cửa sổ, vì người dùng đang gõ ở app khác. Bấm vào thì mở app và Sparkle hiện bản mới; app phụ không tải và không cài gì.
- **Không cài ngầm:** app luôn hỏi trước khi cài. Cài xong, Sparkle mở lại Lynk Key và bản chủ vừa mở thay bộ gõ đã cài, lúc người dùng đang ở Lynk Key chứ không gõ ở app khác (D37, ý "Thay bộ gõ đã cài").
- **Loại bản dựng:** Lynk Key có đúng bốn loại bản dựng.
  - **Bản phát triển Debug** dùng để chẩn đoán và chỉ có trên máy người dựng từ mã nguồn. Bản này có log chẩn đoán mà bản Release không có (D8 (Không telemetry)).
  - **Bản phát triển Release** dùng để thử mã mới như bản thật. Loại này gồm bản Release tự dựng từ mã nguồn và bản fork.
  - **Bản beta** là bản phát hành chỉ tới kênh Beta.
  - **Bản chính thức** là bản phát hành tới cả hai kênh.
  - **Bản phát hành** là bản quy trình phát hành dựng ở cấu hình Release với cờ build chính thức, ký Developer ID, notarize (D6) và công bố trên GitHub Releases. Mọi bản khác là **bản phát triển** và không có kênh. Chữ ký phân biệt hai nhóm: bản phát hành ký Developer ID, còn bản phát triển ký Apple Development của team người dựng (D24 (Tên và định danh)). Các beta tới `v0.1.0-beta.3` ký Apple Development (D6), nên với chúng thì cờ build phân biệt hai nhóm (biểu tượng và URL appcast, D25).
  - **Bản Debug** và **bản Release** là cấu hình build của Xcode. "Release" không có nghĩa là bản phát hành.
- **Đổi chứng chỉ ký** (D6): Sparkle nhận bản mới theo chữ ký EdDSA, nên bản ký Developer ID cập nhật được máy đang chạy beta ký Apple Development (tới `v0.1.0-beta.3`). Tài khoản Developer ID mang cùng Team ID với Personal Team (D24 (Tên và định danh)), nên App Group, cài đặt và phép kiểm chữ ký bộ gõ (D37 (Cài bộ gõ)) như nhau với cả hai chứng chỉ. macOS giữ trạng thái bật và chọn của bộ gõ khi bản cài đổi chứng chỉ. Bản ký Developer ID dùng App Group không hiện hộp thoại.
- Quay về bản trước (D19 (Quay về bản trước)) làm sau bản chính thức đầu tiên.
- **Số phiên bản** theo cách Apple đánh số:
  - Số hiển thị (`CFBundleShortVersionString`) gồm ba số nguyên như "1.3.0", không có chữ beta. Mọi beta của một phiên bản và bản chính thức của nó cùng một số hiển thị.
  - `CFBundleVersion` là số build tăng dần, mỗi bản dựng một số. Sparkle so sánh bản bằng số này.
  - Chữ "beta" chỉ nằm ngoài tệp nhị phân, ở tag git (`v1.3.0-beta.2`), bản pre-release trên GitHub và appcast. Trong app và cửa sổ của Sparkle, các beta phân biệt bằng số build trong ngoặc (D25 (Nhận diện)).
  - **Bản chính thức là tệp nhị phân của bản beta cuối, giữ nguyên, không dựng lại.** Tag `v1.3.0` đặt vào đúng commit của beta cuối. Muốn sửa gì sau beta cuối thì phát thêm một beta.
  - Beta đầu tiên là tag `v0.1.0-beta.1`, số hiển thị "0.1.0".
- Tính năng mới có thể nằm sau công tắc "Thử nghiệm" trong bản chính thức như một cài đặt cục bộ. Tính năng đó được kiểm chéo với các tính năng cùng tác động lên một đầu vào như mọi tính năng khác.
- **Trên Windows** app theo cùng các luật trên, trừ các điểm sau:
  - App tự tải feed, kiểm và chạy bộ cài thay cho Sparkle, với cửa sổ theo giao diện của Lynk Key. WinSparkle không có kênh và chỉ có cửa sổ của riêng nó.
  - Feed là `windows-appcast.xml` ở cùng chỗ với appcast của macOS, cùng dạng và ký bằng cùng khoá.
  - App chạy nền từ lúc mở máy, nên app kiểm tra khi người dùng mở cửa sổ Lynk Key, không kiểm tra lúc chạy nền.
  - App chỉ nhận địa chỉ https và chỉ cài khi chữ ký đúng với cả tệp, tệp là bộ cài của Lynk Key và số build ghi trong tệp vừa khớp feed vừa cao hơn bản đang chạy. Feed không có chữ ký riêng, nên số build phải nằm trong phần đã ký để không ai đưa lại được một bản cũ.
  - Windows hỏi quyền quản trị một lần ở mỗi lần cài. Người dùng từ chối thì bản đang chạy giữ nguyên.
- Lynk Key không phát hành dần theo số liệu, không có cờ tính năng điều khiển từ xa và không dùng TestFlight.

**Hệ quả đã chấp nhận:** nếu người dùng chọn cài rồi thoát Lynk Key (⌘Q) trước khi cài xong, Sparkle cài lúc thoát mà không mở lại Lynk Key. Bộ gõ cũ chạy tới lần mở Lynk Key sau. Lynk Key không thêm mã cho trường hợp này.

**Vì sao:** phát hành dần và cờ điều khiển từ xa cần số liệu từ máy người dùng (D8), nên Lynk Key dựa vào người dùng Beta và báo lỗi. Bản chính thức là nguyên tệp của beta cuối để mọi người nhận đúng tệp người dùng Beta đã chạy, vì dựng lại từ cùng commit chưa chắc ra cùng tệp.

### D8. Không telemetry

- Lynk Key không có telemetry. Báo lỗi chỉ đi qua GitHub issue điền sẵn, người dùng xem lại trước khi gửi. Không có đường email, vì Lynk Key chưa có địa chỉ nhận báo lỗi.
- Lynk Key không tự gửi nội dung người dùng đã gõ. Ngoại lệ duy nhất là phần viết cùng AI (D46), tắt mặc định: đoạn chữ người dùng yêu cầu gửi, và đoạn đang viết trong những app họ đã bật cho ngữ pháp và gợi ý từ.
- Log chẩn đoán dùng `os.Logger` và nằm trên máy. Bản Windows không ghi log. Báo lỗi trên Windows chỉ kèm lần thoát đột ngột gần nhất của Lynk Key mà Windows đã ghi, không nêu tên ứng dụng thoát cùng nó; cửa sổ hiện dòng đó và người dùng tắt được.
- Bản Release không ghi gì theo từng phím, kể cả bản ghi không có chữ. Nhật ký từng phím chỉ có ở bản Debug và chỉ bật bằng khoá `LynkKeyPerfLog`.
- Log của bộ gõ ở bản Release không ghi app nào đang gõ hay gõ lúc nào, kể cả bundle ID theo từng lần kích hoạt và kể cả ở mức riêng tư (`.private`). Đường dẫn ghi ở mức riêng tư. Log chỉ ghi sự kiện của chính Lynk Key (khởi chạy, thoát, nạp cài đặt, mở app chủ) và lỗi của chính Lynk Key.
- Lỗi của chính Lynk Key ghi ở cả bản Release. Lỗi có thể lặp ở mỗi phím hay mỗi lần kích hoạt chỉ ghi một lần mỗi tiến trình, để giờ của dòng log không thành giờ gõ.

**Vì sao:** giờ và app của từng phím hay từng lần kích hoạt là siêu dữ liệu về cách gõ. Giá trị công khai trong log thì tiến trình nào chạy dưới tài khoản admin cũng đọc được, không cần quyền Theo dõi đầu vào. Mức riêng tư che được tên app nhưng không che được giờ của dòng log.

**Xem thêm:** [`DiagnosticLogging.md`](internal/research/DiagnosticLogging.md) mục 1.3.

### D9. Giao diện

- Giao diện dùng thành phần của macOS với thông số mặc định, nên tự theo hình dáng của bản macOS đang chạy, kể cả Liquid Glass. App không tự vẽ nút, công tắc hay ô chọn (N1).
- **Một cửa sổ, ba thẻ trên thanh công cụ:** "Trang chính" (gõ thử và ba công tắc chính), "Viết cùng AI" và "Nâng cao". Trang chính chỉ có thứ ai cũng dùng. Mỗi thẻ là một `Form(.grouped)`. Việc phụ, như thêm dịch vụ, mở trong một sheet.
- **Kính chỉ ở lớp điều khiển:** app không đặt Liquid Glass vào phần nội dung, theo HIG mục Materials. Bảng nổi cạnh chữ dùng vật liệu của popover hệ thống.
- **Màu:** app chỉ dùng màu hệ thống. Thứ đang bật mang màu nhấn người dùng chọn trong macOS. Nút, công tắc và nền không có dải màu; dải màu chỉ có ở biểu tượng app (D25 (Nhận diện)) và ở lượt sáng chạy qua chữ khi AI đang viết.
- **Chữ:** nhãn nói kết quả người dùng nhận được, dòng phụ dài nhất một câu ngắn.
- **Bảng nổi của Lynk mở đầu bằng biểu tượng app và câu "Lynk …:"** nói Lynk đang làm gì (`HintTitle`), vì bảng đứng trên app khác và người dùng cần biết bảng của ai. Thao tác app nào cũng có (sao chép, đóng, hoàn tác, làm lại, thử lại) là icon tròn cùng cỡ, có tên khi rê chuột (`PanelTool`). Lựa chọn riêng của Lynk viết bằng chữ.
- Thay đổi giao diện được duyệt trên ảnh chụp của app thật trước khi commit.

**Vì sao:** thành phần của hệ thống tự đúng khi macOS đổi, và người dùng đã biết cách dùng chúng. Ít thẻ và ít lựa chọn vì phần lớn tuỳ chọn đã đúng sẵn.

**Xem thêm:** hành vi ở [`UI.md`](internal/UI.md), cách dựng ở [`Architecture.md`](internal/Architecture.md) mục "Cửa sổ chính".

### D10. Engine tự viết

Engine do Lynk Key tự viết bằng Swift thuần (struct, hàm thuần, không Foundation).

- OpenKey chỉ là tài liệu tham khảo. Người phát triển đọc mã nguồn OpenKey để hiểu tính năng và ca biên, rồi ghi vào `docs/internal/research/OpenKeyNotes.md`. Lynk Key không nhúng mã OpenKey và không dùng kết quả chạy OpenKey làm đáp án test.
- Lynk Key không dùng UniKey.

### D11. Kiểm tra ngữ cảnh

- Engine tự theo dõi trạng thái trong bộ nhớ. Ở mỗi phím có thay chữ, Lynk Key hỏi `selectedRange` một lần để lấy vị trí con trỏ trong chữ ô nhận đang giữ (N3 (Ít lời gọi vào ứng dụng đích)), thường tính từ đầu văn bản hay đầu dòng.
- Khi vị trí khác dự đoán (app tự sửa chữ hoặc con trỏ đã đi chỗ khác), Lynk Key reset bộ đệm và không thay chữ, trừ các trường hợp dưới đây.
- **Vùng thay còn chọn:** có app, như Blink, báo vùng thay thành một vùng chọn trong lúc đang áp dở một thao tác. Câu trả lời là vùng chọn trùng vùng thay của một thao tác Lynk Key đã gửi, trong giới hạn chậm, thì Lynk Key coi là vị trí con trỏ trước thao tác ấy. Lynk Key xét ý này trước mọi cách hiểu khác của vùng chọn, gồm ý "Gợi ý tự hoàn thành" và ý "Ngoại lệ gõ đè vùng chọn" của N3.
- **Gợi ý tự hoàn thành:** khi Lynk Key đang giữ một từ, vùng bôi đen bắt đầu đúng chỗ con trỏ là gợi ý tự hoàn thành của app (thanh địa chỉ, Spotlight). Lynk Key thay cả từ lẫn phần gợi ý, như phím thường gõ đè vùng chọn.
- **Dựng lại khi lệch:** nếu app cho đọc chữ, Lynk Key đọc từ ngay trước con trỏ. Khi chữ đọc được cho thấy một ranh giới từ không tới bộ gõ, Lynk Key làm theo D4 (ý "Ranh giới từ không tới bộ gõ"). Ngoài trường hợp đó, Lynk Key dựng lại bộ đệm từ chữ thật rồi xử lý phím, khi phím trước cách ít nhất 50 ms hoặc khi từ trước vị trí app trả kết thúc bằng mọi ký tự Lynk Key đã chèn tại con trỏ từ lần app trả lời trước, tối thiểu hai ký tự. Không có điều kiện nào trong hai điều kiện đó thì phím vào như phím đầu của một từ mới. Không đọc được hoặc không có từ thì Lynk Key reset.
- **App trả lời chậm:** Lynk Key tự theo dõi vị trí con trỏ qua các từ, cùng các thao tác và chữ nó vừa gõ. Ở phím có thay chữ mà `selectedRange` khác vị trí đó, ở mọi tốc độ gõ, Lynk Key đọc chữ trước con trỏ một lần. Nếu chữ đó chứng minh app chỉ chưa áp vài thao tác vừa gõ (số thao tác được chậm có giới hạn), Lynk Key thay ở vị trí nó theo dõi thay vì tin chữ cũ app trả. Lần đọc của D20 (Thêm dấu cho từ đã gõ) và của ý "Từ đã hết hợp lệ" dùng phép chứng minh này, mỗi lần đọc có giới hạn chậm riêng ([`Architecture.md`](internal/Architecture.md) mục "App trả lời chậm"). Các bất biến:
  - Vùng thay luôn kết thúc ở vị trí Lynk Key theo dõi, theo hệ vị trí đang dùng.
  - Vị trí app trả mà có thể là vị trí cũ thì không ghi đè vị trí Lynk Key theo dõi.
  - Không chứng minh được và đang ở giữa từ thì Lynk Key làm như "Dựng lại khi lệch", trừ ý về loạt phím dồn ở dưới. Ở lần thay đầu của một từ, khi app chậm trong giới hạn và trước vị trí app trả không có đủ cả từ, Lynk Key vẫn thay ở vị trí nó theo dõi.
  - Ở đầu văn bản, khi mọi chữ trước con trỏ là chữ Lynk Key vừa gõ và phím thuộc cùng loạt phím dồn, Lynk Key coi là app chậm mà không cần chữ của app để so. Sau một quãng nghỉ thì luật này không áp dụng.
  - Trong một loạt phím dồn, khi Lynk Key đã quên bớt các thao tác cũ (lịch sử có giới hạn) và câu trả lời lùi về trước mọi thao tác Lynk Key còn nhớ, Lynk Key vẫn thay ở vị trí nó theo dõi, trừ khi chữ trước câu trả lời kết thúc bằng trọn từ đang gõ. Còn đủ lịch sử mà chữ của app trái với các thao tác Lynk Key đã gửi thì câu trả lời của app vẫn đứng, như ở ô bỏ qua vùng thay (D43). Câu trả lời và chữ trước nó giống hệt lần vừa chứng minh là chậm thì Lynk Key không chứng minh lại. Hệ quả đã chấp nhận: ở phím đầu sau một quãng nghỉ, khi app vẫn chậm hơn số thao tác được chậm, Lynk Key tin câu trả lời cũ.
  - Hệ quả đã chấp nhận: ở app tự xử lý ⌫, ⌃W, ⌃U hay ← mà không đưa phím đó cho bộ gõ, như Terminal của macOS, chữ còn lại sau phím đó có thể khớp một trạng thái cũ của các thao tác Lynk Key đã gửi. Phép chứng minh khi đó qua, và chữ đã xoá hiện lại.
- **Sau phím tắt:** phím tắt (như ⌘Z, ⌘⇧Z, ⌘A) đi thẳng tới app và có thể đổi chữ hay dời con trỏ, nên sau phím tắt Lynk Key không còn theo dõi vị trí con trỏ. Phím chữ cái đầu tiên lấy lại vị trí qua lần đọc của D20. Khi ký tự đầu tiên sau phím tắt là ký tự Lynk Key tự chèn (dấu cách, dấu câu) ở ô cho biết vị trí (D18 (Phòng thủ với IMK)), Lynk Key hỏi `selectedRange` một lần. Câu trả lời là một vị trí, không có vùng chọn, thì Lynk Key lấy nó làm vị trí theo dõi, để phép chứng minh của ý "App trả lời chậm" dùng được ở từ sau đó. App chạy phím tắt của menu (⌘A, ⌘Z ở TextEdit và Notes) mà không đưa phím đó cho bộ gõ; bộ gõ chỉ thấy ⌘ nhấn rồi nhả. Khi ⌘ nhả ra mà không phím hay cú bấm kèm ⌘ nào tới bộ gõ kể từ lần nhả ⌘ trước, Lynk Key hỏi `selectedRange` một lần. Câu trả lời là một vị trí không có vùng chọn, đúng vị trí Lynk Key đang theo dõi hoặc khi Lynk Key chưa theo dõi vị trí nào, thì từ đang gõ giữ nguyên, như khi chỉ nhấn riêng ⌘. Câu trả lời khác thì Lynk Key xử lý như sau một phím tắt. Hệ quả đã chấp nhận: ở app trả lời chậm, câu trả lời khi chỉ nhấn riêng ⌘ có thể thiếu phím cuối, và từ đang gõ kết thúc như sau phím tắt ("express⌘␣" ra "êps "). Vị trí neo ngay sau phím tắt, ở ký tự Lynk Key tự chèn hay ở lần đọc của D20, có thể là vị trí trước khi app áp phím tắt: Chrome chạy phím tắt của menu (⌘A, ⌘Z, ⌘⇧Z) chỉ khi trang trả phím đó lại, nên các phím gõ trong lúc ấy tới trang trước phím tắt. Vì vậy Lynk Key biết chắc chữ mình gõ từ lúc neo, còn vị trí neo chỉ là tạm cho tới khi chữ đọc được cho biết. Ở lần thay mà phép chứng minh không qua, hay chỉ qua khi coi app thiếu mọi thao tác từ lúc neo, Lynk Key so chữ trước câu trả lời với chữ đã gõ từ lúc neo, trong đó app được thiếu tối đa hai thao tác cuối như ở nhịp người gõ, và phần chữ đọc được đem so có ít nhất hai đơn vị:
  - Chữ đó kết thúc bằng mọi chữ đã gõ từ lúc neo và có từ đang gõ ở cuối: Lynk Key dời vị trí theo dõi tới vị trí app thật có và thay ở đó (Chrome áp ⌘Z sau câu trả lời ở dấu cách: "Hôm nay trời đẹp⌘Z quas" ra "Hôm nay trời đ quá").
  - Chữ đó chỉ còn phần cuối của từ đang gõ, đứng sau một ký tự không thuộc từ hay ở đầu văn bản, và mọi chữ đã gõ từ lúc neo là từ đó: ⌘A tới muộn đã chọn rồi để phím sau gõ đè phần đầu của từ. Lynk Key viết lại cả từ thay cho phần còn lại (Chrome áp ⌘A sau chữ "C": "…đẹp⌘AChucs" ra "Chúc"). Chữ bị gõ đè thuộc một từ đã kết thúc thì Lynk Key không viết lại, vì chữ gõ từ lúc neo khi đó không còn là một từ.
  - Ngoài hai trường hợp đó, câu trả lời của app đứng, như khi Lynk Key không theo dõi.
- **Bản sao phím bổ trợ:** Chrome gửi lại cho bộ gõ mỗi sự kiện phím bổ trợ khi trang trả nó về, theo thứ tự bàn phím gửi; bản sao của lần nhả ⌘ sau phím tắt tới khi lệnh của phím tắt đã gửi cho trang. Bản sao lặp lại mã phím và phím bổ trợ, phân biệt phím trái với phím phải, của một thay đổi bàn phím chưa có bản sao, trong vài giây; chỉ ⌘, ⇧, ⌥ và ⌃ được xét. Trước khi client gửi bản sao nào, Lynk Key chỉ tính là bản sao thay đổi mà bàn phím không gửi được: thay đổi không đổi trạng thái và lặp lại đúng thay đổi mới nhất của bàn phím, hay thay đổi mà chính phím bổ trợ của nó trái với trạng thái bàn phím đang giữ, tới sau thay đổi bàn phím gần nhất lâu hơn khoảng trạng thái đó có thể trễ. Thay đổi trái với trạng thái bàn phím chỉ được tính là bản sao khi trạng thái đó là một trạng thái Lynk Key đã thấy gần đây; trạng thái Lynk Key chưa thấy nghĩa là bàn phím đã đi trước và thay đổi là của bàn phím, xử lý muộn. Bản sao không tính ở ý ⌘ nhả của "Sau phím tắt". Ở client đã gửi bản sao, sau một phím có ⌘ tới bộ gõ, Lynk Key giữ các ký tự gõ tiếp mà không gửi gì, cho tới khi bản sao của lần nhả ⌘ sau phím đó tới; rồi Lynk Key chèn chúng tại con trỏ trong một lần `insertText`, và chữ đó tới trang sau lệnh của phím tắt. Phím khác ký tự, cú bấm và mọi lần kết thúc từ chèn chữ đang giữ trước, nên phím khác ký tự kết thúc lần giữ đi sau một `insertText` của chữ đang giữ. Đổi client thì chữ đang giữ bỏ đi. Bản sao không tới sau `ModifierCopies.shortcutWait` thì Lynk Key chèn chữ đang giữ và không giữ nữa cho tới khi client gửi bản sao của một thay đổi ⌘. Hệ quả đã chấp nhận: ở trang bận, chữ gõ sau phím tắt hiện một lượt khi trang trả phím tắt; ở trang nuốt sự kiện ⌘, chữ đầu tiên sau phím tắt chậm tới hạn chờ một lần. Phím tắt đầu tiên trước khi client gửi bản sao nào thì không được giữ, và khi đó ý "Sau phím tắt" ở trên áp dụng. Chữ đang giữ đi qua engine như phím đầu của một từ mới, không qua lần đọc của D20: lúc thôi giữ, câu trả lời của app có thể còn là trạng thái trước phím tắt (với ⌘Z, ⌘⇧Z thì chắc chắn, vì Chrome không báo vùng chọn mới; với ⌘A là suy luận), nên đọc khi đó sẽ thêm dấu nhầm vào từ cũ ("⌘A sao" ra dấu sắc cho từ trước). Hệ quả đã chấp nhận: khi chữ bị giữ (trang bận, phím dồn), phím dấu gõ cho từ trước con trỏ ngay sau một phím tắt không chọn gì (⌘S, ⌘C) ra chữ thường ("toi⌘Ss" ra "tois"). Từ mới bắt đầu bằng phím dấu sau ⌘A hay ⌘Z thường gặp hơn nhiều.
- **Ô chỉ giữ từ trước con trỏ:** có ô chỉ đưa bộ gõ từ ngay trước con trỏ (hoặc một ký tự khi không có từ) và áp vùng thay trong chữ đó, như trình soạn thảo Cursor khi chế độ hỗ trợ trình đọc màn hình của Monaco tắt. Lynk Key nhận ra loại ô này từ câu trả lời, không theo tên app (D5).
  - Lynk Key chỉ xét ở lần đọc vốn có của ý "App trả lời chậm" và của D20, khi phép chứng minh app chậm không qua. Câu trả lời phải cho thấy toàn bộ chữ app giữ, khớp chữ ô giữ ở một trạng thái gần đây tính từ chữ Lynk Key đã gửi (kể cả trạng thái đó cộng ký tự Lynk Key chèn sau nó) và không trùng trạng thái nào của văn bản tính từ đầu văn bản. Câu trả lời một đơn vị chỉ được tính khi đó là một chữ cái khớp một trạng thái của từ đang gõ đã chậm ít nhất một thao tác, không khớp trạng thái hiện tại. Google Docs luôn trả một ký tự là ký tự ngay trước con trỏ, nên chỉ còn bị nhận nhầm khi chữ cái cuối của từ trùng chữ cái đầu của chính từ đó; ca này chưa đo.
  - Ở loại ô này, Lynk Key tự tính chữ ô giữ sau mọi thao tác nó đã gửi theo luật ngăn từ của Monaco và thay k đơn vị cuối của chữ đó. Câu trả lời chỉ dùng để kiểm: trùng vị trí Lynk Key tính là app đúng giờ, khớp một trạng thái gần đây là app chậm, không khớp thì xử lý như lệch.
  - Khi câu trả lời cho thấy chữ ngoài từ trước con trỏ hoặc khi đổi client, Lynk Key về cách tính từ đầu văn bản.
- **Ô bỏ qua vùng thay chữ** (như terminal): Lynk Key không xử lý riêng (D43 (Ô bỏ qua vùng thay chữ)).
- **Từ đã hết hợp lệ:** khi từ trong bộ đệm đã hết hợp lệ (D30 (Kiểm tra chính tả), không tính D33 (Độ dài từ)) mà người dùng gõ phím dấu thanh hoặc phím biến đổi, Lynk Key đọc chữ trước con trỏ một lần cho từ đó. Nếu từ trước con trỏ không kết thúc bằng từ trong bộ đệm, Lynk Key dựng lại từ chữ thật rồi xử lý phím, với cùng điều kiện và cùng ngoại lệ về ranh giới từ không tới bộ gõ như ý "Dựng lại khi lệch". Chữ cái đứng ngay trước từ trong bộ đệm thuộc từ khác khi D20 đã cho phím bắt đầu từ mới sau chúng ("address␣⌫⌫⌫⌫⌫⌫⌫e⌫ddress␣" ra "address␣"). Khi phím trước cách chưa tới 50 ms, Lynk Key chỉ đọc nếu bộ đệm còn chữ có từ trước lần app trả lời trước. Mỗi từ không phải tiếng Việt được đọc một lần, và thêm một lần sau mỗi quãng nghỉ từ 0,25 giây, vì phím Return mà app tự chạy có thể đã rơi vào quãng đó (⇧Return ở Discord). Chữ đọc được ở đúng vị trí Lynk Key theo dõi mà chỉ thiếu các phép thay cùng độ dài vừa gửi (như "ww" vừa đổi "ư" thành "w") là app trả lời chậm, nên Lynk Key không dựng lại từ.
  - Hệ quả đã chấp nhận: nếu app tự đổi từ về đúng chữ trước phép thay đó mà bộ gõ không thấy, phím dấu tiếp theo vào như chữ cái ("ww", app về "ư", rồi "s" ra "ưs").

**Vì sao:** app có thể tự sửa chữ, dời con trỏ mà không báo bộ gõ, hay trả vị trí và chữ cũ khi trang bận, nên Lynk Key kiểm vị trí ở mỗi lần thay và chỉ tin vị trí nó tự theo dõi trong các trường hợp luật trên nêu. Phép chứng minh app chậm coi app áp mọi thao tác theo thứ tự Lynk Key gửi, điều đúng với Chromium và Firefox theo mã nguồn và đúng với Safari nhờ N3. Trong loạt phím dồn, người dùng không kịp bấm chuột hay dùng phím tắt, nên ở app đưa cho bộ gõ mọi phím sửa chữ hay dời con trỏ, câu trả lời lùi quá mọi thao tác Lynk Key còn nhớ chỉ có thể là chữ cũ. Cũng vì app áp theo thứ tự, câu trả lời đã có mọi ký tự Lynk Key chèn sau lần trả lời trước không thể là chữ cũ. Luật cần tối thiểu hai ký tự vì bộ đệm Chromium trả chữ cũ cộng đúng ký tự Lynk Key chèn sau cùng.

**Xem thêm:** cơ chế ở [`Architecture.md`](internal/Architecture.md) mục "App trả lời chậm"; ô chỉ giữ từ trước con trỏ ở [`MonacoInput.md`](internal/research/MonacoInput.md) mục 6.

### D12. Ưu tiên tiến trình

Lynk Key không bật `.latencyCritical` hay `beginActivity` theo mặc định. Lynk Key chỉ thêm chúng khi bài tải nặng chứng minh có App Nap hoặc bộ gõ bị xếp vào nhân tiết kiệm điện.

**Vì sao:** dưới tải, Lynk Key đúng chữ ở Safari, Chrome, VS Code và thời gian mỗi phím gần như không đổi so với lúc rảnh. Đo ngày 10/11/2026, máy M1 Pro, bộ gõ Debug, `scripts/selftest/load/heavy.sh` với mọi nhân bận: thời gian xử lý phím có thay chữ không cao hơn lúc rảnh ở ô nào, trừ p99 ở Chrome tăng từ 6,0 lên 6,7 ms. App Nap và nhân tiết kiệm điện chưa đo trực tiếp.

### D13. Gạch chân là đường lui cuối cùng

- Thay tại chỗ là cách gõ của Lynk Key. Gõ sai ở một app là lỗi của Lynk Key và phải sửa, không giải quyết bằng gạch chân (marked text). Ngoại lệ là ô bỏ qua vùng thay chữ (terminal như Ghostty, xterm.js): ở đó gạch chân là cách gõ đúng và Lynk Key không xử lý riêng (D43).
- Gạch chân chỉ là đường lui cho app mà thay tại chỗ chưa sửa được. Người dùng tự bật theo từng app (D5). **Mặc định mọi app không gạch chân.**
- Nhãn "Đề xuất" trong danh sách tương thích chỉ gắn cho app mà số đo cho thấy thay tại chỗ còn sai ở tốc độ gõ thật. Sửa được ở app nào thì bỏ nhãn của app đó. Lynk Key không gắn nhãn theo công nghệ giao diện khi chưa đo. Gửi cả chuỗi một lần (0 ms) không phải tốc độ gõ thật, nên không dùng làm tiêu chí.
- Ở chế độ gạch chân, ký tự chốt chữ (dấu cách, dấu câu) gửi cùng chữ chốt trong một `insertText`, không đi thẳng, cùng lý do với N3.
- Ghostty, Warp và Terminal của macOS là các app có nhãn.
- **Mức của lỗi gõ:** lỗi gõ xếp mức theo điều kiện đã đo mà nó xảy ra.
  - Mức 1 là sai ở nhịp người gõ (từ khoảng 50 ms giữa hai phím) khi máy và trang bình thường, hay sai ở bài tải của D42 (Ngưỡng hiệu năng). Lỗi mức 1 chặn phát hành.
  - Mức 2 là sai ở nhịp người gõ trong điều kiện xấu mà người dùng vẫn gặp: trang bận tới 300:1000 (`--busy`), máy tải nặng hay một chuỗi phím hiếm. Lỗi mức 2 là việc mở của mốc đang làm.
  - Mức 3 là chỉ sai ở điều kiện dựng ra, vượt mức dùng thật: cả chuỗi phím cách nhau từ 10 ms trở xuống, hay trang treo phần lớn thời gian (từ 600:1000). Lỗi mức 3 không chặn mốc hay bản phát hành và nằm ở [`Compatibility.md`](internal/Compatibility.md) mục 6.11, kèm ranh giới đã đo.
  - Một lỗi chỉ xếp mức 3 khi đã đo ranh giới (điều kiện nhẹ hơn mà Lynk Key đúng) và đã rõ cơ chế; lỗi chưa rõ cơ chế ở mức 2. Lỗi mức 3 gặp ở điều kiện nhẹ hơn hay có người dùng báo thì lên mức. Lỗi mức 3 vẫn là lỗi của Lynk Key, không phải hệ quả đã chấp nhận.

- **Trang giấu chữ** (Google Docs; Slides và Drawings chưa đo, xếp cùng vì cùng vẽ trên canvas) làm rơi dấu của chữ bị thay, nên Lynk Key gõ bằng gạch chân ở đó và **không gạch chân ở trang nào khác**. App phụ đọc địa chỉ trang đang mở trong trình duyệt (`PageWatch`) và chỉ báo cho bộ gõ trang đó có giấu chữ hay không (`BrowserPages`). Ô do chính Chrome vẽ, như thanh địa chỉ, không gạch chân cả khi tab đang mở là Google Docs (`mayBePage`). Trang khác cũng giấu chữ thì lộ ra sau từ đầu: con trỏ vẫn ở vị trí 1 mà trang không đưa lại từ vừa gõ, nên Lynk Key gạch chân từ từ sau (`HiddenText`).
- **Khi app phụ không báo được** (chưa có quyền Trợ năng, nút dịch của D48 đang tắt, hay trình duyệt không cho biết địa chỉ), Lynk Key chỉ hỏi con trỏ: ở vị trí 1, vùng chọn đúng ký tự đầu hay ô trống thì từ đó gõ bằng gạch chân, tới khi trang đưa lại đúng từ vừa gõ. Khi đó từ đầu tiên trong một ô trống của trang web có gạch chân, và ô chỉ có một chữ cái thì không thêm dấu được cho chữ đó (D20).

**Vì sao:** gạch chân là cách bộ gõ mặc định của macOS hiện chữ. Lynk Key muốn làm tốt hơn cách đó. Ở Ghostty, Warp và Terminal của macOS, số đo cho thấy thay tại chỗ còn sai mà gạch chân thì đúng; kết quả đo ở app này không suy ra cho app kia. Không bộ gõ nào đúng ở mọi điều kiện, nên công sức đặt vào chỗ người dùng gặp; phép thử cực đoan dùng để tìm cơ chế.

**Xem thêm:** [`Compatibility.md`](internal/Compatibility.md) mục 6.2; số đo của Terminal, Ghostty và Warp ở mục 5.5, 5.6 và 5.14 cùng file.

### D14. Onboarding

- **Bước 1** chỉ hiện khi một bộ gõ chặn phím (OpenKey, EVKey, GoTiengViet…) đang chạy trong phiên người dùng. App phát hiện nó qua `NSWorkspace` theo bundle ID, hướng dẫn tắt và không tự thoát nó (N4). Đã cài mà không chạy thì không chặn bước nào.
- Nguồn tiếng Việt kiểu IMK khác đang bật (Telex hay VNI của Apple, XKeyIM) không phải xung đột. App chỉ nhắc nhẹ về nó ở bước 2 và không chặn bước nào.
- **Bước 2** bật Lynk Key, một nguồn đầu vào duy nhất (D2). Nếu bộ gõ đã cài có chữ ký sai, bước này yêu cầu cài lại trước (D37).
- **Bước 3** cho chọn kiểu gõ và gõ thử.
- Ở bản không phải bản chủ mà bộ gõ chưa cài, ba bước thay bằng màn hướng dẫn chuyển Lynk Key vào thư mục Applications (D37).

**Vì sao:** bộ gõ chặn phím bằng event tap biến đổi phím bất kể nguồn nào đang chọn, nên gõ chồng với Lynk Key. Bộ gõ IMK chỉ xử lý phím khi chính nó đang được chọn.

**Xem thêm:** danh sách bộ gõ ở [`InputMethodInstall.md`](internal/research/InputMethodInstall.md) mục 8; mã ở [`Architecture.md`](internal/Architecture.md) mục "Danh sách tương thích, bộ gõ cũ".

### D15. Cài đặt mặc định

Kiểu gõ mặc định là Telex. Vị trí dấu thanh mặc định là kiểu mới (hoà, thuý). Đặt dấu tự do, tự khôi phục từ không phải tiếng Việt và "Thêm dấu cho từ đã gõ" mặc định bật. Ba công tắc viết cùng AI (báo lỗi, gợi ý từ tiếp theo, trợ giúp chữ bôi đen) mặc định bật (D46). Nút dịch cạnh chữ bôi đen cũng bật, tới khi người dùng từ chối cấp quyền (D48). Nhóm Nâng cao (gõ tắt phụ âm, cho phép z, f, w, j) mặc định tắt.

### D16. Bảo trì và gỡ cài đặt

- App có nút "Gỡ cài đặt", vì bộ gõ nằm trong `~/Library/Input Methods` và không gỡ được bằng cách kéo vào Thùng rác. "Quay về bản trước" (D19) làm sau bản chính thức đầu tiên.
- **Gỡ cài đặt là một bước:** sau alert xác nhận, app chuyển sang bàn phím của người dùng (như ABC) nếu Lynk Key đang được chọn, chuyển bộ gõ vào Thùng rác, dừng nó và xoá bộ đệm danh sách nguồn của System Settings. App không mở System Settings và không yêu cầu bỏ nguồn đầu vào bằng "–".
- Lỗi giữa chừng thì app báo và người dùng thử lại được.
- App không đụng container riêng của bộ gõ (`~/Library/Containers/com.waynedevvn.lynkkey.inputmethod.LynkKey`), vì app khác đụng vào container có thể làm macOS hỏi quyền.
- **Gỡ trọn cả app:** sau khi bộ gõ đã ra khỏi máy, app chuyển chính nó (bản đang chạy) vào Thùng rác rồi thoát. Nếu không chuyển được (thiếu quyền ghi, chạy từ ảnh đĩa), alert cuối có nút "Hiển thị trong Finder" mở Finder chọn sẵn app để người dùng tự kéo vào Thùng rác, rồi app thoát.

**Hệ quả đã chấp nhận:** macOS giữ mục "đã bật" của Lynk Key trong danh sách của nó, vì chỉ System Settings ghi được danh sách đó. Người dùng không thấy mục này ở đâu. Cài lại Lynk Key thì macOS bật ngay mà không hỏi.

**Vì sao:** bắt người dùng tự bỏ nguồn đầu vào khiến việc gỡ dễ kẹt: bỏ một trong hai nguồn thì System Settings giấu cả hai dòng, hoặc để lại một mục ẩn mà không ai bỏ được.

**Xem thêm:** [`InputMethodInstall.md`](internal/research/InputMethodInstall.md) mục 5.

### D17. Trợ năng

- Chuyển Việt/Anh là chuyển nguồn đầu vào của hệ thống, nên VoiceOver tự đọc tên nguồn (N1). Lynk Key không tự thông báo thêm.
- Khi VoiceOver bật, ⌃⌥Space không chuyển nguồn vì ⌃⌥ là phím bổ trợ của VoiceOver. Người dùng VoiceOver chuyển nguồn bằng menu nguồn đầu vào, đường mà onboarding cũng chỉ.
- Nếu hệ thống không đọc thì quyết định này được xét lại.

**Vì sao:** để VoiceOver không đọc hai lần.

### D18. Phòng thủ với IMK

Lynk Key coi mọi tham số từ IMK là có thể nil hoặc bất thường và không bao giờ crash vì đầu vào.

- Số do app trả (`selectedRange` và các vùng khác) kiểm biên ở một chỗ trước khi dùng. Số âm, `NSNotFound` hay vượt trần thì coi như app không cho dùng vị trí. Lynk Key không thay chữ theo nó.
- Lời gọi từ IMK hay từ app đến trong lúc Lynk Key đang xử lý một phím hoặc đang chốt chữ hoãn tới khi xong, không chạy lồng.
- Thông báo từ tiến trình khác (đổi nguồn, đổi cài đặt, yêu cầu thoát) chỉ là gợi ý để đọc lại trạng thái thật, không tự làm reset hay đổi hành vi.
- **Kiểm bằng fuzz:** engine có test fuzz với seed cố định trong `swift test`, chạy mọi cấu hình với đầu vào thù địch. Người sửa engine hay đường xử lý đầu vào giữ test đó xanh và thêm loại đầu vào mới vào nó.

**Vì sao:** rà soát mã đã tìm ra hai đường crash vì tràn số mà test theo ca không chạm tới, còn fuzz tái hiện được cả hai.

### D19. Quay về bản trước

Quay về bản trước tạm tắt tự động cập nhật cho tới khi có bản mới hơn bản lỗi. Cài đặt và quy tắc ứng dụng giữ nguyên.

- Tính năng này làm sau bản chính thức đầu tiên (D7).
- Bản cũ đặt vào chỗ bản chủ, nên bộ gõ lùi theo ở lần mở kế tiếp (D37).

**Vì sao:** để Sparkle không cài lại bản vừa gặp lỗi.

### D20. Thêm dấu cho từ đã gõ

Tính năng "Thêm dấu cho từ đã gõ" đọc chữ đang hiển thị như chữ cái, không như chuỗi phím đã gõ. Tính năng áp cả phím dấu thanh lẫn phím biến đổi (aa, ee, oo, w, dd…) theo luật bình thường trên chữ đó. Tính năng chỉ áp dụng khi kết quả là âm tiết tiếng Việt hợp lệ; nếu không, Lynk Key chèn nguyên phím đó như chữ cái.

- Tính năng không xung đột với D4: "car" giữ bằng "carr", quay lại gõ thêm "s" vẫn ra "cars". Gõ liền trong cùng từ thì theo D26.
- Lynk Key không tự thêm biến đổi khác để từ thành hợp lệ ("viet" + j → "vietj").
- "Hợp lệ" ở đây xét theo mức tiền tố của D30 (Kiểm tra chính tả), như lúc đang gõ, với một khác biệt. Nguyên âm phải giữ đúng dấu phụ đang hiển thị, vì Lynk Key không tự thêm biến đổi khác. Vì vậy "viet" + j → "vietj", không chờ mũ như lúc gõ "viẹt". Hệ quả là "hoc" + f hiện "hòc". Khi kết thúc từ thì D31 khôi phục thành "hocf".
- Gõ đúp trên từ đọc lại vẫn là xoá dấu theo D26 ("cả" + r → "car").
- Lynk Key không giữ "lịch sử từ" để Backspace quay lại sửa như OpenKey, trừ hai ý "Từ D4 vừa khôi phục sau gõ đúp" và "Gõ lại chữ vừa xoá" dưới đây.
- **Khi nào đọc:** Lynk Key đọc ở phím chữ cái, phím dấu thanh hoặc phím biến đổi đầu tiên khi bộ đệm trống mà chưa biết chữ trước con trỏ (sau reset, click, ⌫, Return hoặc Tab), kể cả khi trước con trỏ không có chữ hay phím cuối cùng được chèn nguyên. Mỗi lần gồm một `selectedRange` và một lần đọc chữ trước con trỏ (N3). Gõ liền qua dấu cách thì không đọc.
- **Phạm vi:**
  - Tính năng không áp dụng ở app đang bật gạch chân (D13), vì chế độ đó không thay chữ đã chốt.
  - App không trả vị trí hay chữ cho một lần đọc thì phím đó đi như phím đầu của từ mới. Hai lần đọc liền nhau đều không nhận được gì thì Lynk Key không đọc lại tới lần kích hoạt sau; một lần đọc được ở giữa thì bộ đếm bắt đầu lại.
  - Lynk Key đọc ở mọi nhịp gõ, kể cả khi phím dồn. Chữ đọc được kiểm như ở D11, ý "App trả lời chậm"; không tin được thì phím đó không đặt dấu vào chữ đã có.
  - Lynk Key chỉ xét phần chữ ngay trước con trỏ ("hoc|tap" + j → "họctap").
- **Chữ cái gõ sát chữ có sẵn:** khi phím đầu tiên là chữ cái thường, Lynk Key cũng đọc từ ngay trước con trỏ. Chữ đó chỉ nối vào từ khi từ ghép vẫn là tiền tố hợp lệ theo D30 ("q" có sẵn + "uer" → "quẻ"); ngược lại, chữ đó bắt đầu từ mới. Vì vậy chữ cái gõ sau khi ⌫ qua dấu cách nối lại vào từ trước nếu kết quả hợp lệ ("ba␣⌫nj" → "bạn").
- **Ba ngoại lệ:**
  - (a) Chữ cuối của từ có sẵn là chữ thường mà phím là chữ hoa thì phím đó bắt đầu từ mới ("#Hà" + "Nooij" → "#HàNội"), trừ khi phím đó đặt dấu thanh hoặc biến đổi lên từ có sẵn ("hoc" + "J" → "học").
  - (b) Từ có sẵn không phải tiếng Việt thì chữ gõ tiếp, kể cả phím dấu, thuộc về từ đó và được chèn nguyên tới hết từ ("foo" + "bar" → "foobar"). Từ không phải tiếng Việt khi nó không là tiền tố hợp lệ theo D30, dài hơn 7 chữ cái như D33 hoặc có chữ cái engine không biết. (b) thắng (a), vì chữ hoa giữa từ nước ngoài là kiểu viết camelCase.
  - (c) Phím đầu tiên là phím dấu thanh hoặc phím biến đổi mà không áp dụng được lên từ tiếng Việt có sẵn thì phím đó bắt đầu từ mới như chữ cái ("anh" + "emx" → "anhẽm"). Gõ đúp để xoá dấu theo D26 vẫn tính là áp dụng được.
- **Từ hệ thống vừa sửa:** tự sửa chính tả của macOS (D4) có thể đổi từ Lynk Key vừa trả ngay sau dấu cách. Giả sử người gõ ⌫ qua dấu cách hoặc dấu câu vừa kết thúc từ (không tính Return, Tab) rồi gõ phím dấu và kết quả D20 trên từ Lynk Key đã trả trùng chữ đang hiện (không phân biệt hoa thường). Khi đó Lynk Key giữ nguyên chữ ("Tôi hoc␣⌫j bài" → "Tôi học bài"). Hệ thống sửa thành chữ khác kết quả đó thì D20 tính trên chữ đang hiện.
  - Luật này không áp dụng khi từ Lynk Key đã trả kết thúc lúc còn hiện chữ của phím gõ đúp (D26) hoặc là từ D4 đã khôi phục, vì người gõ đã chọn chữ không dấu. Từ mà Backspace đã xoá chữ của phím gõ đúp thì tính như mọi từ.
  - Lynk Key chỉ nhớ đúng từ vừa trả và quên nó khi có click, mũi tên, phím tắt, đổi nguồn hay ⌫ thứ hai.
- **Từ D4 vừa khôi phục sau gõ đúp:** khi D4 bỏ mốc gõ đúp ở cuối từ (D4, ý "Mốc khôi phục"), Lynk Key nhớ chữ đang ghép ngay trước lúc khôi phục. Mỗi ⌫ lùi vào từ bỏ chữ cuối ở cả chữ trên màn hình lẫn chữ đã nhớ (D32). Khi chuỗi ⌫ dừng ngay sau khi xoá chữ do phím gõ đúp thêm vào, phím tiếp theo áp lên chữ đã nhớ thay cho chữ trên màn hình nếu kết quả còn là tiền tố hợp lệ theo D30 ("boorr␣⌫⌫r␣" → "bổ␣"); mốc khôi phục của từ khi đó là chữ đang hiện trên màn hình, như mọi từ đọc lại ("worry␣⌫⌫⌫ry␣" → "worry␣"). Chưa xoá tới chữ đó hay đã xoá quá chữ đó thì từ theo luật thường ("monsoom␣⌫⌫n␣" → "monsoon␣"). Chữ đã nhớ cũng không dùng khi ⌫ xoá luôn dấu của một phím trước đó, tức khi gõ phím gõ đúp hai lần lên chữ đã nhớ không cho lại chữ lúc phím đó vừa gõ ("oroo" ⌫ bỏ cả dấu hỏi của r). Lynk Key chỉ dùng chữ đã nhớ cho phím đầu tiên sau chuỗi ⌫, và cho phím ngay sau một ⌫ rút lại phím đó (ý "Gõ lại chữ vừa xoá"). Lynk Key quên nó khi có phím khác ⌫, click, mũi tên, phím tắt, đổi nguồn, khi ⌫ xoá hết từ (trừ ⌫ rút lại phím đầu) hay khi chữ đọc được khác chữ đã nhớ. Lần khôi phục giữa từ của D33 không nhớ chữ.
- **Gõ lại chữ vừa xoá:** ⌫ lùi vào một từ mà khi kết thúc D4 để nguyên như đã gõ (từ không phải âm tiết hợp lệ, kể cả từ dài hơn 7 chữ cái của D33), rồi gõ lại đúng chữ đầu tiên vừa xoá. Khi đó Lynk Key tính tiếp như gõ lại từ đầu các phím của chữ đang hiện cộng phím đó ("their␣⌫⌫⌫ir␣" → "their␣", "hopsg␣⌫⌫⌫s␣" → "hóp␣"). Ở phím đầu, chữ đã nhớ của ý trên thắng khi áp được ("boorr␣⌫⌫r␣" → "bổ␣"), và ngoại lệ (a) cũng thắng, nên chữ hoa gõ sau chữ thường vẫn bắt đầu từ mới ("xinChaof␣⌫⌫⌫⌫⌫⌫Chaof␣" → "xinChào␣"). Chữ đã nhớ chỉ thắng ở phím đó: phím kế tiếp gõ lại đúng chữ thứ hai vừa xoá thì từ trở về các phím đã gõ ("defender␣⌫⌫⌫er␣" → "defender␣"). Một ⌫ ngay sau phím đầu (phím áp lên chữ đã nhớ hay gõ lại chữ vừa xoá) là người gõ rút phím đó lại: phím ký tự kế tiếp, bất kể phím nào, đi như phím đầu sau chuỗi ⌫ trên từ đã khôi phục, và Return hay Tab kết thúc từ đã khôi phục như chuỗi ⌫ để lại, nên phím và ⌫ đó không đổi gì ("boorr␣⌫⌫r⌫r␣" → "bổ␣", "defender␣⌫⌫⌫e⌫er␣" → "defender␣", "defender␣⌫⌫⌫e⌫a␣" như "defender␣⌫⌫⌫a␣", "defender␣⌫⌫⌫e⌫⏎" → "defend⏎"), kể cả khi ⌫ đã xoá cả từ một ký tự ("are␣⌫⌫⌫r⌫re␣" → "are␣"). Lynk Key thay chữ trên màn hình mà không đọc lại. Ở ô chọn rồi gõ, Return hay Tab ở đó giữ chữ trên màn hình, vì D4 ý "Ô chọn rồi gõ" thắng. Mũi tên, click và phím tắt sau ⌫ đó giữ chữ ⌫ để lại trên màn hình, như sau mọi ⌫ (D32). Ngoài các trường hợp sau phím đầu đó, Lynk Key chỉ xét phím đầu tiên sau chuỗi ⌫ và không áp ý này khi chữ đọc được khác chữ đã nhớ. Lynk Key quên từ đó khi có phím khác ⌫, click, mũi tên, phím tắt, đổi nguồn hay khi ⌫ xoá hết từ (trừ ⌫ rút lại phím đầu).
- **Sau sự kiện reset của D4:** sự kiện reset của D4 (mũi tên, click, đổi nguồn, ⌘, ⌃, ⌥) chỉ xoá bộ đệm, không chặn D20, nên phím dấu kế tiếp có thể đặt dấu vào chữ ngay trước con trỏ ("tô|i" + s → "tối"). Ngoại lệ: ký tự Lynk Key giữ lại sau phím tắt ở client gửi bản sao không qua D20 (D11, ý "Bản sao phím bổ trợ"). Muốn không có hành vi này thì tắt công tắc D20.

**Hệ quả đã chấp nhận:** từ tiếng Anh mà ⌫⌫ rồi gõ lại chính chữ cuối, khi chữ đó là phím dấu, thì ra chữ Việt ("swiss␣⌫⌫s␣" → "sứi␣"), vì chuỗi phím trùng với cách sửa một lần lỡ gõ đúp, trừ khi phím giống tiếng Anh hơn hẳn ("express" giữ nguyên, D4). Ngược lại, chuỗi phím trùng với gõ lại từ vừa xoá thì ra các phím đã gõ, kể cả khi người gõ muốn chữ Việt: người muốn "để" gõ thừa "ddeeer", ⌫⌫⌫ rồi gõ lại đúng "er" thì được "ddeeer␣" (VNI tương tự: "d9e66n␣⌫⌫⌫6n␣" → "d9e66n␣"). Từ mới viết thường hoặc viết hoa như từ có sẵn, gõ dính sau từ tiếng Việt mà vài chữ đầu ghép lại vẫn hợp lệ, thì vẫn nối ("ba" + "nawm" → "bănm"). Theo ngoại lệ (b), từ tiếng Việt gõ dính sau từ nước ngoài cũng được chèn nguyên ("iPhone" + "mowis" → "iPhonemowis"). Với từ hệ thống vừa sửa, gõ lại phím dấu để xoá dấu hệ thống vừa thêm không đổi gì ở lần đầu; z hay ⌘Z vẫn xoá được.

**Vì sao:** đọc chữ đang hiện cho người gõ quay lại thêm dấu vào từ đã gõ mà không xung đột với D4. Cách nối và ba ngoại lệ chọn bằng mô phỏng engine trên 10.303 ca ngoài, trong đó luôn nối làm hỏng 34 ca.

**Xem thêm:** mô phỏng ở [`external-test-inputs/README.md`](internal/research/external-test-inputs/README.md) mục 3.4; cơ chế ở [`Architecture.md`](internal/Architecture.md) mục "Thêm dấu cho từ đã gõ".

### D21. Gõ tắt phụ âm

Gõ tắt phụ âm thuộc nhóm Nâng cao và mặc định tắt.

- Gõ tắt chỉ áp dụng khi kết thúc từ (ranh giới theo D4) và khi kết quả là âm tiết tiếng Việt hợp lệ; nếu không thì D4 khôi phục. OpenKey thì cho gõ tắt chạy trước và chặn luôn bước khôi phục.
- Từ trùng như "fix" → "phĩ" vẫn xảy ra vì người dùng đã chủ động bật tuỳ chọn. Test ghi rõ các ca này.
- Khi tuỳ chọn bật, trong lúc gõ, f, j (VNI thêm w) ở đầu từ và g, h, k ở cuối từ được coi là phụ âm tạm hợp lệ để phím dấu vẫn có tác dụng ("fanf" hiện "fàn", kết thúc từ ra "phàn").
- Lynk Key không làm Quick Telex (cc → ch, nn → ng…).

**Vì sao:** Quick Telex kích hoạt cả giữa từ nên phá từ tiếng Anh có phụ âm đôi ("connect" → "congect") và trùng mục đích với gõ tắt phụ âm.

**Xem thêm:** cách OpenKey làm ở [`OpenKeyNotes.md`](internal/research/OpenKeyNotes.md) (B9).

### D22. Gõ tắt loại trừ z, f, w, j

Gõ tắt phụ âm và "Cho phép phụ âm z, f, w, j" loại trừ nhau. Bật mục này thì mục kia tắt. Giao diện ghi rõ điều đó. Với Telex, w đầu từ luôn thành ư (D23 (w → qu chỉ ở VNI)), nên "cho phép w" không có tác dụng; giao diện ghi chú điều này khi người dùng đang dùng Telex.

**Vì sao:** hai tuỳ chọn cùng tác động lên f, j, w ở đầu từ.

### D23. w → qu chỉ ở VNI

Gõ tắt w → qu chỉ có ở VNI. Với Telex, w ở đầu từ luôn là ư ("wa" → "ưa").

**Vì sao:** trong OpenKey, quy tắc w → qu không bao giờ kích hoạt ở Telex.

### D24. Tên và định danh

- Tên hiển thị là "Lynk Key", viết hai chữ, không dịch. Tên đầy đủ dùng khi gọi đích danh app: logo, tên app, tên cửa sổ, "Thoát Lynk Key", "Kéo Lynk Key vào Applications", và ở chỗ macOS hiện đúng tên đó. Câu nào nói về app thì gọi gọn là "Lynk": "Bật Lynk", "Dịch với Lynk". Nguồn đầu vào là "Lynk – Tiếng Việt" và "Lynk – Tiếng Anh", trên macOS tiếng Anh là "Lynk – Vietnamese" và "Lynk – English" (D41). `scripts/check-l10n/check.sh` chặn "LynkKey" trong chuỗi giao diện.
- App phụ hiện là "Lynk" trong Cài đặt hệ thống, nơi người dùng cấp quyền cho nó.
- Tên kỹ thuật là `LynkKey` (target, kiểu, repo) và `lynkkey` (bundle ID, tên file tải về: `lynkkey-0.1.0-beta.1.dmg`).
- Bundle ID: app `com.waynedevvn.lynkkey`, bộ gõ `com.waynedevvn.lynkkey.inputmethod.LynkKey`, input mode thêm `.vi` và `.en`, App Group `<Team ID>.com.waynedevvn.lynkkey.shared`. Tiền tố theo tài khoản GitHub của người bảo trì, không theo tên miền.
- Mọi bản phải ký bằng một Team ID, vì App Group cần Team ID. Team mặc định nằm trong `Config/Signing.xcconfig`; người góp mã ký bằng team của mình.
- **Nguồn gốc:** Lynk Key tách ra từ bộ gõ Dấu của Codefast Labs (GPLv3) và giữ nguyên lịch sử commit, giấy phép và dòng bản quyền của dự án đó. Hai bộ gõ có định danh khác nhau nên cài cùng máy được, nhưng chỉ nên bật một.

**Vì sao:** bản ký ad-hoc bị macOS 27 từ chối App Group mà không báo gì, còn bản có Team ID, kể cả Personal Team miễn phí, dùng được App Group không cần hồ sơ cấp phép và không có hộp thoại. Bản phát triển khác Team với bản phát hành thì dùng App Group khác và hiện banner "Cài lại" khi bộ gõ đang cài là bản phát hành.

### D25. Nhận diện

- Biểu tượng là một phím trắng khoét chữ L với dấu sắc, trên nền chuyển từ xanh trời sang tím. Mọi bản dùng chung một biểu tượng.
- App dùng phông và màu của hệ thống (D9) khi người dùng chưa chọn phông nào. Bản Windows mang theo phông Inter (giấy phép OFL 1.1) để hai bản trông như nhau, vì giấy phép của Apple không cho phát lại phông của macOS; máy đã cài SF Pro thì app dùng SF Pro.
- **Người dùng đổi phông của cửa sổ Lynk Key** ở thẻ Nâng cao của cả hai bản (`LynkKeySettings.typeface`), trong các phông của máy có đủ chữ tiếng Việt. Phông đã chọn mà bị gỡ khỏi máy thì app trở về phông mặc định. Trên macOS, lựa chọn này không đổi biểu tượng, phím vẽ trong app, chữ đơn cách, nút, thẻ và nút phân đoạn, menu, hộp cảnh báo, bảng About và hình minh hoạ hộp thoại của macOS. Lynk Key không đổi phông của app khác.
- Biểu tượng cho các việc viết là bộ riêng (`LynkGlyph`), một nét đều với một điểm nhấn theo màu nhấn của macOS.
- **Dòng phiên bản cho biết loại bản** (D7): bản phát hành ghi số build ("Lynk Key 1.3.0 (6520)"), bản phát triển ghi commit ("Lynk Key 1.0.0 (a1b2c3d)"), bản Debug ghi thêm "Debug". Báo lỗi điền sẵn (D8) ghi cả hai. `scripts/dev/lynkkey-version.sh` in commit và cấu hình của từng bản đã cài.
- Bundle ID (D37) và tên không đổi theo loại bản, vì đổi tên nguồn giữa hai lần cài có thể vướng bộ đệm TIS.

**Vì sao:** người dùng bản tự dựng nhìn thấy biểu tượng này hằng ngày. Bằng chứng một bản là bản phát hành là chữ ký Developer ID đã notarize và SHA-256 của DMG, không phải biểu tượng.

**Xem thêm:** [`Brand.md`](internal/Brand.md).

### D26. Gõ đúp phím dấu

Sau khi gõ đúp phím dấu để giữ chữ gốc (chuẩn Telex, D4), các phím dấu tiếp theo trong cùng từ được chèn nguyên như chữ cái, tới khi kết thúc từ hoặc tới khi Backspace xoá chữ của phím gõ đúp ("carrs" → "cars").

- Gõ đúp phím biến đổi ("aaa" → "aa") và gõ đúp ở VNI ("a11" → "a1") theo cùng luật.
- **Backspace:** khi chữ của phím gõ đúp còn trên màn hình, khoá giữ nguyên. Khi Backspace xoá chữ đó, khoá mở và phím sau lại đặt dấu và biến đổi như thường ("carr" ⌫ r → "cả"); chính lần Backspace đó cho kết quả như khi còn khoá.
- Khoá không sang từ sau.
- "ooo" là ngoại lệ: "ooo" → "oo" nhưng **không** khoá phím dấu sau đó, để gõ được "xoòng" ("xooongf" → "xoòng").
- "ww" trên "ưa" cũng bỏ móc như mọi nguyên âm khác ("huaww" → "huaw").
- Chữ ư từ một phím w đứng riêng (D23) là một ngoại lệ khác. Khi sau chữ ư đó đã có nguyên âm khác, phím w sau không bỏ móc của nó mà là chữ cái. Khi kết thúc từ thì D4 khôi phục ("Warwick" giữ nguyên). "ww" → "w" vẫn theo D26.

**Hệ quả đã chấp nhận:**

- Từ tiếng Anh có chữ cái lặp trùng phím dấu thanh mất một chữ nếu gõ bình thường ("password" → "pasword", "coffee" → "cofee"). Muốn giữ thì gõ chữ đó 3 lần ("passsword", "cofffee").
- Từ tiếng Anh có chữ cái lặp trùng phím dấu thanh hoặc phím biến đổi mà chữ sau lần gõ đúp không còn dấu thì vẫn mất một chữ ("versus" → "veus"). Chữ còn dấu thì D4 khôi phục từ mốc trước lần gõ đúp ("worry" và "express" giữ nguyên).
- Backspace lùi qua chữ của phím gõ đúp rồi gõ lại thì từ thành chữ Việt ("tesst" ⌫⌫ "st" → "tét"); muốn giữ chữ gốc thì gõ đúp lại.
- "carr" ⌫ r ⌫ r ra "cr", vì Backspace trên "cả" bỏ cả chữ "ả" (D32).

**Vì sao:** khôi phục theo phím gốc thay vì chữ hiển thị làm các từ vừa là tiếng Anh vừa là âm tiết hợp lệ (test, best) không còn cách nào gõ ở chế độ Tiếng Việt. Backspace mở khoá vì chữ của phím gõ đúp là dấu hiệu người gõ chọn chữ gốc; xoá chữ đó thì "tiếng Việt thắng" của D4 áp dụng lại.

**Xem thêm:** ca thử của bộ gõ khác ở [`external-test-inputs/README.md`](internal/research/external-test-inputs/README.md) mục 1; mô phỏng sửa chữ ở [`EditingTypedText.md`](internal/research/EditingTypedText.md) mục 4.

### D27. Không có phím gõ nhanh ơ, ư

Telex của Lynk Key không có phím gõ nhanh `[` → ơ, `]` → ư. `[` và `]` luôn là dấu câu và kết thúc từ.

### D28. Đặt dấu tự do

Đặt dấu tự do mặc định bật (D15 (Cài đặt mặc định)).

- **Khi bật:** phím dấu thanh gõ ở đâu sau nguyên âm đầu cũng được, kể cả sau phụ âm cuối. Dấu thanh tự vào đúng nguyên âm và tự dời khi gõ thêm nguyên âm ("hof" + a → "hoà").
  - Phím d sau nguyên âm vẫn biến d đầu từ thành đ ("did" → "đi"); từ trùng thì tiếng Việt thắng theo D4.
  - Phím biến đổi (aa, ee, oo, w, dd; VNI 6, 7, 8, 9) và phím dấu thanh tác dụng lên nguyên âm hay phụ âm phù hợp trong từ, không cần đứng sát ("tuongw" → "tương").
- **Khi tắt:** phím dấu thanh chỉ có tác dụng khi gõ ngay sau nguyên âm, nhưng dấu đã đặt vẫn tự dời khi gõ thêm nguyên âm. Phím biến đổi nguyên âm (w, aa, ee, oo; VNI 6, 7, 8) vẫn tác dụng từ xa. d chỉ thành đ khi hai d liền nhau ("did" giữ "did").
- **Phím biến đổi khác loại:** gõ phím biến đổi lên nguyên âm đã có dấu phụ khác thì đổi sang dấu mới, kể cả trên cụm hai nguyên âm ("aaw" → "ă").

### D29. Telex đơn giản

Telex đơn giản là Telex, trừ một điểm: w chỉ biến đổi khi trong từ có a, o, u để nhận dấu trăng hoặc móc, không cần đứng sát (D28 (Đặt dấu tự do)). Không có các nguyên âm đó thì w là chữ w, nên "web", "www" gõ thoải mái. Như Telex, Telex đơn giản không có `[ ]` (D27 (Không có phím gõ nhanh ơ, ư)) và không có gõ tắt w → qu (D23).

**Xem thêm:** Simple Telex 1 của OpenKey ở [`OpenKeyNotes.md`](internal/research/OpenKeyNotes.md) mục 2.5.

### D30. Kiểm tra chính tả

Kiểm tra chính tả luôn chạy trong engine và không có công tắc riêng. Khi từ đã sai chính tả, engine ngừng biến đổi các phím tiếp theo.

- Trong lúc gõ, engine chỉ xét từ có còn là **tiền tố** của một âm tiết hợp lệ hay không ("hocj" → "học"). Quy tắc đầy đủ của D31 chỉ áp khi kết thúc từ.
- Sau Backspace (D32), trạng thái sai chính tả tính lại từ chữ còn hiển thị.
- Công tắc "Tự khôi phục từ không phải tiếng Việt" chỉ điều khiển việc khôi phục, cả khi kết thúc từ lẫn giữa từ khi từ quá dài (D33).
- **Dấu thanh trên vần tắc:** "tiền tố hợp lệ" chỉ xét chữ cái, còn dấu thanh chỉ được kiểm theo D31 khi kết thúc từ. Vì vậy huyền, hỏi, ngã trên vần có âm cuối p, t, c, ch vẫn được nhận giữa từ ("hoc" + f hiện "hòc"). Khi kết thúc từ, D4 khôi phục từ đó.

**Hệ quả đã chấp nhận:** giữa từ tiếng Anh có thể nháy chữ có dấu ("mẻt…"). Khi tắt tự khôi phục, chữ sai chính tả ở lại.

**Vì sao:** nhận dấu thanh trên vần tắc giữa từ để người gõ vẫn sửa được dấu bằng phím dấu thanh khác ("hocfj" → "học") và vẫn đặt dấu tự do được (D28).

### D31. Âm tiết tiếng Việt hợp lệ

Định nghĩa này dùng cho D4, D20, D21 (Gõ tắt phụ âm) và D30, theo chính tả chuẩn.

- Phụ âm đầu thuộc danh sách chuẩn, có thêm "p" (pin, pa-tê) và "dz" (xì dzách, dzô, dzui); không có từ tiếng Anh thông thường nào bắt đầu bằng "dz".
- c, k, q, g, gh, ng, ngh phân bố theo chính tả. gh và ngh chỉ đứng trước i, e, ê. c, g, ng không đứng trước i, e, ê, y. k đứng trước i, e, ê, y. Theo luật nới cho địa danh thì k đứng trước mọi nguyên âm. c không đứng trước oa, oă, oe, uy, uê, uâ, vì chính tả viết qu. q luôn đi với u.
- iê không đứng đầu âm tiết mà viết là yê (yên). yê sau phụ âm chỉ có trong uyê (khuyên).
- Vần phải thuộc bảng vần hợp lệ do Lynk Key tự lập theo chính tả, không chép bảng của OpenKey. Bảng vần có "oao" (ngoao) và "uêu" (nguều).
- Vần kết thúc bằng p, t, c, ch chỉ mang sắc hoặc nặng, nên không có dấu thanh là không hợp lệ ("bak" với gõ tắt phụ âm vẫn giữ "bak"). Từ không hợp lệ mà gõ dấu cố ý thì theo D4, ý "Chữ đọc được".
- ă, â không đứng cuối âm tiết ("traw" khôi phục thành "traw").
- **Chữ cái đứng một mình:** từ chỉ gồm đúng một chữ ă hoặc â (có hoặc không có dấu thanh) hoặc một chữ đ được giữ khi kết thúc từ, hoa hay thường như nhau (`DD/c` → "Đ/c"). Muốn giữ chữ gốc thì gõ đúp phím (D26: `aaa` → "aa"). Từ dài hơn một chữ không đổi. Với D20, chữ "a" hoặc "d" có sẵn sát con trỏ rồi gõ `a`, `w` hoặc `d` cũng là từ một chữ, nên ra "â", "ă", "đ".
- **Chữ viết tắt có d gõ sau:** phím d gõ sau "dc", "dk", "dh" cũng cho "đc", "đk", "đh" (`dcd` → "đc"), theo D28. d gõ sau v, t thì không nhận vì "DVD", "DTD" là từ. Hai chữ d gõ liền theo D4, ý "Chữ viết tắt bắt đầu bằng dd".
- Phím dấu gõ ngay sau "qu" được nhận như sau "gi" ("qusa" → "quá"). "qui" vẫn không hợp lệ, vì chính tả chuẩn chỉ có "quy".
- b, m, p, v đi với âm đệm o, u là hợp lệ (buýt, voan), nên "more" → "moẻ" theo D4.
- **Nới cho địa danh:** k được đứng trước mọi nguyên âm (Kon Tum), "kr" được làm phụ âm đầu (Krông Pắc) và k được làm âm cuối **chỉ sau ă**, với cùng ràng buộc dấu như c (Đắk Lắk). Lynk Key không dùng danh sách ngoại lệ, cùng tinh thần với D4.
  - Vần "ăk" chỉ được nhận khi ă đã có trước k ("Lawks" → "Lắk"). Phím biến đổi gõ sau k ("lakws") không biến đổi.

**Hệ quả đã chấp nhận:** "AA", "DD", "aw", "dd" gõ hai phím ra "Â", "Đ", "ă", "đ"; muốn chữ gốc thì gõ đúp. Với luật nới cho địa danh, vài từ tiếng Anh đổi ("hawks" → "hắk").

**Vì sao:** người dạy tiếng Việt gõ từng mặt chữ ("a, ă, â… d, đ") và chữ viết tắt "Đ/c" bắt đầu bằng một chữ đ đứng riêng. k làm âm cuối chỉ sau ă vì cho k cuối ở mọi vần làm hỏng 19 từ tiếng Anh (ask → ák).

**Xem thêm:** ba điểm "qu", âm đệm sau b, m, p, v và hai vần "oao", "uêu" lấy từ ca thử ở [`external-test-inputs/README.md`](internal/research/external-test-inputs/README.md) mục 2.2.

### D32. Backspace

Backspace bỏ chữ cuối đang hiển thị cùng mọi dấu trên chữ đó. Dấu thanh nằm ở chữ khác thì giữ nguyên chỗ ("hoà" ⌫ → "ho", "toán" ⌫ → "toá").

- Từ lúc đó, mốc khôi phục của từ là chữ đang hiển thị; Lynk Key không giữ chuỗi phím gốc cũ. Ngoại lệ là chữ đã nhớ của từ D4 vừa khôi phục sau gõ đúp, và từ D4 để nguyên như đã gõ khi ⌫ lùi vào rồi gõ lại chữ vừa xoá (D20, ý "Gõ lại chữ vừa xoá").
- Ở chế độ thay tại chỗ, ⌫ luôn đi thẳng tới app và Lynk Key không thay chữ khi ⌫.

**Hệ quả đã chấp nhận:** ở kiểu đặt dấu cũ, dấu thanh của phần còn lại có thể đứng ở chỗ của kiểu mới cho tới khi từ đổi tiếp ("hoàn" ⌫ → "hoà", không phải "hòa").

**Vì sao:** người gõ không phân biệt được từ đang gõ với từ đã nằm trong app (D13 (Gạch chân là đường lui cuối cùng)). ⌫ trên từ đã nằm trong app do app tự xoá chữ cuối cùng dấu trên chữ đó, nên ⌫ trong từ đang gõ làm đúng như vậy. Lynk Key chỉ có một bộ đệm là chữ đang hiển thị, nên hai bộ đệm không lệch nhau như ở OpenKey.

**Xem thêm:** bốn cách xử lý ⌫ so trên mọi âm tiết ở [`BackspacePolicy.md`](internal/research/BackspacePolicy.md).

### D33. Độ dài từ

Từ dài hơn âm tiết dài nhất (7 chữ cái, như "nghiêng") được khôi phục ngay về chuỗi phím đã gõ nếu đã biến đổi, không chờ kết thúc từ, trừ chữ kéo dài và từ gõ nhầm có phím giống tiếng Việt (D4 (Từ nước ngoài)). Lynk Key chèn nguyên mọi phím còn lại tới hết từ.

- Khi công tắc "Tự khôi phục từ không phải tiếng Việt" tắt, engine chỉ ngừng biến đổi mà không khôi phục (D30).
- Xoá hết từ bằng Backspace thì trạng thái chèn nguyên chấm dứt.

**Vì sao:** nhờ vậy bộ đệm có dung lượng cố định, không cấp phát thêm và không mất chữ.

### D34. Chữ hoa với phím biến đổi

Phím biến đổi và phím dấu thanh không đổi kiểu hoa của chữ. Chữ viết hoa hay thường theo chữ cái gõ đầu tiên ("dD" → "đ", "Dd" → "Đ").

### D35. "uơ" và "ươ"

Móc trên cặp u-o (Telex "uow"/"uwo", VNI "uo7") cho "uơ" khi cặp đứng cuối từ ("thuở") và tự thành "ươ" khi gõ thêm chữ sau ("nguwowif" → "người").

- **Thứ tự u + móc + o:** Telex "uwo" và VNI "u7o" theo cùng luật ("thuwor" → "thuở").
- Phím móc gõ thêm trên cặp đó là móc của chữ còn lại, liền sau hay sau chữ khác ("nguwowif", "nguwoiwf" → "người"), chứ không bỏ móc theo D26. Phím móc thứ ba thì bỏ móc.

**Hệ quả đã chấp nhận:** "thuwowr␣" giữa từ thành "thưở", không phải vần hợp lệ, và chữ đó ở lại khi kết thúc từ vì phím giống tiếng Việt (D4).

### D36. VNI: chữ số thành dấu

Với VNI, chữ số sau âm tiết hợp lệ thành dấu ("lan2" → "làn"), cùng luật tiếng Việt thắng (D4).

- Muốn giữ chữ số thì gõ đúp ("U223" → "U23", D26).
- Lynk Key chèn nguyên chữ số gõ khi bộ đệm rỗng ("2024"), trừ khi trước con trỏ là âm tiết hợp lệ mà D20 đọc lại: khi đó chữ số thành dấu như khi vừa gõ từ đó.
- Bảng gõ VNI và phần hỏi đáp của website ghi rõ luật này.

### D37. Cài bộ gõ

- **App chủ không chạy sandbox.** Bộ gõ vẫn chạy sandbox và không có quyền mạng (N2 (Bộ gõ không có quyền mạng)). App Group giữ nguyên.
- **Không đổi giữa các bản:** bundle ID, ID mode `….LynkKey.vi`, tên kết nối, tên file, tên tiến trình bộ gõ và ngôn ngữ của nguồn. Tên hiển thị và biểu tượng nguồn cũng nên giữ nguyên.
- **Bật lần đầu:** khi người dùng bấm "Bật Lynk", app chép bộ gõ, rồi ngay trước khi đăng ký xoá bộ đệm danh sách nguồn đầu vào của System Settings và của từng app (thư mục không có quyền thì bỏ qua và ghi nhật ký). App thoát System Settings nếu đang chạy, rồi xin macOS bật mục cha; macOS mở System Settings và hỏi "Allow “Lynk Key” to enable “…”?". Trên macOS 27.2, ở tài khoản đã từng cài Lynk Key, các bước này cho bật mà không cần đăng xuất.
- App chỉ tính là đã bật khi `com.apple.inputsources` › `AppleEnabledThirdPartyInputSources` có mục của Lynk Key, không tin cờ enabled của TIS. Sau khi bật, app quét lại một lượt; bộ đệm nào vẫn không có Lynk Key vì dựng lại giữa lúc xoá và lúc đăng ký thì app xoá rồi đăng ký lại một lần.
- Gỡ cài đặt chỉ xoá bộ đệm của System Settings (D16). Bộ đệm riêng của từng app vẫn nhớ bộ gõ đã gỡ; hậu quả chưa đo.
- **Đường lui:** hành vi bộ đệm không có tài liệu Apple và có thể khác ở bản macOS sau. Đọc lại không thấy mục của Lynk Key thì app hướng dẫn tự thêm bằng "+"; "+" không có Lynk Key thì người dùng đăng xuất một lần (Apple DTS).
- **Một app vẫn không chọn được Lynk Key** khi bộ đệm riêng của nó không xoá được (thư mục hệ thống bảo vệ). Lynk Key hướng dẫn đăng xuất rồi đăng nhập lại một lần ở màn "Đã bật" của onboarding, cửa sổ Báo lỗi và phần Hỏi đáp của trang tải về.
- Homebrew cask chỉ khai `app`.
- **Bản chủ:** LynkKey.app nằm trực tiếp trong `/Applications`, tìm theo bundle ID chứ không theo tên file và không tính liên kết tượng trưng, là bản chủ của bộ gõ đã cài. `/Applications` không có thì bản nằm trực tiếp trong `~/Applications` là bản chủ. Một bản đang chạy là bản chủ khi mã băm chữ ký (cdhash) của nó trùng bản đó, bất kể chạy từ đường dẫn nào; thư mục có hơn một bản thì trùng bản nào cũng được. Khi đó mở bản nào thì bộ gõ theo bản đó. App không thêm màn yêu cầu xoá bớt.
- **Chỉ bản chủ cài và thay bộ gõ:** bản không phải bản chủ (ảnh đĩa, Downloads, thư mục build) không chép, không thay, không cài lại và không kiểm chữ ký bộ gõ đã cài. Khi bộ gõ chưa cài, bản đó hướng dẫn chuyển Lynk Key vào thư mục Applications rồi mở lại. Cài đặt, bật lại và gỡ cài đặt vẫn dùng được.
- **Bộ gõ đã cài là bản nhúng của bản chủ:** mỗi lần mở, bản chủ so mã băm chữ ký của bộ gõ đã cài với bản nhúng ở mọi kiến trúc, khác thì thay bằng bản nhúng mà không đổi trạng thái bật hay chọn. Bản chủ không so số phiên bản. Bộ gõ chưa cài thì bản chủ không làm gì, vì lần cài đầu do người dùng bấm.
- **Thay bộ gõ đã cài** (cài lại, nâng cấp, lùi bản):
  - App chép bản nhúng vào một thư mục tạm ẩn trong thư mục đích, gỡ cờ quarantine, kiểm chữ ký bản tạm, rồi đổi chỗ cả khối trong một bước, không ghi đè từng file lên bundle đang chạy.
  - App dừng bộ gõ cũ bằng một thông báo Darwin. Bộ gõ chốt từ đang gõ rồi tự thoát và chỉ thoát khi bundle trên đĩa không còn là bản nó đã chạy. Quá hạn mà bộ gõ còn chạy thì app chủ dừng đúng tiến trình bộ gõ của Lynk Key.
  - Khi bộ gõ cũ đang chạy lúc thay, app chủ chạy bản mới ngay sau khi bản cũ thoát, không mở cửa sổ và không đi qua đường người dùng tự mở bộ gõ. Nếu chờ macOS chạy bản mới ở phím kế tiếp thì các phím gõ trong khoảng một giây mà bản mới cần để khởi động đi thẳng vào app ở dạng thô. Khi không có tiến trình bộ gõ nào đang chạy, app không chạy bản mới; macOS chạy nó khi một app cần.
  - App không dừng tiến trình hệ thống nào (`imklaunchagent`, `TextInputMenuAgent`…), đăng ký lại bộ gõ và không đổi trạng thái bật hay chọn.
  - Lần thay diễn ra khi bản chủ vừa mở, lúc người dùng không gõ ở app khác (D7).
- **Kiểm chữ ký:** mỗi lần mở app và mỗi lần app lên trước, app kiểm bộ gõ đã cài theo một yêu cầu mã (code requirement): chữ ký hợp lệ ở mọi kiến trúc, chứng chỉ do Apple cấp, chứng chỉ lá thuộc Team ID của app chủ và định danh là bundle ID của bộ gõ. App chủ không có Team ID thì không bản nào đạt. Không đạt thì app hiện banner "Cài lại". Bản tạm lúc cài và thay cũng kiểm theo yêu cầu đó.
  - Mục "Cài đặt Lynk Key…" của bộ gõ kiểm app chủ trước khi mở, theo bundle ID app chủ và cùng Team ID với bộ gõ. Bản nào đọc được mà không đạt thì không được mở.
  - **Giới hạn:** kiểm chữ ký chỉ phát hiện, không chặn. Mọi tiến trình của người dùng ghi được `~/Library/Input Methods`. Bản thay thế giữ trạng thái đã bật nên macOS không hỏi lại. Bản đó nhận phím tới lúc người dùng mở app chủ. macOS có chặn bundle bị thay hay vẫn đưa phím cho nó thì chưa đo. Cách chặn là cài vào thư mục chỉ quản trị viên ghi được. Lynk Key chỉ cài cho từng tài khoản (`~/Library/Input Methods`) nên chấp nhận giới hạn này; cài cho cả máy để sau, khi có người dùng cần.
- **Chữ ký sai thì không tự thay:** khi bộ gõ đã cài có chữ ký sai hoặc khác Team ID, app không tự thay, kể cả khi nó khác bản nhúng; banner "Cài lại" hiện ra và người dùng bấm. Trong onboarding (D14 (Onboarding)), bước 2 hiện màn lỗi cài với nút "Cài lại" thay cho "Bật Lynk", cài lại xong mới bật. Bản chủ không bật một bộ gõ có chữ ký sai.

**Hệ quả đã chấp nhận:**

- Bản đổi biểu tượng thì macOS còn hiện biểu tượng cũ tới khi đăng xuất, vì Lynk Key không dừng tiến trình hệ thống giữ ảnh đó. Tên nguồn chưa đo, nên mọi bản giữ cùng tên (D25).
- Trong lúc một app giữ Secure Input (ô mật khẩu đang được chọn), người dùng không chọn lại được Lynk Key, vì macOS chỉ cho chọn bộ gõ bên thứ ba nằm ở `/Library/Input Methods` do root sở hữu. Lynk Key đang được chọn sẵn vẫn gõ được. Cài cho cả máy thì tránh được, nhưng cần quyền quản trị mỗi lần cài, cập nhật và gỡ, mà tài khoản thường (như máy công ty) không có.

**Vì sao:** app chủ phải chép bộ gõ, nâng cấp tại chỗ và dừng bộ gõ cũ, mà app có sandbox thì không gỡ được cờ quarantine và không dừng được app khác. Bộ đệm danh sách nguồn không tự làm mới khi có nguồn mới, nên app xoá nó để bật không cần đăng xuất; bản chủ giữ bộ gõ khớp bản app đã cài, kể cả khi lùi bản.

**Xem thêm:** [`InputMethodInstall.md`](internal/research/InputMethodInstall.md) (mục 6 nâng cấp; mục 1 và 3 số đo khi bật); cách mã làm ở [`Architecture.md`](internal/Architecture.md) mục "Cài, bật, thay, gỡ bộ gõ".

### D38. Chữ trên giao diện

- Chữ của Lynk Key theo ngôn ngữ giao diện của Lynk Key (D41).
- Mọi tên giao diện của macOS (System Settings, Keyboard, Input Sources, Allow, tên bàn phím…) hiện **đúng như macOS của người dùng đang hiện**, theo ngôn ngữ của macOS chứ không theo ngôn ngữ của app. Lynk Key lấy chữ từ chuỗi của hệ thống và không tự dịch.
- Tên "Thùng rác" (Trash) trong thông báo gỡ cài đặt cũng đọc từ chuỗi của macOS; không đọc được thì dùng tên tiếng Anh.
- Khi nói về khái niệm chung, câu tiếng Việt dùng thuật ngữ Apple tiếng Việt ("nguồn đầu vào", không phải "nguồn nhập liệu"), câu tiếng Anh dùng thuật ngữ Apple tiếng Anh ("input source").
- D38 áp cho chữ người dùng thấy. Tài liệu nội bộ có thể còn "nguồn nhập liệu".

**Vì sao:** hướng dẫn chỉ đúng khi tên khớp với thứ người dùng thấy.

### D39. Ủng hộ dự án

- Lynk Key nhận ủng hộ tự nguyện qua GitHub Sponsors và qua chuyển khoản trong nước bằng mã VietQR cho người không có thẻ thanh toán quốc tế. Lynk Key vẫn hoàn toàn miễn phí (D6): không có bản trả phí, không khoá tính năng, không quảng cáo.
- **Tiền ủng hộ đến tay người làm Lynk Key,** với tư cách cá nhân, như lời cảm ơn cho công sức. Một phần dùng cho chi phí của Lynk Key, trước hết là tài khoản Apple Developer Program (99 USD/năm) để ký Developer ID và notarize (D6). Trang web và app nói đúng điều này, không nói như thể tiền đến một nhóm hay tổ chức. Tài khoản Sponsors của `codefastlabs` và tài khoản ngân hàng nhận chuyển khoản là của người làm Lynk Key, người cũng lo phần thuế và pháp lý.
- **Mục tiêu tài khoản Apple:** mục Góp sức ghi mục tiêu này cùng trạng thái "đang gây quỹ" hay "đã đăng ký ngày …", không ghi số tiền. Trạng thái không nói tiền đăng ký đến từ đâu. Khoản đã chi từ tiền ủng hộ ghi ở phần "đã chi" như mọi khoản khác.
- **Người ủng hộ tự chọn số tiền.** Mã VietQR mang sẵn số tiền và nội dung người ủng hộ chọn, sinh ngay trên trình duyệt, không gọi dịch vụ ngoài (D45 (Trang web)). Không có số tiền nào được chọn sẵn.
- Chân trang tải về có liên kết "Ủng hộ dự án". Trang Cập nhật & hỗ trợ của app có hàng "Ủng hộ dự án" với nút "Ủng hộ…" mở mục Góp sức của trang web.
- **Ghi nhận người ủng hộ.** Lynk Key ghi công người ủng hộ ở bốn chỗ:
  - Trang Cập nhật & hỗ trợ của app có mục "Người ủng hộ". Danh sách đi kèm bản phát hành như danh sách tương thích (D7); app không tải danh sách qua mạng.
  - Mục Góp sức của trang web có phần Cảm ơn hiện cùng danh sách đó.
  - Ghi chú phát hành của mỗi bản nêu những người ủng hộ trong khoảng thời gian làm ra bản đó.
  - Mục Góp sức ghi tiền ủng hộ đã dùng vào việc gì, chỉ ghi khoản đã chi thật (N5).
- Danh sách tên nằm ở một file trong repo. App, trang web và ghi chú phát hành cùng lấy tên từ file đó.
- Lynk Key chỉ nêu tên khi người ủng hộ đồng ý. Ủng hộ qua GitHub Sponsors ở chế độ công khai tính là đồng ý. Người chuyển khoản VietQR muốn được nêu tên thì ghi tên vào nội dung chuyển khoản; Lynk Key không bao giờ nêu tên chủ tài khoản ngân hàng.
- Lynk Key không hiện số tiền, không xếp hạng người ủng hộ và không có huy hiệu hay đặc quyền nào trong app.

**Vì sao:** Lynk Key không có tài khoản người dùng và không gửi dữ liệu đi (D8, N2), nên ghi nhận là ghi công công khai có sự đồng ý, không phải đặc quyền xác minh qua mạng. Số tiền và xếp hạng lộ thông tin riêng và tạo áp lực.

### D40. Chữ dựng sẵn và phím z

- Chữ tiếng Việt dựng sẵn đến như một phím (từ bàn phím khác hay khi dán từng chữ) được coi là một chữ cái của từ đang gõ ("chuýên" → "chuyến").
- Ký tự không thuộc bảng chữ (ß…) kết thúc từ.
- Trong Telex, phím z gõ khi từ chưa có dấu thanh là chữ z, không bỏ mũ hay móc ("kongoz" → "kongoz").

**Xem thêm:** ca thử ở [`external-test-inputs/README.md`](internal/research/external-test-inputs/README.md) mục 1.

### D41. Ngôn ngữ giao diện

App chủ và bộ gõ có tiếng Việt và tiếng Anh.

- **Chọn ngôn ngữ:** Lynk Key lấy ngôn ngữ đầu tiên có bản dịch trong danh sách ngôn ngữ ưu tiên của macOS, không có thì dùng tiếng Anh. Ngôn ngữ khác chỉ được thêm khi có người nói thạo duyệt bản dịch (N5).
- **String Catalog:** ngôn ngữ gốc là tiếng Anh (`developmentLanguage: en`) và khoá là câu tiếng Anh. Tiếng Việt là bản dịch và phải đủ mọi chuỗi; thiếu chuỗi nào thì người dùng Việt thấy tiếng Anh ở chuỗi đó.
- **Tên nguồn đầu vào:** "Lynk – Tiếng Việt" trên macOS tiếng Việt và "Lynk – Vietnamese" trên macOS tiếng Anh. macOS chọn tên theo ngôn ngữ hệ thống, Lynk Key không đổi được. ID input mode không đổi (D24, D37). Câu chữ của Lynk Key nhắc tên nguồn thì dùng đúng tên macOS đang hiện, như ở D38 (Chữ trên giao diện).
- **Nội dung song ngữ:** chỗ nào đặt hai thứ tiếng cạnh nhau, như ghi chú phát hành, hộp thoại cập nhật hay mẫu issue, thì tiếng Việt đứng trước.
- **Đặt ngôn ngữ riêng cho Lynk Key:** người dùng dùng mục ngôn ngữ riêng từng ứng dụng của macOS (System Settings › General › Language & Region › Applications). Lynk Key không làm ô chọn riêng. Cài đặt không có hàng "Ngôn ngữ" (N1). Menu bộ gõ theo ngôn ngữ hệ thống (câu hỏi mở "Bộ gõ trong mục ngôn ngữ riêng từng ứng dụng").

**Vì sao:** Lynk Key có hai nhóm người dùng, người Việt và người nước ngoài học tiếng Việt. Người Việt là nhóm chính, nên nội dung song ngữ đặt tiếng Việt trước. Khoá là câu tiếng Anh vì macOS tự lùi về ngôn ngữ gốc. Mục ngôn ngữ của macOS đã làm việc của một ô chọn riêng (N1).

### D42. Ngưỡng hiệu năng

Trước mỗi bản phát hành, chạy `scripts/selftest/load/heavy.sh` với bộ gõ bản Debug, 20 phím mỗi giây, ở Safari, Chrome, VS Code, lúc rảnh và dưới tải.

- Chữ gõ ra phải khớp đáp án ở mọi ô.
- Với phím có thay chữ, thời gian xử lý phía bộ gõ có p50 không quá 3 ms và p99 không quá 20 ms ở từng ô. Mỗi ô có khoảng 40 phím thay chữ, nên p99 của một ô là phím chậm nhất của ô đó.
- Đối chứng là Telex của Apple: chữ nó gõ ra dưới tải phải giống chữ của chính nó lúc rảnh, khác thì lần chạy đó không hợp lệ.
- Bộ nhớ của tiến trình bộ gõ (RSS, đo trước và sau mỗi nhóm) không quá 96 MB.
- Vượt ngưỡng thì không phát hành cho tới khi rõ nguyên nhân.

**Vì sao:** ngưỡng cao hơn mức cao nhất đã đo khoảng 1,4–1,6 lần, để một lần chạy xấu không gây báo động giả. Mức cao nhất đó là p50 1,92 ms, p99 14,2 ms và bộ nhớ 64 MB, đo bằng bản Debug trên máy M1 Pro ngày 10 và 12/11/2026. Đo trên bản Debug vì bản Release không ghi gì theo từng phím (D8). Lời gọi chẩn đoán của bản Debug nằm ngoài thời gian đo; chênh lệch giữa Debug và Release chưa đo.

### D43. Ô bỏ qua vùng thay chữ

Có ô nhận chữ của `insertText(_:replacementRange:)` nhưng bỏ qua vùng thay, nên chữ mới thêm vào sau thay vì thay chữ cũ. Các ô đã đo là Ghostty, terminal dựng bằng xterm.js (terminal tích hợp của VS Code) và terminal Reworked của WebStorm. Cursor và terminal trong app Claude cùng cơ chế nhưng chưa đo. Ô lệnh của Warp báo con trỏ ở `{0,0}`, nên Lynk Key không thay mà để phím đi nguyên; Warp có bỏ qua vùng thay hay không thì chưa đo. Ở các ô này, trừ hai terminal dưới đây, Lynk Key thay tại chỗ như mọi ô nên chữ ra sai; cách gõ đúng là gạch chân, do người dùng tự bật theo app (D13).

- **Rex và Ghostty gõ bằng ký tự xoá** (`TerminalComposer`): Lynk Key nhận hai app theo bundle ID và gửi phím vừa gõ, đủ số ký tự xoá (U+007F) rồi chữ mới trong một `insertText` tại con trỏ, như "o⌫⌫ô". Chữ gửi không bao giờ bắt đầu bằng ký tự điều khiển, vì Ghostty bỏ chữ như vậy trong lúc xử lý phím. Return và Tab đi cùng phần khôi phục của từ trước nó, để shell đọc đúng lệnh. Cách này không cần quyền Trợ năng. Người dùng chọn gạch chân cho app đó thì gạch chân thắng (D5).
  - Rex: người dùng gõ tay đúng trong Claude Code (22/12/2026, Rex 1.0.1, macOS 26.5). Ghostty chưa đo với cách gửi này.
  - Chương trình nhận ký tự xoá như phím thường (vim ở chế độ lệnh, less) sẽ hiểu sai. Terminal không cho đọc chữ, nên D20 chạy trên dòng Lynk Key nhớ từ lần Return, phím tắt hay phím di chuyển gần nhất: ⌫ lùi vào từ trước thì gõ tiếp từ đó ("gi␣⌫f" ra "gì"). Từ gõ trước lần nhớ đó thì không thêm dấu được.

- **Warp mang nhãn "Đề xuất"** (D13); Ghostty còn giữ nhãn tới khi đo xong cách gửi ký tự xoá. Ở Warp, ô lệnh là ô gõ chính và thay tại chỗ ở đó không đổi được chữ; các ô khác của Warp chưa đo.
- **Bấm chuột và phím tắt menu trong terminal** không tới bộ gõ, nên sau đó dòng Lynk Key nhớ có thể là dòng của khung khác hay của chữ đã đổi, và chữ mới ra thô cho tới dấu cách. Lynk Key so số lần bấm phím và bấm chuột mà macOS đếm với số phím nó nhận (`UnseenInput`); có lần nào đi qua mà nó không thấy thì nó quên từ và dòng đang nhớ. macOS chỉ cho biết bao nhiêu lần và lúc nào, không cho biết phím nào. Số phím chỉ so sau một lần ngừng gõ 0,4 giây, vì khi gõ dồn bộ đếm cập nhật theo cụm ([`UnseenEdits.md`](internal/research/UnseenEdits.md)).
- **App mà terminal chỉ là một ô** (VS Code, Cursor, app Claude, WebStorm) không được gắn nhãn vì terminal, vì bật gạch chân cho cả app thì mọi ô mất D20 chỉ để chữa một ô.

**Hệ quả đã chấp nhận:** không bật gạch chân thì chữ trong các ô này sai từ đầu tới cuối. Ở Ghostty và Warp có gạch chân, Return nhấn ngay sau từ đang gạch chân bị nuốt; đây là lỗi của hai app đó và Telex của Apple cũng bị. Gạch chân không có D20 (D13).

**Vì sao:** gạch chân đo ra đúng ở cả hai loại ô, còn cách sửa tại chỗ đã thử tốn khoảng 2 600 dòng mã và test mà vẫn không đạt. Mỗi nhánh riêng trong đường xử lý phím là thêm một chỗ có thể sinh lỗi.

**Xem thêm:** cơ chế ở [`GhosttyInput.md`](internal/research/GhosttyInput.md) cho Ghostty và [`TerminalAndUnderline.md`](internal/research/TerminalAndUnderline.md) cho xterm.js; số đo ở [`Compatibility.md`](internal/Compatibility.md) mục 5.6, 5.9, 5.14, 6.8; cách sửa tại chỗ đã thử là phần mã mà commit `5eb1edb` gỡ.

### D44. Văn xuôi tiếng Việt

Tài liệu tiếng Việt viết thành câu đủ ý, tự nhiên, rõ ràng và chính xác, như một người viết tiếng Việt viết cho người khác đọc. Câu rút gọn đến mức người đọc phải tự điền chủ ngữ, vị ngữ hoặc tự đoán mối liên hệ giữa các vế thì chưa viết xong.

- Mỗi câu nói trọn một ý, có đủ chủ ngữ và vị ngữ. Nhiều ý ngang hàng thì mỗi ý một câu, xuống dòng hoặc sau gạch đầu dòng; mỗi gạch là một câu đủ ý, không phải cụm danh từ cộc. Các câu nối tiếp nhau viết thành đoạn văn, không nhồi nhiều việc vào một câu bằng dấu hai chấm, gạch chéo hay ngoặc đơn chỉ để lấy ngắn.
- Khi viết lại hoặc viết mới, giữ tối đa ý nghĩa gốc: không thêm sự kiện, không bỏ số đo, không làm lệch dữ liệu kiểm chứng, không đổi thuật ngữ trong [`Glossary.md`](internal/Glossary.md). Số N/D, mã lệnh và đường dẫn giữ nguyên.
- Luật áp cho mọi tài liệu markdown, kể cả sổ này, trừ `.claude/` (ý dưới). Tài liệu hiện có được viết lại từng bước, có đối chiếu với bản cũ.
- Văn bản trong `.claude/` (file agent, lệnh) viết bằng tiếng Anh, vì người đọc là agent; luật văn xuôi tiếng Việt không áp cho chúng. Chữ mà agent ghi vào tài liệu của repo, chat với người bảo trì và đầu ra của script vẫn theo D44.
- **Văn tiếng Việt, không văn dịch.** Câu theo cú pháp tiếng Việt, không theo khuôn câu tiếng Anh, ở cả tài liệu lẫn chuỗi giao diện tiếng Việt. Danh mục lỗi và cách sửa ở [`docs/CLAUDE.md`](CLAUDE.md) mục "Văn tiếng Việt, không văn dịch"; nguồn ở [`VietnameseProse.md`](internal/research/VietnameseProse.md).
- Tiêu đề và cột nhãn dùng cụm danh từ rõ nghĩa, không viết tắt khó hiểu. Phần diễn giải, tóm tắt luật và ghi chú phân tích là văn xuôi đủ câu.
- Chuỗi giao diện theo quy chuẩn của macOS về độ dài và cách gọi tên, nhưng dấu câu và cú pháp theo luật văn tiếng Việt.
- Chữ trên trang web là lời giới thiệu sản phẩm, viết bằng giọng trong sáng và trang nhã. Tiêu đề và câu dẫn được viết gọn, dùng phép đối, từ láy và thành ngữ có nghĩa đen khớp nội dung, và không câu nào buộc phải mở bằng chủ ngữ "Lynk Key". Hướng dẫn từng bước, quyền riêng tư và hỏi đáp vẫn viết câu đủ ý. Luật văn tiếng Việt, không văn dịch áp cho mọi chữ trên trang.

**Hệ quả đã chấp nhận:** phần diễn giải dài hơn.

**Vì sao:** câu cụt buộc người đọc tự dịch lại trong đầu ở mọi loại tài liệu, nên luật không miễn trừ tài liệu nào mà người đọc là người. Trang web có giọng riêng vì câu đủ chủ ngữ ở mọi chỗ làm lời giới thiệu đọc như biên bản.

**Xem thêm:** [`docs/CLAUDE.md`](CLAUDE.md), mục "Thứ tự theo người đọc" và "Câu đủ ý".

### D45. Trang web

- Trang chủ là https://lynkkey.e18.us, tiếng Việt ở `/`, tiếng Anh ở `/en/`. Mã nằm ở `site/`: HTML, CSS và JavaScript tĩnh, không bước dựng, không phông hay mã của bên thứ ba, không theo dõi người xem.
- Phần nổi bật là ô gõ thử Telex. `site/assets/telex.js` là bản nhỏ của engine cho từng từ; `site/tests/telex.sh` so nó với engine thật trên mọi âm tiết.
- Nút tải đọc appcast (D7 (Cập nhật và loại bản dựng)) để trỏ vào bản mới nhất, nên phát hành không phải sửa trang.
- Trang có giao diện sáng và tối, theo hệ thống của người xem cho tới khi họ bấm nút đổi ở đầu trang (`theme.js`). Màu nằm ở chữ của ô gõ thử và ở nền mềm dưới mỗi bảng; nền trang, chữ và nút tải không có màu.
- Mỗi mục có một bảng của Lynk bấm được ngay trên trang (gợi ý khi chat, dịch theo loại chữ, sửa lỗi), cùng tên và câu chữ với app. Bảng trong app đổi thì sửa cả ở trang.
- Trang có mục "Chữ của bạn đi đâu?" nói chữ nào ở lại trên máy và chữ nào được gửi đi, theo N2, D46 và D48.
- Trang chỉ nói điều app làm được (N5), và ghi rõ ví dụ nào dựng sẵn.

**Vì sao:** người dùng phổ thông cần một nơi thấy bộ gõ làm gì và tải về, thay vì đọc README trên GitHub. Gõ thử được ngay thì không phải tin lời giới thiệu.

### D46. Viết cùng AI

- **Mở bằng hai cách:** ⌃⇧R hay nút cạnh chữ vừa bôi đen. Có vùng chọn thì Lynk Key lấy vùng chọn, không thì lấy đoạn văn chứa con trỏ, tới đâu app cho đọc. Mọi bước theo Writing Tools của macOS: bảng chọn việc có mũi nhọn chỉ vào chữ, rồi chữ mới thay ngay tại chỗ, kèm một thanh nhỏ có số chỗ đã sửa, Hoàn tác và nút đóng. Chữ chỉ được gửi khi người dùng chọn một việc. Return chọn "Sửa lỗi" rồi đóng thanh, Esc hoàn tác.
- **Mọi bảng đứng cùng một chỗ** (`PanelSide`): ngay dưới chữ đang nói tới, cùng mép trái, để người dùng không phải tìm. Dưới không đủ chỗ cho bảng cao nhất thì tất cả cùng ở phía trên.
- **Bảng chọn việc theo tình huống, không phải danh sách chức năng** (`RefineOffer`). Bảng có một dòng để gõ yêu cầu và tối đa bốn việc hay cần nhất cho đoạn chữ đó: sửa lỗi, viết hay hơn, dịch, thêm tóm tắt khi đoạn dài. Bôi đen tới ba từ thì việc đầu là "Từ khác". Chưa có dịch vụ thì bảng chỉ có "Sửa lỗi" và một dòng nhỏ "Thêm AI để viết lại và dịch…", mở thẳng biểu mẫu thêm dịch vụ. Phần còn lại nằm sau "Thêm": tự nhiên hơn, chi tiết hơn, ý chính, viết từ ý này, "Người đọc sẽ hiểu gì".
- **Chỉnh sau khi thấy kết quả:** "Ngắn hơn", "Thân thiện hơn", "Trang trọng hơn" nằm trên thanh cạnh chữ mới, vì người dùng chỉ biết mình muốn đổi gì khi đã đọc nó. Hoàn tác luôn trả về chữ của người dùng.
- **Yêu cầu tự gõ:** bảng chọn việc có một dòng ở đầu, và phím gõ lúc bảng đang mở vào dòng đó. Ở dòng trống, ⌃⇧R mở bảng chỉ có dòng này để viết chữ mới; phần này cần một dịch vụ.
- **Trang giấu chữ thì kết quả đi qua bộ nhớ tạm:** ở Google Docs và trang Lynk Key chưa biết có giấu chữ hay không (D13), một bảng cho người dùng đọc chữ mới, chép sẵn chữ đó và nhắc nhấn ⌘V (`PasteCardView`), vì Google Docs nhận lệnh thay chữ rồi bỏ qua hay xoá trắng mà không báo. Bảng ở lại tới khi người dùng gõ phím hay bấm chuột. Bản Windows hiện bảng này (`ReadingPanel.ToPaste`) khi chữ bôi đen đã đổi nên Lynk Key không thay được. Trang khác được thay thẳng như mọi app. Trang không đưa chữ thì Lynk Key nhắc nhấn ⌘C trước. Không bôi đen thì chỉ sửa cả đoạn khi trang không giấu chữ. Chữ mới giống hệt chữ cũ, như khi dịch một câu lệnh, thì Lynk Key nói là không có gì để dịch hay sửa.
- **Bảng giữ bàn phím khi mở** (`FloatingPanel.takeKeys`): Chromium vẫn chuyển cho trang phím mà bộ gõ đã nhận, nên Return dành cho bảng sẽ gửi tin hay đè lên đoạn bôi đen.
- **Chữ vừa sao chép:** ở dòng trống, bảng có thêm các việc trên chữ vừa sao chép: trả lời, sửa lỗi, viết hay hơn, dịch. Lynk Key chỉ đọc bảng nhớ tạm khi người dùng chọn việc này hay nhấn ⌘C theo lời nhắc, và macOS có thể hỏi người dùng trước. Chữ do app mật khẩu sao chép thì không dùng. Người dùng chưa gõ ý trả lời thì AI không nhận lời, từ chối hay hẹn giờ thay họ.
- **Nút cạnh chữ vừa bôi đen:** Lynk Key nghe sự kiện nhấn và nhả chuột của app khác, thứ macOS cho mọi app mà không cần quyền, và không nghe phím. Lynk Key chỉ hỏi app có vùng chọn hay không và không đọc chữ cho tới khi người dùng bấm. Nút nằm trên dòng cuối, ngay sau chữ đang chọn; sau đó còn chữ thì nút móc xuống dưới góc cuối để không che chữ. Chọn bằng phím mà app không cho biết dòng cuối thì nút nằm trên dòng đầu (`SelectionSpot`). Nút mất khi gõ phím, bấm chỗ khác, đổi app hoặc sau vài giây. Nút không hiện trong terminal.
- **Bảng nào cũng tự đóng khi hết việc:** thanh kết quả và báo lỗi sau 8 giây, lời nhắc ⌘C sau 12 giây, tin không cần trả lời sau 2 tới 4 giây, gợi ý từ sau 10 giây. Con trỏ đang ở trên thanh thì thanh ở lại. Bấm chuột trong app cũng đóng, trừ khi chữ mới có từ đang được đánh dấu để bấm vào.
- **Khung tự hiện nào cũng cho biết nó là của Lynk:** khung gợi ý từ, gợi ý cách viết (D48) và báo lỗi mở đầu bằng biểu tượng Lynk cùng tên việc Lynk đang làm: "Lynk gợi ý:" (từ tiếp theo), "Lynk trau chuốt:" (khi chat), "Lynk nắn nót chính tả:" hoặc "Lynk gọt giũa câu chữ:". Câu hỏi lần đầu ở một app chat có biểu tượng ở đầu. Các khung này hiện trên app khác mà người dùng không gọi, nên không có tiêu đề thì họ không biết khung của ai.
- **Báo lỗi khi ngừng gõ:** từ sai có gạch chân lượn sóng, đỏ là chính tả, xanh là ngữ pháp hay sai từ; bấm vào từ thì hiện chữ đúng, "Sửa hết", "Bỏ qua" và "Nhớ từ này". Bấm sang chỗ khác thì gạch chân vẫn còn, kể cả khi app chỉ cho đọc chữ quanh con trỏ như Chromium: chỉ từ đã đổi hay ô đã trống mới mất gạch chân. Chính tả kiểm trên máy bằng từ điển của macOS: một từ chỉ bị báo khi sai ở cả tiếng Việt lẫn tiếng Anh, từ có dấu thì chỉ xét tiếng Việt. App không cho biết từ nằm ở đâu thì lỗi được ghi ra cạnh con trỏ ("sem → xem"), bấm vào có cùng các lựa chọn. Chỉ khác chữ hoa hay dấu câu thì không báo, vì không đáng làm người viết dừng lại; "Sửa lỗi" vẫn sửa chúng. Bản Windows kiểm tiếng Việt bằng danh sách từ đi kèm Lynk Key và tiếng Anh bằng từ điển của Windows, vì máy Windows có thể không có từ điển tiếng Việt. Ở đó không có AI trên máy, nên ngữ pháp chỉ được báo trong app mà người dùng cho dịch vụ đọc.
- **Gợi ý từ tiếp theo:** ngừng gõ sau dấu cách ở cuối đoạn thì hiện tối đa tám từ; Tab để nhận. AI phải viết lại cả câu đang dở rồi viết tiếp, và Lynk chỉ hiện phần viết thêm (`NextWords`). Câu trả về không mở đầu bằng câu của người dùng nghĩa là AI đang đáp lời họ, nên không hiện gì. Phần viết thêm có dấu nháy, có ngoặc chưa đóng hay lặp lại chữ vừa viết cũng không hiện, và từ lửng ở cuối ("là", "đã", "của") bị bỏ, vì một gợi ý vô nghĩa làm phiền hơn là không gợi ý.
- **AI của máy này là mặc định** (Apple Intelligence, macOS 26 trở lên): không cần khoá, không cần mạng, chữ không rời máy. Nó chỉ sửa lỗi và gợi ý từ. Dịch và viết lại cần một dịch vụ, vì mô hình này làm sai ý khi thử. Câu sửa của nó chỉ được nhận ở chỗ trông như lỗi gõ (`TextChanges.careful`).
- **Dịch vụ AI do người dùng thêm** bằng khoá API: DeepSeek, OpenAI, Claude, Gemini, OpenRouter, hoặc một địa chỉ trả lời như OpenAI. Khoá được thử trước khi cất. Bỏ dịch vụ đang dùng thì Lynk Key về AI của máy này, không tự gửi chữ sang dịch vụ khác.
- **Khoá nằm trong Keychain và chỉ app phụ `LynkKeyRefine.app` đọc.** Khoá cất cùng địa chỉ của dịch vụ và chỉ dùng cho địa chỉ đó, vì tiến trình khác của người dùng sửa được cài đặt. Chữ chỉ đi qua https, hoặc http tới chính máy này; Lynk Key không theo chuyển hướng.
- **Cụm từ hay viết sai** ("tựu chung", "sáng lạng"): từ điển trên máy tìm hai chữ đi liền không phải cụm từ nhưng nghe giống một cụm có thật. Với một dịch vụ, AI được hỏi riêng từng chỗ và quyết định; với AI của máy này, cụm của từ điển được dùng luôn.
- **Phong cách riêng:** người dùng tả cách viết của mình hoặc dán một mẫu, dùng khi viết lại và viết từ ý. Từ riêng không bị báo và không bị sửa. Cả hai chỉ gửi kèm khi có yêu cầu.
- **Các công tắc đều bật mặc định.** Ngữ pháp và gợi ý từ tự đọc đoạn đang viết, nên mặc định do AI của máy này làm và chữ không rời máy. Một dịch vụ chỉ tự đọc trong app người dùng đã bật ở thẻ "Viết cùng AI" (`LynkKeySettings.reader`). Thẻ đó nói đúng thứ được gửi và gửi tới đâu.
- **Bộ gõ vẫn không có mạng (N2).** Bộ gõ đọc và thay chữ; app phụ hỏi AI. Hai bên trao đổi trong bộ nhớ. Nội dung không vào log, cài đặt hay file.
- **Trong terminal của D43**, app không cho đọc chữ, nên Lynk Key lấy dòng người dùng vừa gõ từ lần Return, phím tắt hay phím di chuyển gần nhất. Chữ AI trả về vào terminal thành một dòng, bỏ mọi ký tự điều khiển, nên không bao giờ tự chạy lệnh.
- Lynk Key không làm gì khi ô mật khẩu đang được chọn. Bộ gõ không xin quyền Trợ năng (N4).

**Hệ quả đã chấp nhận:** thay bằng chữ trơn nên định dạng trong đoạn có thể mất. Chữ chỉ đọc không dùng được. Từ điển trên máy sửa nhầm khoảng 1 trong 100 câu khi không có dịch vụ. Tiến trình khác của cùng người dùng có thể mạo danh app phụ, cùng mức với giới hạn ở D37.

**Vì sao:** bộ gõ là nơi biết ô đang viết mà không cần thêm quyền. Tách phần hỏi AI ra app khác giữ nguyên lời hứa rằng tiến trình thấy mọi phím không vào được Internet. API thay cho công cụ dòng lệnh vì thêm dịch vụ nào cũng cùng một cách, không tốn bộ nhớ và không hỏng theo bản cập nhật của app khác.

**Số đo** (23/12/2026, macOS 26.5): AI của máy này sửa 55/65 lỗi hay gặp trong 40 câu, 0,33 giây một câu. Gợi ý từ trên 50 câu viết dở (30 câu dùng khi chỉnh cách hỏi, 20 câu khác): không lần nào AI đáp lời người viết; AI của máy này bỏ trống 9 câu, khoảng 0,3 giây một câu, dịch vụ khoảng 0,7 giây. DeepSeek, đo qua app của họ trước khi chuyển sang API, bắt 37/40 và 25/25 ở hai bộ câu, 0,4 giây.

### D47. Đọc cùng AI

- **Dịch chữ của người khác, ở bất kỳ app nào:** tin nhắn, trang web, thực đơn, tin rao bán, bài báo. Người dùng bôi đen rồi bấm nút hiện bên cạnh (D48), chọn "Dịch với Lynk" trong menu Dịch vụ, hoặc nhấn ⌃⇧D (`GlobalShortcuts`). Bảng kết quả hiện cạnh con trỏ; bấm ra ngoài hay nhấn Esc thì đóng, còn cuộn trang thì bảng ở lại để đọc cạnh bản gốc.
- **Menu Dịch vụ không cần quyền nào:** chữ bôi đen tới app phụ qua Services của macOS (`NSServices` trong Info.plist của `LynkKeyRefine.app`). macOS tự mở app phụ khi cần. App chủ đăng ký app phụ với macOS mỗi lần mở (`ReadingShortcut`).
- **Loại nội dung quyết định điều đáng nói** (`Reading`): tin nhắn có từ lóng được giải thích và ô để trả lời; thực đơn là từng món, món đó là gì và giá; tin rao bán nêu giá, tình trạng, điều kiện và điều còn phải hỏi; bài báo có ý chính trước bản dịch.
- **Trả lời giúp:** người dùng gõ ý của mình bằng tiếng nào cũng được, Lynk Key viết câu trả lời bằng tiếng của người gửi, đúng giọng của họ. Lynk Key chỉ đưa câu để sao chép, không tự gửi.
- **Dịch ảnh:** nút "Chọn vùng…" ở trang chính, nút trên thanh menu hay ⌃⇧S để khoanh một vùng màn hình, "Dịch ảnh với Lynk" cho file ảnh trong Finder, hoặc "Dịch thứ đã chép" trên thanh menu. Máy Mac đọc chữ trong ảnh (Vision); chỉ chữ đọc được mới tới dịch vụ AI, ảnh không rời máy.
- **Đoạn chat hiện thành từng tin**, mỗi tin một ô có tên người gửi giữ nguyên như trong chat (`Reading.Message`). Giờ gửi, "edited", vai trò như "admin" và số lượt xem bị bỏ. Khoảng trống giữa các đoạn trong ảnh được giữ (`PictureText.lines`), vì đó là dấu hiệu duy nhất cho biết tin nào hết ở đâu.
- **Biểu tượng trong ảnh không thành chữ:** bộ đọc chữ đọc ✅ thành "V" hay 🔀 thành "2". Lynk nhận ra biểu tượng bằng màu và độ xám của chỗ đó so với chữ bên cạnh (`PictureIcons`) rồi bỏ. Biểu tượng đánh số 1️⃣ 2️⃣ 3️⃣ được giữ khi có số 1. Biểu tượng xám và mảnh như 🛒 vẫn có thể bị đọc nhầm.
- **Phần phụ hỏng không làm mất bản dịch:** AI viết phần giải thích hay ý chính theo dạng khác thì chỉ phần đó bị bỏ.
- **Dịch ảnh trên Windows** dùng bộ đọc chữ của Windows, chỉ đọc được những ngôn ngữ mà máy đã cài bộ đọc. Lynk Key không hứa đọc đúng dấu tiếng Việt trong ảnh. Khoanh vùng không cần xin quyền.
- **Quyền chỉ xin khi cần, và có người dẫn:** khoanh vùng màn hình cần quyền Quay màn hình, thứ duy nhất phần này phải xin. Thiếu quyền thì app phụ mở đúng trang của Cài đặt hệ thống và đứng cạnh với từng bước (`PermissionGuide`), tự nhận ra khi quyền đã bật rồi làm tiếp việc người dùng vừa yêu cầu. Quyền thuộc app phụ; phần gõ chữ không có quyền nào (N2, N4).
- **Việc nào cũng làm được bằng chuột.** Trang chính chỉ nói cách dùng bằng nút.
- **Phím tắt đổi được** ở thẻ "Phím tắt" (`Shortcuts`): bấm vào rồi nhấn phím mới, Xoá để tắt, phím trùng hay phím gõ ra chữ thì bị từ chối. Phím phải có ⌃, vì tổ hợp chỉ có ⌘ thuộc về app đang dùng. Lynk tự đăng ký phím với macOS thay vì để macOS giữ như phím của menu Dịch vụ: đổi phím của menu Dịch vụ thì app đang mở không nhận phím mới. Phím dịch chữ vì vậy cần quyền Trợ năng (D48); app không cho biết chữ bôi đen thì app phụ nhấn ⌘C thay người dùng rồi trả bộ nhớ tạm về như cũ (`CopyKey`).
- **Tiếng Việt dịch sang tiếng Anh, mọi tiếng khác dịch sang tiếng Việt.**
- **Ai dịch:** dịch vụ AI người dùng đã kết nối (D46). Chưa có thì máy dịch của macOS 26 dịch ngay trên máy, miễn phí, sau khi người dùng tải ngôn ngữ một lần; máy dịch này không giải thích và không trả lời giúp được.
- Chữ chỉ được gửi khi người dùng nhấn phím tắt hay chọn mục dịch. Nội dung không vào log, cài đặt hay file. Câu lệnh nằm trong chữ được dịch chỉ được dịch, không được làm theo.

**Hệ quả đã chấp nhận:** từ chối quyền Trợ năng thì phím dịch chữ không dùng được, menu Dịch vụ vẫn dùng được.

**Vì sao:** người dùng gặp tiếng nước ngoài ở chữ của người khác nhiều hơn ở chữ của mình. Services là đường duy nhất cho mọi app mà không phải xin quyền Trợ năng (N4), nên vẫn là cách mặc định.

**Số đo** (23/12/2026, macOS 26.5): bảng hiện sau 0,6 giây khi app phụ chưa chạy, dưới 10 mili giây khi đang chạy. Với dịch vụ dùng DeepSeek, tin nhắn mất 1,0 tới 3,4 giây, thực đơn 2,3 tới 2,8 giây, bài báo và tin rao bán 4,8 tới 6,4 giây.

### D48. Xem ứng dụng khác

- **Gợi ý cách viết khi chat:** trong app chat (`ChatApps`), người dùng ngừng gõ thì Lynk đưa tối đa ba cách nói chính câu họ đang viết (`Versions`), dựa trên cuộc trò chuyện phía trên. Câu viết dở được viết cho trọn. Tab nhận câu đang sáng, lúc đầu là câu đầu; ↑ ↓ chuyển sang câu khác, và khi đó Return cũng nhận câu, còn trước đó Return vẫn gửi tin. Bấm chuột chọn câu bất kỳ, gõ tiếp thì bảng mất. Esc nghĩa là thôi: không gợi ý gì nữa cho tới tin sau (`HintRest`). Câu vừa nhận cũng không được gợi ý lại cho tới khi viết thêm. Bảng hiện từ hai từ trở lên, có dấu cách ở cuối hay không cũng vậy. Khi bật, phần này thay hẳn gợi ý từ tiếp theo trong app chat: một ô chỉ có một loại gợi ý, vì hai loại xen nhau theo số từ và dấu cách làm người dùng không đoán được lúc nào có gì. Câu ngắn mà chỉ bị bớt chữ thì không hiện.
- **Tên người được nhắc giữ nguyên:** với một tên được nhắc hay emoji riêng, Discord đưa cho bộ gõ một mã như `<@…>`. Cách viết nào làm mất hay đổi chỗ mã thì không hiện, và bảng ghi "@…" thay cho mã. Khi nhận câu, Lynk chỉ thay phần chữ quanh mã (`ChatTokens`), nên có thể cần nhiều hơn một lần chèn, vì chữ đè lên mã làm mất lời nhắc.
- **Tab, Esc, ↑ và ↓ trên macOS** là phím tắt toàn hệ thống trong lúc gợi ý đang hiện (`GlobalShortcuts.hold`), vì trang trong Chromium vẫn nhận phím mà bộ gõ đã dùng để thay chữ, và Tab khi đó chuyển focus sang nút khác.
- **Công tắc riêng** ở trang chính và trên thanh menu ("Khi chat"). Trên thanh menu, "Bôi đen" bật tắt cả nút của D46 lẫn nút dịch. Bảng gợi ý có sẵn "Tắt gợi ý"; tắt ở đó thì một bảng nhỏ chỉ vào biểu tượng Lynk trên thanh menu, nơi bật lại, vì người dùng tắt lúc đang viết và không biết công tắc ở đâu.
- **Lynk không trả lời thay người dùng.** Ba cách viết giữ ý, giọng và đại từ của họ: câu hỏi vẫn là câu hỏi, lời từ chối vẫn là lời từ chối.
- **Hỏi một lần ở từng app chat:** câu đang viết và các tin đang hiện sẽ tự được gửi tới dịch vụ AI mỗi lần ngừng gõ, nên lần đầu ở mỗi app Lynk hỏi "Gợi ý cách viết hay hơn trong …?" và nói rõ điều đó. Đồng ý thì app vào danh sách ở thẻ "Viết cùng AI" (`LynkKeySettings.reader`), từ chối thì không hỏi lại. Chưa có dịch vụ thì không có phần này.
- **Ai nói câu nào** (`Conversation`): theo tên app cho biết, không thì theo bên trái hay bên phải. Cả hai đều không có thì AI được báo là không rõ. Người dùng ghi tên của mình trong chat ở thẻ "Viết cùng AI" để Lynk nhận ra tin của họ trong nhóm.
- **Nút dịch cạnh chữ bôi đen ở mọi ứng dụng**, bật mặc định. Nút chỉ hiện ở chỗ người dùng không sửa được chữ, vì trong ô đang viết đã có nút của D46. Bấm nút thì mở bảng của D47. Chữ chỉ được đọc khi người dùng bấm; trước đó app phụ chỉ hỏi vùng bôi đen nằm ở đâu. App không cho biết có gì đang được bôi đen (Telegram, Discord) thì nút hiện khi người dùng kéo hay bấm đúp bằng con trỏ chữ I ở ngoài ô đang viết, và chữ lấy bằng ⌘C như phím dịch của D47. Terminal đã biết (`TerminalApps`) coi cả màn hình là một ô viết, nên ở đó nút hiện sau mọi lần kéo trên phần chữ. Chương trình trong terminal như Claude Code tự chép chữ vừa bôi đen thì Lynk dùng chữ đó.
- **Hai phần này cần quyền Trợ năng, và chỉ app phụ có quyền.** Cài xong, khi cửa sổ chính hiện ra, một bảng nói quyền dùng để làm gì; người dùng bấm thì bảng mới mở Cài đặt hệ thống và dẫn từng bước như D47. macOS gắn quyền với chữ ký của app, nên công tắc của một bản khác chữ ký vẫn hiện là bật mà không có tác dụng; "Xin lại quyền" trong bảng xoá quyền cũ (`tccutil reset`) rồi xin lại. Bấm "Để sau" thì công tắc tự tắt và Lynk không hỏi lại. Không có quyền thì gợi ý trong chat chỉ dựa trên câu đang viết.
- **Trên Windows** không có quyền nào phải xin. Lynk Key không nghe phím (D1), nên chỉ nhận Tab, Esc, ↑ và ↓ từ Windows trong lúc gợi ý đang hiện, thêm Return khi người dùng đã bấm mũi tên, và trả lại các phím ngay khi gợi ý mất. Gửi tin cũng không có dấu hiệu nào ngoài ô trống, nên ô trống khi ngừng gõ nghĩa là bắt đầu tin mới.
- Tin đọc được không vào log, cài đặt hay file. Câu lệnh nằm trong tin không được làm theo.

**Hệ quả đã chấp nhận:** tin đọc được gồm cả chữ của người khác. Claude, Chrome và các app cùng loại cần vài giây cho lần đọc đầu, nên khi nút dịch đang bật, app phụ báo trước cho app ngay lúc người dùng chuyển sang nó. Chrome khi đó chạy như lúc có trình đọc màn hình, nặng hơn một chút. Ở app không cho biết vùng bôi đen, nút có thể hiện khi chưa có chữ nào được bôi đen; bấm vào thì Lynk báo cần bôi đen trước. App chỉ cho biết cửa sổ thì không có nút, nhưng phím dịch vẫn dùng được. Tiến trình khác của cùng người dùng có thể nhờ app phụ đọc cuộc trò chuyện của app đang ở trước, nhưng câu trả lời chỉ về cổng của bộ gõ, cùng mức với giới hạn ở D46.

**Vì sao:** cách nói hợp nhất phụ thuộc vào điều vừa được nói, còn bộ gõ chỉ thấy ô đang viết. Người dùng muốn câu của mình hay hơn, không muốn máy nói thay.

**Số đo** (23/12/2026, macOS 26.5): đọc cửa sổ mất 0,05 giây ở Telegram, 0,06 giây ở Discord, 2,2 giây ở Claude lần đầu. Ba cách viết mất 0,9 tới 1,7 giây với dịch vụ dùng DeepSeek, trên mười câu viết dở trong các đoạn trò chuyện mẫu.

## Đã biết nhưng không làm

Bộ gõ khác có các tính năng dưới đây, còn Lynk Key cố ý không làm; muốn làm thì sửa quyết định được dẫn trước. Cột "Bộ gõ khác có" theo `docs/internal/research/OpenKeyNotes.md` (OpenKey) và `docs/internal/research/external-test-inputs/README.md` (uvie-rs); "—" là chưa đối chiếu.

| Tính năng | Bộ gõ khác có | Vì sao Lynk Key không làm |
|---|---|---|
| Macro, gõ tắt văn bản | OpenKey | D3, N1 |
| Viết hoa chữ đầu câu | OpenKey | D3 |
| Bảng mã cũ (TCVN3, VNI-Windows, CP1258, Unicode tổ hợp), nhớ bảng mã theo ứng dụng | OpenKey | D3 |
| Công cụ chuyển mã, kể cả chuẩn hoá Unicode cho chữ dán vào | OpenKey | D3, N1 |
| Tự đổi Việt/Anh theo ứng dụng | OpenKey | D5, D2 |
| Từ điển tiếng Anh để giữ từ tiếng Anh | — | D4 |
| Quick Telex (cc → ch, nn → ng…) | OpenKey | D21 |
| `[ ]` thành ơ ư | OpenKey | D27 |
| Phím chuyển Việt/Anh riêng (nhấn-nhả ⌃ hoặc ⇧), tiếng bíp khi chuyển | OpenKey | D2 |
| Tạm tắt bộ gõ hoặc kiểm tra chính tả bằng nhấn-nhả ⌃/⌘ | OpenKey | D2, D30 |
| Thông báo nổi và âm thanh khi chuyển Việt/Anh | — | D2, N1 |
| Thống kê gõ phím, telemetry | — | D8 |
| Phát hành trên Mac App Store | — | D6, D37 |
| Tự thêm mũ/móc còn thiếu để từ thành hợp lệ ("thuocs" → "thuốc"), tự tách âm tiết giữa từ ("neeboo" → "nê" + "bô") | uvie-rs | D20, D30 |

## Đã cân nhắc và loại bỏ

Các cách làm dưới đây đã bị loại.

- Lõi bằng Rust hay WASM.
- Event tap kèm Backspace giả (cách của OpenKey).
- Tự nhận ra terminal theo hành vi rồi mới gửi ký tự xoá (D43): một, hai từ đầu sau mỗi lần chuyển vào app luôn sai, và ký tự xoá lọt vào ô soạn thảo cùng cửa sổ. Lynk Key nhận theo bundle ID.
- Gạch chân mặc định cho Ghostty (D13). Ghostty chỉ mang nhãn "Đề xuất" và người dùng tự bật gạch chân, vì mặc định theo bundle ID là mã Lynk Key phải giữ cho một app mà nhiều người dùng không cài.
- Ghi bundle ID của app đang gõ ở mức riêng tư (`.private`) trong log bản Release (D8), vì giờ của dòng log vẫn lộ lúc gõ.
- Dùng `NSSpellChecker` trong đường nóng.
- Nhúng engine UniKey qua C++ interop.
- Chạy engine OpenKey làm đáp án cho test (oracle).
- Tách engine ra giấy phép MIT hay MPL riêng.
- Nâng giới hạn lịch sử thao tác của D11, hay giữ vị trí tự theo dõi với mọi câu trả lời lùi không chứng minh được trong loạt phím dồn.
- Sau phím tắt ở Chrome (D11, ý "Sau phím tắt" và "Bản sao phím bổ trợ"): không neo vị trí, chờ app áp phím tắt rồi mới xử lý phím, hay tin câu trả lời của app khi phép chứng minh không qua. Không neo thì câu trả lời chậm thay nhầm chỗ; chờ trong lúc xử lý phím không được vì Chrome chỉ áp phím tắt sau khi bộ gõ trả phím (Lynk Key giữ chữ mà vẫn trả phím ngay); tin câu trả lời thì thay nhầm chỗ khi vị trí neo là vị trí trước phím tắt.
- Chỉ coi chữ dạng phần đầu là bằng chứng app chậm sau khi client đã đưa ⌫ hay phím di chuyển trong lần kích hoạt, để chữ đã xoá không hiện lại trong Terminal của macOS. Luật này làm Firefox gõ sai khi trang bận, ngay từ đầu lần kích hoạt ([`UnseenEdits.md`](internal/research/UnseenEdits.md) mục 3.3).
- Các cách cho Google Docs gõ được. Google Docs sai khi thay tại chỗ, nên Lynk Key gõ bằng gạch chân ở đó (D13, ý "Trang giấu chữ") ([`Compatibility.md`](internal/Compatibility.md) mục 5.10; nguyên nhân ở [`WebEditorInput.md`](internal/research/WebEditorInput.md)). Các cách đã loại:
  - Input mode "Tiếng Việt (gạch chân)" thứ hai trái D2, vốn chỉ cho hai input mode Việt và Anh.
  - Quy tắc theo app ba trạng thái không tách được Google Docs với các tab khác trong cùng trình duyệt.
  - Mọi đường sửa thay tại chỗ ngay trong Google Docs trong tầm bộ gõ đã thử và không được.
  - Gạch chân cho mọi app làm mọi app mất D20. Telex của Apple chỉ gạch chân ở các app không áp vùng thay, như Chromium và Electron ([`IMKCapabilities.md`](internal/research/IMKCapabilities.md) mục 5).
  - Cài đặt trợ năng trong Google Docs hay Telex của Apple cho tab Google Docs là cách vòng người dùng phải tự làm.
  - Gạch chân vô hình không làm được, vì Google Docs tự vẽ gạch chân cho chữ đang soạn.

## Câu hỏi mở

Mục này chỉ giữ câu chưa có trả lời. Khi một câu đã được trả lời, luật chuyển vào quyết định liên quan và câu hỏi rời khỏi mục này.

- **Hộp thoại và đăng xuất khi bật bộ gõ** (D37): trên macOS 27.2 và 15.8.1, bật có hộp thoại xin phép và không cần đăng xuất. Chưa biết điều đó có đúng trên macOS 14, macOS 26, với bản ký Developer ID (kể cả bản mang quarantine) và trên tài khoản macOS mới hay không.
- **Bản chủ trong `~/Applications`** (D37): sandbox của bộ gõ không đọc được bản trong thư mục nhà, nên mục "Cài đặt Lynk Key…" không kiểm được chữ ký của bản đó và chỉ mở nó khi `/Applications` không có bản nào đạt. Việc mở nó từ sandbox có chạy thật không thì chưa đo.
- **Bộ gõ trong mục ngôn ngữ riêng từng ứng dụng** (D41): chưa biết mục đó có chọn được bộ gõ Lynk Key không. Nếu chọn được, cũng chưa biết menu bộ gõ có đổi theo không.
- **VoiceOver đọc tên nguồn tiếng Việt** (D17): chưa biết VoiceOver có đọc đúng "Lynk – Tiếng Việt" khi macOS để tiếng Việt không.
- **Độ ổn định của "Thêm dấu cho từ đã gõ"** (D20) trên các web editor (Google Docs, Notion…) chưa được biết.
- **Từ tiếng Anh gõ nhầm rồi ⌫ trong từ** (D32, D4): giữ D32 hay đổi mốc khôi phục sau ⌫ cho phần chữ đã chèn nguyên ([`EditingTypedText.md`](internal/research/EditingTypedText.md), K3 và mục 4.2).
- **Tên "Lynk Key"** (D24): chưa tra nhãn hiệu.
