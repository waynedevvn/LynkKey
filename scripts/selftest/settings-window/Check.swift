// Pixel checks of the real Settings window's screenshots, and frame checks of the in-app captures:
// onboarding, uninstall, problem report, release-build Updates page (docs/internal/UIChecks.md).
// run.sh compiles this file with Reference.swift (every pass value) and runs it after the app
// launches.
//
// Usage: check <out-dir> whenScrolling:<dir> always:<dir>…
//   whenScrolling:<dir>  ax-check --geometry output (When scrolling scroll bars): (b), (c), (e)
//   always:<dir>   ax-check --pixels output (Always scroll bars): (b), (c), (d), (e)
// Each <dir> holds the screenshots and frames.json written by ax-check (window points, origin at
// the window's top-left; "meta": the primary display's scale and the appearance). Only the primary
// display's screenshots are checked. Sample positions are in points, so the checks follow the
// image's scale; the probe offsets in Reference.swift were set on a 2x display, which the output
// says when the primary display is 1x.
//   (b) The page color reaches the right edge (or the scroll bar sitting there), the toolbar band
//       is one color from the middle to the right edge.
//   (c) No strip of another color in the Form's right margin: every When scrolling screenshot, and
//       an Always one only on a page without a scroll bar (an Always bar fills the strip).
//   (d) Scrolled (Reference.scrollingSection, Always): the header looks as when not scrolled.
//   (e) Ứng dụng with a rule selected (apps-selected-<scale>x): the row's fill is the system's
//       selection color and no focus ring is drawn outside it.
//   (f) onboarding/, onboarding-no-shortcut/ (LynkKey --capture-onboarding): every shot has the app
//       name, title, card and buttons where the mockup puts them, and the window shows no title
//       text; a view missing from a shot is FAIL (the app drops a view's frame when it
//       disappears).
//   (g) uninstall/ (LynkKey --capture-uninstall): both alerts and both sheets of "Bỏ Lynk Key khỏi nguồn
//       đầu vào" in both appearances, not cut.
//   (h) report/ (LynkKey --capture-report): the "Báo ứng dụng gõ lỗi" window in each state of
//       Reference.reportStates, both appearances: Reference.reportWindowWidth wide, its bottom
//       button bar inside the window's content, as wide as it, with the line of its state
//       (Reference.reportStatus) and no other; the "discard" alert not cut.
//   (i) updates-release/ (LynkKey --capture-updates): Cập nhật & hỗ trợ as an official build shows it, on
//       a fake updater, for both stages of the SettingsAbout artboard in both appearances (the
//       window is not active, so selected segments are grey): the version line on its sample
//       values, no installed input method line, the first card as wide as the real window's (a),
//       the "Kênh phát hành" row in the card, its control in the row's slot, right-aligned with
//       the "Tự động kiểm tra bản mới" switch and Reference.controlHeight tall, the segments on
//       or off by stage, Beta selected. Frames are the app's layout probes (rows, not cards), as
//       for (f) and (h).
// Results as ax-check: FAIL for a UI result off Reference; HARNESS when an input the check needs is
// missing (the step that writes it says why in its own table); "skip" only for (e) when ax-check
// skipped the rule selection.
// Exit status 0 only when every row is ok or that skip.
import AppKit

let args = Array(CommandLine.arguments.dropFirst())
guard let rootArg = args.first else {
    print("usage: check <out-dir> whenScrolling:<dir> always:<dir>…")
    exit(2)
}
let root = URL(fileURLWithPath: rootArg, isDirectory: true)
let windowDirs: [(style: String, dir: String)] = args.dropFirst().compactMap {
    let parts = $0.split(separator: ":", maxSplits: 1).map(String.init)
    return parts.count == 2 && ["whenScrolling", "always"].contains(parts[0])
        ? (parts[0], parts[1]) : nil
}
guard windowDirs.count == args.count - 1 else {
    print("usage: check <out-dir> whenScrolling:<dir> always:<dir>…")
    exit(2)
}

