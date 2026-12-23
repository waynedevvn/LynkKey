# Chrome ở nhịp 1 ms: câu trả lời cũ vượt giới hạn thao tác Lynk Key nhớ

Trang này chẩn đoán lượt gõ sai duy nhất của Chrome trong thang nhịp ngày 13/12/2026 (máy M3 Max, macOS 27.2.1, Chrome 158.0.8127.109, bản Debug của `9c3553a`). Người phát triển Lynk Key đọc trang này trước khi sửa phép chứng minh "app trả lời chậm" của D11 hay giới hạn `FollowedText.editLimit`. Mỗi ý ghi rõ đó là dữ liệu đọc từ log, suy luận từ mã hay giả thuyết.

## Hiện trạng (20/12/2026)

- **Kết luận.** Cơ chế lỗi trong logic của Lynk Key đã xác định. Hành vi của Chrome mới là mô hình khớp log, chưa đo trực tiếp. Chrome trả một vị trí cũ (11) suốt khoảng 190 phím. Ở phím thứ 271, Lynk Key không còn chứng minh được vị trí đó là cũ và tin nó, nên thay nhầm chữ ở đầu câu.
- Test đơn vị `ChromeStaleReplayTests` (mục 6) cho chính composer của Lynk Key gõ lại cả 280 phím. Đồ giả client trả vị trí theo log và chữ theo dạng bộ đệm của Chromium: chữ cũ "Sáng nay m" cộng ký tự vừa gõ. Với đồ giả đó, bản dựng lại khớp log ở kind của mọi phím, ở các phím hỏi app và ở chữ cuối cùng ("mét", "danx", "nhe."). Các chữ cố định hay chữ đổi qua lại giữa "mọ" và "mộ" đều không khớp.
- Lưới `isStaleInBurst` (kind `late_burst`) không bắt được ca này vì một ranh giới. Thao tác cũ nhất Lynk Key còn nhớ là chữ "t" chèn tại đúng vị trí 11, trùng câu trả lời. Trong khi đó `isBeforeHistory` đòi câu trả lời phải nằm *trước* vị trí đó. Test đã kiểm điều này trên trạng thái dựng lại.
- Lưới `prove` không qua vì mọi chứng minh trước đó cần các thao tác của phím 12–14, mà các thao tác này đã rời bộ nhớ 256 thao tác. Lưới `isStillProvedLate` không qua vì chữ đọc được đổi theo ký tự vừa gõ. Cả hai điều này đã kiểm trên mô hình, chưa kiểm trên Chrome thật.
- Mã Chromium 158 có cơ chế sinh đúng dạng chữ đó (mục 11). Khi bộ gõ chèn ký tự không kèm vùng thay, Chrome sửa bản sao vị trí và chữ của chính nó tại *M*, với *M* là con trỏ trong bản chụp renderer gần nhất đã áp. Lần đọc ở phím 146 trên Chrome thật cũng khớp dạng này. Theo log, trình duyệt chỉ áp ba bản chụp suốt lượt (*M* = 0, 2, 10). Bản cuối đã cũ khoảng 55 phím. Vì sao bản chụp áp hiếm và muộn như vậy thì chưa rõ (mục 14). Mục 16.1 tả log chẩn đoán của Lynk Key, mục 16.2 tả cách dùng trace Perfetto, còn mục 17 là phép thử theo giai đoạn.
- **Giai đoạn 1 (mục 17), máy M3 Max ngày 13/12/2026.** Ở Chrome nhịp 1 ms, bản Release sai 2/10, bản Debug tắt log sai 0/10 và bản Debug bật log sai 0/10. Phép kiểm Fisher không đạt mức ý nghĩa, nên chưa đủ dữ liệu để nói log hay kiểu build làm đổi tỉ lệ lỗi. Các lượt sai cùng dạng chữ với lượt đã chẩn đoán, nhưng không lượt nào có log. Không ô bật log nào có câu trả lời cũ kéo dài, nên theo 17.4 giai đoạn 2 chưa chạy. Kế hoạch của giai đoạn 2 nằm ở mục 17.6. Chi phí log đạt ba trong bốn điều của 17.4. Điều không đạt là p99 thời gian chép bản ghi, bằng 26,7 µs và vượt ngưỡng 10 µs.
- Đây là lỗi do thời điểm, không phải giới hạn tốc độ xử lý của Lynk Key. Lynk Key xử lý mỗi phím trong 0,01–1,34 ms. Mỗi phím tới bộ gõ chậm hơn lúc gửi khoảng 0,1 ms.

## 1. Điều kiện và bằng chứng

- Lượt chạy dùng Chrome 158.0.8127.109, macOS 27.2.1, máy M3 Max và bản Debug của `9c3553a` (`BuildCommit.txt` khớp, cây sạch). Kiểu gõ là Telex, câu `edit` gồm 284 phím. Phím gửi bằng CGEvent cách nhau 1,000 ms lúc máy rảnh, giờ chạy là 10:39:12–10:39:16. Đây là lượt 1 trong 3 ở nhịp này. Hai lượt kia đúng.
- Bằng chứng giữ trên máy đo, ngoài repo, gồm chữ đọc lại, log perf (`LynkKeyPerfLog`) có 282 dòng phím, giờ gửi của từng phím và báo cáo `perf-report.sh`. Với lượt 2, bằng chứng chỉ còn hai dòng. Lượt này có `sel=1,0` ở đầu câu, rồi `sel=27,0` từ khoảng vị trí 36.
- Chữ ra khác đáp án ở ba từ: "một" ra "mét", "dẫn" ra "danx", "nhé." ra "nhe.". Các từ còn lại đều đúng.

## 2. Dòng thời gian

Số thứ tự phím đếm theo dòng `key` trong log. Thao tác (edit) thứ *k* là thao tác do phím *k* ghi. Quan hệ này đọc được từ log: trường `edits` luôn bằng số phím trước đó, cho tới khi chạm 256.

| Phím | Giờ | Dữ liệu trong log | Ý nghĩa |
|---|---|---|---|
| 13 (`j` của "mojot") | .688 | `late`, `sel=3,0`, `known=11`, thay (10,1) | Lynk Key đặt dấu nặng: "mo" thành "mọ", con trỏ ở 11. |
| 14 (`o`) | .690 | `late_same`, thay (10,1) | "mọ" thành "mộ". Con trỏ vẫn ở 11. |
| 15 (`t`) | .691 | `pass` | Lynk Key chèn "t" tại 11 (thao tác 15, vị trí 11). |
| 13–64 | .688–.742 | Chrome trả `sel=3,0` | Mọi phím thay chữ chứng minh được là trả lời chậm (`late`). |
| 79–266 | .766–.968 | Chrome trả `sel=11,0` | Lynk Key chứng minh mới 31 lần (`late`) và dùng lại chứng minh 14 lần (`late_same`). Lần cuối chứng minh được là phím 264 (`known=209`, `rebuilt=209`). |
| 146 | .841 | `seed`, `typed_read_sel=11,0`, `typed_read_form=b`, `typed_read_proved=1`, `typed_read_lag=134`; dòng `replace` ghi `sel=118,0`, `after=11,0` | Chrome vẫn trả 11. Lần đọc của D20 chứng minh được câu trả lời là cũ theo dạng (b), lùi 134 thao tác. Số 118 trong dòng `replace` là con trỏ Lynk Key tự theo dõi. Lynk Key dùng số này thay cho câu trả lời sau khi chứng minh. |
| 271 (`a` thứ hai của "daan") | .975 | `replace`, `sel=11,0`, `known=214`, `rebuilt=-1`, `edits=256`, `burst=256`, `read=11` | Lynk Key không chứng minh được và tin vị trí 11. Lynk Key thay (10,1) bằng "â", nên "một" thành "mât" và "da" giữ nguyên "a". |
| 273 (`x`) | .980 | `mismatch`, `expected=12`, `sel=11,0`, `after=notfound` | Sau phím 271, Lynk Key theo con trỏ ở 11 rồi 12, nhưng Chrome vẫn trả 11. Phím đi thẳng vào app thành chữ "x", nên ra "danx". |
| 278 (`s` của "nhes") | .997 | `replace`, `known=-1`, `sel=11,0`, thay (10,1) | Sau `mismatch`, Lynk Key đã quên con trỏ, nên không còn gì để so với câu trả lời. Lynk Key thay (10,1) bằng "é", nên "mât" thành "mét", còn "nhe" giữ nguyên. |
| — | 15.927 | `event name=commit-composition` | Sự kiện này đến sau khi gõ xong 1,9 giây, lúc script đọc lại chữ. Ba từ sai không liên quan tới sự kiện này. |

Ba lần thay ở (10,1) đều có trong log (`rep=10,1`). Chữ "mét" ở bản đọc lại khớp đúng hai lần thay ở phím 271 và 278, nên Chrome đã áp vùng thay theo văn bản thật của nó. Đây là dữ liệu thực tế.

## 3. Chrome trả lời gì

Dữ liệu thực tế:

- Chrome trả `selectedRange` cũ suốt loạt phím. Giá trị 3 xuất hiện ở phím 13–64, còn 11 ở phím 79–278. Vị trí thật lúc đó đi từ 11 tới 214.
- Vị trí 11 là chỗ con trỏ đứng sau phím 13 và phím 14, khoảng 290 ms trước phím 271. Sau thời gian đó Chrome vẫn trả 11.
- Lần đọc `attributedSubstring` trước vị trí 11 luôn trả đủ 11 đơn vị (`read=11`). Log không ghi nội dung chữ.
- Mỗi lần hỏi lại sau khi thay (`after=`), Chrome cũng trả 11. Chrome không trả đúng vị trí lần nào trong khoảng phím 79–278.
- Ở phím 146, lần đọc của D20 khớp dạng (b) trên Chrome thật (`typed_read_form=b`, `typed_read_proved=1`). Đây là lần duy nhất log ghi dạng của chữ đọc được.

Suy luận từ mã cho thấy chữ Chrome đưa trước vị trí 11 không giữ nguyên giữa các lần đọc. `isStillProvedLate` dùng lại chứng minh cũ khi cả bốn điều kiện sau cùng đúng:

1. Phím thuộc loạt phím dồn.
2. Lynk Key đang tính vị trí theo đầu văn bản.
3. Lynk Key còn theo con trỏ.
4. Cặp (vị trí, chữ đọc được) trùng cặp đã chứng minh lần trước.

