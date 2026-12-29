import AppKit
import MonitorCore

/// Mantém os blocos do desktop de acordo com as configurações e as telas conectadas.
@MainActor
final class DesktopController: NSObject, ObservableObject {
    private let store: SettingsStore
    private let engine: MonitorEngine
    private let actions: AppMenu.Actions
    private var windows: [UUID: BlockWindow] = [:]
    @Published private(set) var screen: DesktopScreen?
    /// O que está na tela, já ajustado ao tamanho dela.
    @Published private(set) var layout: DesktopLayout?
    /// Durante a edição, quem mostra os blocos é o editor.
    @Published private(set) var isEditing = false
    private var editor: DesktopEditorWindow?
    /// A página do desktop está aberta nas configurações e mostra também o valor de blocos escondidos.
    var isConfiguring = false {
        didSet { if isConfiguring != oldValue { onConfiguringChange?() } }
    }
    var onConfiguringChange: (() -> Void)?

    init(store: SettingsStore, engine: MonitorEngine, actions: AppMenu.Actions) {
        self.store = store
        self.engine = engine
        self.actions = actions
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(occlusionChanged),
                                               name: NSWindow.didChangeOcclusionStateNotification, object: nil)
    }

    /// Escolhe a tela e garante o layout dela. Pode mudar as configurações.
    func prepare() {
        let screen = DesktopScreen.current(chosen: store.settings.desktop.screen)
        if self.screen != screen { self.screen = screen }
        guard let screen else {
            if layout != nil { layout = nil }
            return
        }
        var desktop = store.settings.desktop
        desktop.prepare(screen: screen.key, name: screen.name, grid: screen.grid)
        if desktop != store.settings.desktop { store.settings.desktop = desktop }
        let fitted = desktop.layouts[screen.key]?.fitted(to: screen.grid)
        if layout != fitted?.layout { layout = fitted?.layout }
    }

    // MARK: Mudanças no layout

    /// Grava na tela atual o que mudou em relação ao que está à vista.
    func save(_ edited: DesktopLayout) {
        guard let screen, let layout, let saved = store.settings.desktop.layouts[screen.key] else { return }
        store.settings.desktop.layouts[screen.key] = saved.merging(edited, shown: layout)
    }

    /// `nil` quando não há espaço livre.
    @discardableResult
    func add(_ metric: MetricID) -> UUID? {
        let item = DisplayItem(metric: metric)
        guard let screen, let layout = layout?.adding(item, in: screen.grid) else { return nil }
        save(layout)
        return item.id
    }

    func remove(_ id: UUID) {
        guard var layout else { return }
        layout.blocks.removeAll { $0.id == id }
        save(layout)
    }

    func change(_ item: DisplayItem) {
        guard var layout, let index = layout.blocks.firstIndex(where: { $0.id == item.id }) else { return }
        layout.blocks[index].item = item
        save(layout)
    }

    enum SizeResult { case kept, moved, noRoom }

    func resize(_ id: UUID, to size: GridSize) -> SizeResult {
        guard let screen, let layout, let old = layout.blocks.first(where: { $0.id == id })?.frame,
              let resized = layout.placing(id, size: size, in: screen.grid),
              let new = resized.blocks.first(where: { $0.id == id })?.frame else { return .noRoom }
        save(resized)
        return new.x == old.x && new.y == old.y ? .kept : .moved
    }

    /// O layout com o bloco uma ou mais células adiante; `nil` se ele não puder ir para lá.
    func moved(_ block: DesktopBlock, x: Int, y: Int) -> DesktopLayout? {
        screen.flatMap { layout?.moving(block.id, x: block.frame.x + x, y: block.frame.y + y, in: $0.grid) }
    }

    func copyLayout(from key: String) {
        guard let screen else { return }
        store.settings.desktop.copyLayout(from: key, to: screen.key, grid: screen.grid)
    }

    // MARK: Edição

    func edit() {
        guard !isEditing else {
            editor?.makeKeyAndOrderFront(nil)
            return
        }
        if !store.settings.desktop.isVisible { store.settings.desktop.isVisible = true }
        isEditing = true
        let editor = DesktopEditorWindow(desktop: self, store: store, engine: engine) { [weak self] in self?.finishEditing() }
        self.editor = editor
        apply()
        NSApp.comeToFront()
        editor.makeKeyAndOrderFront(nil)
    }

    func finishEditing() {
        guard isEditing else { return }
        editor?.close()
        editor = nil
        isEditing = false
        apply()
    }

    func apply() {
        if isEditing, !store.settings.desktop.isVisible { return finishEditing() }
        if isEditing, let screen, let editor, editor.frame != screen.area { editor.setFrame(screen.area, display: true) }
        let desktop = store.settings.desktop
        let blocks = desktop.isVisible && !isEditing ? layout?.blocks ?? [] : []
        let ids = Set(blocks.map(\.id))
        for (id, window) in windows where !ids.contains(id) {
            window.close()
            windows[id] = nil
        }
        guard let screen else { return }
        for block in blocks {
            let window = windows[block.id] ?? makeWindow(for: block.id)
            let frame = screen.global(block.frame)
            if window.frame != frame { window.setFrame(frame, display: false) }
            window.setBackground(desktop.background, theme: desktop.theme, opacity: desktop.opacity)
            if !window.isVisible { window.orderFrontRegardless() }
        }
        update()
    }

    func update() {
        guard !windows.isEmpty, let layout else { return }
        for block in layout.blocks { update(block) }
    }

    private func update(_ block: DesktopBlock) {
        windows[block.id]?.update(block.item, history: engine.histories[block.item.metric] ?? History(), now: engine.now,
                                  options: store.settings.general.displayOptions, look: store.settings.desktop.look(for: block.item.metric.group))
    }

    private func makeWindow(for id: UUID) -> BlockWindow {
        let window = BlockWindow()
        window.onClick = { [weak self] in
            ActivityMonitorLauncher.open(group: self?.layout?.blocks.first { $0.id == id }?.item.metric.group)
        }
        window.makeMenu = { [weak self] in
            guard let self else { return NSMenu() }
            return AppMenu.make(store.texts, desktopIsVisible: store.settings.desktop.isVisible, actions: actions)
        }
        windows[id] = window
        return window
    }

    /// Ao reaparecer, o bloco mostra já o valor atual, sem esperar a próxima leitura.
    @objc private func occlusionChanged(_ notification: Notification) {
        guard let window = notification.object as? BlockWindow, let id = windows.first(where: { $0.value === window })?.key,
              let block = layout?.blocks.first(where: { $0.id == id }) else { return }
        update(block)
    }
}