// MARK: - Results

nonisolated(unsafe) var rows: [String] = []
nonisolated(unsafe) var failures: [String] = []
nonisolated(unsafe) var harnessProblems: [String] = []
func record(_ place: String, _ metric: String, expected: String, got: String, ok: Bool) {
    rows.append("\(place) | \(metric) | \(expected) | \(got) | \(ok ? "ok" : "FAIL")")
    if !ok { failures.append("\(place) \(metric): expected \(expected), got \(got)") }
}
func harness(_ place: String, _ metric: String, _ missing: String) {
    rows.append("\(place) | \(metric) | input | \(missing) | HARNESS")
    harnessProblems.append("\(place) \(metric): \(missing)")
}
/// Check (e) when ax-check skipped the rule selection (no stored rule): neither ok nor a failure.
func skip(_ place: String, _ metric: String, _ why: String) {
    rows.append("\(place) | \(metric) | a stored rule | \(why) | skip")
}
func fmt(_ v: CGFloat) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v) }
func fmt(_ r: CGRect) -> String { "\(fmt(r.minX)),\(fmt(r.minY)) \(fmt(r.width))×\(fmt(r.height))" }
func near(_ a: CGFloat?, _ b: CGFloat, _ tolerance: CGFloat = Reference.tolerance) -> Bool {
    a.map { abs($0 - b) <= tolerance } ?? false
}

// MARK: - Inputs

typealias Frames = [String: CGRect]
/// frames.json of a directory: frames by shot, plus the raw "meta" entry.
func loadFrames(_ dir: URL) -> (shots: [String: Frames], meta: [String: [Double]])? {
    guard let data = try? Data(contentsOf: dir.appendingPathComponent("frames.json")),
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: [Double]]]
    else { return nil }
    var shots: [String: Frames] = [:]
    for (key, entries) in json where key != "meta" {
        var frames: Frames = [:]
        for (name, v) in entries where v.count == 4 {
            frames[name] = CGRect(x: v[0], y: v[1], width: v[2], height: v[3])
        }
        shots[key] = frames
    }
    return (shots, json["meta"] ?? [:])
}
func image(_ url: URL) -> NSBitmapImageRep? {
    (try? Data(contentsOf: url)).flatMap(NSBitmapImageRep.init(data:))
}

struct Pixel {
    var r, g, b: Double
    func distance(_ o: Pixel) -> Double { max(abs(r - o.r), abs(g - o.g), abs(b - o.b)) }
}
/// A screenshot with its window size in points: samples are taken in points, whatever the scale.
struct Shot {
    let rep: NSBitmapImageRep
    let width: CGFloat, height: CGFloat
    var scale: CGFloat { CGFloat(rep.pixelsWide) / width }
    func pixel(_ x: CGFloat, _ y: CGFloat) -> Pixel {
        var p = [Int](repeating: 0, count: 4)
        rep.getPixel(
            &p, atX: min(max(Int(x * scale), 0), rep.pixelsWide - 1),
            y: min(max(Int(y * scale), 0), rep.pixelsHigh - 1))
        return Pixel(r: Double(p[0]), g: Double(p[1]), b: Double(p[2]))
    }
}

let colorTol = Reference.colorTolerance

// MARK: - Selected rule row (e)

