# Cửa sổ của app chủ: API Apple cho sidebar, thanh công cụ, tiêu đề và giới hạn cỡ

Cửa sổ Cài đặt của app chủ dựng theo System Settings (D9 (Giao diện)). File này ghi API nào của Apple làm việc gì cho sidebar, thanh công cụ, tiêu đề và cụm Lùi/Tiến. Cửa sổ không có cụm Lùi/Tiến (D9). Mỗi ý có nguồn. File cũng giải thích vì sao Lynk Key dựng cửa sổ như hiện nay. Mã nằm ở `SettingsWindow` (`Apps/LynkKey/Sources/SettingsWindow.swift`). Mục 6 ghi cách giữ giới hạn cỡ của một cửa sổ AppKit có nội dung SwiftUI, như cửa sổ Báo lỗi (`ReportWindowController.makeWindow`, `Apps/LynkKey/Sources/ReportWindow.swift`). Số đo giao diện nằm ở [`docs/internal/research/SystemSettingsReference.md`](SystemSettingsReference.md). Người góp mã đọc file này khi đổi bố cục cửa sổ Cài đặt hay cỡ của một cửa sổ có `NSHostingController`.

## Hiện trạng (20/12/2026)

- **Cửa sổ có `NSHostingController` lấy giới hạn cỡ từ nội dung SwiftUI** (mục 6). Khi `NSHostingController` là `contentViewController` của cửa sổ, nó tự cập nhật `contentMinSize` và `contentMaxSize` của cửa sổ, nên giá trị đặt thẳng trên cửa sổ không giữ được. Cửa sổ Báo lỗi đặt giới hạn trong `.frame` của view gốc và dùng `sizingOptions = [.minSize, .maxSize]`. Trên bản Release `66a34e2` và một máy M3 Max, cửa sổ giữ rộng 640 pt khi kéo cạnh phải, cạnh dưới và góc, khi phóng to và với ba lệnh tiling đã thử. Phép kéo cạnh trái chưa có kết luận. Màn hình 13 inch và các chế độ tiling khác chưa kiểm.
- **Sidebar cố định bằng split view của chính app** (mục 1). Scene SwiftUI chứa một `NSSplitViewController` do app tạo (`SettingsSplitViewController`). Mục sidebar không thu gọn được và có độ dày tối thiểu bằng độ dày tối đa. Sidebar và trang vẫn là view SwiftUI trong `NSHostingController`. App không với vào view nào do SwiftUI dựng.
- **SwiftUI không có API khoá sidebar của `NavigationSplitView`** (mục 2). Độ rộng cột chỉ là "ưu tiên", còn `columnVisibility` chỉ là "điều khiển bằng mã". Chỉ mục tài liệu SwiftUI và `SwiftUI.swiftinterface` không có API nào khác.
- **Tiêu đề trang là `navigationTitle` của hệ thống** và nằm ở mép trái thanh công cụ, như System Settings. macOS không có placement nào để thay tiêu đề bằng view tự vẽ (mục 3).
- **Trang không có mục nào trên thanh giữ thanh bằng `ToolbarSpacer(.flexible)`**. API này có từ macOS 26 và nằm ở nhánh không có ô tìm của `PageSearch`. Khi trang không có mục nào, SwiftUI bỏ thanh công cụ và cửa sổ đổi dáng khi chuyển trang. Apple không có API đặt chiều cao thanh hay giữ thanh khi không còn mục. Số đo cho thấy `toolbar(.visible, for: .windowToolbar)` và `.unified(showsTitle: true)` không có tác dụng (mục 3, "Chiều cao thanh công cụ"). macOS 14–25 không có `ToolbarSpacer`, nên thanh có lẽ co lại ở các trang đó. Điểm này chưa kiểm và là hệ quả đã chấp nhận của D9.
- **Ô tìm sidebar là `NSSearchField` cỡ lớn**, vì `searchable(placement: .sidebar)` cần sidebar của `NavigationSplitView` (mục 4).
- **Cửa sổ không có cụm Lùi/Tiến**, vì bốn trang không cần cụm này (D9). Nếu cần, cụm là một `ControlGroup` kiểu `.navigation` ở `ToolbarItemPlacement.navigation`. App phải tự giữ lịch sử vì SwiftUI không có và phải thêm lệnh trong menu View. Tiêu đề trang nằm sau cụm (mục 3, 5).
- Phiên bản macOS ghi trong file là phiên bản Apple ghi trên trang tài liệu. D1 (Nền tảng) đặt tối thiểu macOS 14, nên API cần macOS 15 trở lên phải có `if #available`.

Mỗi ý trong file mang một nhãn nguồn:
- **[Tài liệu]** là trang tài liệu API của Apple.
- **[HIG]** là Human Interface Guidelines.
- **[WWDC]** là bản ghi lời phiên WWDC.
- **[SDK]** là phần đọc từ `SwiftUI.swiftinterface` và header AppKit (macOS SDK 27.2). Nhãn này chỉ chứng minh API có hay không và dẫn comment trong header.
- **[Đo trên app thử]** là số đo trên app thử ném đi với ID riêng, không phải Lynk Key. App thử của mục 1 nằm ở `build/probe-fixed-sidebar/`, app thử của mục 6 nằm ngoài repo.
- **[Đo của Lynk Key]** là số đo trên Lynk Key, kèm bản, máy và số lượt.
- **[Suy luận, cần kiểm chứng]** là điều Apple không viết thẳng và chưa đo.
- **[Chưa kiểm]** là điều chưa đo, chưa tra, nên không rút kết luận.

## 1. Sidebar cố định: `NSSplitViewController` của app

