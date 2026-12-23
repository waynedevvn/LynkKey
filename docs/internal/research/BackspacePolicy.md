# Cách xử lý ⌫ trong từ đang gõ: bốn phương án trên mọi âm tiết

Trang này so bốn cách xử lý ⌫ trong từ đang gõ trên mọi âm tiết engine của Lynk Key nhận. Đây là cơ sở của D32 (Backspace). Người bảo trì và người góp mã đọc trang trước khi bàn lại D32 hay D26 (Gõ đúp phím dấu). Bộ gõ khác làm gì và người dùng đã nói gì nằm ở [`TypingCorrectionHabits.md`](TypingCorrectionHabits.md). Sửa chữ ở mức câu (sau dấu cách, quay xa hơn) nằm ở [`EditingTypedText.md`](EditingTypedText.md).

## Hiện trạng (20/12/2026)

- **D32 theo cách xoá chữ kèm dấu, vì đó là phương án duy nhất cho kết quả ⌫ chỉ phụ thuộc chữ đang hiện.** Từ đang gõ và từ đã nằm trong app trông như nhau trên màn hình, vì Lynk Key thay chữ tại chỗ, không gạch chân (D13 (Gạch chân là đường lui cuối cùng)). ⌫ trên từ đã nằm trong app đi thẳng tới app. App xoá chữ cuối cùng mọi dấu trên chữ đó. Cách xoá chữ kèm dấu cho cùng kết quả ở cả hai chỗ. Cách đặt lại dấu cho kết quả khác ở 675 âm tiết: "hoà" đang gõ ⌫ ra "hò", còn "hoà" đã nằm trong app ⌫ ra "ho".
- **Cách đặt lại dấu làm hỏng thói quen xoá tới chữ sai rồi gõ lại.** Đây là cách sửa của người quen app thường và các bộ gõ xoá chữ kèm dấu (UniKey, OpenKey, EVKey). Với lỗi lỡ phím dấu, thói quen này ra đúng ở 12.845 trên 12.975 ca với cách xoá chữ kèm dấu, nhưng chỉ ở 7.645 ca với cách đặt lại dấu. Ví dụ, với cách đặt lại dấu, "hoá" ⌫ rồi `a` lại ra "hoá", vì dấu dời sang "o" rồi lại về "a".
- **Cách đặt lại dấu chỉ hơn ở lỗi nhầm nguyên âm cuối.** Ví dụ, "hoà" ⌫ `e` ra "hoè" vì dấu còn lại. Ở loại lỗi này, cách đặt lại dấu cần trung bình 2,39 phím, còn cách xoá chữ kèm dấu cần 2,52.
- **Cách hoàn tác phím của iOS và cách bỏ dấu trước bị loại.** Cả hai cho kết quả ⌫ phụ thuộc lịch sử phím hoặc khác ⌫ của app ở hầu hết dạng chữ có dấu (mục 3).
- **Với mọi luật ⌫, cách sửa ngắn nhất cho lỡ phím dấu và nhầm dấu chỉ cần một phím.** Gõ z để bỏ dấu, gõ phím dấu đúng để đổi dấu.

## 1. Bốn phương án

