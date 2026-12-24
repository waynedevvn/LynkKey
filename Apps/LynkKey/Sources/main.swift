import Foundation

#if DEBUG
    // Before the reconcile: the read must see the log as it was, with nothing started.
    FaultLogCommand.runIfRequested()
#endif

ReconcileCommand.runIfRequested()
LoginCommand.runIfRequested()

#if DEBUG
    // Debug checks without a window: each prints one value and exits.
    DebugSettingsCommand.runIfRequested()
    SettingsCapture.runIfRequested()
    if CommandLine.arguments.contains("--print-localizations") {
        print(Bundle.main.preferredLocalizations)
        exit(0)
    }
    if CommandLine.arguments.contains("--print-input-source-name") {
        print(SystemUINames.system().lynkKeyInputSource)
        exit(0)
    }
#endif

LynkKeyApp.main()
