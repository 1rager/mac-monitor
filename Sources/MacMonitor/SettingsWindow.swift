import AppKit
import MonitorCore
import SwiftUI

@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private static let size = CGSize(width: 930, height: 660)
    private static let frameName = "settings"
    private var window: NSWindow?
    private weak var desktop: DesktopController?

    func show(store: SettingsStore, engine: MonitorEngine, status: TrayStatus, desktop: DesktopController) {
        self.desktop = desktop
        if window == nil {
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: Self.size),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.delegate = self
            let hosting = NSHostingController(
                rootView: SettingsView().environmentObject(store).environmentObject(engine).environmentObject(status).environmentObject(desktop))
            // Sem isto, o conteúdo define o tamanho mínimo e a janela cresce sozinha.
            hosting.sizingOptions = []
            window.contentViewController = hosting
            window.contentMinSize = CGSize(width: 880, height: 520)
            window.setContentSize(DebugOptions.settingsFile == nil ? Self.size : window.contentMinSize)
            if DebugOptions.settingsFile != nil || !window.setFrameUsingName(Self.frameName) { window.center() }
            // Um tamanho guardado antes pode ser menor que o mínimo de hoje.
            var content = window.contentRect(forFrameRect: window.frame).size
            content = CGSize(width: max(content.width, window.contentMinSize.width), height: max(content.height, window.contentMinSize.height))
            if content != window.contentRect(forFrameRect: window.frame).size { window.setContentSize(content) }
            if DebugOptions.settingsFile == nil { window.setFrameAutosaveName(Self.frameName) }
            self.window = window
        }
        // Com a janela aberta, o app aparece no Dock e no Cmd+Tab, para ela não se perder atrás das outras.
        NSApp.setActivationPolicy(.regular)
        NSApp.comeToFront()
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        window?.makeKeyAndOrderFront(nil)
    }

    /// Solta a janela ao fechar; escondida, ela continuaria redesenhando a cada leitura.
    func windowWillClose(_ notification: Notification) {
        window?.contentViewController = nil
        window = nil
        // Solta junto com a janela, a página pode não avisar que saiu de cena.
        desktop?.isConfiguring = false
        NSApp.setActivationPolicy(.accessory)
    }
}

/// Se o tray está cabendo na barra de menus.
@MainActor
final class TrayStatus: ObservableObject {
    @Published var advice = TrayWidthAdvice.fits
}

private struct SettingsView: View {
    private enum Page: String { case tray, desktop, general }
    @EnvironmentObject private var store: SettingsStore
    private static let pageKey = "settingsPage"
    @State private var page: Page? = (DebugOptions.page ?? UserDefaults.standard.string(forKey: pageKey)).flatMap(Page.init) ?? .tray

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                SidebarRow(title: store.texts[.tray], symbol: "menubar.rectangle", color: .blue).tag(Page.tray)
                SidebarRow(title: store.texts[.desktop], symbol: "square.grid.2x2.fill", color: .teal).tag(Page.desktop)
                SidebarRow(title: store.texts[.general], symbol: "gearshape.fill", color: .gray).tag(Page.general)
            }
            .safeAreaInset(edge: .bottom) {
                Text(verbatim: "Powered by OMNIZE")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 12)
            }
            .frame(minWidth: 200)
            .toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 260)
        } detail: {
            switch page ?? .tray {
            case .tray: TraySettingsView().navigationTitle(store.texts[.tray])
            case .desktop: DesktopSettingsView().navigationTitle(store.texts[.desktop])
            case .general: GeneralSettingsView().navigationTitle(store.texts[.general])
            }
        }
        .onChange(of: page) { UserDefaults.standard.set(page?.rawValue, forKey: Self.pageKey) }
    }
}

private struct SidebarRow: View {
    let title: String
    let symbol: String
    let color: Color

    var body: some View {
        Label {
            Text(title)
        } icon: {
            IconTile(symbol: symbol, color: color, size: 22)
        }
        .padding(.vertical, 2)
    }
}
