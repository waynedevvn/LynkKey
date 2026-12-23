// Every pass value of the Settings window UI checks, in one place. Compiled together
// with AXCheck.swift (the real window, through the Accessibility API) and Check.swift
// (pixels of its screenshots, and the in-app onboarding and uninstall captures) by
// run.sh; docs/internal/UIChecks.md holds no numbers, it points here. Unit: pt, origin at the
// window's (or sheet's) top-left, unless a name says otherwise.
//
// Where a number comes from:
// - System Settings: measured on macOS 27.2 with the Accessibility API and pixels
//   (docs/internal/research/SystemSettingsReference.md); D9 makes it the layout reference.
// - Deliberate: Lynk Key's own choice, noted where it differs from System Settings.
// - System: a value the system or SwiftUI fixes (measured, not chosen).
// - Mockup: the artboards in docs/internal/UI.md (content only under D9; noted where a size
//   still comes from one).
// - Content: follows from what a page holds (docs/internal/UI.md), not from a metric.
// - Probe: how the check looks, not a property of the window; changing it changes what
//   is sampled, not what is expected.
import CoreGraphics

enum Reference {
    // MARK: Pages

    /// The pages of the Settings window, in sidebar order.
    static let sections = [
        "updates", "typing", "smart", "apps", "writing", "services", "personal",
    ]
    /// Content (docs/internal/UI.md): their titles, in the same order: the system's page title and
    /// the window's title.
    static let sectionTitles = [
        "Chung", "Gõ phím", "Thông minh", "Ứng dụng", "Viết cùng AI", "Dịch vụ AI",
        "Phong cách riêng",
    ]
    /// The app menu's first items (artboard "AppMenu"); the update item is on the official build
    /// only (D7).
    static let checkForUpdatesItem = "Kiểm tra bản mới…"
    static let appMenuItems = ["Giới thiệu về Lynk Key", "Cài đặt…"]
    static let officialAppMenuItems = ["Giới thiệu về Lynk Key", checkForUpdatesItem, "Cài đặt…"]
    /// The whole Help menu (artboard "AppMenuHelp").
    static let helpMenuItems = ["Hướng dẫn thiết lập…", "Báo lỗi…"]
    /// The scene titles, which SwiftUI lists in the Window menu by default.
    static let sceneTitles = ["Cài đặt Lynk Key", "Thiết lập Lynk Key"]

    // MARK: Tolerance

    /// Frames read through accessibility are compared within ±1 pt.
    static let tolerance: CGFloat = 1
    /// Counts and rows (no tolerance).
    static let exact: CGFloat = 0

    // MARK: Window size and limits (System Settings; the minimum height is deliberate)

    /// System Settings opens every pane at 740 × 560; every pass sets Lynk Key's window to it
    /// before measuring (a launch can open at a frame macOS restored).
    static let windowWidth: CGFloat = 740
    static let windowHeight: CGFloat = 560
    static var windowSize: CGSize { CGSize(width: windowWidth, height: windowHeight) }
    /// Narrowest window: System Settings' width.
    static let minWindowWidth: CGFloat = windowWidth
    /// The content column's minimum height (deliberate); the window adds the toolbar.
    static let contentMinHeight: CGFloat = 400
    static let minWindowHeight: CGFloat = contentMinHeight + toolbarHeight
    /// Widest window: System Settings' window has a fixed width (setting another width
    /// reads back 740, measured on macOS 27.2; SystemSettingsReference.md, "Cửa sổ có đổi
    /// rộng được không"), and so has Lynk Key's.
    static let maxWindowWidth: CGFloat = windowWidth
    /// Probe: sizes the real window is asked for to read its limits.
    static let probeLargeSize = CGSize(width: 1400, height: 700)
    static let probeSmallSize = CGSize(width: 600, height: 300)

    // MARK: Toolbar (System Settings)

    /// Title bar + toolbar height.
    static let toolbarHeight: CGFloat = 52
    /// Apps toolbar: the search field's right edge is this far from the window's edge
    /// (lower to upper bound).
    static let appsSearchRightInset: ClosedRange<CGFloat> = 4...24
    // MARK: Title (Measured on Lynk Key)

