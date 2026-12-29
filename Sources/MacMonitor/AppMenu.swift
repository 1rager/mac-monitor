import AppKit
import MonitorCore

/// Menu do clique direito, o mesmo no tray e nos blocos.
@MainActor
enum AppMenu {
    struct Actions {
        let openSettings: () -> Void
        let editDesktop: () -> Void
        let toggleDesktop: () -> Void
    }

    static func make(_ texts: Texts, desktopIsVisible: Bool, actions: Actions) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ActionItem(texts[.settingsMenu], symbol: "gearshape", key: ",", actions.openSettings))
        menu.addItem(.separator())
        menu.addItem(ActionItem(texts[.editDesktop], symbol: "square.grid.2x2", actions.editDesktop))
        menu.addItem(ActionItem(texts[desktopIsVisible ? .hideDesktop : .showDesktop],
                                symbol: desktopIsVisible ? "eye.slash" : "eye", actions.toggleDesktop))
        menu.addItem(.separator())
        menu.addItem(ActionItem(texts[.quit], symbol: "power", key: "q") { NSApp.terminate(nil) })
        return menu
    }
}

private final class ActionItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, symbol: String, key: String = "", _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(chosen), keyEquivalent: key)
        target = self
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError() }

    @objc private func chosen() { run() }
}

extension NSApplication {
    /// Para janelas que a pessoa acabou de pedir.
    ///
    /// `activate()` é só um pedido: vindo de um app sem ícone no Dock, o macOS o ignora sem avisar
    /// e a janela abre atrás do app em uso.
    func comeToFront() { activate(ignoringOtherApps: true) }
}