Ở 9 phím giữa từ, cách phím trước dưới 1 ms và cùng trả `sel=11,0`, Lynk Key vẫn chứng minh lại thay vì dùng lại (`late` có `expected` khác -1, như ở phím 92 và 214). Không đường nào khác xoá chứng minh cũ giữa các phím đó, nên chữ đọc được đã khác lần trước. Phím 271 cũng vậy: ba điều kiện đầu đúng (`held=0`, `known=214`, cách phím trước 3,3 ms, dưới `settleInterval` 50 ms), nhưng Lynk Key không dùng lại chứng minh của phím 264.

Từ log và mã không biết được Chrome lấy vị trí và chữ từ đâu. Theo [`LateAnswerFixes.md`](LateAnswerFixes.md) mục 1.1 và 3.1, Chrome trả lời từ một bộ đệm cập nhật chậm hơn văn bản thật.

## 4. Vì sao Lynk Key tin câu trả lời ở phím 271

Lynk Key có ba cách nhận ra câu trả lời cũ (`InPlaceComposer.replaceIfLate`). Ở phím 271 cả ba đều không qua.

1. **`isStillProvedLate` không qua.** Cách này dùng lại chứng minh cũ, nhưng chữ đọc được đã khác lần chứng minh cuối (mục 3). Trên mô hình bộ đệm, chữ ở phím 271 là "Sáng nay ma", còn chữ đã chứng minh ở phím 264 khác (test `cacheFormAtKeys264And271`).
2. **`prove` không qua (`rebuilt=-1`).** Phép chứng minh tua ngược các thao tác Lynk Key nhớ, tìm một trạng thái có con trỏ ở 11 mà chữ trước đó khớp chữ đọc được. Lynk Key chỉ nhớ 256 thao tác gần nhất (`FollowedText.editLimit`).
   - Ở phím 271, Lynk Key nhớ các thao tác 15–270 và đã bỏ thao tác 13, 14. Đây là suy luận từ quan hệ giữa phím và thao tác ở mục 2.
   - Trạng thái cũ nhất còn dựng lại được là trạng thái trước thao tác 15: "Sáng nay mộ", con trỏ ở 11. Test cho thấy chỉ chữ "Sáng nay mộ" còn chứng minh được ở phím 271 (lùi 256 thao tác). "Sáng nay mo", "Sáng nay mọ" và "Sáng nay ma" đều không.
   - Trên mô hình bộ đệm, lần chứng minh ở phím 264 lùi về thao tác của phím 13 (dạng (a), 251 thao tác), vì ký tự vừa gõ lúc đó là "o". Ở phím 271, chữ "Sáng nay ma" chỉ còn ứng viên dạng (a) tại chữ "t". Phép kiểm `typed` từ chối ứng viên này. Ứng viên dạng (b) cần thao tác của phím 12 (chữ "o" gõ tại 10), mà Lynk Key đã bỏ thao tác này.
   - Các phím 267–270 không hỏi gì (`sel_ns=-1`), nên phím 271 là phím đầu tiên hỏi Chrome sau khi các thao tác 12–14 rời bộ nhớ.
3. **`isStaleInBurst` không qua.** Đây là cách dành cho app chậm hơn số thao tác Lynk Key nhớ (Architecture.md, mục "App trả lời chậm"). Cách này đòi câu trả lời nằm trước mọi vị trí mà các thao tác còn nhớ chạm tới (`isBeforeHistory`: vị trí < vị trí nhỏ nhất). Thao tác cũ nhất còn nhớ là thao tác 15, chèn "t" tại vị trí 11, nên điều kiện thành 11 < 11 và trả về sai.
   - Trường hợp ranh giới này có trong test: `isBeforeHistory(11)` là sai khi thao tác cũ nhất ở 11 (`CursorTrackerTests`). Đây là ý đồ của thiết kế, không phải lỗi gõ nhầm trong mã.
   - Tuy vậy, thao tác chèn *tại* vị trí 11 không cho biết gì về chữ *trước* 11. Vì vậy ca này thuộc nhóm "không chứng minh được chỉ vì thiếu lịch sử" mà `late_burst` định bắt, nhưng nằm ngoài điều kiện của nó. Đây là suy luận.

Khi cả ba cách không qua, Lynk Key làm như với câu trả lời đúng giờ (Architecture.md, "Khi không chứng minh được"). `plan` không thấy lệch, vì đây là lần thay đầu của từ "daa" và chưa có `predictedCaret`. Lynk Key thay ở (11 − 1, 1) = (10, 1). Phím 273 và 278 là hệ quả nối tiếp, theo đúng luật hiện có: lệch thì quên con trỏ, quên con trỏ thì tin câu trả lời.

## 5. Các giả thuyết về `prove` và `isStillProvedLate`

| Giả thuyết | Dự đoán | Khớp với dữ liệu? |
|---|---|---|
| G1. Chữ trước 11 luôn là "Sáng nay mọ" (trạng thái sau thao tác 13). | `prove` hỏng ở phím 271, vì thiếu thao tác 13, 14. `isStillProvedLate` phải qua, vì chữ không đổi. | Không khớp. `isStillProvedLate` không qua ở phím 271 và ở 9 phím giữa từ. |
| G2. Chữ trước 11 luôn là "Sáng nay mộ" (trạng thái sau thao tác 14). | `prove` qua ở phím 271, vì còn thao tác 15 với 256 ≤ giới hạn 258. | Không khớp, vì log ghi `rebuilt=-1`. Giả thuyết chỉ đúng nếu `prove` từ chối vì một phép kiểm khác (`typed`, `fit`), mà log không ghi lý do. |
| G3. Chữ trước 11 đổi qua lại giữa "mọ" và "mộ", tức hai trạng thái có cùng con trỏ 11. | `isStillProvedLate` hỏng mỗi khi chữ đổi. Ở phím 271, nếu chữ là "mọ" thì `prove` hỏng vì thiếu thao tác 14. | Khớp mọi quan sát, nhưng chưa kiểm được vì thiếu nội dung chữ. |
| G4. Chrome đưa chữ khác hẳn (ví dụ từ một vùng đệm bị dời). | `prove` chỉ qua khi chữ khớp một trạng thái Lynk Key nhớ. Phép này đã qua 31 lần với cùng vị trí 11, nên chữ phải khớp ít nhất ở các lần đó. | Không loại được nếu chữ chỉ lạ ở vài lần đọc. |
| G5. Dạng bộ đệm Chromium: chữ cũ có con trỏ một đơn vị trước câu trả lời, cộng ký tự vừa gõ ("", "Sá", "Sáng nay m" cho các câu trả lời 1, 3 và 11). | Chữ đọc được đổi ở mỗi phím gõ thêm, nên `isStillProvedLate` chỉ qua giữa các phím thay chữ liền nhau. `prove` cần thao tác của phím 12–14, nên hỏng từ phím 271. | Khớp. Bản dựng lại cho đúng kind của cả 280 phím và đúng chữ cuối cùng. |

Kết quả test (mục 6) bác G1–G4. Với chữ cố định (G1, G2 và "Sáng nay mo"), bản dựng lại dùng lại chứng minh (`late_same`) ở 37 phím mà log có chứng minh mới (`late`). Lệch này xảy ra ngay từ giai đoạn câu trả lời 3 (phím 22, 28, 33…). Với G3, bản dựng lại lệch log ở 18 phím. G5, một dạng cụ thể của G4, là giả thuyết duy nhất khớp. Dạng (b) này có sẵn trong `prove` ([`LateAnswerFixes.md`](LateAnswerFixes.md) mục 1.1), nhưng chưa có bằng chứng trực tiếp từ Chrome ở lượt này.

## 6. Test tái dựng

`Packages/LynkKeyInputMethodCore/Tests/LynkKeyInputMethodCoreTests/ChromeStaleReplayTests.swift` gõ 280 phím của câu `edit` qua `InPlaceComposer` và `VietEngine` của bản production, cách nhau 1 ms như log (ba quãng 10,5 ms ở phím 66, 139 và 275).

Đồ giả client lấy từ log những điều sau:

- Đồ giả trả vị trí `selectedRange` như Chrome: 1 ở phím 3, 3 ở phím 13–78, 11 từ phím 79 và đúng vị trí ở phím 1. Đồ giả trả đúng vị trí cả ở phím 146. Theo log, Chrome trả 11 ở phím này (mục 2). Kind của phím 146 vẫn là `seed` ở cả hai cách, nên test không phân biệt được chỗ lệch này.
- Chrome áp vùng thay ở đúng chỗ Lynk Key đưa. Bằng chứng là chữ "mét" khi đọc lại.
- Lần thay trước con trỏ để con trỏ ở cuối văn bản. Bằng chứng là chữ "n" và "x" ra sau "da".

Đồ giả không lấy được từ log phần chữ mà Chrome đưa trước vị trí cũ. Mỗi giả thuyết của mục 5 là một trường hợp của test. Đồ giả không mô phỏng vì sao Chrome trả như vậy. Đồ giả cũng không mô phỏng câu trả lời sau lần thay (`after=`), vì log cho thấy câu trả lời đó không đổi đường đi của phím.

| Test | Kết quả |
|---|---|
| `askingKeys`: các phím hỏi app trùng các phím log có `sel_ns` | Đạt ở cả 5 giả thuyết. |
| `historyBeforeKey271`: trước phím 271, con trỏ 214, giữ 256 thao tác, đã bỏ thao tác, `editsInBurst` 256, thao tác cũ nhất là "t" tại 11, `isBeforeHistory(11)` sai, `isBeforeHistory(10)` đúng | Đạt ở cả 5 giả thuyết. |
| `wholeRun`: kind của mọi phím và chữ cuối cùng trùng log | Chỉ khớp ở G5. Test khẳng định G1–G4 không khớp. |
| `threeWrongKeys`: phím 271 thay (10,1), phím 273 `mismatch`, phím 278 thay (10,1), chữ cuối trùng log | Chỉ G5 tới phím 271 đúng như log. Ở G3, ba phím này đúng như log nhưng các phím trước đó lệch. Test khẳng định cả hai điều. |
| `proofAtKey271`: `prove` có qua với từng chữ không | Không qua với "Sáng nay mo", "Sáng nay mọ" và "Sáng nay ma". `prove` qua với "Sáng nay mộ" vì chữ đó chứng minh được ở 256 thao tác. Log có `rebuilt=-1`, nên chữ đó không phải chữ Chrome đưa. |
| `cacheFormAtKeys264And271`: ở G5, phím 264 còn giữ thao tác tại 10. Ở phím 271, chứng minh cũ không dùng lại được, thao tác tại 10 đã bỏ và `prove` không qua | Đạt, với lý do từ chối là `typed`, không phải `limit`. |
| `cacheFormProofAtKey264`: chứng minh ở phím 264 lùi về một thao tác của phím 12–14 | Đạt. Chứng minh có dạng (a), lùi 251 thao tác tới phím 13, không phải dạng (b). |