/// An sRGB color (0…1) at a point of `shot`, averaged over a square of `side` points.
func srgb(_ shot: Shot, _ x: CGFloat, _ y: CGFloat, side: CGFloat = 0) -> [Double] {
    var sum: [Double] = [0, 0, 0]
    var n = 0.0
    let step = 1 / shot.scale
    var py = y - side / 2
    repeat {
        var px = x - side / 2
        repeat {
            let ix = min(max(Int(px * shot.scale), 0), shot.rep.pixelsWide - 1)
            let iy = min(max(Int(py * shot.scale), 0), shot.rep.pixelsHigh - 1)
            if let c = shot.rep.colorAt(x: ix, y: iy)?.usingColorSpace(.sRGB) {
                sum[0] += c.redComponent
                sum[1] += c.greenComponent
                sum[2] += c.blueComponent
                n += 1
            }
            px += step
        } while px < x + side / 2
        py += step
    } while py < y + side / 2
    return n > 0 ? sum.map { $0 / n } : [0, 0, 0]
}
func systemColor(_ color: NSColor, dark: Bool) -> [Double] {
    var out: [Double] = [0, 0, 0]
    NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
        if let c = color.usingColorSpace(.sRGB) {
            out = [c.redComponent, c.greenComponent, c.blueComponent]
        }
    }
    return out
}
func colorDistance(_ a: [Double], _ b: [Double]) -> Double {
    sqrt(zip(a, b).map { ($0 - $1) * ($0 - $1) }.reduce(0, +))
}
func rgb(_ c: [Double]) -> String {
    c.map { String(Int(($0 * 255).rounded())) }.joined(separator: ",")
}

/// (e) The selected rule row's fill, sampled in the fill left of the row's content, is the
/// system's selection color (nearer it than the inactive grey and the card), and nothing
/// of that color is drawn outside the fill: in the strips between the fill and the card's
/// sides, and for Reference.focusRingProbeReach above and below the fill (a focus ring).
func checkRuleSelection(_ at: String, _ shot: Shot, row: CGRect, card: CGRect, dark: Bool) {
    let selection = systemColor(.selectedContentBackgroundColor, dark: dark)
    let grey = systemColor(.unemphasizedSelectedContentBackgroundColor, dark: dark)
    let fill = srgb(
        shot, card.minX + Reference.selectionFillProbeX, row.midY,
        side: Reference.selectionFillProbeSide)
    let cardColor = srgb(
        shot, card.maxX - Reference.cardColorProbeInset,
        card.maxY - Reference.ruleBarButtonSize.height / 2,
        side: Reference.selectionFillProbeSide)
    let toSelection = colorDistance(fill, selection)
    record(
        at, "(e) selected row fill is the selection color",
        expected: "nearer \(rgb(selection)) than grey \(rgb(grey)) and the card \(rgb(cardColor))",
        got:
            "\(rgb(fill)) (to selection \(String(format: "%.2f", toSelection)), grey \(String(format: "%.2f", colorDistance(fill, grey))), card \(String(format: "%.2f", colorDistance(fill, cardColor))))",
        ok: toSelection < colorDistance(fill, grey) && toSelection < colorDistance(fill, cardColor))

    // A pixel of the selection color: nearer it than half its distance to the card.
    let limit = colorDistance(selection, cardColor) / 2
    func isSelectionColor(_ x: CGFloat, _ y: CGFloat) -> Bool {
        colorDistance(srgb(shot, x, y), selection) < limit
    }
    let step = 1 / shot.scale
    let reach = Reference.focusRingProbeReach
    var stray = 0
    var samples = 0
    let top = max(card.minY, row.minY - reach)
    let bottom = min(card.maxY, row.maxY + reach)
    for x in [card.minX + 1, card.maxX - 1] + [card.minX + 2, card.maxX - 2] {
        var y = top
        while y < bottom {
            samples += 1
            if isSelectionColor(x, y) { stray += 1 }
            y += step
        }
    }
    // Up and down the row's middle: past the fill's edge, `reach` more points.
    for direction in [-1.0, 1.0] {
        var y = row.midY
        while isSelectionColor(card.midX, y) && abs(y - row.midY) < row.height + 2 * reach {
            y += direction * step
        }
        let edge = y
        while abs(y - edge) < reach {
            samples += 1
            if isSelectionColor(card.midX, y) { stray += 1 }
            y += direction * step
        }
    }
    record(
        at, "(e) no focus ring around the selected row",
        expected: "0 of \(samples) samples outside the fill in the selection color",
        got: "\(stray)", ok: stray == 0 && samples > 0)
}

// MARK: - Settings window: (b)–(e)

