import ServiceManagement

/// Abrir junto com o Mac. O estado é do sistema, não do nosso arquivo.
@MainActor
final class LoginItem: ObservableObject {
    @Published private(set) var isEnabled = false
    @Published private(set) var problem: Problem?

    enum Problem { case needsApproval, failed(String) }

    init() { refresh() }

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        problem = status == .requiresApproval ? .needsApproval : nil
    }

    func set(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            refresh()
        } catch {
            refresh()
            problem = .failed(error.localizedDescription)
        }
    }
}