Với mỗi giả thuyết bị bác, test khẳng định bản dựng lại lệch log, nên bộ test xanh vẫn giữ bằng chứng bác giả thuyết đó. Test chỉ chứng minh logic của Lynk Key với một đồ giả khớp log. Các test này không chứng minh Chrome thật trả dạng bộ đệm.

## 7. Telex của Apple

Đối chứng Telex của Apple ra cùng một chữ ở mọi nhịp 30–1 ms trong cả ba app. [`Decisions.md`](../../Decisions.md), mục "Đã cân nhắc và loại bỏ", ghi rằng Telex của Apple gạch chân ở mọi app, tức soạn từ bằng chữ đang soạn (marked text). Theo suy luận, Telex của Apple không dùng vùng thay tính từ `selectedRange` của app, nên vị trí cũ của Chrome không ảnh hưởng tới nó. Chưa có log của Telex của Apple để kiểm điều này.

## 8. Dấu hiệu của lỗi do thời điểm

Các dữ liệu thực tế sau cho thấy lỗi do thời điểm:

- Lỗi chỉ xảy ra khi hai điều cùng đúng. Chrome giữ một câu trả lời cũ lâu hơn 256 thao tác của Lynk Key. Câu trả lời đó cũng trùng vị trí của thao tác cũ nhất còn nhớ.
- Lượt 2 cùng nhịp có câu trả lời cũ dời từ 1 lên 27, nên khoảng cách giữa câu trả lời và thao tác cũ nhất còn nhớ không chạm ranh giới này.
- Ngày 02/12/2026 trên máy M1 Pro, nhịp 1 ms đúng 3/3.
- Lynk Key xử lý mọi phím trong 0,01–1,34 ms (`handle_ns`). Khoảng cách giữa lúc gửi và lúc tới bộ gõ có p50 0,10 ms, max 0,48 ms. Không có hàng đợi tích lại phía Lynk Key.

## 9. Đường dữ liệu từ macOS tới `CursorTracker`

Mỗi phím đi qua các bước sau, đọc từ mã của Lynk Key:

1. IMK gọi `LynkKeyInputController.handle(_:client:)` với đối tượng `IMKTextInput` của phiên gõ. Controller bọc đối tượng đó trong `TimedClient` để đo từng lời gọi (D8: chỉ ghi thời gian, không ghi chữ).
2. `InPlaceComposer.handle` gửi ký tự thường bằng `insertText(_:replacementRange:)` với vùng thay `NSNotFound`. Log của lượt sai có `insertText_us n=278`, tức gần như mọi phím đều có một lời gọi này.
3. Phím thay chữ hỏi `selectedRange()`, rồi đọc tối đa 16 đơn vị trước vị trí đó bằng `attributedSubstring(from:)` (`readBefore`).
4. `CursorTracker` so cặp (vị trí, chữ đọc được) với các trạng thái nó dựng lại được từ lịch sử thao tác (`replaceIfLate`, `prove`, `rebuild`), rồi chọn vùng thay.
5. Lynk Key gửi `insertText(_:replacementRange:)` với vùng thay tính từ đầu văn bản.
6. Bản Debug của lượt sai (`9c3553a`) có `ReplaceDiag.log`. Hàm này hỏi `selectedRange()` thêm một lần sau khi thay (trường `after`). Lần hỏi này nằm ngoài phần đo thời gian, nhưng vẫn là một lời gọi tới Chrome. Mã hiện tại không có lời gọi này (mục 16.1).

## 10. Apple bảo đảm gì

Nguồn là các header `IMKInputSession.h` (trong HIToolbox của SDK), `IMKServer.h`, `NSTextInputClient.h` và trang tài liệu của `NSTextInputClient`. Trang tài liệu của `IMKTextInput` trả lỗi 404, như [`IMKAPINotes.md`](IMKAPINotes.md) đã ghi.

- Apple ghi rằng vị trí trong `selectedRange` và vùng thay tính từ đầu tài liệu. Vùng thay `NSNotFound` nghĩa là chèn tại vùng chọn hiện tại.
- Apple ghi rằng app có thể trả nil hay `NSNotFound`. Chuỗi trả về có thể dài hay ngắn hơn vùng xin. `attributedSubstring(forProposedRange:actualRange:)` của AppKit được phép trả phần giao với tài liệu hay trả nil khi vùng xin nằm ngoài.
- Apple không ghi lời gọi có đồng bộ không, chờ bao lâu và `selectedRange` có phải phản ánh các lần `insertText` bộ gõ đã gửi trước đó không. Không có bảo đảm thứ tự nào giữa `insertText` và một lần `selectedRange` sau đó.
- Apple không ghi IMK chuyển `attributedSubstring(from:)` sang hàm nào của `NSTextInputClient` và chuyển `actualRange` ra sao. Lynk Key không biết chuỗi nhận được bắt đầu ở đâu.

Vì vậy câu trả lời cũ của Chrome không trái với hợp đồng của Apple. Mọi điều Lynk Key biết về độ mới của câu trả lời đều là quan sát hay đọc từ mã của app.

## 11. Chrome 158 trả lời thế nào

Phần này đọc từ mã Chromium ở tag `158.0.8127.109`, chưa đo trên Chrome thật. Nhãn [mã] đánh dấu điều đọc thẳng từ mã, còn nhãn [suy luận] đánh dấu điều suy ra.

- [mã] `selectedRange` trả `_textSelectionRange`. Hàm `attributedSubstringForProposedRange:actualRange:` cắt từ `_availableText`, bắt đầu ở `_availableTextOffset`. Cả ba là bản sao trong `RenderWidgetHostViewCocoa`, ở tiến trình trình duyệt. Cả hai hàm đều không hỏi renderer. Ngoài bản sao thì hàm đọc chữ trả nil.
- [mã] `insertText:replacementRange:` có vùng thay chỉ gửi `ImeCommitText` cho renderer và không đổi bản sao. Renderer áp vùng thay trên DOM lúc nó chạy (`ReplaceTextAndKeepSelection`).
- [mã] `insertText:replacementRange:` với `NSNotFound` sửa bản sao ngay. Hàm gán `_textSelectionRange` = *L* + độ dài chữ và chèn chữ vào `_availableText` tại *L*, với *L* là `_markedRange.location`. Lần chèn này **không** đổi *L*.
- [mã] *L* có hai nhóm chỗ ghi (mục 13). Nhóm thường gặp nhất là `RenderWidgetHostNSViewBridge::SetTextSelection`. Mỗi khi trình duyệt áp một bản chụp vùng chọn từ renderer mà không có chữ đánh dấu, hàm này gán *L* bằng vùng chọn trong bản chụp đó.

Hệ quả [suy luận, chắc ở mức mã] như sau. Gọi *M* là vị trí con trỏ trong bản chụp gần nhất đã áp. Sau mỗi lần chèn ký tự thường, Chrome trả *M* + 1. Chữ trước vị trí đó là (chữ trong bản chụp)[..*M*] + ký tự vừa chèn. Các ký tự chèn liên tiếp chồng ngược tại *M* trong `_availableText`. Với *M* = 0, 2 và 10, quy tắc này cho đúng ba giá trị 1, 3, 11 và đúng dạng chữ mà đồ giả G5 dùng. Quy tắc cũng giải thích vì sao vị trí đứng yên hàng trăm phím và vì sao `after=` luôn bằng câu trả lời trước khi thay.

Ba bản chụp đó ứng với trạng thái thật sau phím 0 (ô trống), sau phím 3 ("Sá", con trỏ 2) và sau phím 11 ("Sáng nay m", con trỏ 10).

## 12. Điều đã chứng minh và điều còn là giả thuyết

| Mệnh đề | Mức bằng chứng |
|---|---|
| Ở phím 271, thao tác cũ nhất còn giữ là "t" tại 11, `isBeforeHistory(11)` sai, nên `late_burst` không chạy. | Đã chứng minh trên logic của Lynk Key (test) và khớp log. |
| Mọi chứng minh trước phím 271 cần thao tác của phím 12–14. Các thao tác này rời bộ nhớ 256 thao tác trước phím 271. | Đã chứng minh trên logic của Lynk Key với đồ giả G5. |
| Chrome trả lời từ bản sao ở tiến trình trình duyệt, không hỏi renderer. | Đọc từ mã Chromium 158, chưa đo. |
| Vị trí cũ là *M* + 1, với *M* là con trỏ trong bản chụp renderer gần nhất đã áp. Chữ là chữ của bản chụp tới *M* cộng ký tự vừa chèn. | Đọc từ mã. Khớp mọi phím hỏi app trong log và khớp test G5. Một lần đọc trên Chrome thật (phím 146) có dạng (b). |
| Trình duyệt chỉ áp ba bản chụp suốt lượt. Bản chụp *M* = 10 đã cũ khoảng 50–55 phím lúc áp. | Suy luận từ log và mã, chưa đo trực tiếp. |
| Vì sao bản chụp tới muộn và hiếm như vậy. | Chưa rõ (mục 14). |
| Chrome có lỗi. | Không có cơ sở. Câu trả lời cũ nằm trong hợp đồng của Apple (mục 10). Mã Chromium tự ghi rằng sửa bản sao là cách vá vòng cho một API đồng bộ. |

## 13. Mọi đường ghi `_markedRange` ở Chrome 158

Mã ghi *L* cả qua setter tự sinh `setMarkedRange:`, không chỉ qua các phép gán thẳng vào biến trong `setMarkedText`. Bảng dưới tính cả hai loại.

**Khai báo và giá trị đầu.**

- [mã] `render_widget_host_view_cocoa.h` khai báo `@property(nonatomic, assign) NSRange markedRange;`, tức thuộc tính đọc ghi. File `.mm` có `@synthesize markedRange = _markedRange;` và chỉ viết tay hàm đọc, nên trình biên dịch sinh `setMarkedRange:` ghi thẳng vào biến.
- [mã] `initWithHost:withHostHelper:` không gán *L*. [suy luận, chắc] Objective-C điền 0 cho biến thực thể khi `alloc`, nên view mới có *L* = {0, 0}.

**Mọi chỗ ghi tìm thấy:**