for (style, dirName) in windowDirs {
    let dir = root.appendingPathComponent(dirName)
    guard let (shots, meta) = loadFrames(dir) else {
        harness(dirName, "frames.json", "missing (see \(dirName).txt)")
        continue
    }
    guard let scale = meta["primaryScale"]?.first, let dark = meta["dark"]?.first else {
        harness(
            dirName, "frames.json meta",
            "no primary display scale or appearance (see \(dirName).txt)")
        continue
    }
    let tag = "\(fmt(CGFloat(scale)))x"
    let mode = dark == 1 ? "dark" : "light"
    if scale == 1 {
        print(
            "note: \(dirName): the primary display is 1x, so one pixel per point; the probe offsets in Reference.swift were set on a 2x display."
        )
    }
    /// The screenshot `key` and its frames; nil (HARNESS) when ax-check did not write them.
    func load(_ key: String, _ metric: String) -> (Shot, Frames)? {
        guard let frames = shots[key], let window = frames["window"],
            let rep = image(dir.appendingPathComponent("\(key).png"))
        else {
            harness("\(dirName)/\(key)", metric, "no screenshot (see \(dirName).txt)")
            return nil
        }
        return (Shot(rep: rep, width: window.width, height: window.height), frames)
    }

    for section in Reference.sections {
        let key = "\(section)-\(tag)"
        let at = "\(dirName)/\(key) \(mode)"
        guard let (shot, f) = load(key, "(b)–(c) \(style)") else { continue }
        let width = shot.width
        let height = shot.height
        let scroller = f["scroller"].flatMap { $0.width > 0 ? $0 : nil }
        // Page color: the Form's left margin, between the sidebar and the cards.
        let low = height - Reference.pageSampleBottomInset
        let page = shot.pixel(Reference.pageSampleX, low)

        // (b) Page background reaches the right edge (or the system scroll bar, which then
        // sits at the edge); the toolbar band is one color from the middle to the edge.
        let atEdge =
            scroller.map { $0.minX <= width - Reference.scrollerEdgeBand && $0.maxY > low } ?? false
        let edgeX =
            atEdge
            ? scroller!.minX - Reference.scrollerPageColorGap : width - Reference.rightEdgeInset
        let edge = shot.pixel(edgeX, low)
        record(
            at, "(b) page color at the right edge",
            expected: "within \(Int(colorTol)) of the left margin (x \(fmt(edgeX)))",
            got: "\(Int(page.distance(edge)))", ok: page.distance(edge) <= colorTol)
        if atEdge, let s = scroller {
            record(
                at, "(b) scroll bar ends at the window edge", expected: fmt(width),
                got: fmt(s.maxX),
                ok: near(s.maxX, width))
        }
        if section != "apps" {  // the Ứng dụng toolbar holds the search field there
            let y = Reference.toolbarSampleY
            let mid = shot.pixel(
                (Reference.sidebarWidth + width) / 2 + Reference.toolbarSampleMidOffset, y)
            let edge = shot.pixel(width - Reference.toolbarSampleEdgeInset, y)
            record(
                at, "(b) toolbar color at the right edge",
                expected: "within \(Int(colorTol)) of its middle",
                got: "\(Int(mid.distance(edge)))", ok: mid.distance(edge) <= colorTol)
        }

        // (c) No strip of another color in the Form's right margin (item 11). When scrolling bars
        // are not drawn at rest, so the whole strip is sampled. An Always bar fills the strip, so
        // (c) runs only on a page without one; with one, (a) in ax-check holds the lane to the
        // bar's width and (b) reads the page color left of it.
        if style == "whenScrolling" || scroller == nil {
            var stray = 0
            var samples = 0
            for x in stride(
                from: width - Reference.formMargin + Reference.strayStripInset, to: width, by: 1)
            {
                for y in stride(
                    from: Reference.straySampleTop, to: low, by: Reference.straySampleStep)
                {
                    samples += 1
                    if shot.pixel(x, y).distance(page) > colorTol { stray += 1 }
                }
            }
            record(
                at, "(c) right margin is page color", expected: "0 of \(samples) samples differ",
                got: "\(stray)", ok: stray == 0 && samples > 0)
        }
    }

    // (e) Item 8: Ứng dụng with a rule selected.
    let selectedKey = "apps-selected-\(tag)"
    if shots["skippedShots"]?[selectedKey] != nil {
        skip(
            "\(dirName)/\(selectedKey) \(mode)", "(e) selected rule row",
            "no stored rule, ax-check skipped the selection")
    } else if let (shot, f) = load(selectedKey, "(e) selected rule row") {
        let at = "\(dirName)/\(selectedKey) \(mode)"
        if let row = f["selectedRow"], let card = f["firstCard"] {
            checkRuleSelection(at, shot, row: row, card: card, dark: dark == 1)
        } else {
            harness(at, "(e) selected rule row", "no row or card frame (see \(dirName).txt)")
        }
    }

    // (d) Scrolled through the bar: the header right of the title looks as when not
    // scrolled (the system's hard scroll edge, item 9).
    if style == "always" {
        let section = Reference.scrollingSection
        let at = "\(dirName)/\(section)-scrolled-\(tag) \(mode)"
        if let (base, _) = load("\(section)-\(tag)", "(d) header when scrolled"),
            let (scrolled, _) = load("\(section)-scrolled-\(tag)", "(d) header when scrolled")
        {
            var diff = 0.0
            var n = 0.0
            for x in stride(
                from: Reference.scrolledProbeStartX,
                to: scrolled.width - Reference.scrolledProbeRightInset,
                by: Reference.scrolledProbeStepX)
            {
                for y in stride(
                    from: Reference.scrolledProbeY.lowerBound,
                    to: Reference.scrolledProbeY.upperBound, by: Reference.scrolledProbeStepY)
                {
                    diff += scrolled.pixel(x, y).distance(base.pixel(x, y))
                    n += 1
                }
            }
            let mean = n > 0 ? diff / n : .infinity
            record(
                at, "(d) header when scrolled",
                expected: "mean difference ≤ \(fmt(CGFloat(Reference.scrolledHeaderMeanDiff)))",
                got: String(format: "%.1f", mean), ok: mean <= Reference.scrolledHeaderMeanDiff)
        }
    }
}

