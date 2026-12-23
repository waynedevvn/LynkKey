import Carbon
import SwiftUI

/// "Remove Lynk Key from Your Input Sources": the sheet that waits while the user removes Lynk Key,
/// which only the user can do (D16; `InputMethodActions.performUninstall`). Built like the
/// add-rule sheet (D9), with no default button, so Return opens nothing by accident.
struct UninstallRemoveSheet: View {
    let actions: InputMethodActions
    @Environment(\.controlActiveState) private var activeState
    private var ui: SystemUINames { SystemUINames.system() }

    static let width: CGFloat = 470

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Remove Lynk Key from Your Input Sources")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    "Only you can remove an input source from macOS. \(ui.systemSettings) has the \(ui.inputSources) list open for you."
                )
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            OnboardingCard(spacing: 10) {
                NumberedLine(
                    number: 1,
                    text: Text(
                        "Select **\(ui.lynkKeyInputSource)** in the list on the left, click **–**, then **\(ui.done)**."
                    ),
                    isCurrent: true)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityHidden(true)
                Text(
                    "Once Lynk Key is gone from the list, the input method is moved to \(ui.trash)."
                )
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
            // Lynk Key being the selected input source can dim "–".
            if actions.lynkKeyIsSelected {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Hint(
                        Text(
                            "You’re using Lynk Key. If the – button is dimmed, first choose another keyboard from the Input menu."
                        ))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(20)
        .frame(width: Self.width, alignment: .leading)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel Uninstall", role: .cancel) { actions.cancelUninstall() }
                    .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Open \(ui.systemSettings)") { actions.showInputSources() }
            }
        }
        // So the hint follows the user's switch of input source.
        .onAppear { actions.refreshLynkKeyIsSelected() }
        .onChange(of: activeState) { _, state in
            if state == .key { actions.refreshLynkKeyIsSelected() }
        }
        .onReceive(
            DistributedNotificationCenter.default().publisher(
                for: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String))
        ) { _ in
            // The notification can come before this process's state changes
            // (`InputMethodActions.selectionPollInterval`).
            actions.refreshLynkKeyIsSelected()
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                actions.refreshLynkKeyIsSelected()
            }
        }
    }
}