| Chỗ ghi | Khi nào | Giá trị |
|---|---|---|
| `setMarkedText:selectedRange:replacementRange:`, bốn câu lệnh | Khi có chữ đánh dấu, chủ yếu từ bộ gõ dùng chữ đánh dấu | Điểm đầu vùng thay, con trỏ trong bản sao, giá trị giữ vị trí nhưng đổi độ dài hoặc `NSNotFound` khi chữ rỗng |
| `RenderWidgetHostNSViewBridge::SetTextSelection` | Mỗi bản chụp vùng chọn từ renderer, nếu `hasMarkedText` sai | Vùng chọn của bản chụp |
| `RenderWidgetHostNSViewBridge::SetCompositionRangeInfo` | Mỗi lần renderer báo vùng soạn (`OnImeCompositionRangeChanged`), không điều kiện | Vùng soạn của widget đang hoạt động |

**Các đường đã soát mà không thấy chỗ ghi nào:**

- [mã] `insertText`, `unmarkText`, `cancelComposition`, `finishComposingText`, `keyEvent:` và các hàm focus không ghi *L*.
- [mã] Không có KVC (`setValue:forKey:`, `accessInstanceVariablesDirectly`) trong view, bridge hay `render_widget_host_view_mac.mm`. [suy luận] Nếu thành phần ngoài gọi KVC với khoá `markedRange` thì lời gọi đi qua `setMarkedRange:`. Tài liệu Apple chỉ cho thấy AppKit đọc thuộc tính này.
- [mã] View không có subclass. View chỉ có một phần mở rộng ẩn danh và một category cho dịch vụ hệ thống. Cả hai không chạm *L*.
- Trong Chromium, chỉ test gọi `setMarkedText:` trực tiếp. [suy luận] Ngoài Chromium, mọi lời gọi `setMarkedText:` đi qua `NSTextInputContext`, từ bộ gõ, phím chết, bảng dấu khi giữ phím, đọc chính tả và có thể cả gợi ý chữ.

Lần soát có một giới hạn. Tìm kiếm mã trên GitHub chỉ đánh chỉ mục nhánh main. Các chỗ gọi đã thấy đều đã kiểm lại trong file của tag, nhưng toàn bộ cây mã của tag chưa grep.

**Vòng đời của view:**

- [mã] Mỗi `RenderWidgetHostViewMac` tạo một `RenderWidgetHostNSViewBridge`. Bridge này `alloc` một view mới. Chrome không bao giờ dùng lại view cho widget khác.
- [mã] Khi điều hướng khung chính đổi `RenderViewHost` (đổi tiến trình hay cùng site khi RenderDocument áp dụng), `RenderFrameHostManager::CommitPending` ẩn view cũ và đưa focus sang view mới. View mới có *L* = 0.
- [mã] Popup có view và cửa sổ riêng. Khung con chạy ngoài tiến trình (OOPIF) không có NSView. Bộ gõ đi qua view gốc.
- [suy luận] Đổi tab, focus lại ô hay chuyển ô trong cùng trang dùng lại view cũ. Tuy vậy, mỗi lần như vậy renderer thường gửi bản chụp vùng chọn mới, nên *L* thường đổi theo bản chụp đó.

**Kết luận về vòng đời *L*.** Ở lượt sai, chỉ `SetTextSelection` có thể ghi 2 và 10. Kết luận này là loại trừ từ mã, chưa quan sát trực tiếp.

- `setMarkedText` cần chữ đánh dấu. Lynk Key không tạo chữ đánh dấu (log không có kind `mark`). Log cũng bác khả năng IMK tự đổi lần thay thành `setMarkedText`, vì ở cả 59 lần thay không phải `seed`, `after` bằng câu trả lời trước.
- [mã] `SetCompositionRangeInfo` chỉ chạy khi renderer gửi `WidgetInputHandlerHost.ImeCompositionRangeChanged`. `WidgetBase::UpdateCompositionInfo` chỉ gửi khi vùng soạn hợp lệ (`ShouldUpdateCompositionInfo` trả sai với vùng không hợp lệ). Không có phiên soạn thì `CompositionRange` trả vùng không hợp lệ, không lấy vùng chọn thay vào. Trình duyệt trên Mac luôn xin cập nhật không tức thời (`RequestCompositionUpdates(false, …)`). Comment trong `OnImeCompositionRangeChanged` nói renderer gửi vị trí con trỏ khi không có vùng soạn, nhưng mã của renderer không làm vậy.
- [mã] Giá trị mà `SetCompositionRangeInfo` đưa vào là vùng soạn của view đang hoạt động trong `TextInputManager` (giá trị mặc định là {0, 0}). Đường này chỉ có thể ghi 0 khi một view khác có phiên soạn. Ở lượt này, đường đó không thể ghi 2 hay 10.
- [suy luận] Nếu *L* là `NSNotFound` thì lần chèn một ký tự sẽ làm `selectedRange` trả 0, do phép cộng tràn rồi cắt xuống `int`. Log không có câu trả lời 0.
- Bản chụp *M* = 10 có thể là trạng thái sau phím 11 (con trỏ 10). Bản chụp đó cũng có thể là bước giữa của lần thay (10, 1) ở phím 13 hay 14, khi renderer chọn vùng (10, 11) trước khi chèn (`ReplaceTextAndKeepSelection`). Log không phân biệt được hai trường hợp, vì Lynk Key không hỏi app ngay sau lần áp đó.

## 14. Khi nào trình duyệt áp bản chụp từ renderer

**Đường đi** [mã, trừ chỗ ghi khác]:

1. Trong renderer, `FrameSelection` gọi `Editor::RespondToChangedSelection`, rồi `Editor::SyncSelection` (sự kiện trace `blink` "Editor::SyncSelection"). Đường này gọi `RenderFrameImpl::DidChangeSelection` trong cùng tác vụ với lần sửa chữ.
2. `DidChangeSelection` thoát sớm nếu không đang xử lý sự kiện nhập hay lệnh chọn. `ImeCommitText` và sự kiện phím đều đặt cờ đang xử lý, nên điều kiện này không chặn trường hợp ở đây.
3. `SyncSelectionIfRequired` chỉ gửi khi offset, vùng chọn hay chữ đổi. Chữ đổi ở mỗi phím, nên mỗi phím có một tin `blink.mojom.LocalFrameHost.TextSelectionChanged`.
4. Ở trình duyệt, tin đi qua `RenderFrameHostImpl::TextSelectionChanged`, `RenderWidgetHostImpl::SelectionChanged`, `TextInputManager::SelectionChanged`, `RenderWidgetHostViewMac::OnTextSelectionChanged`, rồi `SetTextSelection` của bridge. Với tab thường, bridge nằm cùng tiến trình, nên bước cuối là lời gọi C++ thẳng trên luồng UI.
5. [suy luận] Tin mojo tới luồng IO, rồi vào hàng tác vụ của luồng UI.

**Hàng đợi và thứ tự:**

- [mã] Ở renderer, `ImeCommitText` và sự kiện phím cùng đi qua một hàng FIFO (`MainThreadEventQueue`). Renderer không gom hay hoãn sự kiện phím tới khung hình kế tiếp.
- [mã] Trong một lần `keyDown`, Chrome gửi `ImeCommitText` có vùng thay trong `interpretKeyEvents:`, trước sự kiện phím. Ký tự thường thì Chrome gửi sau `interpretKeyEvents:`, dưới dạng `kChar` hay `ImeCommitText`.
- [mã] Ở trình duyệt, bơm tác vụ (`message_pump_apple.mm`) gắn nguồn công việc vào `kCFRunLoopCommonModes`. Tác vụ mojo chỉ chạy khi run loop quay trong một chế độ thuộc tập đó.
- [chưa có tài liệu] Apple không ghi AppKit hay IMK chờ bộ gõ trong `interpretKeyEvents:` bằng cách nào. Vì vậy chưa biết tác vụ của Chrome có chạy được trong lúc chờ không.
- [mã, trong các file đã đọc] Không có chỗ nào hãm cập nhật vùng chọn khi phím chưa được xác nhận. `isHandlingKeyDown` không chặn `setTextSelectionText:`.

**Thứ tự có thể xảy ra** [suy luận từ mã]:

- Một bản chụp áp *sau* một lần chèn `NSNotFound` thì kéo vị trí, chữ và *L* về trạng thái của renderer lúc gửi.
- Một lần chèn `NSNotFound` sau đó trả vị trí về *M* + 1 và chồng ký tự tại *M*.
- Bản chụp không mang số thứ tự, nên một bản chụp cũ có thể làm vị trí lùi lại.
- Bản sao không bao giờ cập nhật nửa chừng. Bản chụp ghi đè cả ba trường. Lần chèn `NSNotFound` sửa vị trí và chữ nhưng không sửa *L* và offset. Đây chính là chỗ làm bản sao lệch khỏi văn bản thật.

**Đối chiếu với log:**

| Quan sát | Suy ra |
|---|---|
| Câu trả lời 1 ở phím 3 | *M* = 0. Khi đó hoặc chưa có bản chụp nào, hoặc bản chụp là của ô trống. |
| Câu trả lời 3 từ phím 13 | Trình duyệt áp một bản chụp *M* = 2 (trạng thái sau phím 3) giữa phím 4 và 12. Khoảng này có quãng 8,6 ms trước phím 4. |
| Câu trả lời 11 từ phím 79 | Trình duyệt áp một bản chụp *M* = 10 (trạng thái sau phím 11) giữa phím 65 và 78, tức muộn khoảng 55 phím. Khoảng này có quãng 10,4 ms trước phím 66. |
| 32 lần đọc (0, 11) trả đủ 11 đơn vị khi con trỏ thật ở 102–214 (phím 127–271) | Từ phím 79 tới 278, trình duyệt không áp bản chụp nào, vì một bản chụp bất kỳ cũng đổi *M*. |
| Quãng 10,5 ms trước phím 139 không đổi gì | Quãng dài không đủ để trình duyệt áp bản chụp. |

Các khả năng còn lại:

- **(b) Trình duyệt nhận nhưng áp muộn**, vì luồng UI bận với chuỗi `keyDown` và lời gọi bộ gõ hay vì luồng đó chờ trong một chế độ run loop ngoài tập chung. Khả năng này khớp quãng 8,6 ms. Khả năng này không giải thích được vì sao bản chụp áp ở quãng 10,4 ms lại cũ 55 phím, trong khi hàng FIFO phải áp cả các bản chụp mới hơn.
- **(b′) Renderer xử lý chậm**, nên chính bản chụp đã cũ khi gửi. Khả năng này giải thích bản chụp cũ 55 phím. Nhưng khi đó renderer cũng phải gửi tiếp các bản chụp mới hơn trong khoảng phím 79–278, mà không bản nào được áp.
- **(c) Bản chụp thuộc widget khác.** Khả năng này thấp, vì trang chỉ có một ô nhập.