- **Xoá chữ kèm dấu (D32 hiện nay).** ⌫ xoá chữ cuối đang hiện. Dấu thanh nằm trên chữ đó thì mất theo, nằm trên chữ khác thì giữ nguyên chỗ ("hoà" ⌫ → "ho", "toán" ⌫ → "toá"). Đây là cách của UniKey, bamboo, Gõ Nhanh, XKey và OpenKey ([`TypingCorrectionHabits.md`](TypingCorrectionHabits.md) mục 1.1). App cũng tự làm như vậy khi ⌫ trên chữ đã có.
- **Đặt lại dấu.** ⌫ xoá chữ cuối đang hiện. Dấu thanh thuộc về âm tiết nên còn lại khi từ còn nguyên âm và chuyển sang chỗ đúng theo luật đặt dấu ("hoà" ⌫ → "hò", "toán" ⌫ → "toá").
- **Hoàn tác phím.** ⌫ bỏ tác dụng của phím vừa gõ, trừ khi phím đó đặt dấu lên chính chữ cuối thì xoá chữ đó ("toans" ⌫ → "toan", "tosan" ⌫ → "toá", "hoaf" ⌫ → "ho", "cass" ⌫ → "cá"). Đây là luật suy ra từ Telex của iOS 26.5. Luật này cho đúng 14 ca ⌫ đã đo trên iOS ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4.1 và 4.2). Với ba ⌫ liên tiếp trở lên, luật chỉ là ngoại suy, chưa đo.
- **Bỏ dấu trước.** ⌫ bỏ dấu thanh khi từ có dấu, từ không có dấu thì xoá chữ cuối ("toán" ⌫ → "toan", "toan" ⌫ → "toa"). Chưa bộ gõ nào trong số đã kiểm làm vậy. Phương án này có trong phép so vì nó sửa được lỗi lỡ phím dấu bằng một ⌫.

## 2. Tiêu chí

1. **Kết quả ⌫ chỉ phụ thuộc chữ đang hiện.** Người gõ không thấy từ nào đang gõ và từ nào đã nằm trong app, vì chế độ thay tại chỗ không gạch chân (D13). D20 (Thêm dấu cho từ đã gõ) chỉ đọc lại từ ở phím chữ cái hay phím dấu, nên ⌫ trên từ đã nằm trong app đi thẳng tới app. Một luật ⌫ đạt tiêu chí này khi cho cùng kết quả với mọi lịch sử phím ra cùng dạng chữ và với ⌫ của app trên cùng chữ đó.
2. **Thói quen sửa của người gõ ra đúng.** Phép đo xét hai thói quen. Thói quen iOS tin rằng ⌫ bỏ đúng phím vừa gõ. Thói quen xoá tới chữ sai bấm ⌫ tới chữ sai đầu tiên, gõ lại phần còn lại, rồi gõ phím dấu nếu dấu vẫn sai.
3. **Số phím để sửa xong.** Phép đo tính số phím ít nhất từ chữ sai tới chữ người gõ muốn theo hai cách. Cách thứ nhất bắt đầu bằng phím tốt nhất, cách thứ hai bắt đầu bằng ⌫.
4. **Số lần Lynk Key phải thay chữ khi ⌫** (N3 (Ít lời gọi vào ứng dụng đích)). ⌫ luôn đi thẳng tới app, vì app Chromium tự xoá cả khi bộ gõ đã nhận phím. Muốn kết quả khác chữ cuối bị xoá thì Lynk Key phải thay thêm chữ trước đó.

Phép đo có tính hai tính chất sau nhưng không dùng chúng để chọn phương án. "⌫ xoá chữ cuối đang hiện" đúng với cả hai cách xoá chữ, nên không phân biệt được chúng. "Kết quả ⌫ không phụ thuộc kiểu đặt dấu" diễn lại mô hình "dấu thuộc âm tiết" của cách đặt lại dấu. Với cách xoá chữ kèm dấu, kiểu đặt dấu đổi chữ trên màn hình ("hoà" hay "hòa"), nên kết quả ⌫ khác nhau vẫn suy được từ chữ đang hiện.

## 3. Kết quả theo tiêu chí

Phép đo chạy trên 15.571 dạng chữ engine nhận là âm tiết hoàn chỉnh. Trong đó 12.975 dạng có dấu thanh (mục 6).