// MARK: - Onboarding (f)

/// The system's Always scroll bar width (what a scrolling step gives up when the bars are Always).
let alwaysScrollerWidth = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)

// Mockup positions ("OnboardingMoveToApplications", "OnboardingConflict", "OnboardingEnable", "OnboardingEnableNotes",
// "OnboardingEnableWaiting", "OnboardingEnableFailed", "OnboardingEnableError",
// "OnboardingEnableDone", "OnboardingEnableDoneNoShortcut", "Onboarding"; window at
// 50,40 in the artboard), the same in every step and both appearances.
let onboardingShots = [
    "0-move", "1", "2", "2-notes", "2-waiting", "2-failed", "2-error", "2-done",
    "2-done-noshortcut", "3",
]
.flatMap { step in ["light", "dark"].map { "onboarding-\(step)-\($0)" } }
for dirName in ["onboarding", "onboarding-no-shortcut"] {
    guard let (shots, _) = loadFrames(root.appendingPathComponent(dirName)) else {
        harness(dirName, "(f)", "no frames.json (see the capture step in run.sh's output)")
        continue
    }
    // Flags beside the frames: "titleHidden" is the window's `titleVisibility == .hidden`.
    let flags =
        (try? Data(
            contentsOf: root.appendingPathComponent(dirName).appendingPathComponent("frames.json")))
        .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: [String: [Double]]] }
        ?? [:]
    for key in onboardingShots {
        let at = "\(dirName)/\(key)"
        guard let f = shots[key] else {
            harness(at, "(f)", "no capture (see the capture step in run.sh's output)")
            continue
        }
        // The mockup has no title text; `.hiddenTitleBar` alone hides it (no window code).
        let hidden = flags[key]?["titleHidden"]?.first
        record(
            at, "(f) window title hidden", expected: "hidden",
            got: hidden.map { $0 == 1 ? "hidden" : "shown" } ?? "missing",
            ok: hidden == 1)
        func place(_ name: String, _ ok: (CGRect) -> Bool, expected: String) {
            guard let r = f[name] else {
                record(
                    at, "(f) \(name)", expected: expected, got: "missing (view not shown)",
                    ok: false)
                return
            }
            record(at, "(f) \(name)", expected: expected, got: fmt(r), ok: ok(r))
        }
        place(
            "window",
            {
                near($0.width, Reference.onboardingSize.width)
                    && near($0.height, Reference.onboardingSize.height)
            },
            expected:
                "\(fmt(Reference.onboardingSize.width))×\(fmt(Reference.onboardingSize.height))")
        let name = Reference.onboardingAppNameOrigin
        let title = Reference.onboardingTitleOrigin
        place(
            "onbAppName", { near($0.minX, name.x) && near($0.minY, name.y) },
            expected: "at \(fmt(name.x)),\(fmt(name.y))")
        place(
            "onbTitle",
            {
                near($0.minX, title.x)
                    && near($0.minY, title.y, Reference.onboardingTitleYTolerance)
            },
            expected:
                "at \(fmt(title.x)),\(fmt(title.y)) (y ± \(fmt(Reference.onboardingTitleYTolerance)))"
        )
        // The step scrolls when its content is taller than the window (the divider above the
        // buttons shows then). With the system's Always scroll bars the bar takes its own width from
        // the cards; When scrolling bars take none. Same rule as the Settings window: full width, or
        // one system scroller less, and only while the content scrolls.
        let scrolls = f["onbDivider"] != nil
        let cardWidths =
            scrolls
            ? [Reference.onboardingCardWidth, Reference.onboardingCardWidth - alwaysScrollerWidth]
            : [Reference.onboardingCardWidth]
        place(
            "onbCard",
            { r in
                near(r.minX, Reference.onboardingCardX)
                    && cardWidths.contains { w in near(r.width, w) }
            },
            expected:
                "x \(fmt(Reference.onboardingCardX)), width \(fmt(Reference.onboardingCardWidth))"
                + (scrolls
                    ? " or \(fmt(Reference.onboardingCardWidth - alwaysScrollerWidth)) (scrolls, Always scroll bar)"
                    : ""))
        place(
            "onbButtons",
            {
                near($0.maxX, Reference.onboardingButtonsMaxX)
                    && near($0.maxY, Reference.onboardingButtonsMaxY)
            },
            expected:
                "ending at \(fmt(Reference.onboardingButtonsMaxX)),\(fmt(Reference.onboardingButtonsMaxY))"
        )
    }
}