Chưa khả năng nào giải thích được mọi quan sát, nên nguyên nhân bản chụp áp hiếm và muộn ghi là **chưa rõ**.

## 15. Ảnh hưởng của lời gọi chẩn đoán

Lynk Key gọi `selectedRange` ngoài lần hỏi chính ở hai chỗ:

1. **`ReplaceDiag.log`** chỉ có ở bản Debug của lượt sai. Log ở mục 16.1 không có lời gọi này. Hàm chạy trong `LynkKeyInputController.handleOutsideReentry`, sau `record` và trước khi `handle` trả về, khi `LynkKeyPerfLog` bật và phím đã gửi một vùng thay. Lượt sai có 60 lần gọi như vậy.
2. **`InPlaceComposer.probeField`** có ở mọi bản. Hàm chạy sau lần thay khi ô nhập chưa phân loại xong. Lượt sai có 3 lần, ở phím 3, 13 và 14, mỗi lần 122–150 µs (`probe_ns`). Đây là hành vi thật của Lynk Key, không phải lời gọi chỉ để ghi log.

Ảnh hưởng lên Chrome:

- [mã] `selectedRange` của Chrome chỉ đọc biến, nên không đổi bản sao.
- [suy luận] Lời gọi kéo dài thời gian Chrome nằm trong `keyEvent:` thêm khoảng 0,1–0,15 ms, tức 10–15 % khoảng 1 ms. Nếu tác vụ mojo không chạy được trong lúc chờ bộ gõ (mục 14), bản chụp vì vậy tới còn muộn hơn.

Ảnh hưởng trong Lynk Key: `record` dựng chuỗi log và gọi `os_log` ngay trên đường xử lý phím, trước khi `handle` trả về. Phần dựng chuỗi `extra` chạy trước lúc đo `handle_ns`, nên `handle_ns` hiện đã gồm cả chi phí ghi log. `os_log` không ghi file đồng bộ mà ghi vào bộ đệm của tiến trình. `logd` lưu sau.

## 16. Cách quan sát đã chọn: log của Lynk Key (C) và trace Perfetto (D)

### 16.1 Log của Lynk Key ở giai đoạn 1

**Nguyên tắc.**

- Log không gọi thêm API nào của app. Log không có `ReplaceDiag` (mục 15), nên không có lời gọi `selectedRange` thêm và không có hai trường `after`, `after_expected`. `probeField` giữ nguyên vì là hành vi thật của Lynk Key. Dòng thời gian lời gọi chỉ ghi lại hàm này với nhãn `probe`.
- Log không đổi logic xử lý phím. Mọi bản Debug ghi các trường chẩn đoán trong composer, bất kể `LynkKeyPerfLog`. Bảng ba chế độ ở mục 17.1 liệt kê chính xác thao tác nào có ở chế độ nào.
- Log không có trường `read_match`. Trường `path` cũng không có, vì `kind` cùng với `reject` và `read_len` đã cho biết phím đi đường nào.
- Log chỉ có ở bản Debug và chỉ bật bằng `LynkKeyPerfLog`. Bản Release không chứa chuỗi hay symbol nào của log này (đã kiểm bằng `strings` và `nm` trên bản build Release). Log không ghi chữ và không ghi mã băm của chữ (D8).

**Miền đồng hồ của `NSEvent.timestamp`.**

- Tài liệu Apple chỉ ghi `NSEvent.timestamp` là "thời gian kể từ khi hệ thống khởi động", không nói rõ có tính lúc máy ngủ hay không. `ProcessInfo.systemUptime` khớp `CLOCK_UPTIME_RAW` tới khoảng 0,1 µs.
- Sự kiện tự tạo bằng `CGEvent` có timestamp 0, nên không dùng để kiểm offline được.
- Bằng chứng gián tiếp từ lượt sai: trên máy M3 Max, `CLOCK_MONOTONIC_RAW` (tính cả lúc ngủ) lệch `CLOCK_UPTIME_RAW` khoảng 11,4 ngày. Trong khi đó `t_ns − ev_ns` của cả 282 phím nằm trong khoảng 91–475 µs, luôn dương. Vì vậy `NSEvent.timestamp` gần như chắc chắn thuộc miền không tính lúc ngủ.
- Chưa tách được độ lệch gốc giữa hai đồng hồ khỏi độ trễ thật. Log vì vậy giữ `ev_ns` thô và không in giá trị nào tính từ `ev_ns` với một đồng hồ khác. Báo cáo không gồm độ trễ tới bộ gõ cho tới khi có cách đổi đáng tin.

**Mốc giờ.** Mọi mốc trừ `ev_ns` dùng `PerfLog.now()` (`CLOCK_UPTIME_RAW`, ns).

| Trường | Dòng | Lấy ở đâu |
|---|---|---|
| `t_ns` | `key` | Câu lệnh đầu của `handleOutsideReentry`, sau khi `reentry.key` đã nhận lần gọi |
| `calls` | `key` | Mỗi lời gọi tới app có một mục `loại:start:end` (`sel`, `probe`, `read`, `insert`, `mark`), lấy ngay quanh lời gọi. Trường giữ tối đa 8 mục, `calls_overflow` đếm phần vượt. |
| `slept_ns` | `key` | Tổng thời gian quanh các lần `Thread.sleep` trong `pause` (vòng chờ sau ⌫) |
| `handle_end_ns` | `key` | Câu lệnh đầu của `record()`, khi mọi quyết định và mọi lời gọi tới app của phím đã xong. `handle_ns = handle_end_ns − t_ns`, không gồm chi phí log. |
| `capture_start_ns` | `key` | Trong `PerfLog.capture`, sau bước kiểm log có bật, trước khi dựng `KeyTrace` |
| `capture_end_ns` | `key` | Trong khoá của bộ đệm, ngay sau khi chép xong bản ghi, trước khi cập nhật chỉ số và nhả khoá |
| `handle_last_stmt_ns` | `handle_tail` | Câu lệnh cuối của `LynkKeyInputController.handle`, sau `reentry.key`, trước khi chép bản ghi `handle_tail` |
| `stored_ns` | `handle_tail` | Ngay sau khi chép xong bản ghi `handle_tail`, trong khoá |
| `at_ns` | `drain` | Câu lệnh đầu của `drain()`, trước lần lấy lô đầu tiên, trên luồng chạy lần xả |
| `last_append_ns` | `drain` | Đọc trong khoá lúc bắt đầu xả: mốc bắt đầu của bản ghi cuối đã chép vào bộ đệm (`capture_start_ns` của phím, giờ của sự kiện hay `handle_last_stmt_ns`), không phải lúc chép xong |
| `ev_ns` | `key` | `NSEvent.timestamp` đổi sang ns, giữ thô |

**Mốc cuối của `handle` gắn thẳng với phím.**

- `TraceRing.append` trả về `.stored(seq:)` hay `.dropped(seq:)`. `PerfLog.capture` trả về `seq` của bản ghi phím đã chép hay nil khi log tắt hoặc bản ghi bị bỏ.
- `handle(_:client:)` giữ `seq` đó trong một biến cục bộ của chính lần gọi. Chỉ khi lần gọi đó đã chép một bản ghi phím, câu lệnh cuối của `handle` mới lấy mốc và chép một bản ghi riêng `handle_tail key_seq=<seq của phím>`.
- Lần gọi không tạo bản ghi phím thì không ghi mốc nào. Đó là các lần gọi có event nil, loại event không xử lý, client không phải `IMKTextInput` hoặc phím bị từ chối vì một phím khác đang chạy. Bản ghi phím bị bỏ do tràn cũng không có `handle_tail`. Bản ghi `handle_tail` bị bỏ thì tính vào `dropped`. Phím đó khi ấy không có dòng `handle_tail`.
- Không có giá trị nào mang sang bản ghi sau, nên bản ghi đầu của một ô không bao giờ mang mốc của ô trước hay của app khác.
- **Giới hạn.** `handle_last_stmt_ns` không phải lúc `handle` trả về IMK. Sau mốc này còn bước chép bản ghi `handle_tail` (đo được tới `stored_ns`), bước nhả khoá, phần trả về qua thunk Objective-C và phần IMK gửi trả lời cho app. Các phần đó không đo được từ trong Lynk Key. Log không tạo số thay thế.

**Dòng `drain` và cách phân loại lần xả.**

- Mỗi lần xả ghi một dòng `drain` gồm:
  - `trigger`: `idle`, `half_full`, `deactivate`, `request` hay `quit`;
  - `drain_index` (đếm từ 1 trong tiến trình), `at_ns`, `drain_ns`, `thread` (`main` hay `worker`);
  - `pending_at_start`, `last_append_ns`, `batch`, `first_seq` và `last_seq` của các bản ghi lần xả này đã ghi;
  - `created`, `written`, `dropped`, `pending` (một lần đọc trong khoá, sau khi xả), `lock_contended`, `contended_delta` (số lần bên ghi phải chờ khoá kể từ lần xả trước), `lock_wait_ns_total` và `lock_wait_ns_max`.
- `at_ns` một mình không cho biết lần xả có chen vào loạt phím hay không. Phân loại cần đặt khoảng [`at_ns`, `at_ns + drain_ns`] cạnh các mốc của phím, cùng đồng hồ:
  - **Xả trong lúc xử lý một phím:** khoảng xả giao với [`t_ns`, `handle_last_stmt_ns`] của một phím. Chỉ lần xả trên luồng worker (`idle`, `half_full`) mới có thể rơi vào ca này, vì lần xả trên luồng chính không chạy được khi `handle` đang chạy.
  - **Xả giữa hai phím trong cùng một loạt:** khoảng xả nằm giữa `handle_last_stmt_ns` của một phím và `t_ns` của phím kế tiếp trong cùng ô, với hai phím cách nhau dưới 200 ms. Lần xả `idle` chỉ bắt đầu khi bản ghi cuối đã cũ ít nhất 200 ms, nên chỉ lần xả `half_full` mới rơi vào ca này.
  - **Xả sau khi loạt phím kết thúc:** lần xả bắt đầu sau phím cuối của loạt, tức `at_ns − last_append_ns ≥ 200 ms` hay không còn phím nào sau nó trong ô. Lần xả `request` của script và lần xả `deactivate` thuộc ca này.
  - **Xả do bộ đệm chạm ngưỡng:** `trigger=half_full`. Khi điều kiện "đã 200 ms không có bản ghi mới" cũng đúng, trigger ghi `idle`.