Lynk Key dùng các API AppKit sau:
- [Tài liệu] `NSSplitViewItem(sidebarWithViewController:)` (macOS 10.11+) tạo sidebar có sẵn "the ability to collapse and expand on split view size changes". `canCollapse` mặc định là `true`. https://developer.apple.com/documentation/appkit/nssplitviewitem/init(sidebarwithviewcontroller:)
- [Tài liệu] `canCollapse` (macOS 10.10+) "determines whether a **user interaction** can collapse the child view controller". `canCollapseFromWindowResize` (macOS 10.14+) chỉ áp cho thu gọn do co cửa sổ. Vì "Setting `canCollapse` for sidebars resets this value to that new value", giá trị này phải đặt sau `canCollapse`. Độ dày đặt bằng `minimumThickness`/`maximumThickness` (macOS 10.11+). https://developer.apple.com/documentation/appkit/nssplitviewitem/cancollapse
- [Tài liệu] `NSSplitViewController.toggleSidebar(_:)` (macOS 10.11+) thu gọn hoặc mở sidebar đầu tiên. Lynk Key giữ hành động này luôn tắt. https://developer.apple.com/documentation/appkit/nssplitviewcontroller/togglesidebar(_:)
- [Tài liệu] `NSHostingController.sceneBridgingOptions` (macOS 14+) chọn phần nào của cửa sổ do hosting controller quản lý. Trang đặt `[.toolbars, .title]`, còn sidebar đặt rỗng.
- [WWDC] Phiên WWDC22 "Use SwiftUI with AppKit" cho thấy Shortcuts dùng `NSSplitViewController` của AppKit, với sidebar viết bằng SwiftUI trong `NSHostingController`. https://developer.apple.com/videos/play/wwdc2022/10075/

[Đo trên app thử] Đo ngày 06/11/2026 trên macOS 27.2, qua Accessibility, lấy `scripts/selftest/settings-window/Reference.swift` làm chuẩn:

| Cấu hình | Sidebar giữ 232 (kéo, bấm đúp, `AXSplitter`, đổi cỡ) | Thanh công cụ, tiêu đề, Lùi/Tiến so với chuẩn | ⌘[ ⌘] trong menu View | Ô tìm sidebar |
|---|---|---|---|---|
| Scene `Window` SwiftUI + `NSViewControllerRepresentable` bọc split view, `.searchable(placement: .sidebar)` | có | khớp | chạy | lên thanh công cụ |
| Như trên + `NSSearchField` `controlSize = .large` (lề 10) | có | khớp | chạy | Lệch chuẩn 1–2 pt. Gõ "upd" lọc còn một mục. |
| `NSWindow` do app tạo | có | khớp | **không chạy**, vì `focusedSceneValue` không tới cửa sổ AppKit. Menu View thêm "Show Tab Bar" và "Show All Tabs". | lên thanh công cụ |
| `NSWindow` do app tạo + `NSToolbar` AppKit (`sidebarTrackingSeparator`, nhóm `isNavigational`) | có | Lùi/Tiến lệch | không chạy | lên thanh công cụ |
| `NSWindow` do app tạo, đường chia để AppKit tự quản | có | khớp | không chạy | con trỏ đổi cỡ hiện ở đường chia |

- Lynk Key dùng cấu hình thứ hai. Con trỏ ở đường chia là mũi tên thường nhờ `splitView(_:effectiveRect:forDrawnRect:ofDividerAt:)` trả `.zero`.
- Trong 20 lần đổi cỡ cửa sổ 740 ↔ 976 trên app thử, mỗi lần mất trung vị 9,7 ms, tối đa 22,2 ms. Sidebar không lệch lần nào. File không có số so sánh với `NavigationSplitView`.
- [Đo của Lynk Key] Sidebar cố định đã kiểm trên cửa sổ thật bằng `scripts/selftest/settings-window/run.sh` (trang `sidebar-fixed`, [`docs/internal/UIChecks.md`](../UIChecks.md)).

## 2. Vì sao không dùng `NavigationSplitView`

- [Tài liệu] `navigationSplitViewColumnWidth(_:)` "Sets a **fixed, preferred** width", còn bản `min:ideal:max:` là "flexible, preferred". Tài liệu của cả hai bản ghi "Only some platforms enable resizing columns. If you specify a width that the current presentation environment doesn't support, SwiftUI may use a different width". Trang `NavigationSplitView` viết rằng nó "does its best to accommodate the preferences that you specify, but might make adjustments". https://developer.apple.com/documentation/swiftui/view/navigationsplitviewcolumnwidth(_:), https://developer.apple.com/documentation/swiftui/navigationsplitview
- [Tài liệu] `init(columnVisibility:sidebar:detail:)` "enables **programmatic control** of the sidebar's visibility". Trang `NavigationSplitViewVisibility` viết "Some platforms don't respect every option". Không câu nào nói binding này chặn người dùng thu gọn sidebar. https://developer.apple.com/documentation/swiftui/navigationsplitviewvisibility
- [Tài liệu] `navigationSplitViewStyle` (`.balanced`, `.prominentDetail`) chỉ đổi cách cột chi tiết co giãn khi sidebar ẩn hay hiện. https://developer.apple.com/documentation/swiftui/navigationsplitviewstyle
- [SDK] SDK không có API nào khác để khoá sidebar.
- [Đo của Lynk Key] Cửa sổ Cài đặt dựng bằng `NavigationSplitView` vẫn cho kéo đường chia dù độ rộng cố định. Kéo đường chia có thể thu gọn sidebar mà không có cách mở lại.
- [HIG] Hai trang Sidebars và Split views khuyên cân nhắc cho phép ẩn sidebar. Nếu cho ẩn thì "Provide multiple ways to reveal hidden panes". System Settings không cho thu gọn sidebar (số đo ở `SystemSettingsReference.md`), nên Lynk Key theo System Settings và không cần lệnh mở lại. https://developer.apple.com/design/human-interface-guidelines/sidebars, https://developer.apple.com/design/human-interface-guidelines/split-views
- Cách khoá sidebar của `NavigationSplitView` bằng cách tìm `NSSplitView` mà nó dựng dựa trên cấu trúc bên trong SwiftUI không công bố, nên D9 đã loại cách này. Chặn thu gọn bằng `columnVisibility` không có tài liệu nào ủng hộ, nên Lynk Key loại hướng này mà không đo.
- [WWDC] Ở phiên WWDC22 "What's new in SwiftUI", Apple nói System Settings dựng bằng SwiftUI, "built using the navigation split view and stacks". Apple không nói sidebar của nó cố định bằng cách nào. https://developer.apple.com/videos/play/wwdc2022/10052/