    /// The system's page title (an AXStaticText in the toolbar) starts here, with no
    /// Back/Forward cluster before it (D9). Measured on Lynk Key's Ứng dụng page, the one page
    /// that kept its toolbar (macOS 27.2: 235.5 at 2x, 236 at 1x).
    /// The system draws it; System Settings has no pane without the cluster to read it
    /// from (SystemSettingsReference.md).
    static let titleX: CGFloat = 235.5
    /// ... and is centered in the toolbar.
    static let titleCenterY: CGFloat = toolbarHeight / 2

    // MARK: System menus (D38: titles read from the system's string tables)

    /// System: run.sh launches the app with `-AppleLanguages (vi)`, so the system's own
    /// menu items are in that language; English is accepted too. Read from the
    /// system's string tables, never typed here (D38).
    static let menuLanguages = ["vi", "en"]
    static let menuStringTables = [
        "/System/Library/Frameworks/SwiftUI.framework/Versions/A/Resources/MainMenu.loctable",
        "/System/Library/Frameworks/SwiftUI.framework/Versions/A/Resources/Localizable.loctable",
        "/System/Library/Frameworks/AppKit.framework/Resources/MenuCommands.loctable",
    ]
    /// Edit › Find › Find… (the Find submenu of `TextEditingCommands`, added by `LynkKeyApp`):
    /// present, ⌘F, enabled while the sidebar list has the focus; ⌘F puts the focus in the
    /// sidebar search field (D9).
    static let editMenuKey = "Edit"
    static let findSubmenuKey = "Find"
    static let findItemKey = "Find…"
    /// Character and the Accessibility API's modifier mask (0 = ⌘ alone).
    static let findShortcut = ("F", 0)

    // MARK: Close button (System Settings)

    /// Traffic light as the Accessibility API reports it.
    static let closeFrame = CGRect(x: 18, y: 18, width: 16, height: 16)

    // MARK: Sidebar (System Settings)

    static let sidebarWidth: CGFloat = 232
    /// Inset of the search field and the selection cell from the column's edges.
    static let sidebarInset: CGFloat = 10
    /// Search field: x 10, 212 × 28 as System Settings. Deliberate y: Lynk Key's field is an
    /// `NSSearchField` at the large size with the sidebar's standard 10 pt inset under the
    /// toolbar (D9, fixed sidebar), so it sits at 62 where System Settings' is at 61; D9
    /// accepts the 1–2 pt rather than an offset tuned to the pixel.
    static let sidebarSearchY: CGFloat = 62
    static let sidebarSearchHeight: CGFloat = 28
    static var sidebarSearchFrame: CGRect {
        CGRect(
            x: sidebarInset, y: sidebarSearchY, width: sidebarWidth - 2 * sidebarInset,
            height: sidebarSearchHeight)
    }
    static let sidebarRowHeight: CGFloat = 32
    /// First row's y (below the search field). Deliberate, as the search field: 100, System
    /// Settings 98 (D9 accepts 1–2 pt).
    static let sidebarFirstRowY: CGFloat = 100
    /// Selection cell of row `i`: x 10, as wide as the column minus both insets.
    static func sidebarRowFrame(_ i: Int) -> CGRect {
        CGRect(
            x: sidebarInset, y: sidebarFirstRowY + sidebarRowHeight * CGFloat(i),
            width: sidebarWidth - 2 * sidebarInset, height: sidebarRowHeight)
    }
    /// Probe: the selected row's background is sampled in a square of this side, this far
    /// left of the selection cell's right edge (clear of the label), at the row's middle
    /// (--focus: accent selection at launch).
    static let selectionSampleSize: CGFloat = 8
    static let selectionSampleRightInset: CGFloat = 12
    /// Icon tile: x 19, 20 tall.
    static let sidebarIconX: CGFloat = 19
    static let sidebarIconSize: CGFloat = 20
    /// Where an unselected row's text begins (pixels, so the pixel probe below).
    static let sidebarTextX: CGFloat = 46
    /// Probe: ink search for the text start, x range and y band inside a row.
    static let sidebarTextProbeX: ClosedRange<CGFloat> = 40...70
    static let sidebarTextProbeY: ClosedRange<CGFloat> = 9...23
    /// Probe: a pixel counts as ink when a channel is this far from the background (of 255).
    static let sidebarInkThreshold = 60