- **Giới hạn của phân loại.** Mốc của phím chỉ có từ lúc `handle` bắt đầu (`t_ns`). Lúc sự kiện tới tiến trình của Lynk Key và lúc IMK nhận kết quả thì không đo được. Vì vậy log không cho biết một lần xả trên luồng worker có làm chậm việc giao phím kế tiếp hay không, chỉ cho biết khoảng xả có chồng lên khoảng xử lý phím hay không. "Loạt phím" ở đây là định nghĩa theo khoảng cách 200 ms giữa các `t_ns`, không phải ranh giới mà script gõ đặt ra.
- **Worker vẫn dùng CPU.** `contended_delta = 0` chỉ cho biết bên ghi không phải chờ khoá. Con số này không chứng minh worker không ảnh hưởng tới hệ thống. Worker dùng CPU khi định dạng và gọi `os_log`. Worker cũng có thể ảnh hưởng tới lập lịch luồng.

**Thống kê lần xả.** `scripts/perf/perf-report.sh` thêm nhóm `diagnostics` khi log có dòng `drain`: `drain_count`, số lần xả theo từng trigger, `drain_batch` (số bản ghi mỗi lần xả), `drain_us`, `drain_contended_delta_sum` và `handle_tail_count`. Nhóm này tính cho cả tiến trình, không lọc theo `--app`. Số lần xả trong một lượt gõ là số dòng `drain` trong log của ô đó, vì `typing/run.sh` cắt log theo từng ô.

**Xả theo từng ô trong `typing/run.sh`.**

- *Vì sao cần.* Worker chỉ tự xả khi đã 200 ms không có bản ghi mới, cộng tối đa một nhịp timer 50 ms và độ trễ lập lịch của QoS utility. Các phím mà script dùng để đọc lại chữ cũng đi qua `handle` và tạo bản ghi. `log show --start` chỉ nhận giờ tới từng giây, nên hai ô bắt đầu trong cùng một giây lấy lẫn dòng của nhau. Tiến trình thử chạy đúng mã `DiagnosticLog` cho thấy điều đó ở 2/15 ô liền nhau. Giờ ghi trên dòng `log show` cũng lệch giờ của shell vài ms, nên không thể so giờ tới mili giây để phân ô.
- *Lúc chạy.* Script gửi `notifyutil -p <bundle ID>.diagnosticDrain` hai lần mỗi ô: trước phím đầu, rồi sau khi đã gõ xong và đọc lại chữ. Mỗi lần, script hỏi lại `log show` tới khi thấy dòng `drain trigger=request` có `at_ns` sau lúc gửi, đo bằng cùng đồng hồ `CLOCK_UPTIME_RAW` (`scripts/selftest/typing/UptimeNs.swift`). `notifyutil` thoát không có nghĩa lần xả đã xong. Bản ghi của ô là các bản ghi có `seq` lớn hơn `created` của lần xả đầu và không lớn hơn `created` của lần xả cuối, cùng tiến trình (`scripts/selftest/typing/CellLog.swift`). Số dòng thấy được cộng số bản ghi bị bỏ phải bằng hiệu hai giá trị `created`; lệch thì ô không có kết quả về log. Script ghi riêng ô có bản ghi bị bỏ (`dropped`). Cả hai trường hợp đều không cho số đo từng phím và không đổi kết quả gõ của ô. `scripts/tests/cell-log-tests.sh` kiểm các ca này offline. Một tiến trình thử chạy 17 ô liền nhau, với cửa sổ log của mỗi ô chứa mọi ô trước nó. Kết quả là mỗi ô giữ đúng và đủ bản ghi của mình.
- *Chặn luồng nào.* Lần xả `request` chạy đồng bộ trên luồng chính của bộ gõ. Lúc đó không có phím nào đang chờ xử lý trong ô vừa xong. Lần xả chặn luồng chính trong khoảng `drain_ns` của chính dòng `drain` đó. Trên máy thật thời gian này là 3,0–10,8 µs, trung vị 4,8 µs, qua 82 lần xả cuối ô (13/12/2026, máy M3 Max).
- *Ảnh hưởng tới lượt sau.* Script chỉ gõ phím đầu của ô sau khi đã thấy dòng của lần xả đầu ô, nên lần xả đã xong trước phím đầu. Lần xả để bộ đệm trống khi ô sau bắt đầu. Đây là điều kiện giống nhau cho mọi ô D-on. Bản Release và bản Debug tắt `LynkKeyPerfLog` không nghe thông báo này, nên ở R và D-off lệnh không có tác dụng.

**Bộ đệm vòng (`TraceRing`) và worker (`DiagnosticLog`).**

- Bộ đệm chứa 4 096 bản ghi, cấp phát một lần khi bật log. Có một bên ghi (luồng chính) và một bên đọc (worker). Mỗi phím tạo hai bản ghi (`key` và `handle_tail`). Các sự kiện `event name=…` cũng đi qua bộ đệm này, nên bộ đệm giữ được thứ tự giữa phím và sự kiện.
- **Đồng bộ bằng `os_unfair_lock`, không lock-free.**
  - Bên ghi thử khoá trước. Nếu phải chờ thì bên ghi đếm số lần chờ, tổng thời gian chờ và thời gian chờ dài nhất.
  - Khi đầy, bên ghi bỏ bản ghi mới và tăng `dropped`, không ghi đè.
  - Worker giữ khoá chỉ để chuyển tối đa 256 bản ghi ra vùng đệm riêng, rồi nhả khoá ngay. Định dạng và `os_log` chạy khi không giữ khoá.
- Worker là một hàng đợi nối tiếp QoS utility với timer 50 ms. Bên ghi không báo hiệu gì cho worker. Ở mỗi nhịp, worker chỉ thử khoá để xem có nên xả không.
- Mọi lần xả chạy trên cùng hàng đợi nối tiếp đó (lần xả đồng bộ dùng `queue.sync`), nên hai lần xả không chạy cùng lúc. Lần lấy lô chuyển bản ghi ra khỏi bộ đệm, nên worker không thể ghi một bản ghi hai lần.
- Lần xả đồng bộ chạy khi IMK gọi `deactivateServer`, ngay trước khi tiến trình thoát theo yêu cầu và khi nhận thông báo Darwin. Tiến trình chết đột ngột (bị kill, crash) thì các bản ghi còn trong bộ đệm bị mất. Dòng `drain` cuối cùng của lượt cho biết còn `pending` bao nhiêu.
- Test chạy song song bên ghi, worker và một luồng đọc bộ đếm cùng lúc, với bộ đệm nhỏ để có tràn. Các test này kiểm tính đúng, không đo hiệu năng. Chúng kiểm các điều sau:
  - `created = written + dropped + pending` đúng ở mọi lần đọc.
  - Worker ghi mỗi bản ghi đúng một lần.
  - `seq` tăng theo thứ tự của bên ghi.
  - Tập `seq` đã ghi và tập đã bỏ không giao nhau và hợp lại đủ 1…`created`.
  - Mỗi `handle_tail` chỉ tới một phím đã ghi trước nó.
- Bên ghi vẫn chép một `String` (bundle ID) và có thể một mảng bên trong kết quả của composer. Chép như vậy chỉ tăng bộ đếm tham chiếu, không cấp phát. Nhận định này suy ra từ cách Swift chép giá trị, chưa đo bằng công cụ đếm cấp phát.

**Chi phí đo offline.** Phép đo là microbenchmark trên bản sao package, không qua IMK và không gồm bản ghi `handle_tail`. Phép đo chạy trên máy M3 Max với build `-Onone` như bản Debug, tải trung bình khoảng 2,3.

| Thành phần | Kết quả | Loại số |
|---|---|---|
| Một lần đọc `PerfLog.now()` | Khoảng 110 ns, trung bình của 1 triệu lần (gồm cả vòng lặp `-Onone`) | Đo |
| Dựng `KeyTrace` + khoá + chép, worker không chạy | p50 0,46 µs, p99 0,58 µs, max 43,7 µs (40 000 lần) | Đo |
| Như trên, worker xả liên tục trên luồng khác (trường hợp xấu nhất) | p50 0,33 µs, p99 0,54 µs; 12 lần phải chờ khoá trong 40 000 lần, chờ lâu nhất 11,2 µs | Đo |
| Worker xả 284 phím (một câu `edit`): định dạng + `os_log` | p50 2,97 ms, max 3,17 ms (20 lần), khoảng 10,5 µs mỗi phím | Đo offline; số trên máy thật đọc từ `drain_ns` |

- Max 43,7 µs và lần chờ khoá 11,2 µs đều vượt ngưỡng 10 µs ở mục 17.4. Ngưỡng đó áp cho số đo trên máy thật trong lượt gõ, không áp cho microbenchmark.
- Chi phí trên máy thật đọc từ `capture_*`, `stored_ns − handle_last_stmt_ns` và dòng `drain` của 82 ô gõ (13/12/2026, máy M3 Max). Chép bản ghi phím có p99 26,7 µs, max 603 µs. Chép bản ghi `handle_tail` có p99 21,9 µs, max 389 µs. Lần xả lâu nhất mất 18,0 ms. Đó là một lần xả `idle` với 454 bản ghi, chạy sau khi loạt phím đã kết thúc.

### 16.2 Trace Perfetto ở giai đoạn 2 (chuẩn bị, chưa ghi)

Trace không quan sát trực tiếp được `SetTextSelection`, `SetCompositionRangeInfo` hay `_markedRange`. Các hàm này không có sự kiện trace ở tag 158. Trace chỉ cho thấy tin nào tới trình duyệt và lúc nào.

**Nhóm trace cần bật** (đọc từ mã ở tag 158, chưa kiểm trên trace thật):