## 3. Thanh công cụ, tiêu đề, Lùi/Tiến

### Chiều cao thanh công cụ

Mục này trả lời một câu hỏi. Khi không có cụm Lùi/Tiến (D9), làm sao để các trang không có mục nào trên thanh vẫn giữ thanh cao 52 với tiêu đề lớn ở mép trái, như trang Ứng dụng và System Settings? Ba trang đó là Gõ phím, Thông minh và Cập nhật & hỗ trợ. Số đo của System Settings nằm ở `SystemSettingsReference.md`.

Trên macOS 26 trở lên, `ToolbarSpacer(.flexible)` đặt ở trang không có mục giữ được thanh (ứng viên 2 trong bảng dưới). API mà Apple thiết kế để hiện thanh (`toolbar(.visible, for: .windowToolbar)`) không có tác dụng khi đo. Trên macOS 14–25 chưa có cách nào đã đo.

Số đo khi trang không có mục nào trên thanh:
- [Đo của Lynk Key] Lượt đo ngày 13/11/2026 chạy trên macOS 27.2, máy M1. Ba trang đó không có thanh công cụ (ax-check báo "toolbar: missing"). Nút đóng ở 8,8 thay vì 18,18. Tiêu đề thành chữ tiêu đề cửa sổ nhỏ, tâm y 15,3 thay vì 26. Trang Ứng dụng có "+" và ô tìm nên giữ thanh đầy đủ, vì vậy cửa sổ đổi dáng khi chuyển trang. Khung cửa sổ không đổi (740×560 trước và sau khi chuyển), nên tiêu chí "đổi trang không đổi khung" ở dưới không phân biệt được các ứng viên. Số đo trên app thử `NavigationSplitView` cho cùng kết quả (`SystemSettingsReference.md`, mục "Hành vi SwiftUI khác hệ thống", ý "Nút sidebar").

Kết luận từ tài liệu (13/11/2026):
- **Thanh cao với tiêu đề cùng hàng là của cửa sổ có thanh công cụ.** Apple tả hai loại cửa sổ, loại có thanh công cụ và loại chỉ có thanh tiêu đề.
  - [SDK] Trong `NSWindow.h`, `toolbarStyle` ghi "Specifies how the titlebar area of the window should appear **when the window displays an NSToolbar**", còn `NSWindowToolbarStyleUnified` ghi "The window title will appear inline with the toolbar when visible". https://developer.apple.com/documentation/appkit/nswindow/toolbarstyle-swift.property
  - [WWDC] Phiên WWDC25 "Build an AppKit app with the new design" nói: "Windows with toolbars now use a larger radius … Titlebar-only windows retain a smaller corner radius, wrapping compactly around the window controls." https://developer.apple.com/videos/play/wwdc2025/310/
- **Không có API đặt chiều cao thanh hay giữ thanh khi không còn mục.** `SwiftUI.swiftinterface`, header AppKit, tài liệu, HIG và các phiên WWDC dẫn trong mục này đều không có API như vậy. SwiftUI dựng thanh từ các mục, theo `toolbar(content:)` "Populates the toolbar or navigation bar with the specified items". Apple không ghi SwiftUI làm gì khi không còn mục nào. https://developer.apple.com/documentation/swiftui/view/toolbar(content:)
- **API duy nhất nói về chuyện cả thanh có hiện hay không là `toolbar(_:for:)` với `.windowToolbar`**. Giá trị `.visible` chỉ là gợi ý (ứng viên 1 dưới đây).
- **Không có mục thật, hữu ích nào cho mọi trang** (mục "Mục thật cho mọi trang" dưới đây). Mục thật duy nhất mà System Settings dùng là cụm Lùi/Tiến. D9 không dùng cụm này.

Bảng dưới ghi các ứng viên đã xét. Một ứng viên "đạt" khi ba trang ra giống trang Ứng dụng: có thanh, nút đóng ở 18,18, tâm y tiêu đề 26 và đổi trang không đổi khung.