// MARK: - Uninstall alerts (g)

let uninstallDir = root.appendingPathComponent("uninstall")
let uninstallShots = loadFrames(uninstallDir)?.shots
for key in ["confirm", "done", "done-left-behind", "remove", "remove-hint"].flatMap({ k in
    ["light", "dark"].map { "uninstall-\(k)-\($0)" }
}) {
    let at = "uninstall/\(key)"
    guard let sheet = uninstallShots?[key]?["sheet"],
        image(uninstallDir.appendingPathComponent("\(key).png")) != nil
    else {
        harness(at, "(g)", "no capture (see the capture step in run.sh's output)")
        continue
    }
    let min = Reference.alertMinSize
    record(
        at, "(g) alert not cut", expected: "≥ \(fmt(min.width))×\(fmt(min.height))",
        got: "\(fmt(sheet.width))×\(fmt(sheet.height))",
        ok: sheet.width >= min.width && sheet.height >= min.height)
}

// MARK: - Problem report window (h)

// Artboard ReportWindow, each `state` the capture shows (DebugCapture.reportStates). Frames in
// window points from the window's top-left, title bar included (the layout probes' space);
// "content" is the size of the area under the title bar, so it spans
// window.height - content.height … window.height.
let reportDir = root.appendingPathComponent("report")
let reportShots = loadFrames(reportDir)?.shots
for mode in ["light", "dark"] {
    for state in Reference.reportStates {
        let key = "report-\(state)-\(mode)"
        let at = "report/\(key)"
        guard image(reportDir.appendingPathComponent("\(key).png")) != nil,
            let shot = reportShots?[key]
        else {
            harness(at, "(h)", "no capture (see the capture step in run.sh's output)")
            continue
        }
        if state == "discard" {
            guard let alert = shot["sheet"] else {
                harness(at, "(h)", "no alert frame")
                continue
            }
            let min = Reference.alertMinSize
            record(
                at, "(h) alert not cut", expected: "≥ \(fmt(min.width))×\(fmt(min.height))",
                got: "\(fmt(alert.width))×\(fmt(alert.height))",
                ok: alert.width >= min.width && alert.height >= min.height)
            continue
        }
        guard let window = shot["window"], let content = shot["content"] else {
            harness(at, "(h)", "no window frame")
            continue
        }
        record(
            at, "(h) window width", expected: fmt(Reference.reportWindowWidth),
            got: fmt(window.width),
            ok: abs(window.width - Reference.reportWindowWidth) < 1)
        guard let bar = shot["reportButtonBar"] else {
            record(at, "(h) button bar shown", expected: "a frame", got: "none", ok: false)
            continue
        }
        // The bottom bar's line of each state (`ReportView.statusLine`), none in the others.
        let expectedStatus = Reference.reportStatus[state]
        let shownStatus = shot.keys.filter { $0.hasPrefix("reportStatus-") }
            .map { String($0.dropFirst("reportStatus-".count)) }.sorted()
        record(
            at, "(h) bottom bar line", expected: expectedStatus ?? "none",
            got: shownStatus.isEmpty ? "none" : shownStatus.joined(separator: ","),
            ok: shownStatus == [expectedStatus].compactMap { $0 })
        let contentTop = window.height - content.height
        record(
            at, "(h) button bar inside the window",
            expected: "\(fmt(contentTop))…\(fmt(window.height)), \(fmt(content.width)) wide",
            got: fmt(bar),
            ok: bar.height > 0 && bar.minY >= contentTop - 0.5 && bar.maxY <= window.height + 0.5
                && abs(bar.width - content.width) < 1)
    }
}