    // MARK: Form (System Settings, one deliberate difference)

    /// Margin of the cards to the column's edges, left and right.
    static let formMargin: CGFloat = 20
    /// Toolbar to the first card or header. Deliberate: SwiftUI's grouped Form gives 20,
    /// System Settings has 12 (`.contentMargins` adds to it instead of replacing it).
    static let formTopMargin: CGFloat = 20
    /// First card or section header's y.
    static let formFirstItemY: CGFloat = toolbarHeight + formTopMargin
    /// Inside a card: a row's left and right inset, which is also a section header's
    /// offset from the card's edge.
    static let cardInset: CGFloat = 10
    /// Apps "+"/"−" bar under the rule list: each button's frame, the bar as tall as System
    /// Settings' (Privacy & Security › Accessibility), the width the "SettingsApps" artboard
    /// gives it (glyph centers 12.5 and 37.5 from the card's edge).
    static let ruleBarButtonSize = CGSize(width: 25, height: 24)
    /// Apps rule selection (check (e), deliberate): the selection fill starts 4 pt inside the
    /// card ("SettingsAppsSelected" artboard) and the row's content 10 pt inside (cardInset),
    /// so the fill is sampled between the two, in a square of this side.
    static let selectionFillProbeX: CGFloat = 6.5
    static let selectionFillProbeSide: CGFloat = 2
    /// Probe: the card's own color, in the "+"/"−" bar this far from the card's right edge
    /// (nothing is drawn there).
    static let cardColorProbeInset: CGFloat = 20
    /// Probe: how far past the fill a focus ring would show (the system draws it about 3 pt wide).
    static let focusRingProbeReach: CGFloat = 6
    /// A click on a rule row lands this far right of the row's left edge: on its 24 pt icon,
    /// away from the popup.
    static let ruleRowClickInset: CGFloat = 12
    /// Section header to its card.
    static let headerToCard: CGFloat = 10
    /// A card to the next section header.
    static let cardToHeader: CGFloat = 30

    // MARK: Controls (System Settings)

    static let switchSize = CGSize(width: 36, height: 16)
    /// Buttons, pop-ups, segmented controls.
    static let controlHeight: CGFloat = 24

    // MARK: Add-rule sheet

    /// Content: apps every macOS install has in /System/Applications and its Utilities
    /// folder, whose visible names are the same in English and Vietnamese (the sheet
    /// shows localized names; checked on macOS 27.2). The sheet must list
    /// them unless the user stored a rule for one.
    static let alwaysInstalledApps = ["Mail", "FaceTime", "QuickTime Player", "Terminal"]
    /// Capture check (g): the uninstall alerts' sheets are at least this big (deliberate
    /// floor, not a System Settings number).
    static let alertMinSize = CGSize(width: 200, height: 120)
    /// Capture check (h) (Mockup: "ReportWindow"): the problem report window's fixed width.
    static let reportWindowWidth: CGFloat = 640
    /// Capture check (h): the states `--capture-report` writes (`DebugCapture.reportStates`).
    static let reportStates = [
        "default", "loading", "timeout", "empty", "unreadable", "long", "toolong", "discard",
        "opened",
    ]
    /// Capture check (h): the bottom bar's line in each state that has one (`ReportView.BarStatus`).
    static let reportStatus = [
        "loading": "reading", "long": "long", "toolong": "toolong", "opened": "opened",
    ]
    /// Capture check (i) (Mockup: "SettingsAbout"): the version line of the release-build
    /// capture, on its sample values (`DebugCapture.releaseVersionSample`, D25).
    static let releaseVersionSample = "Lynk Key 0.1.0 (6520)"

    // MARK: Onboarding window, check (f) (Mockup: "OnboardingConflict", "OnboardingEnable", "Onboarding")

