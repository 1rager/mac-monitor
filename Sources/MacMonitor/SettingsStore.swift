import AppKit
import MonitorCore

/// Configurações em uso. Grava sozinha pouco depois da última mudança.
@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            onChange?()
            scheduleSave()
        }
    }
    var texts: Texts { Texts(settings.general.language) }
    var onChange: (() -> Void)?
    /// Aviso a mostrar depois que o app abrir.
    private(set) var startupWarning: String?

    private let file: SettingsFile
    private var canSave = true
    private var pendingSave: Timer?
    private var warnedAboutSaving = false
    /// Há mudança ainda não gravada, inclusive por falha.
    private var isDirty = false

    init(file: SettingsFile = .standard) {
        self.file = file
        settings = .standard
        do {
            switch try file.load() {
            case .firstRun: break
            case .loaded(let saved): settings = saved
            case .recovered(let backup):
                startupWarning = texts.format(.settingsCorrupted, backup.path(percentEncoded: false))
            }
        } catch {
            canSave = false
            startupWarning = texts.format(.settingsUnreadable, error.localizedDescription)
        }
    }

    /// Grava já o que estiver pendente.
    func flush() {
        pendingSave?.invalidate()
        pendingSave = nil
        guard canSave, isDirty else { return }
        do {
            try file.save(settings)
            isDirty = false
            warnedAboutSaving = false
        } catch {
            guard !warnedAboutSaving else { return }
            warnedAboutSaving = true
            Alerts.warn(texts[.saveFailed], error.localizedDescription)
        }
    }

    private func scheduleSave() {
        isDirty = true
        pendingSave?.invalidate()
        let timer = Timer(timeInterval: 0.3, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.flush() }
        }
        RunLoop.main.add(timer, forMode: .common)
        pendingSave = timer
    }
}

@MainActor
enum Alerts {
    static func warn(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate()
        alert.runModal()
    }
}
