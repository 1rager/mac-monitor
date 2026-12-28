import AppKit
import MonitorCore

@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store: SettingsStore
    private let engine: MonitorEngine
    private let status: TrayStatus
    private let actions: AppMenu.Actions

    private static let padding: CGFloat = 4
    /// Segundos entre atualizações da cópia na tela inativa, que é a parte cara.
    private static let copyInterval: TimeInterval = 3

    private let view = TrayView(frame: .zero)
    private var copyIsStale = false
    private var lastCopy = -TimeInterval.infinity
    /// Ao abrir, a barra da outra tela ainda está sendo montada; as primeiras cópias não esperam.
    private var eagerCopies = 3

    /// O que está desenhado agora; igual, não há o que fazer.
    private struct Drawn: Equatable {
        var tray: TraySettings
        var options: DisplayOptions
        var dark: Bool
        var scale: CGFloat
        var items: [ItemFingerprint]
    }
    private var drawn: Drawn?

    init(store: SettingsStore, engine: MonitorEngine, status: TrayStatus, actions: AppMenu.Actions) {
        self.store = store
        self.engine = engine
        self.status = status
        self.actions = actions
        super.init()
        item.autosaveName = "MacMonitor"
        guard let button = item.button else { return }
        button.setAccessibilityLabel("Mac Monitor")
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        update()
    }

    func update() {
        guard let button = item.button else { return }
        let settings = store.settings
        let options = settings.general.displayOptions
        let dark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let next = Drawn(tray: settings.tray, options: options, dark: dark, scale: button.window?.backingScaleFactor ?? 2,
                         items: settings.tray.items.map {
            ItemRenderer.fingerprint(of: $0, history: engine.histories[$0.metric] ?? History(), now: engine.now, options: options)
        })
        if next != drawn {
            let settingsChanged = next.tray != drawn?.tray || next.options != drawn?.options
            drawn = next
            draw(next, in: button)
            copyIsStale = true
            if settingsChanged { lastCopy = -.infinity }
        }
        refreshCopy(button)
        updateAdvice(button)
    }

    private func draw(_ next: Drawn, in button: NSStatusBarButton) {
        guard let image = TrayRenderer.image(store.settings, histories: engine.histories, now: engine.now, dark: next.dark) else {
            view.removeFromSuperview()
            item.length = NSStatusItem.variableLength
            button.image = NSImage(systemSymbolName: "gauge.with.dots.needle.50percent", accessibilityDescription: nil)
            return
        }
        if view.superview == nil {
            button.image = nil
            button.addSubview(view)
        }
        let length = image.size.width + Self.padding * 2
        if item.length != length { item.length = length }
        let frame = CGRect(x: Self.padding, y: ((button.bounds.height - image.size.height) / 2).rounded(),
                           width: image.size.width, height: image.size.height)
        if view.frame != frame { view.frame = frame }
        view.show(image, scale: next.scale)
    }

    private func refreshCopy(_ button: NSStatusBarButton) {
        // Folga para o intervalo de leitura não empurrar a cópia para a leitura seguinte.
        guard copyIsStale, NSScreen.screens.count > 1,
              eagerCopies > 0 || engine.now - lastCopy >= Self.copyInterval - 0.5 else { return }
        eagerCopies = max(0, eagerCopies - 1)
        copyIsStale = false
        lastCopy = engine.now
        button.needsDisplay = true
    }

    private func updateAdvice(_ button: NSStatusBarButton) {
        // Também fica invisível com um app em tela cheia; aí a janela de configurações não está à vista.
        let screen = button.window?.screen
        let notchSide = screen?.auxiliaryTopRightArea?.width
        let hidden = notchSide != nil && button.window?.occlusionState.contains(.visible) == false
        let advice = TrayWidthAdvice(trayWidth: view.superview == nil ? 0 : view.frame.width, notchSideWidth: notchSide, isHidden: hidden)
        if status.advice != advice { status.advice = advice }
    }

    @objc private func clicked() {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showMenu()
        } else {
            ActivityMonitorLauncher.open(group: group(at: event))
        }
    }

    private func group(at event: NSEvent) -> MetricGroup? {
        guard let button = item.button else { return nil }
        let layout = TrayRenderer.layout(store.settings)
        let x = button.convert(event.locationInWindow, from: nil).x - view.frame.minX
        return layout.index(at: x).map { store.settings.tray.items[$0].metric.group }
    }

    private func showMenu() {
        // Com um menu fixo o clique esquerdo também o abriria; por isso ele só existe durante o clique.
        item.menu = AppMenu.make(store.texts, desktopIsVisible: store.settings.desktop.isVisible, actions: actions)
        item.button?.performClick(nil)
        item.menu = nil
    }
}