// MARK: - Updates page of an official build (i)

// Artboard SettingsAbout, both values of its `stage` tweak; a fake updater, so Sparkle itself is
// tested only with real official builds. Frames are the page's layout probes, window points. The
// probes measure rows, not the card: a row spans the card less Reference.cardInset on each
// side (as AXCheck's "Kiểu gõ spans its row"), so the card is the first row widened by it.
let updatesDir = root.appendingPathComponent("updates-release")
let updatesJSON = (try? Data(contentsOf: updatesDir.appendingPathComponent("frames.json")))
    .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: [String: [Double]]] }
let updatesShots = loadFrames(updatesDir)?.shots
let fullCardWidth = Reference.windowWidth - Reference.sidebarWidth - 2 * Reference.formMargin
for (stage, enabled) in [("nostable", [1.0, 0.0]), ("stable", [1.0, 1.0])] {
    for mode in ["light", "dark"] {
        let key = "updates-release-\(stage)-\(mode)"
        let at = "updates-release/\(key)"
        guard let f = updatesShots?[key], let raw = updatesJSON?[key],
            image(updatesDir.appendingPathComponent("\(key).png")) != nil
        else {
            harness(at, "(i)", "no capture (see the capture step in run.sh's output)")
            continue
        }
        record(
            at, "(i) version line", expected: "\"\(Reference.releaseVersionSample)\"",
            got: raw["versionSample"] == [1] ? "shown" : "other", ok: raw["versionSample"] == [1])
        // The version card's first row is always on the page: without it no probe reported,
        // and an absent frame below would prove nothing.
        guard let first = f["firstRow"] else {
            harness(
                at, "(i) probes",
                "no layout probe frames (an older capture, or the probes did not report)")
            continue
        }
        record(
            at, "(i) no installed input method line (official build)", expected: "absent",
            got: f["installedBuild"].map { "shown at \(fmt($0))" } ?? "absent",
            ok: f["installedBuild"] == nil)
        let card = first.insetBy(dx: -Reference.cardInset, dy: 0)
        // Same card as the real window's (a): the detail column less the Form's margins, or
        // one Always scroll bar less when the page scrolls.
        record(
            at, "(i) card x, width",
            expected:
                "x \(fmt(Reference.sidebarWidth + Reference.formMargin)), width \(fmt(fullCardWidth)) (or \(fmt(fullCardWidth - alwaysScrollerWidth)) with an Always scroll bar)",
            got: "x \(fmt(card.minX)), width \(fmt(card.width))",
            ok: near(card.minX, Reference.sidebarWidth + Reference.formMargin)
                && (near(card.width, fullCardWidth)
                    || near(card.width, fullCardWidth - alwaysScrollerWidth))
        )
        guard let row = f["releaseChannel"], let control = f["channelControl"] else {
            record(
                at, "(i) \"Kênh phát hành\" row and control", expected: "shown", got: "missing",
                ok: false)
            continue
        }
        record(
            at, "(i) \"Kênh phát hành\" row in the card",
            expected: "x \(fmt(first.minX)), width \(fmt(first.width))",
            got: "x \(fmt(row.minX)), width \(fmt(row.width))",
            ok: near(row.minX, first.minX) && near(row.width, first.width))
        if let toggle = f["autoCheck"] {
            // The Form centres a row's control on the label's first line, so a control taller
            // than that line starts above the label's frame (the row probe), by a few points.
            // Its slot is between the row above and the row's bottom, across the row's width.
            let slot = CGRect(
                x: row.minX, y: toggle.maxY, width: row.width, height: row.maxY - toggle.maxY)
            record(
                at, "(i) control in its row's slot", expected: "inside \(fmt(slot))",
                got: fmt(control),
                ok: slot.insetBy(dx: -Reference.tolerance, dy: -Reference.tolerance).contains(
                    control))
            // The switch sits at the row's right end, so the row's right edge is the switch's.
            record(
                at, "(i) control right edge = switch right edge", expected: fmt(toggle.maxX),
                got: fmt(control.maxX),
                ok: near(control.maxX, toggle.maxX))
        } else {
            record(
                at, "(i) \"Tự động kiểm tra bản mới\" row", expected: "shown", got: "missing",
                ok: false)
        }
        record(
            at, "(i) control height", expected: fmt(Reference.controlHeight),
            got: fmt(control.height),
            ok: near(control.height, Reference.controlHeight))
        let got =
            raw["channelEnabled"].map { $0.map { $0 == 1 ? "on" : "off" }.joined(separator: ", ") }
            ?? "missing"
        let want = enabled.map { $0 == 1 ? "on" : "off" }.joined(separator: ", ")
        record(
            at, "(i) segments Beta, Chính thức", expected: want, got: got,
            ok: raw["channelEnabled"] == enabled)
        let selected = raw["channelSelected"]?.first
        record(
            at, "(i) selected segment", expected: "Beta (0)",
            got: selected.map { fmt(CGFloat($0)) } ?? "missing",
            ok: selected == 0)
    }
}

print("where | check | expected | got | result")
for row in rows { print(row) }
for failure in failures { print("FAIL", failure) }
for problem in harnessProblems { print("HARNESS", problem) }
if !harnessProblems.isEmpty {
    print("\(harnessProblems.count) harness problem(s): an input was missing; not a UI result.")
}
if !failures.isEmpty { print("\(failures.count) check(s) failed.") }
if failures.isEmpty && harnessProblems.isEmpty {
    print("Pixel and capture checks passed (\(rows.count)).")
}
exit(failures.isEmpty && harnessProblems.isEmpty ? 0 : 1)