| # | Ứng viên | Tài liệu nói | Có từ | Loại | Kết quả |
|---|---|---|---|---|---|
| 1 | `.toolbar(.visible, for: .windowToolbar)` trên trang (`SettingsDetail`, trong host có `.toolbars`) và trên gốc scene (`SettingsWindow`) | "Specifies the visibility of a bar managed by SwiftUI"; `.windowToolbar`: "The placement for the containing window's toolbar"; "Depending on the specified bars, the requested visibility may not be able to be fulfilled"; `Visibility.visible`: "The element may be visible … a hint or preference, rather than a mandatory assertion". Ví dụ của Apple chỉ có `.hidden`. https://developer.apple.com/documentation/swiftui/view/toolbar(_:for:), https://developer.apple.com/documentation/swiftui/toolbarplacement/windowtoolbar, https://developer.apple.com/documentation/swiftui/visibility/visible | macOS 13. macOS 15 đổi tên thành `toolbarVisibility(_:for:)`. Tên cũ chỉ mang nhãn đổi tên, không có hạn bỏ ([SDK]), nên không cần `if #available`. | API có thiết kế | **Đo 13/11: không có tác dụng.** Ba trang vẫn mất thanh, nút đóng ở 8,8, tâm y tiêu đề 15,3. Kết quả khớp tài liệu, vì `.visible` chỉ là gợi ý và tài liệu chỉ tả cách ẩn. AppKit cũng không ghi thanh không có mục thì cao bao nhiêu. |
| 1b | Như 1, thêm `.windowToolbarStyle(.unified(showsTitle: true))` cho scene `Window` | "A window toolbar style which displays its toolbar and title bar inline". https://developer.apple.com/documentation/swiftui/unifiedwindowtoolbarstyle | macOS 11 | API có thiết kế | **Đo 13/11: không có tác dụng**, như ứng viên 1. Kiểu thanh chỉ áp khi cửa sổ có `NSToolbar` (theo header dẫn ở trên). Trang Ứng dụng cho thấy `.automatic` đã cho kiểu unified có tiêu đề cùng hàng. |
| 2 | `ToolbarSpacer(.flexible)` ở trang không có mục (nhánh không có ô tìm của `PageSearch`), trong `if #available(macOS 26, *)` | "A standard space item in toolbars. A space item creates visual breaks in the toolbar between items." https://developer.apple.com/documentation/swiftui/toolbarspacer | macOS 26 | Cách vá. Đây là mục giữ chỗ, dù là mục chuẩn của hệ thống, không có control và không có nền kính. Trang Ứng dụng dùng mục này để đẩy ô tìm sang phải. | **Đo 13/11: đạt, đang dùng.** Ở cả bốn trang, nút đóng ở 18,18, tiêu đề ở x 236, tâm y 26 và đổi trang không đổi khung. Thanh chỉ chứa mục khoảng trống, mục mà Accessibility không thấy. Cửa sổ có thanh với một mục khoảng trống, như trang Ứng dụng. macOS 14–25 không có `ToolbarSpacer`, nên thanh có lẽ vẫn co ở đó. Ứng viên này mới thử trên macOS 27.2. |
| 3 | Mục tự làm rỗng, ví dụ `ToolbarItem { Color.clear.frame(width: 1, height: 1) }` | Không có tài liệu cho mục rỗng. macOS 26 đặt nền kính chung sau mục; nền này bỏ được bằng `sharedBackgroundVisibility(.hidden)`. https://developer.apple.com/documentation/swiftui/toolbarcontent/sharedbackgroundvisibility(_:) | macOS 11 (bỏ nền: macOS 26) | Cách vá, kém hơn 2. Mục là view tự làm và có thể hiện với trợ năng như một mục trống. | **Đo 13/11: đạt**, như ứng viên 2. Ứng viên này có thể đạt cả trên macOS 14–25, nhưng chưa đo. Lynk Key không dùng vì đây là view giả (D9). |
| 4 | `NSToolbar` của AppKit gắn vào cửa sổ (`view.window` của `SettingsSplitViewController`). Trang chỉ bắc cầu `.title`. "+" và ô tìm của trang Ứng dụng viết lại bằng `NSToolbarItem` và `NSSearchToolbarItem`. | `NSHostingSceneBridgingOptions.toolbars` ghi "Toolbars populated in this manner **overwrite any toolbar set on the window using AppKit**." https://developer.apple.com/documentation/swiftui/nshostingscenebridgingoptions/toolbars. Apple không ghi host gốc mà scene `Window` tạo có bắc cầu thanh hay không. | macOS 11 | API có thiết kế, nhưng hai bên cùng đặt thanh và tài liệu không ghi kết quả. Cách này phải viết lại trang Ứng dụng. Trên app thử, cửa sổ AppKit có `NSToolbar` đã cho Lùi/Tiến lệch (mục 1). | Không đo, vì ứng viên 2 đã đạt. Kết quả không đoán trước được, vì SwiftUI có thể ghi đè thanh của app. |
| 5 | `.unifiedCompact` | "similar to unified, but with a more compact vertical sizing". https://developer.apple.com/documentation/swiftui/unifiedcompactwindowtoolbarstyle | macOS 11 | API có thiết kế, sai việc | Loại, không đo. Trang Ứng dụng cũng thấp đi và lệch chiều cao 52 của System Settings. Trang không có mục vẫn không có thanh (suy luận). |
| 6 | `.expanded` | "displays its title bar area above the toolbar". https://developer.apple.com/documentation/swiftui/expandedwindowtoolbarstyle | macOS 11 | sai việc | Loại, không đo. Tiêu đề lên hàng riêng, khác System Settings. |
| 7 | `toolbarBackground(.visible, for: .windowToolbar)` (macOS 13), `toolbarBackgroundVisibility` (macOS 15) | "Specifies the preferred visibility of backgrounds on a bar managed by SwiftUI". https://developer.apple.com/documentation/swiftui/view/toolbarbackgroundvisibility(_:for:) | macOS 13 / 15 | Sai việc, vì API này chỉ chỉnh nền của một thanh đã có. | Loại, không đo. API này không đổi gì (suy luận). |
| 8 | `toolbar(removing:)`, `ToolbarDefaultItemKind` | "Remove a toolbar item present by default". Kiểu này chỉ có `.sidebarToggle` (macOS 14), `.title` (macOS 15) và `.search` (macOS 26). Không có API thêm mục mặc định. https://developer.apple.com/documentation/swiftui/view/toolbar(removing:), https://developer.apple.com/documentation/swiftui/toolbardefaultitemkind | macOS 14 | sai việc | Loại, không đo. API này không đổi gì (suy luận). |
| 9 | `navigationSubtitle` (`NSWindow.subtitle`) | "A secondary line of text that appears in the title bar of the window". https://developer.apple.com/documentation/appkit/nswindow/subtitle | macOS 11 | thêm nội dung, không phải mục thanh | Loại, không đo. Không tài liệu nào nói phụ đề làm thanh cao lên. System Settings không có phụ đề. Thêm phụ đề thì cần artboard. |
| 10 | `NSTitlebarAccessoryViewController` | "manages a custom view … in the title bar–toolbar area of a window". https://developer.apple.com/documentation/appkit/nstitlebaraccessoryviewcontroller | macOS 10.10 | Cách vá, phải với vào `NSWindow` | Loại, không đo. Cách này thêm một dải dưới thanh tiêu đề, còn tiêu đề vẫn nhỏ và nút đóng vẫn ở 8,8 (suy luận). |
| 11 | `titlebarSeparatorStyle`, `NSToolbar.displayMode`, `windowToolbarFullScreenVisibility`, `windowToolbarLabelStyle` | Bốn API lần lượt chỉnh vạch ngăn dưới thanh, cách hiện nhãn mục, thanh khi toàn màn hình và kiểu nhãn mục. https://developer.apple.com/documentation/appkit/nswindow/titlebarseparatorstyle, https://developer.apple.com/documentation/appkit/nstoolbar/displaymode-swift.property, https://developer.apple.com/documentation/swiftui/windowtoolbarfullscreenvisibility | macOS 11 / 15 | sai việc | Loại, không đo. Các API này không đổi gì (suy luận). |
| 12 | Tiêu đề tự vẽ (`PageTitle`, `.principal`) | `ToolbarItemPlacement.title` và `.largeTitle` không có trên macOS (ý "Tiêu đề" dưới đây). | — | D9 cấm tự vẽ tiêu đề | Loại, vì D9 cấm tự vẽ tiêu đề. |

