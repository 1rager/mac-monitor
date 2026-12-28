import AppKit
import MonitorCore
import UniformTypeIdentifiers

/// Guarda as configurações num arquivo escolhido pela pessoa e lê de volta.
@MainActor
enum SettingsTransfer {
    static func export(_ store: SettingsStore) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Mac Monitor"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.settings.exported().write(to: url, options: .atomic)
        } catch {
            Alerts.warn(store.texts[.exportFailed], error.localizedDescription)
        }
    }

    /// As configurações atuais só mudam depois de o arquivo ser lido por inteiro e a pessoa confirmar.
    static func importFile(into store: SettingsStore) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let texts = store.texts
        do {
            let settings = try AppSettings.imported(from: Data(contentsOf: url))
            let question = NSAlert()
            question.messageText = texts[.importQuestion]
            question.informativeText = texts[.importDetail]
            question.addButton(withTitle: texts[.replace])
            question.addButton(withTitle: texts[.cancel])
            if question.runModal() == .alertFirstButtonReturn { store.settings = settings }
        } catch is AppSettings.NotAnExport {
            Alerts.warn(texts[.importFailed], texts[.importInvalid])
        } catch {
            Alerts.warn(texts[.importFailed], error.localizedDescription)
        }
    }
}