| Tiêu chí | Xoá chữ kèm dấu (D32) | Đặt lại dấu | Hoàn tác phím | Bỏ dấu trước |
|---|---|---|---|---|
| 1. Dạng chữ có ⌫ cho kết quả khác nhau theo lịch sử phím hay khác ⌫ của app, trên 12.600 dạng có từ hai lịch sử trở lên | 0 | 675 | 11.200 | 12.600 |
| ⌫ trong từ đang gõ khác ⌫ của app trên cùng chữ, trên 12.975 âm tiết có dấu, kiểu mới | 0 | 675 | 11.025 | 12.975 |
| Như dòng trên, kiểu cũ | 0 | 1.425 | 11.400 | 12.975 |
| 4. Số ⌫ Lynk Key phải thay chữ khi xoá hết 12.975 từ có dấu (49.255 chữ), kiểu mới | 0 | 5.635 | 14.130 | 12.975 |
| Số ⌫ để xoá hết 12.975 từ có dấu đang gõ | 49.255 | 49.255 | 62.605 (ngoại suy) | 62.230 |
| Âm tiết có ⌫ giữ hay bỏ dấu khác nhau giữa kiểu mới và kiểu cũ | 375 | 0 | 375 | 0 |
| Âm tiết mất dấu sau một ⌫ dù vẫn còn nguyên âm, kiểu mới | 675 | 0 | 11.700 | 12.975 |

Một số ví dụ:
- Ở tiêu chí 1 với cách đặt lại dấu, "oá" đang gõ ⌫ ra "ó", còn "oá" đã nằm trong app ⌫ ra "o". Với cách hoàn tác phím, "ais" ⌫ ra "ai" nhưng "asi" ⌫ ra "á". Ca cùng dạng đã đo trên iOS: `toans⌫` → toan, `tosan⌫` → toá. Với cách bỏ dấu trước, "á" đang gõ ⌫ ra "a", còn app xoá hết chữ.
- Ở kiểu cũ, D32 không đặt lại dấu còn lại theo kiểu cũ ("hoàn" ⌫ ra "hoà", không phải "hòa"), nên vẫn khớp ⌫ của app ở mọi âm tiết. Đây là hệ quả đã chấp nhận của D32.
- Số ⌫ để xoá hết từ chỉ tính cho từ đang gõ. Từ đã nằm trong app thì app tự xoá, như nhau ở mọi phương án.

## 4. Số phím để sửa xong, theo từng loại lỗi

Bốn loại lỗi lấy từ ma trận ở [`EditingTypedText.md`](EditingTypedText.md) và từ các ca ở [`CompetitorComparison.md`](CompetitorComparison.md) mục 4.2. Phép đo dựng mỗi loại lỗi trên mọi âm tiết phù hợp.

- **Lỡ phím dấu:** người gõ muốn một từ không dấu nhưng lỡ gõ thêm một phím dấu ("ngoan" thành "ngoán").
- **Nhầm dấu:** người gõ gõ một phím dấu khác với dấu muốn ("toàn" thành "toán").
- **Nhầm nguyên âm cuối:** người gõ gõ nhầm nguyên âm cuối rồi mới đặt dấu ("hoè" thành "hoà").
- **Gõ đúp phím dấu:** người gõ lỡ gõ phím dấu hai lần ("cá" thành "cas").

Mỗi ô ghi bốn số theo thứ tự xoá chữ kèm dấu (D32) / đặt lại dấu / hoàn tác phím / bỏ dấu trước.

| Loại lỗi | Số ca | Ít phím nhất, bắt đầu bằng phím tốt nhất | Ít phím nhất khi bắt đầu bằng ⌫ | Số ca thói quen iOS ra đúng | Số ca thói quen xoá tới chữ sai ra đúng |
|---|---|---|---|---|---|
| Lỡ phím dấu | 12.975 | 1 / 1 / 1 / 1 | 2,90 / 2,95 / 1,20 / 1,00 | 0 / 0 / 11.025 / 12.975 | 12.845 / 7.645 / 1.950 / 1.730 |
| Nhầm dấu | 51.900 | 1 / 1 / 1 / 1 | 3,05 / 3,05 / 2,20 / 2,00 | 0 / 0 / 44.100 / 51.900 | 51.380 / 51.380 / 7.800 / 6.920 |
| Nhầm nguyên âm cuối | 10.335 | 2,52 / 2,39 / 3,56 / 4,05 | 2,55 / 2,44 / 3,56 / 4,05 | 150 / 150 / 5.370 / 9.805 | 10.335 / 9.905 / 5.115 / 0 |
| Gõ đúp phím dấu | 12.975 | 2 / 2 / 1 / 2 | 2 / 2 / 1 / 2 | 0 / 0 / 12.975 / 0 | 12.840 / 12.840 / 1.950 / 12.840 |