Mục thật cho mọi trang là lựa chọn sản phẩm, không phải mục giữ chỗ. Các khả năng đã xét như sau.
- Ở System Settings, mọi pane đã đo chỉ có cụm Lùi/Tiến và tiêu đề trên thanh (`SystemSettingsReference.md`). System Settings giữ thanh nhờ Lùi/Tiến.
- Nút trợ giúp bị loại. [HIG] Trang Buttons viết "Use a help button within a view, not in the window frame. For example, avoid placing a help button in a toolbar". Lynk Key cũng không có sách trợ giúp; menu Help có "Setup Guide…" và "Report a Problem…". https://developer.apple.com/design/human-interface-guidelines/buttons
- Ô tìm trên thanh ở mọi trang bị loại, vì nó trùng ô tìm sidebar. Trang Ứng dụng có ô tìm riêng của nó.
- File không đề xuất mục trạng thái. [Tài liệu] `ToolbarItemPlacement.status` (macOS 11) ghi "Status items are informational in nature … In macOS …, the system places status items in the center of the toolbar". https://developer.apple.com/documentation/swiftui/toolbaritemplacement/status. Nội dung có thể đặt ở đó là Lynk Key đang bật hay không, nhưng banner "Lynk Key chưa được bật" trong trang đã làm việc này (D9). System Settings cũng không có mục như vậy. Mục này đổi nội dung, nên cần artboard và cần người dùng chọn.
- Ba trang chỉ có toggle, picker và nút gắn với một hàng ("Change…", "Uninstall…"), nên không có hành động cấp trang nào để đưa lên thanh.
- [HIG] Trang Settings viết "use a noncustomizable toolbar that remains visible", cho cửa sổ cài đặt có thanh nút chuyển pane. Câu này ủng hộ thanh ổn định giữa các trang nhưng không nói cách làm. https://developer.apple.com/design/human-interface-guidelines/settings

[Đo của Lynk Key] Lượt đo ngày 13/11/2026 chạy trên macOS 27.2, máy M1. Mỗi ứng viên 1, 1b, 2, 3 có một lượt mở cửa sổ thật, cộng thêm một lượt không có ứng viên nào. Mã của từng ứng viên đúng như cột "Ứng viên". Mỗi lượt đọc trên bốn trang xem có thanh hay không (AX), khung nút đóng, x và tâm y của tiêu đề, khung cửa sổ trước và sau khi đổi trang, rồi chụp ảnh cả cửa sổ. Lynk Key dùng ứng viên 2 vì ứng viên 1, dù là API có thiết kế, không có tác dụng, còn ứng viên 3 là view giả. D9 ghi luật thanh cao như nhau và hệ quả trên macOS 14–25. Lượt `run.sh` thường kiểm luật này ở mọi trang. Vì thanh chỉ có khoảng trống không hiện với AX, ax-check đọc chiều cao thanh qua vị trí nút đóng ("toolbar height (close button y)", `checkToolbarHeight`).

### Tiêu đề và chỗ đặt nút

Tiêu đề:
- [Tài liệu] Trang `navigationTitle` viết: "on macOS, the primary destination's title is used as the window title in the titlebar, Windows menu and Mission Control." https://developer.apple.com/documentation/swiftui/view/navigationtitle(_:)
- [WWDC] Phiên WWDC20 "Adopt the new look of macOS" nói kiểu unified "supports the new inline title, which is placed at the leading edge of the toolbar, next to the sidebar". https://developer.apple.com/videos/play/wwdc2020/10104/
- [HIG] Trang Settings viết: "Update the window's title to reflect the currently visible pane." https://developer.apple.com/design/human-interface-guidelines/settings
- [Tài liệu] Trên macOS không có chỗ hợp lệ cho tiêu đề tự vẽ. `ToolbarItemPlacement.title` và `.largeTitle` chỉ có trên iOS/iPadOS/Mac Catalyst, còn `toolbarTitleDisplayMode(_:)` "has no effect on macOS". https://developer.apple.com/documentation/swiftui/toolbaritemplacement/title, https://developer.apple.com/documentation/swiftui/view/toolbartitledisplaymode(_:)
- [Tài liệu] Ở `toolbarRole`, giá trị `.automatic` trên macOS là `.editor`, còn `.browser` và `.navigationStack` không có trên macOS. https://developer.apple.com/documentation/swiftui/toolbarrole

Chỗ đặt nút:
- [Tài liệu] Trang `ToolbarItemPlacement.navigation` viết: "the forward and back buttons of a web browser are navigation actions. In macOS …, the system places navigation items in the leading edge of the toolbar **ahead of the inline title if that is present**." https://developer.apple.com/documentation/swiftui/toolbaritemplacement/navigation
- [WWDC] Phiên WWDC20 nói: "back and forward … belong to the leading edge of the window … they can't be moved out of this title-leading position."
- [HIG] Trang Toolbars viết "Elements that let people return to the previous document and show or hide a sidebar appear at the far leading edge, followed by the view title" và "Make every toolbar item available as a command in the menu bar." https://developer.apple.com/design/human-interface-guidelines/toolbars
- [Tài liệu] `ControlGroup` (macOS 12+) "displays semantically-related controls in a visually-appropriate manner for the context". https://developer.apple.com/documentation/swiftui/controlgroup

Lùi/Tiến:
- [SDK] SwiftUI không có API lịch sử Lùi/Tiến cho split view. `NavigationStack` chỉ có Lùi. Trang đã xoá khỏi ngăn xếp thì mất luôn. https://developer.apple.com/documentation/swiftui/navigationstack
- Apple không ghi System Settings làm Lùi/Tiến thế nào.
- [Đo của Lynk Key] Khi có cụm ở `.navigation`, thanh và tiêu đề đúng chuẩn System Settings. Nếu gắn `.toolbar` của cụm lên trang trong cột chi tiết thì đổi trang làm mục dựng lại, nên cụm phải gắn quanh trang. AXPress trên Lùi/Tiến trả lỗi -25205 dù vẫn chạy (System Settings trả 0). Mục gắn theo trang (như ứng viên 2 ở "Chiều cao thanh công cụ") cũng dựng lại khi đổi trang.

