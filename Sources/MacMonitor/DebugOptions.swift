import Foundation
import MonitorCore

/// Só na compilação de teste: abre a janela com outro arquivo, sem tocar nas configurações reais.
enum DebugOptions {
    #if DEBUG
    static let settingsFile: SettingsFile? = SettingsFile(
        url: ProcessInfo.processInfo.environment["MACMONITOR_SETTINGS"].map { URL(filePath: $0) }
            ?? .applicationSupportDirectory.appending(path: "MacMonitor-dev/settings.json"))
    static let page = ProcessInfo.processInfo.environment["MACMONITOR_PAGE"]
    static let startsEditing = ProcessInfo.processInfo.environment["MACMONITOR_EDIT"] != nil
    static let drawsCoveredBlocks = ProcessInfo.processInfo.environment["MACMONITOR_COVERED"] != nil
    #else
    static let settingsFile: SettingsFile? = nil
    static let page: String? = nil
    static let startsEditing = false
    static let drawsCoveredBlocks = false
    #endif
}
