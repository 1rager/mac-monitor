import AppKit
import MonitorCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = SettingsStore(file: DebugOptions.settingsFile ?? .standard)
    private let engine = MonitorEngine()
    private let trayStatus = TrayStatus()
    private let settingsWindow = SettingsWindow()
    private let power = PowerSource()
    private let widgets = WidgetService()
    private var statusItem: StatusItemController?
    private var desktop: DesktopController?
    private var menuTexts: Texts?
    private var terminationSignal: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let actions = AppMenu.Actions(
            openSettings: { [weak self] in self?.showSettings() },
            editDesktop: { [weak self] in self?.desktop?.edit() },
            toggleDesktop: { [weak self] in self?.store.settings.desktop.isVisible.toggle() })
        statusItem = StatusItemController(store: store, engine: engine, status: trayStatus, actions: actions)
        desktop = DesktopController(store: store, engine: engine, actions: actions)
        engine.onUpdate = { [weak self] in
            self?.statusItem?.update()
            self?.desktop?.update()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        store.onChange = { [weak self] in self?.apply() }
        desktop?.onConfiguringChange = { [weak self] in self?.apply() }
        power.onChange = { [weak self] in self?.apply() }
        apply()
        quitCleanlyOnTerminationSignal()
        if DebugOptions.settingsFile != nil { showSettings() }
        if DebugOptions.startsEditing { desktop?.edit() }
        if let warning = store.startupWarning { Alerts.warn(store.texts[.settingsAlert], warning) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
        widgets.flush()
    }

    /// Clique num widget.
    func application(_ application: NSApplication, open urls: [URL]) {
        if let group = urls.lazy.compactMap(ActivityLink.group).first { ActivityMonitorLauncher.open(group: group) }
    }

    private func apply() {
        if menuTexts != store.texts {
            menuTexts = store.texts
            NSApp.mainMenu = MainMenu.make(store.texts)
        }
        desktop?.prepare()
        engine.configure(metrics: store.settings.metricsInUse(desktop: desktop?.layout, isConfiguring: desktop?.isConfiguring ?? false),
                         interval: store.settings.general.interval(onBattery: power.isOnBattery))
        statusItem?.update()
        desktop?.apply()
        widgets.update(store.settings)
    }

    @objc private func screensChanged() { apply() }

    /// Abrir o app de novo (Spotlight, por exemplo) leva às configurações, mesmo com o tray escondido.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    private func showSettings() {
        guard let desktop else { return }
        // O editor cobre a tela e deixaria a janela atrás dele.
        desktop.finishEditing()
        settingsWindow.show(store: store, engine: engine, status: trayStatus, desktop: desktop)
    }

    /// O instalador encerra o app com SIGTERM; assim uma mudança recente ainda é gravada.
    private func quitCleanlyOnTerminationSignal() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        source.resume()
        terminationSignal = source
    }
}