Kiểu cửa sổ (tham khảo):
- [Tài liệu] `ToolbarDefaultItemKind.title` (macOS 15+) dùng với `toolbar(removing:)` thì ẩn tiêu đề mà cửa sổ vẫn giữ tên. Phiên WWDC24 "Tailor macOS windows with SwiftUI" nói về tên đó: "it will be used by accessibility". Lynk Key dùng tiêu đề hệ thống nên không cần API này. https://developer.apple.com/documentation/swiftui/toolbardefaultitemkind/title, https://developer.apple.com/videos/play/wwdc2024/10148/
- [Tài liệu] Trang `WindowResizability.automatic` viết: "`Settings` windows use the `contentSize` strategy, while all others use `contentMinSize`." Lynk Key dùng scene `Window` với `.windowResizability(.contentSize)`. https://developer.apple.com/documentation/swiftui/windowresizability
- [HIG] Trang Settings khuyên "Restore the most recently viewed pane". Lynk Key không làm theo, vì cửa sổ Cài đặt chỉ có năm mục và lần nào cũng mở ở mục Gõ phím.

## 4. Ô tìm ở sidebar: `NSSearchField` thay `searchable`

- [Tài liệu] Trang `SearchFieldPlacement.sidebar` (macOS 12+) viết: "In macOS the search field appears as a sticky header in the sidebar, attached to the toolbar. If a sidebar isn't available … SwiftUI uses automatic placement instead." https://developer.apple.com/documentation/swiftui/searchfieldplacement/sidebar
- [Đo trên app thử] Khi không có `NavigationSplitView`, ô tìm này lên thanh công cụ (mục 1).
- Lynk Key dùng `NSSearchField` (`SidebarSearchField`) trong `safeAreaInset` ở đầu sidebar, với lề chuẩn 10. Cỡ `.large` đặt ở cả phía AppKit (`controlSize`) lẫn phía SwiftUI (`.controlSize(.large)`).
- [Đo trên app thử] Chiều cao của `NSSearchField` theo `controlSize` (`intrinsicContentSize`) là mini 16, small 20, regular 24, large 28, extraLarge 36.
- Lúc mở cửa sổ, Lynk Key đặt tiêu điểm vào danh sách bằng `focused(_:)` khi danh sách hiện ra, vì `defaultFocus` không có tác dụng trong hosting controller này. Lệnh Edit › Find (⌘F) đưa tiêu điểm vào ô tìm bằng `makeFirstResponder(_:)`. https://developer.apple.com/documentation/swiftui/view/focused(_:), https://developer.apple.com/documentation/appkit/nswindow/makefirstresponder(_:)

## 5. Lệnh trên thanh menu

- [Tài liệu] Trang `CommandGroupPlacement.sidebar` viết: "By default, this group includes the following commands in macOS: Show/Hide Sidebar, Enter/Exit Full Screen." https://developer.apple.com/documentation/swiftui/commandgroupplacement/sidebar
- [Tài liệu] Trang `SidebarCommands` viết: "These commands are optional and can be explicitly requested". https://developer.apple.com/documentation/swiftui/sidebarcommands
- [Tài liệu] `CommandGroup(replacing:)` thay toàn bộ nhóm, nên thay nhóm `.sidebar` sẽ bỏ cả mục toàn màn hình. https://developer.apple.com/documentation/swiftui/commandgroup/init(replacing:addition:)
- [HIG] Về menu View, HIG ghi: "Show/Hide Sidebar — In a window that includes a sidebar, toggles the sidebar's visibility." https://developer.apple.com/design/human-interface-guidelines/the-menu-bar
- Lynk Key không dùng `SidebarCommands` và không thay nhóm `.sidebar`. Menu View còn mục toàn màn hình và không có Show/Hide Sidebar. `SettingsSplitViewController` giữ `toggleSidebar(_:)` luôn tắt. `swift test` kiểm điều này ("Settings window shell", [`docs/internal/UIChecks.md`](../UIChecks.md)), nhưng chưa có lượt đọc riêng menu View trên cửa sổ thật. Nếu có lệnh Lùi ⌘[ và Tiến ⌘], hai lệnh này đặt **trước** nhóm `.sidebar` bằng `CommandGroup(before:)` để giữ nhóm đó.
- [Tài liệu] `CommandGroupPlacement.singleWindowList` (macOS 13) là nhóm "commands that describe and reveal any windows that the app defines", tức các mục mở cửa sổ trong menu Cửa sổ. https://developer.apple.com/documentation/swiftui/commandgroupplacement/singlewindowlist
- [Tài liệu] `commandsRemoved()` bỏ mọi lệnh mà một scene định nghĩa, kể cả lệnh mặc định. https://developer.apple.com/documentation/swiftui/scene/commandsremoved()
- [Đo của Lynk Key] Bản Debug, máy M1 Pro, macOS 27.3.1, ngày 22/12/2026, đọc thanh menu qua Accessibility, mỗi cách một lượt. `commandsRemoved()` trên cả hai scene làm mất cả menu Cửa sổ, Thoát, Ẩn, Hoàn tác và Cắt/Sao chép/Dán. Thay nhóm `.singleWindowList` trên scene Cài đặt chỉ bỏ mục của scene đó. Lynk Key vì vậy thay nhóm này trên scene Cài đặt và chỉ đặt `commandsRemoved()` trên scene thiết lập. Các mục khác giữ nguyên.

## 6. Giới hạn cỡ khi nội dung là `NSHostingController`

Cửa sổ Báo lỗi là `NSWindow` do app tạo, với nội dung là `NSHostingController`. Chiều rộng cố định là `ReportWindow.width` (640 pt) như artboard, còn chiều cao tối thiểu là `ReportWindow.minContentHeight` ([`docs/internal/UI.md`](../UI.md), mục cửa sổ Báo lỗi).

### Tài liệu Apple nói gì