| Nhóm | Cho thấy gì |
|---|---|
| `toplevel` | `ThreadControllerImpl::RunTask` trên mọi luồng; "Receive mojo message" (cùng với `mojom`); `BrowserCrApplication::sendEvent` |
| `toplevel.flow` | Flow vào của tác vụ và của tin mojo |
| `mojom` | Thêm `mojo_interface_method_iid` vào sự kiện nhận |
| `disabled-by-default-mojom` | `mojo::Message::Message` ở phía gửi, có flow; sự kiện của đường kênh liên kết (`ipc_mojo_bootstrap.cc`) |
| `disabled-by-default-toplevel.ipc` | `ipc_hash` trên tác vụ do tin mojo tạo ra |
| `blink` | `Editor::SyncSelection` ở renderer |
| `renderer` | `WidgetBase::UpdateTextInputStateInternal`, `WidgetBase::UpdateCompositionInfo`, `WidgetBase::UpdateSelectionBounds` |
| `input` | `WidgetInputHandlerImpl::DispatchEvent`, `MainThreadEventQueue::HandleEvent`, `RenderWidgetHostImpl::ForwardKeyboardEvent`, `InputRouterImpl::KeyboardEventHandled` |
| `browser` | `RenderWidgetHostViewCocoa::keyEvent` |
| `ime` | `TextInputManager::UpdateTextInputState`, với vùng chọn và vùng soạn trong tham số |
| `latencyInfo` | `LatencyInfo.Flow`, nối một phím từ trình duyệt tới renderer |

**Nhận diện tin.**

- Bản chính thức không đưa tên phương thức vào sự kiện và xáo mã thứ tự tin.
- Sự kiện nhận mang `ipc_hash`, là 8 chữ số hex đầu của SHA-256 trên tên phương thức đầy đủ (`_IpcHash`). Giá trị tính trước: `LocalFrameHost::TextSelectionChanged` = `0x459e64e7`, `WidgetInputHandlerHost::ImeCompositionRangeChanged` = `0xffffbf60`.
- Chuỗi chính xác đưa vào hàm băm lấy từ biến `message_name` của template. Chuỗi này chưa kiểm. Bước đầu của giai đoạn 2 là kiểm hai giá trị này trên một trace thật.
- Ở trace ghi tại máy, `mojo_interface_tag` cho thêm tên interface dạng chuỗi.

**Flow.** Với `disabled-by-default-mojom` cộng `toplevel.flow` (hay `mojom.flow`), sự kiện gửi `mojo::Message::Message` và sự kiện nhận nối với nhau bằng `perfetto::Flow::Global` theo mã nhận diện của tin. Hai tin trên đi trên hai ống khác nhau, nên thứ tự giữa chúng phải đọc từ trace.

**Đối chiếu giờ với log của Lynk Key.**

- Lynk Key dùng `CLOCK_UPTIME_RAW`. `base::TimeTicks` của Chrome trên Mac dựa trên `mach_absolute_time`, cùng gốc với đồng hồ đó trên lý thuyết. Perfetto có thể đổi miền đồng hồ khi xuất trace. Điểm này chưa kiểm.
- Mốc chung đề xuất là giờ của sự kiện phím. Lynk Key ghi `ev_ns` thô từ `NSEvent.timestamp`, còn Chrome đưa giờ gốc của sự kiện vào `LatencyInfo`. Nếu nhóm `latencyInfo` cho thấy được giờ gốc đó thì hai nguồn khớp nhau từng phím. Cách này chỉ dùng được khi miền đồng hồ của `NSEvent.timestamp` đã kiểm (mục 16.1).
- Nếu không thì dùng mốc thô hơn: lát `RenderWidgetHostViewCocoa::keyEvent` phải bao trọn khoảng [`t_ns`, `handle_end_ns`] của cùng phím. Lệch đồng hồ ước lượng từ các cặp đó.

**Chi phí của trace chưa có số.** `builtin_categories.h` gắn nhãn `disabled-by-default-mojom` là chậm. Giai đoạn 2 đo chi phí này trước khi dùng trace để kết luận.

## 17. Thử theo giai đoạn

Mọi lượt là lần chạy chiếm màn hình, gõ câu `edit` trên Chrome ở nhịp 1 ms. Trước khi cài bản khác, ghi `lynkkey-version.sh` và các khoá `defaults`, rồi trả về đúng trạng thái cũ sau lượt đo. Giai đoạn 1 trả lời câu hỏi instrumentation có làm đổi hành vi hay không, không nhằm tìm lại tỉ lệ lỗi. Kết quả của giai đoạn 1 (13/12/2026, máy M3 Max) nằm cạnh từng tiêu chí ở 17.4. Giai đoạn 2 (17.6) chưa chạy và dùng lại các nhóm, thứ tự chạy, cách báo cáo và tiêu chí ở 17.1–17.4.

### 17.1 Các nhóm

Bảng dưới liệt kê thao tác có trong từng chế độ, đọc từ mã. D-off không phải chế độ "không instrumentation". Chế độ này chỉ tắt phần chép bản ghi và ghi log.

| Thao tác | R (Release) | D-off (Debug, tắt `LynkKeyPerfLog`) | D-on (Debug, bật `LynkKeyPerfLog`) |
|---|---|---|---|
| Mức tối ưu khi biên dịch | `-O` | `-Onone` | `-Onone` |
| `t_ns` và hai lần đọc đồng hồ quanh mỗi lời gọi tới app và mỗi `pause` (`ClientCallTimeline`) | Có | Có | Có |
| Signpost (`OSSignposter`) | Tắt (`.disabled`) | Bật | Bật |
| Ghi trường chẩn đoán trong composer: quét `oldest` (tối đa 256 thao tác ở mỗi phím thay chữ), `read_tail_is_last`, các trường của phép chứng minh | Không | Có | Có |
| Đọc đồng hồ cho `handle_end_ns` | Không | Có | Có |
| Dựng `KeyTrace`, `capture_*`, bản ghi `handle_tail`, bản ghi sự kiện | Không | Không | Có |
| Khoá, đo thời gian chờ khoá, chép vào bộ đệm | Không | Không | Có |
| Worker, timer 50 ms, định dạng, `os_log` | Không | Không | Có |
| Xả đồng bộ trên luồng chính (`deactivate`, `request`, `quit`) | Không | Không | Có |

- So D-off với D-on tách đúng phần chép bản ghi, worker và ghi log, vì hai nhóm cùng một bản build và cùng đoạn mã composer.
- So R với D-off lẫn ba yếu tố: mức tối ưu, signpost và các trường chẩn đoán trong composer.
- R phải build từ cùng cây mã với bản Debug. Ở giai đoạn 1, R là bản Release của `5e4b222`, còn D-off và D-on là bản Debug của `5e4b222` cộng phần log của mục 16.1 khi đó chưa commit, nên R không dựng cùng cây với D-off và D-on. Theo diff, phần Release của phần log chỉ khác `5e4b222` ở `ClientCallTimeline`, không khác logic xử lý phím.
- Thời gian đo ở nhóm Debug không bao giờ gộp vào số của bản Release. Bản Release không có số đo thời gian theo phím.

**Chế độ Debug tối giản hơn chưa cần.** Chế độ đó sẽ tắt signpost, `ClientCallTimeline` và các trường chẩn đoán trong composer, để tách ba yếu tố khi R khác D-off. Chế độ này chưa cần. Ở giai đoạn 1, R sai 2/10 và D-off sai 0/10. Chênh lệch này không đạt mức ý nghĩa của 17.4. Chế độ thứ tư chỉ đáng làm khi số đo cho thấy R khác D-off rõ rệt theo tiêu chí ở 17.4. Khi đó cách rẻ hơn là build bản Release có thêm từng phần một, vì mức tối ưu là yếu tố lớn nhất mà một chế độ Debug không tách được.

### 17.2 Thứ tự chạy

- **Đổi giữa R và Debug cần cài lại bộ gõ.** Xen kẽ từng lượt vì vậy tốn công và có thêm rủi ro đăng ký lại nguồn đầu vào. Thứ tự chạy theo khối ABBA: R ×5, Debug ×5, Debug ×5, R ×5. Cách này cân bằng các thay đổi tuyến tính theo thời gian, như máy nóng dần.
- **Đổi giữa D-off và D-on chỉ cần đổi `LynkKeyPerfLog`.** `PerfLog.enabled` chỉ đọc khoá này khi khởi tạo, nên phải khởi động lại tiến trình bộ gõ. Dừng tiến trình bộ gõ có lần làm Chrome không nối lại. Vì vậy trong mỗi khối Debug, D-off và D-on chạy thành khối năm lượt thay vì xen kẽ từng lượt. Thứ tự của hai nhóm đổi chiều giữa hai khối. Giai đoạn 1 chạy R ×5, D-off ×5, D-on ×5, D-on ×5, D-off ×5, R ×5.
- Mỗi lượt dùng tab mới. Cạnh mỗi lượt ghi giờ bắt đầu, `pmset -g therm`, tải trung bình 1 phút và phiên bản Chrome.

### 17.3 Báo cáo theo từng lượt

Mỗi lượt có một dòng gồm:

- thứ tự chạy, nhóm, giờ bắt đầu, trạng thái máy;
- kết quả: đúng, sai hoặc không có kết quả; nếu sai thì các từ sai;
- ở D-on: số phím có câu trả lời cũ, các giá trị *M* và phím đầu của mỗi giá trị, chuỗi dài nhất có câu trả lời cũ, `created` / `written` / `dropped` / `pending` ở dòng `drain` cuối, số lần xả theo trigger và theo bốn ca ở mục 16.1, `batch` và `drain_ns` của từng lần xả, tổng `contended_delta`, p50/p99/max của thời gian instrumentation (`capture_end_ns − capture_start_ns` và `stored_ns − handle_last_stmt_ns`), thời gian xử lý nội bộ và thời gian chờ app. Độ trễ tới bộ gõ không báo cáo cho tới khi miền đồng hồ của `ev_ns` đã kiểm (mục 16.1).

Số đúng/sai gộp chỉ đứng sau bảng từng lượt.

### 17.4 Tiêu chí kết luận, đặt trước khi chạy

- **Chi phí instrumentation (đo trên D-on):** coi là không đáng kể khi cả bốn điều sau đúng:
  - p99 thời gian instrumentation dưới 10 µs, tức 1 % khoảng 1 ms;
  - không lần xả nào thuộc ca "trong lúc xử lý một phím" hay "giữa hai phím trong cùng một loạt" (mục 16.1);
  - không lần chờ khoá nào trong loạt phím (tổng `contended_delta` của các lần xả trong ô bằng 0);
  - `dropped = 0` ở mọi lượt.

  Nếu một điều sai thì báo con số và sửa thiết kế trước khi đi tiếp. Bốn điều này đúng vẫn không chứng minh worker không ảnh hưởng tới hệ thống, vì worker dùng CPU khi xả. Chỉ phép so D-off với D-on trên kết quả gõ mới trả lời câu đó.

  *Kết quả giai đoạn 1* (82 ô D-on lúc rảnh) là ba điều sau đạt, điều đầu không đạt. Trong 536 lần xả, không lần nào rơi vào hai ca trên. Tổng `contended_delta` bằng 0, còn `dropped` và `pending` cuối ô bằng 0 ở mọi ô. Thời gian chép bản ghi phím có p99 26,7 µs, bản ghi `handle_tail` có p99 21,9 µs.
