import AppKit
import LynkKeyShared
import Observation
import SwiftUI

/// Leads the user through turning a permission on: opens the page of System Settings, stands beside
/// it with the one thing to do, and goes on by itself once it is done.
@MainActor
@Observable
final class PermissionGuide {
    enum Step: Int, CaseIterable { case open, turnOn, done }

    private(set) var step = Step.open
    @ObservationIgnored let permission: Permission
    @ObservationIgnored private var watch: Task<Void, Never>?
    @ObservationIgnored private var panel: NSPanel?
    /// Whether the user moved the panel, which then stays there.
    @ObservationIgnored private var placed = CGPoint.zero
    @ObservationIgnored private let finished: (Bool) -> Void

    /// - Parameter finished: told once whether the permission is there now.
    init(for permission: Permission, finished: @escaping (Bool) -> Void) {
        self.permission = permission
        self.finished = finished
    }

    func start(opensSettings: Bool) {
        show()
        if opensSettings { openSettings() }
        watch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(600))
                guard let self, !Task.isCancelled else { return }
                if await permission.isGranted() { return complete() }
                follow()
            }
        }
    }

    #if DEBUG
        /// Shows a step that waits for the user, with System Settings left alone.
        func preview(_ step: Step) {
            show()
            self.step = step
        }
    #endif

    func openSettings() {
        permission.request()
        NSWorkspace.shared.open(permission.settings)
        step = .turnOn
    }

    /// The switch is on and does nothing (`Permission.forget`): puts this build in the list instead.
    func startOver() {
        Task {
            await permission.forget()
            openSettings()
        }
    }

    func cancel() { end(false) }

    private func complete() {
        step = .done
        NSRunningApplication.runningApplications(
            withBundleIdentifier: "com.apple.systempreferences"
        ).first?.terminate()
        Task {
            // Long enough to see the last check mark.
            try? await Task.sleep(for: .milliseconds(900))
            end(true)
        }
    }

    private func end(_ isGranted: Bool) {
        watch?.cancel()
        guard let panel else { return }
        panel.orderOut(nil)
        self.panel = nil
        finished(isGranted)
    }

    private func show() {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered, defer: true)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            panel.standardWindowButton(button)?.isHidden = true
        }
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let host = NSHostingController(rootView: PermissionGuideView(guide: self).followsTypeface())
        host.sizingOptions = .preferredContentSize
        host.safeAreaRegions = []
        panel.contentViewController = host
        panel.layoutIfNeeded()
        self.panel = panel
        panel.center()
        placed = panel.frame.origin
        panel.orderFrontRegardless()
    }

    /// Stands beside the window of System Settings.
    private func follow() {
        guard let panel, panel.frame.origin == placed, let window = Self.settingsWindow(),
            let area = (NSScreen.screens.first { $0.frame.intersects(window) } ?? .main)?
                .visibleFrame
        else { return }
        let size = panel.frame.size
        let fits = window.maxX + 14 + size.width <= area.maxX
        let x = fits ? window.maxX + 14 : max(area.minX + 8, window.minX - 14 - size.width)
        placed = CGPoint(x: x, y: max(area.minY + 8, window.maxY - size.height))
        panel.setFrameOrigin(placed)
        placed = panel.frame.origin
    }

    private static func settingsWindow() -> CGRect? {
        guard
            let settings = NSRunningApplication.runningApplications(
                withBundleIdentifier: "com.apple.systempreferences"
            ).first,
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID)
                as? [[String: Any]],
            let info = list.first(where: {
                $0[kCGWindowOwnerPID as String] as? pid_t == settings.processIdentifier
                    && $0[kCGWindowLayer as String] as? Int == 0
            }),
            let bounds = info[kCGWindowBounds as String] as? NSDictionary,
            let rect = CGRect(dictionaryRepresentation: bounds),
            let height = NSScreen.screens.first?.frame.height
        else { return nil }
        // Window lists count from the top of the first screen.
        return CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }
}

private struct PermissionGuideView: View {
    let guide: PermissionGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(
                    isScreen ? "Let Lynk read the screen" : "Translate what you select, in any app"
                )
                .typeface(.headline)
                Text(
                    isScreen
                        ? "Only the area you pick, only when you ask."
                        : "Lynk has to see other apps. It reads only what you click for."
                )
                .typeface(.callout)
                .foregroundStyle(.secondary)
            }
            row(.open, guide.step == .open ? "Allow it once" : "Open System Settings") {
                if guide.step == .open {
                    Button("Open System Settings") { guide.openSettings() }
                        .buttonStyle(.borderedProminent)
                } else if guide.step == .turnOn {
                    Button("Open Again") { guide.openSettings() }.buttonStyle(.link)
                }
            }
            row(.turnOn, "Turn on the switch beside Lynk") {
                if guide.step == .turnOn { example }
            }
            row(.done, "Lynk goes on by itself") { EmptyView() }
            HStack {
                Spacer()
                Button("Not Now") { guide.cancel() }.disabled(guide.step == .done)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
        .frame(width: 330)
        .animation(.easeOut(duration: 0.2), value: guide.step)
    }

    private var isScreen: Bool { guide.permission == .screen }

    private func row(
        _ step: PermissionGuide.Step, _ title: LocalizedStringKey,
        @ViewBuilder more: () -> some View
    ) -> some View {
        let isDone = guide.step.rawValue > step.rawValue || guide.step == .done
        let isNow = guide.step == step && !isDone
        return HStack(alignment: .top, spacing: 11) {
            ZStack {
                Circle().fill(
                    isDone
                        ? AnyShapeStyle(.green)
                        : isNow ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                if isDone {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    Text(verbatim: "\(step.rawValue + 1)").typeface(size: 12, weight: .bold)
                        .foregroundStyle(isNow ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                }
            }
            .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 9) {
                Text(title).fontWeight(isNow ? .semibold : .regular)
                    .chosenTypeface(.body, weight: isNow ? .semibold : .regular)
                    .foregroundStyle(isNow || isDone ? .primary : .secondary)
                    .padding(.top, 3)
                more()
            }
        }
    }

    /// The row to look for, and the way to add it when it is not in the list.
    private var example: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                icon.frame(width: 26, height: 26)
                Text(verbatim: "Lynk")
                Spacer()
                SwitchHint()
            }
            .padding(.horizontal, 11)
            .frame(height: 42)
            .background(.quinary, in: RoundedRectangle(cornerRadius: 9))
            HStack(spacing: 9) {
                icon.frame(width: 34, height: 34)
                    .onDrag { NSItemProvider(object: Bundle.main.bundleURL as NSURL) }
                    .accessibilityHidden(true)
                Text("Not in the list? Drag this icon into it.")
                    .typeface(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Already on?").foregroundStyle(.secondary)
                Button("Ask Again") { guide.startOver() }.buttonStyle(.link)
            }
            .typeface(.callout)
        }
    }

    private var icon: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)).resizable()
    }
}

/// A switch that turns itself on, again and again: a picture, not a control.
private struct SwitchHint: View {
    @State private var isOn = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        Capsule().fill(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            .frame(width: 38, height: 22)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle().fill(.white).padding(2)
            }
            .task {
                if reducesMotion {
                    isOn = true
                    return
                }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(isOn ? 1.4 : 0.9))
                    withAnimation(.easeInOut(duration: 0.25)) { isOn.toggle() }
                }
            }
            .accessibilityHidden(true)
    }
}