- [Tài liệu] Theo trang `NSHostingController.sizingOptions` (macOS 13+), khi `NSHostingController` là `contentViewController` của một `NSWindow`, nó cập nhật cả `contentMinSize` lẫn `contentMaxSize` của cửa sổ theo cỡ nhỏ nhất và lớn nhất của nội dung SwiftUI. Giá trị mặc định là `.standardBounds`, gồm `minSize`, `intrinsicContentSize` và `maxSize`. Giá trị `[]` không tạo ràng buộc nào. https://developer.apple.com/documentation/swiftui/nshostingcontroller/sizingoptions
- [Tài liệu] `NSHostingSizingOptions.minSize` và `.maxSize` tạo ràng buộc theo cỡ vừa với đề xuất `0 × 0` và `∞ × ∞`, tức cỡ nhỏ nhất và lớn nhất của nội dung. `.preferredContentSize` theo cỡ lý tưởng của nội dung và ảnh hưởng tới `preferredContentSize` của controller. https://developer.apple.com/documentation/swiftui/nshostingsizingoptions
- [Tài liệu] Giới hạn `NSWindow.contentMinSize` và `contentMaxSize` áp cho lúc người dùng đổi cỡ, cho `setContentSize(_:)` và cho các hàm `setFrame…`, trừ `setFrame(_:display:)` và `setFrame(_:display:animate:)`. `contentMaxSize` thắng `maxSize`. Danh sách đó không nêu nút phóng to. https://developer.apple.com/documentation/appkit/nswindow/contentminsize, https://developer.apple.com/documentation/appkit/nswindow/contentmaxsize
- [Tài liệu] `NSWindow.zoom(_:)` đảo cửa sổ giữa trạng thái chuẩn và trạng thái người dùng. Trạng thái chuẩn lấy từ `windowWillUseStandardFrame(_:defaultFrame:)` của delegate; không có hàm đó thì trạng thái chuẩn là khung gần đầy màn hình chứa phần lớn cửa sổ. Trạng thái người dùng là cỡ và vị trí lưu ở lần phóng to trước; chưa có thì cửa sổ không đổi. Khung kết quả sau đó chỉnh cho vừa màn hình. Tài liệu không nói khung phóng to có bị `contentMaxSize` giới hạn không. https://developer.apple.com/documentation/appkit/nswindow/zoom(_:), https://developer.apple.com/documentation/appkit/nswindowdelegate/windowwillusestandardframe(_:defaultframe:)
- Về tiling của macOS (menu Cửa sổ › Lấp đầy, Di chuyển & định cỡ lại), các trang đã tra không nói tiling có theo `contentMinSize` và `contentMaxSize` hay không. `NSWindow.CollectionBehavior` chỉ có `fullScreenAllowsTiling` và `fullScreenDisallowsTiling`, dùng cho ô xếp cạnh nhau ở chế độ toàn màn hình. https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/fullscreenallowstiling. [Chưa kiểm] Chưa tra phiên WWDC24 và trang riêng về Move & Resize, nếu có.

### Nguyên nhân nội dung bị cắt

Tài liệu không nói `contentMinSize` và `contentMaxSize` của cửa sổ ra sao khi `sizingOptions = []`. Số đo cho thấy hosting controller ghi đè giá trị đặt trên cửa sổ:
- [Đo của Lynk Key] Khi đặt hai giá trị này thẳng trên cửa sổ cùng `sizingOptions = []`, `ReportWindowSizeTests` thấy chúng khác 640 pt sau khi view bố cục xong. Kéo cạnh phải bằng chuột làm cửa sổ hẹp còn 486 pt và cắt nội dung. Nút phóng to cho cửa sổ rộng bằng màn hình. Số đo lấy trên bản Release `6a8f80d`, máy M3 Max, macOS 27.2.1, ngày 11/12/2026, bằng chuột thật, 3/3 lượt mỗi ô.
- [Đo trên app thử] App thử ném đi ngoài repo đọc được 0 × 0 và ∞ × ∞ sau một vòng run loop, kể cả khi đặt lại sau khi cửa sổ hiện. Cửa sổ có `NSView` thường giữ giá trị đã đặt.

### Cách Lynk Key làm

View gốc mang giới hạn trong `.frame(minWidth:maxWidth:minHeight:maxHeight:)`. `ReportWindowController.makeWindow` đặt `sizingOptions = [.minSize, .maxSize]`. Lynk Key không dùng `.preferredContentSize`, nên cỡ lúc mở cửa sổ do `ReportWindowController.defaultContentSize` đặt chứ không theo cỡ lý tưởng của form. `ReportWindowSizeTests` kiểm min và max của cửa sổ sau khi bố cục.

### Kết quả trên Lynk Key

[Đo của Lynk Key] Lượt đo chạy trên bản Release `66a34e2`, máy M3 Max, macOS 27.2.1, ngày 11/12/2026. Các phép kéo dùng sự kiện chuột thật. Lệnh menu Cửa sổ bấm qua Accessibility. Khung cửa sổ cũng đọc qua Accessibility. Trừ khi ghi khác, cửa sổ ở màn hình 2560 × 1440 và bắt đầu mỗi lượt ở 640 × 600 pt.

