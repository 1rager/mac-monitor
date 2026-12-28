import AppKit
import MonitorCore

@MainActor
enum ActivityMonitorLauncher {
    private static let bundleID = "com.apple.ActivityMonitor"

    /// Abre na aba do grupo. Se o app já estiver aberto, só o traz para a frente:
    /// trocar a aba nesse caso exigiria permissão de Acessibilidade.
    static func open(group: MetricGroup?) {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
        if let group, !running {
            CFPreferencesSetAppValue("SelectedTab" as CFString,
                                     group.activityMonitorTab as CFNumber,
                                     bundleID as CFString)
            CFPreferencesAppSynchronize(bundleID as CFString)
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            NSSound.beep()
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }
}
