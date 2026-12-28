import AppKit
import MonitorCore

/// Menu principal, visível com a janela de configurações aberta. É ele que faz
/// Cmd+W, Cmd+C, Cmd+V e afins funcionarem nela.
@MainActor
enum MainMenu {
    static func make(_ texts: Texts) -> NSMenu {
        let main = NSMenu()
        add(to: main, "Mac Monitor", [(texts[.quit], #selector(NSApplication.terminate(_:)), "q")])
        add(to: main, texts[.edit], [
            (texts[.undo], Selector(("undo:")), "z"),
            (texts[.redo], Selector(("redo:")), "Z"),
            (texts[.cut], #selector(NSText.cut(_:)), "x"),
            (texts[.copy], #selector(NSText.copy(_:)), "c"),
            (texts[.paste], #selector(NSText.paste(_:)), "v"),
            (texts[.selectAll], #selector(NSText.selectAll(_:)), "a"),
        ])
        add(to: main, texts[.window], [(texts[.close], #selector(NSWindow.performClose(_:)), "w")])
        return main
    }

    private static func add(to main: NSMenu, _ title: String, _ items: [(String, Selector, String)]) {
        let menu = NSMenu(title: title)
        for (title, action, key) in items { menu.addItem(withTitle: title, action: action, keyEquivalent: key) }
        main.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
    }
}