Cách đọc bảng:

- Ở lỗi lỡ phím dấu và lỗi nhầm dấu, mọi phương án đều sửa được bằng một phím. Lỡ phím dấu thì gõ z, nhầm dấu thì gõ phím dấu đúng. Thói quen xoá tới chữ sai cần trung bình 4,64 phím cho lỡ phím dấu và 5,63 phím cho nhầm dấu.
- **Cách đặt lại dấu làm hỏng thói quen xoá tới chữ sai khi phần còn lại vẫn có nguyên âm.** Lỡ phím dấu trên "ngoan" ra "ngoán". Người gõ xoá "án" rồi gõ lại "an". Cách đặt lại dấu dời dấu sang "o" khi xoá "á", nên kết quả lại là "ngoán". Ở lỗi nhầm nguyên âm cuối, "oé" ⌫ `a` ra "oá" với cách đặt lại dấu, rồi phím `s` gõ thêm thành gõ đúp và ra "oas".
- Thói quen xoá tới chữ sai cũng hỏng ở 130 ca lỡ phím dấu, 520 ca nhầm dấu và 135 ca gõ đúp với mọi phương án. Đó là các từ có "oo" như "xoong", vì gõ lại "oo" ra "ô". Lỗi này thuộc cách dựng thói quen trong phép đo, không thuộc luật ⌫.
- **Hai cách xoá chữ chỉ khác nhau khi chữ bị xoá mang dấu và từ còn nguyên âm.** Ở lỗi lỡ phím dấu có dấu nằm ở chữ cuối (1.950 ca, như "hoà" lẽ ra là "hoa"), khi bắt đầu bằng ⌫, cách xoá kèm dấu cần 2,34 phím, còn cách đặt lại dấu cần 2,69. Ở lỗi nhầm nguyên âm cuối có dấu nằm ở chữ cuối (5.115 ca, như "hoà" lẽ ra là "hoè"), cách xoá kèm dấu cần 3,10 phím, còn cách đặt lại dấu cần 2,88.
- Năm ca không sửa được trong sáu phím ở ba phương án là "nghiêng" cộng phím dấu gõ đúp. D26 khôi phục từ thành "nghieengs", dài hơn 7 chữ (D33 (Độ dài từ)). Đây không phải hệ quả của luật ⌫.

## 5. Kết luận

- **D32 theo cách xoá chữ kèm dấu.** Lý do của D32 ("Lynk Key chỉ có một bộ đệm là chữ đang hiển thị") đúng với cả hai cách xoá chữ. So với cách đặt lại dấu, cách xoá chữ kèm dấu:
  - cho cùng kết quả với ⌫ của app ở mọi âm tiết, thay vì khác ở 675 âm tiết kiểu mới và 1.425 âm tiết kiểu cũ;
  - giữ đúng thói quen xoá tới chữ sai ở thêm 5.200 ca lỡ phím dấu và 430 ca nhầm nguyên âm cuối;
  - không cần thay chữ khi ⌫, thay vì 5.635 lần;
  - tốn thêm trung bình 0,13 phím ở lỗi nhầm nguyên âm cuối khi sửa bằng ít phím nhất, vì phải gõ lại phím dấu ("hoà" ⌫ `e` ra "hoe", cần thêm `f`).