- **Ảnh hưởng lên kết quả (D-off với D-on, R với D-off):** dùng phép kiểm Fisher chính xác hai phía, α = 0,05, trên số lượt sai.
  - Với 10 lượt mỗi nhóm, chỉ chênh lệch lớn mới đạt mức này: 0/10 với 5/10 cho p ≈ 0,033; 0/10 với 4/10 cho p ≈ 0,087; 0/10 với 3/10 cho p ≈ 0,21.
  - Kết quả không đạt mức ý nghĩa thì ghi là "không đủ dữ liệu để kết luận", kèm khoảng tin cậy 95 % (Clopper–Pearson) của tỉ lệ sai ở từng nhóm. Kết quả đó không được ghi là "không có khác biệt". Ví dụ, 0/10 cho khoảng 0–31 %.
  - *Kết quả giai đoạn 1:* R sai 2/10, D-off 0/10, D-on 0/10. R với D-off cho p ≈ 0,47, D-off với D-on cho p = 1, nên không đủ dữ liệu để kết luận. Khoảng tin cậy 95 % là 2,5–55,6 % cho 2/10 và 0–30,8 % cho 0/10. Hai lượt R sai là lượt thứ 28 và 29 trong 30 lượt.
- **Hiện tượng có xuất hiện không:** giai đoạn 2 chỉ có ý nghĩa nếu ít nhất một lượt D-on có câu trả lời cũ kéo dài (*M* đứng yên qua nhiều phím hỏi app). Nếu không lượt nào có thì dừng và báo lại trước khi đổi điều kiện.
  - *Kết quả giai đoạn 1:* không ô D-on nào có. Chuỗi dài nhất các dòng `replace` liên tiếp cùng vị trí `sel` là 8–10 dòng ở mỗi ô, so với khoảng 190 phím ở lượt sai đã chẩn đoán. Giai đoạn 2 vì vậy chưa chạy.

### 17.5 Xác suất 10 lượt đều đúng

- Nếu mỗi lượt sai với xác suất *p* và các lượt độc lập thì xác suất 10 lượt đều đúng là (1 − *p*)^10. Với *p* = 1/3, giá trị này là (2/3)^10 ≈ 0,0173, tức khoảng 1,7 %.
- **Con số 1,7 % dựa trên một giả định yếu.**
  - *p* = 1/3 lấy từ 1 lượt sai trong 3 lượt; khoảng tin cậy 95 % của tỉ lệ đó là 0,8 %–90,6 %.
  - Với *p* = 0,2, xác suất 10 lượt đều đúng là 10,7 %. Với *p* = 0,1 là 34,9 %. Với *p* = 0,05 là 59,9 %.
  - Lượt ngày 02/12/2026 trên máy M1 Pro đúng 3/3, nhưng đó là máy khác, nên không gộp được.
  - Vì vậy một nhóm 0/10 sai không đủ để nói instrumentation hay kiểu build đã làm mất lỗi.
- **Giả định độc lập có thể sai.** Các lượt dùng chung một tiến trình Chrome và cùng một tiến trình bộ gõ. Máy nóng dần theo thời gian. Tải nền cũng thay đổi. Lỗi vì vậy có thể dồn cụm, chẳng hạn khi trạng thái của Chrome sau một lượt làm lượt sau dễ sai hơn. Dồn cụm làm phép kiểm Fisher đánh giá sai mức chắc chắn. Thứ tự ABBA giảm ảnh hưởng của trôi theo thời gian, nhưng không loại được phụ thuộc giữa các lượt liền nhau. Khi đọc kết quả, người đọc xem các lượt sai cả theo vị trí trong thứ tự chạy.

### 17.6 Giai đoạn 2 và phần mở rộng

- **Giai đoạn 2** chạy D-on có trace và D-on không trace xen kẽ, 5 lượt mỗi nhóm.
  - Áp dụng cùng tiêu chí ở 17.4 cho chi phí của trace.
  - Kiểm `ipc_hash`, flow và cách đối chiếu giờ ở 16.2.
- **Mở rộng (chưa làm).** Các ô đổi tab, đổi ô nhập, chuyển từ Telex của Apple và điều hướng chỉ chạy khi giai đoạn 1 và 2 đã xác định được đường ghi *L* và thời điểm áp bản chụp.

### 17.7 Bảy câu hỏi và giai đoạn trả lời chúng

| Câu hỏi | Hiện có | Giai đoạn trả lời |
|---|---|---|
| Ai ghi 0, 2, 10 | Chỉ `SetTextSelection` khả dĩ, theo loại trừ từ mã (mục 13). Chưa quan sát trực tiếp. | 2: chỉ thấy `TextSelectionChanged`, không thấy `ImeCompositionRangeChanged`, quanh lúc *M* đổi. Trace vẫn không cho thấy chính lần ghi. |
| Ghi lúc nào | *M* = 2 giữa phím 4 và 12; *M* = 10 giữa phím 65 và 78 | 1 khoanh theo phím hỏi app ở lượt D-on có câu trả lời cũ (giai đoạn 1 chưa có lượt nào như vậy). 2 cho giờ tin tới. |
| Renderer gửi lúc nào | Chưa có dữ liệu | 2 |
| Trình duyệt nhận và áp lúc nào | Chưa có dữ liệu; lượt sai cho thấy không áp bản nào từ phím 79 tới 278 | 2 cho giờ nhận. Giờ áp chỉ suy ra được, vì `SetTextSelection` không có sự kiện trace. |
| Chữ và vùng chọn trong bản sao có lệch nhau không | Có, theo mã: chèn `NSNotFound` sửa vị trí và chữ nhưng không sửa *L* và offset | Đã trả lời bằng mã. Giai đoạn 1 chưa kiểm được trên Chrome thật, vì không ô D-on nào có câu trả lời cũ kéo dài. |
| Log làm đổi nhịp đáng kể không | Ba trong bốn điều của 17.4 đạt. Riêng p99 thời gian chép bản ghi là 26,7 µs, vượt ngưỡng 10 µs. Tỉ lệ lỗi khi tắt và bật log là 0/10 với 0/10, chưa đủ để kết luận. | 1 |
| Đủ bằng chứng kết luận nguyên nhân chưa | Chưa | Sau giai đoạn 2 |

## 18. Rủi ro về hiệu năng và riêng tư

- **Đổi chính hiện tượng đang đo.** Mỗi lời gọi thêm tới Chrome chiếm luồng chính của Chrome lúc đang xử lý phím (mục 15), nên log chẩn đoán không có `after`. Trace D cũng tốn thời gian trên luồng UI, nên lượt có trace ghi riêng điều kiện.
- **Chi phí trong Lynk Key.** Mục 16.1 ghi chi phí đo offline và trên máy thật. Trên máy thật p99 vượt ngưỡng 10 µs của mục 17.4, nên chưa coi chi phí là không đáng kể. Khoá `os_unfair_lock` không lock-free, nên bên ghi vẫn có thể phải chờ nếu worker đang giữ khoá.
- **Riêng tư.** Log không ghi chữ hay mã băm của chữ. Trace Perfetto có thể chứa URL và tên trang, nên trace thô nằm ở `build/` và không đưa lên repo. Bundle ID và giờ của từng phím vẫn có ở log Debug như hiện nay. D8 chỉ cho phép điều đó ở bản Debug khi bật `LynkKeyPerfLog`.
- **Không làm lệch số đo đã công bố.** Số của lượt chẩn đoán không gộp vào bảng của [`Compatibility.md`](../Compatibility.md).

## 19. Hướng sửa (chưa bàn)

Chưa đề xuất sửa D11 hay đổi kiến trúc cho tới khi biết trình duyệt áp bản chụp khi nào (mục 14 và 17). `Decisions.md` mục "Đã cân nhắc và loại bỏ" đã loại hai hướng. Hướng thứ nhất là nâng giới hạn lịch sử thao tác của D11. Hướng thứ hai là giữ vị trí tự theo dõi với mọi câu trả lời lùi không chứng minh được trong loạt phím dồn. Test `ChromeStaleReplayTests` ở G5 dùng được để kiểm một bản sửa sau này.

## Nguồn

Chromium, tag `158.0.8127.109`:

- `render_widget_host_view_cocoa.mm` (`selectedRange`, `attributedSubstringForProposedRange:actualRange:`, `setTextSelectionText:offset:range:`, `setMarkedText:selectedRange:replacementRange:`, `insertText:replacementRange:`, `keyEvent:wasKeyEquivalent:`, `initWithHost:withHostHelper:`): https://github.com/chromium/chromium/blob/158.0.8127.109/content/app_shim_remote_cocoa/render_widget_host_view_cocoa.mm
- `render_widget_host_view_cocoa.h` (khai báo thuộc tính `markedRange`): https://chromium.googlesource.com/chromium/src/+/refs/tags/158.0.8127.109/content/app_shim_remote_cocoa/render_widget_host_view_cocoa.h
- `render_widget_host_ns_view_bridge.mm` (`SetTextSelection`, `SetCompositionRangeInfo`, nơi tạo view): https://chromium.googlesource.com/chromium/src/+/refs/tags/158.0.8127.109/content/app_shim_remote_cocoa/render_widget_host_ns_view_bridge.mm
- `render_frame_impl.cc` (`DidChangeSelection`, `SyncSelectionIfRequired`, `kExtraCharsBeforeAndAfterSelection`): https://github.com/chromium/chromium/blob/158.0.8127.109/content/renderer/render_frame_impl.cc
- `render_frame_host_manager.cc` (`CommitPending`): https://chromium.googlesource.com/chromium/src/+/refs/tags/158.0.8127.109/content/browser/renderer_host/render_frame_host_manager.cc
- `message_pump_apple.mm` (chế độ run loop của bơm tác vụ): https://chromium.googlesource.com/chromium/src/+/refs/tags/158.0.8127.109/base/message_loop/message_pump_apple.mm

Chromium nhánh main:

- `input_method_controller.cc` (`ReplaceTextAndKeepSelection`): https://github.com/chromium/chromium/blob/762791643905dab4661e4194e4796c499d322d98/third_party/blink/renderer/core/editing/ime/input_method_controller.cc
- Commit đổi điểm chèn: https://github.com/chromium/chromium/commit/b151c4051d2abfb28eb3bd886326086772885b41

Apple:

- `NSTextInputClient`: https://developer.apple.com/documentation/appkit/nstextinputclient