    static let onboardingSize = CGSize(width: 720, height: 500)
    static let onboardingAppNameOrigin = CGPoint(x: 20, y: 50)
    static let onboardingTitleOrigin = CGPoint(x: 266, y: 40)
    /// The title's y moves with the text's line height.
    static let onboardingTitleYTolerance: CGFloat = 2
    static let onboardingCardX: CGFloat = 266
    static let onboardingCardWidth: CGFloat = 418
    static let onboardingButtonsMaxX: CGFloat = 684
    static let onboardingButtonsMaxY: CGFloat = 472

    // MARK: Scroll and background checks, (a)–(d) (System for the scroller; the rest deliberate, content or probe)

    /// Content: the section check (d) scrolls. No section
    /// overflows the default window; Gõ phím, the longest with Thông minh (content ends
    /// near y 510 of 560), scrolls 58 pt at the smallest height, where (d) runs;
    /// its content does not depend on a disclosure. `scrolledProbeStartX` starts right of its title.
    static let scrollingSection = "typing"
    /// Probe: how far check (d) scrolls the page (through the scroll bar's value), and the
    /// least that counts: past the Form's top margin, content is under the toolbar.
    static let scrollProbeOffset: CGFloat = 60
    static let scrollProbeMinOffset: CGFloat = formTopMargin
    /// A color differs when a channel is more than 6 of 255 away (page, toolbar band).
    static let colorTolerance = 6.0
    /// Mean per-sample color difference allowed in the header once scrolled (of 255). The
    /// system's scroll edge blurs content under the toolbar, it does not hide it. Measured
    /// on Cập nhật & hỗ trợ with the banner, Always bars, 2x: Lynk Key 6.8 dark / 5.2
    /// light; a build without `HardTopScrollEdge` (content sharp over the title, item 9)
    /// 31.8 / 31.2. System Settings (Appearance, General; 1x, dark, same sampling) 18–20.
    /// The limit lies halfway between Lynk Key and the broken build.
    static let scrolledHeaderMeanDiff = 19.0
    /// The scroll bar's lane: it sits in the right margin, at most `formMargin` wide
    /// from the window's edge (System: Always bar), and starts no higher than the
    /// toolbar's bottom edge minus 1.
    static let scrollerLane: CGFloat = formMargin
    static let scrollerMinY: CGFloat = toolbarHeight - 1
    /// Probe: a scroller that reaches at least 10 pt in from the right edge (and below the
    /// page sample) covers the edge: (b) then reads the page color 2 pt left of it.
    static let scrollerEdgeBand: CGFloat = 10
    static let scrollerPageColorGap: CGFloat = 2
    /// Probe: the page color is read this far above the window's bottom, in the Form's
    /// left margin (x = sidebar + half a margin).
    static let pageSampleBottomInset: CGFloat = 40
    static let pageSampleX: CGFloat = sidebarWidth + formMargin / 2
    /// Probe: toolbar band samples at y 44, from the middle (+ 60) and 3 from the edge.
    static let toolbarSampleY: CGFloat = 44
    static let toolbarSampleMidOffset: CGFloat = 60
    static let toolbarSampleEdgeInset: CGFloat = 3
    static let rightEdgeInset: CGFloat = 2
    /// Probe: right-margin strip, sampled from `formMargin - strayStripInset` pt left of
    /// the edge, y 64 down to `pageSampleBottomInset` above the bottom, every 16.
    static let strayStripInset: CGFloat = 2
    static let straySampleTop: CGFloat = 64
    static let straySampleStep: CGFloat = 16
    /// Probe: header region compared when scrolled; x from just right of the page title
    /// ("Gõ phím": ends near 311; the longest title, "Cập nhật & hỗ trợ", near 372) to
    /// 24 from the edge every 6; y 6...46 every 4.
    static let scrolledProbeStartX: CGFloat = 470
    static let scrolledProbeRightInset: CGFloat = 24
    static let scrolledProbeStepX: CGFloat = 6
    static let scrolledProbeY: Range<CGFloat> = 6..<46
    static let scrolledProbeStepY: CGFloat = 4
}