- **Loại cách hoàn tác phím** vì trái tiêu chí 1 ở 11.200 trên 12.600 dạng chữ. Cách này cũng không làm được với từ đã nằm trong app, vì từ đó không có phím nào để hoàn tác. Thế mạnh của nó ở lỗi lỡ phím dấu và lỗi gõ đúp nằm ở chính lịch sử phím mà Lynk Key không giữ.
- **Loại cách bỏ dấu trước** vì trái tiêu chí 1 ở mọi dạng chữ có dấu. Cách này cũng làm hỏng thói quen xoá tới chữ sai (chỉ đúng 1.730 trên 12.975 ca lỡ phím dấu) và kém nhất ở lỗi nhầm nguyên âm cuối (4,05 phím).
- **Z và phím dấu đúng là cách sửa ngắn nhất ở mọi luật ⌫.** Hai cách này cần một phím, còn thói quen xoá tới chữ sai cần 4,64 và 5,63 phím. Dù luật ⌫ là gì, người gõ biết hai cách này thì có lợi.

Quan sát ngoài phạm vi ⌫: ở 400 dạng chữ có chữ ư gõ bằng một phím w (D23 (w → qu chỉ ở VNI)), phím gõ sau ⌫ cho kết quả khác nhau theo cách gõ chữ ư ("ứa" ⌫ rồi `o` ra "uớ" hay "ứo"). Trạng thái này có cả khi không bấm ⌫ ("uwo" → uơ, "wo" → ưo), nên không do luật ⌫.

## 6. Phương pháp

- **Lệnh:** `LYNKKEY_PROOF=1 swift test -c release --package-path Packages/LynkKeyEngine --filter BackspacePolicyProofTests`. Bốn phương án nằm trong `BackspacePolicyProofTests.swift`: `lynkkey` là `VietEngine.backspace` thật, `keepTone` dựng lại cách đặt lại dấu trên engine thật, `undo` và `toneFirst` sửa trạng thái của engine sau lời gọi đó. Đo ngày 30/11/2026 trên máy M3 Max, macOS 27.2.1, Swift 6.4.2, cấu hình D15 (Cài đặt mặc định), kiểu Telex, kiểu đặt dấu mới trừ các dòng ghi kiểu cũ. Lần chạy mất khoảng 3 phút.
- **Kiểm mô hình:** test `modelsReproduceMeasuredResults` chạy 14 ca ⌫ đã đo trên iOS và trên Lynk Key ([`CompetitorComparison.md`](CompetitorComparison.md) mục 4.1 và 4.2), các ca đọc từ mã của nhóm xoá chữ kèm dấu ([`TypingCorrectionHabits.md`](TypingCorrectionHabits.md) mục 1.1) và các ví dụ trích trong trang này. Mọi mô hình đều ra đúng mọi ca.
- **Âm tiết:** phép đo tìm âm tiết theo chiều rộng trên các phím chữ, nên mỗi dạng chữ ứng với chuỗi phím ngắn nhất. Phép tìm chỉ giữ các tiền tố không dấu mà luật chính tả của Lynk Key (D31) còn nhận, giữ dạng hoàn chỉnh, rồi thêm từng phím dấu.
- **Lịch sử phím (tiêu chí 1):** với mỗi âm tiết có dấu, phép đo đặt phím dấu vào mọi vị trí sau nguyên âm đầu (D28 (Đặt dấu tự do)), cộng thêm cùng chữ đó đã nằm trong app. Với chữ đã nằm trong app, ⌫ xoá ký tự cuối như app. Phím chữ hay phím dấu gõ sau đó đọc lại từ theo D20.
- **Thói quen (tiêu chí 2):** thói quen iOS là ⌫ cho lỡ phím dấu và gõ đúp, ⌫ rồi phím dấu đúng cho nhầm dấu, hai ⌫ rồi nguyên âm và phím dấu cho nhầm nguyên âm cuối. Thói quen xoá tới chữ sai dựng trên cách xoá chữ kèm dấu rồi chạy lại trên từng phương án.
- **Số phím ít nhất (tiêu chí 3):** phép đo tìm theo chiều rộng, tối đa sáu phím. Bảng phím gồm ⌫, năm phím dấu, z và các phím chữ của từ người gõ muốn. Mọi số trung bình tính đều trên các dạng chữ, không theo tần suất từ trong văn bản. Các tiêu chí chọn phương án đếm số dạng chữ trái tiêu chí, nên không phụ thuộc cách tính trung bình này.