| Ô | Khung sau thao tác (pt) | Lượt | Kết luận |
|---|---|---|---|
| Kéo cạnh phải vào trong 200 pt | 640 × 600 | 3/3 | Giữ rộng. Trên bản `6a8f80d`, nơi giới hạn đặt thẳng trên cửa sổ, cùng cách nắm cạnh phải làm cửa sổ hẹp còn 486, nên cách nắm có đối chứng. |
| Kéo cạnh dưới lên 400 pt | 640 × 452 (nội dung 420) | 3/3 | Giữ rộng và dừng ở chiều cao tối thiểu. |
| Kéo góc dưới phải chéo vào (−200, −100) | 640 × 503, nội dung cuộn | 3/3 | Giữ rộng, chiều cao giảm. |
| Kéo cạnh trái vào trong 200 pt, rồi ra ngoài 200 pt | 640 × 600 cả hai hướng | 3 lượt mỗi hướng | Chưa kết luận. Khung không đổi theo cả hai hướng. Chưa có đối chứng cho thấy chuột nắm trúng cạnh trái. |
| Phóng to | 640 × 1410 | 2/3; lượt 3 khung không đổi (mục "Chưa biết") | Giữ rộng ở các lượt có đổi cỡ. |
| Phóng to rồi kéo cạnh phải vào trong 300 pt | 640 × 1410; lượt 3: 640 × 600 | 2 lượt từ 640 × 1410; lượt 3 bắt đầu từ 640 × 600 | Giữ rộng. |
| Phóng to hai lần liền nhau | 640 × 1410, rồi về 640 × 600 | 3 cặp | Cửa sổ đảo giữa trạng thái phóng to và trạng thái người dùng, như `zoom(_:)`. |
| Cửa sổ › Lấp đầy | 640 × 1410 | 3/3 | Giữ rộng. |
| Di chuyển & định cỡ lại › Bên trái | 640 × 1410, sát mép trái màn hình | 3/3 | Giữ rộng. |
| Di chuyển & định cỡ lại › Trên cùng bên trái | 640 × 705 | 3/3 | Giữ rộng. |
| Màn hình Retina tích hợp 1512 × 982: kéo cạnh phải vào trong 200 pt | 640 × 600 | 3/3 | Giữ rộng. Trên màn hình này chưa có đối chứng riêng cho cách nắm cạnh. |
| Màn hình Retina tích hợp: phóng to, rồi phóng to lần nữa | 640 × 949, rồi về 640 × 600 | 3 cặp | Giữ rộng, cao hết màn hình. |

Các ảnh chụp đã xem không có nội dung nào bị cắt. Mỗi ô sau có một ảnh: kéo góc, phóng to rồi kéo, Trên cùng bên trái và phóng to trên màn hình Retina.

Các số trên đúng cho một máy, hai màn hình và ba lệnh tiling đã thử; chúng không bảo đảm cho mọi cỡ màn hình hay mọi chế độ tiling.

### Chưa biết

- **Lần phóng to không đổi cỡ.** Lượt 3 của ô "Phóng to" giữ khung 640 × 600. Sáu lần phóng to sau đó (ba cặp trên màn hình 2560 × 1440, ba cặp trên màn hình Retina) đều đổi cỡ. Hiện tượng này chưa tái hiện sau 6 lượt. Với tần suất 1/3 đã thấy, cần khoảng 9 lượt sạch mới nói được là nó đã hết, nên chưa có kết luận. [Suy luận, cần kiểm chứng] Còn hai giả thuyết chưa loại. Một là cú bấm không trúng nút. Hai là `zoom(_:)` không có trạng thái người dùng để đảo về, nên giữ nguyên khung như tài liệu tả.
- **Kéo cạnh trái** chưa có kết luận (bảng trên). Đối chứng cần có là cùng thao tác trên bản `6a8f80d`, khi cửa sổ không giữ được giới hạn.
- [Chưa kiểm] Các trường hợp chưa kiểm gồm màn hình 13 inch và các màn hình khác ngoài hai màn hình trên, các bản macOS khác 27.2.1 và phép kéo cửa sổ vào mép màn hình. Các lệnh tiling chưa kiểm là Bên phải, Trên cùng, Dưới cùng, các góc còn lại, các mục Sắp xếp và Xếp cạnh nhau toàn màn hình.
- [Chưa kiểm] Chưa biết bỏ `.intrinsicContentSize` khỏi `sizingOptions` có ảnh hưởng gì khác ngoài cỡ lúc mở cửa sổ hay không.
- [Đo của Lynk Key] Trên bản `6a8f80d`, đổi cỡ bằng Accessibility vẫn bị giữ ở 640 pt, dù kéo bằng chuột thì không. Chưa rõ vì sao.

## Nguồn Apple đã tra

File chỉ dùng nguồn chính thức: tài liệu trên developer.apple.com (đọc qua dạng JSON `https://developer.apple.com/tutorials/data/documentation/…json`), HIG, bản ghi lời phiên WWDC cùng `SwiftUI.swiftinterface` và header AppKit (`NSWindow.h`, `NSToolbar.h`) của macOS SDK 27.2 trong Xcode. Link nằm cạnh từng câu ở các mục trên. Ngoài ra còn các nguồn sau.
- [WWDC] Phiên Platforms State of the Union (WWDC22) nói System Settings "was built using [SwiftUI]". https://developer.apple.com/videos/play/wwdc2022/102/
- [WWDC] Phiên "The SwiftUI cookbook for navigation" (WWDC22) nói: "NavigationStack represents a push-pop interface like you see in … the new System Settings app". https://developer.apple.com/videos/play/wwdc2022/10054/
- [Tài liệu] `NSTrackingSeparatorToolbarItem` (macOS 11+) là vạch ngăn thanh công cụ đi theo đường chia split view. https://developer.apple.com/documentation/appkit/nstrackingseparatortoolbaritem
- [Tài liệu] Hai trang `NSWindow.toolbarStyle` và `NSWindow.titleVisibility`. https://developer.apple.com/documentation/appkit/nswindow/toolbarstyle-swift.property, https://developer.apple.com/documentation/appkit/nswindow/titlevisibility-swift.property

## Cách vá bị loại

- Tiêu đề 15 đậm tự vẽ ở `ToolbarItem(.navigation)` (`PageTitle`) bị loại, cùng hai cách giấu tiêu đề hệ thống đi kèm (`NSWindow.titleVisibility = .hidden`, `toolbar(removing: .title)`). D9 cấm tự vẽ tiêu đề, còn `navigationTitle` đã cho tiêu đề hệ thống (mục 3).
- Cách khoá sidebar của `NavigationSplitView` bằng cách tìm `NSSplitView` nó dựng, đặt `canCollapse = false` và phủ view chặn chuột lên đường chia bị loại. Cách này dựa trên cấu trúc bên trong SwiftUI không công bố (mục 2). `NSSplitViewController` của app làm được việc này bằng API công khai (mục 1).
- Cách dùng `CommandGroup(replacing: .sidebar) {}` để bỏ Show/Hide Sidebar bị loại, vì nó bỏ luôn mục toàn màn hình. Không dùng `SidebarCommands` là đủ (mục 5).
