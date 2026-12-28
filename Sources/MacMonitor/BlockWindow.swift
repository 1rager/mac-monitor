import AppKit
import MonitorCore
import SwiftUI

/// Um bloco do desktop. Cada um tem a própria janela: o vão entre eles deixa o clique passar
/// e o macOS avisa quais estão cobertos.
final class BlockWindow: NSPanel {
    private let chart = BlockView()
    private let rim = RimView()
    private var backdrop: NSView?
    private var background: (BlockBackground, BlockTheme, Double)?

    /// Clique esquerdo; o direito pede o menu.
    var onClick: (() -> Void)?
    var makeMenu: (() -> NSMenu)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        // Definido à mão, vale também para as partes transparentes do bloco.
        ignoresMouseEvents = false
        let content = NSView()
        content.wantsLayer = true
        content.layer?.cornerCurve = .continuous
        content.layer?.masksToBounds = true
        contentView = content
        chart.frame = content.bounds
        chart.autoresizingMask = [.width, .height]
        content.addSubview(chart)
        rim.frame = content.bounds
        rim.autoresizingMask = [.width, .height]
        content.addSubview(rim)
    }

    override func setFrame(_ frame: NSRect, display: Bool) {
        super.setFrame(frame, display: display)
        contentView?.layer?.cornerRadius = BlockShape.cornerRadius(height: frame.height)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Redesenha só se algo visível mudou e o bloco não está coberto. Coberto, ganha ao menos a primeira leitura.
    func update(_ item: DisplayItem, history: History, now: TimeInterval, options: DisplayOptions, look: BlockLook) {
        guard occlusionState.contains(.visible) || !chart.hasReading || DebugOptions.drawsCoveredBlocks else { return }
        chart.update(item, history: history, now: now, options: options, look: look)
    }

    func setBackground(_ style: BlockBackground, theme: BlockTheme, opacity: Double) {
        guard background == nil || background! != (style, theme, opacity) else { return }
        background = (style, theme, opacity)
        appearance = theme.appearance
        rim.isHidden = style == .none
        backdrop?.removeFromSuperview()
        backdrop = nil
        guard style != .none, let contentView else { return }
        let backdrop = NSView(frame: contentView.bounds)
        backdrop.autoresizingMask = [.width, .height]
        // Opaco, o desfoque não apareceria e só gastaria.
        if style == .translucent, opacity < 1 {
            let blur = NSVisualEffectView(frame: backdrop.bounds)
            blur.autoresizingMask = [.width, .height]
            blur.material = .hudWindow
            blur.blendingMode = .behindWindow
            blur.state = .active
            backdrop.addSubview(blur)
        }
        let fill = FillView(frame: backdrop.bounds)
        fill.autoresizingMask = [.width, .height]
        fill.theme = theme
        fill.alphaValue = opacity
        backdrop.addSubview(fill)
        contentView.addSubview(backdrop, positioned: .below, relativeTo: chart)
        self.backdrop = backdrop
    }

    override func mouseUp(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { showMenu(event) } else { onClick?() }
    }

    override func rightMouseUp(with event: NSEvent) { showMenu(event) }

    private func showMenu(_ event: NSEvent) {
        guard let menu = makeMenu?() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: chart)
    }
}

/// O fundo do tema. Como o brilho, não é desenhado de novo a cada leitura.
private final class FillView: NSView {
    var theme = BlockTheme.automatic

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) { NSGradient(colors: theme.colors)?.draw(in: bounds, angle: -90) }
}

/// O brilho da borda, em camada própria: só é desenhado de novo se o bloco mudar de tamanho.
private final class RimView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current.map { BlockShape.drawRim(in: bounds, $0.cgContext) }
    }
}

/// O desenho do bloco, sem o fundo.
private final class BlockView: NSView {
    private struct Drawn: Equatable {
        var item: DisplayItem
        var options: DisplayOptions
        var look: BlockLook
        var size: CGSize
        var content: ItemFingerprint
    }
    private var drawn: Drawn?
    private var history = History()
    private var now: TimeInterval = 0
    var hasReading: Bool { history.latest != nil }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func update(_ item: DisplayItem, history: History, now: TimeInterval, options: DisplayOptions, look: BlockLook) {
        let next = Drawn(item: item, options: options, look: look, size: bounds.size,
                         content: BlockRenderer.fingerprint(of: item, history: history, now: now, size: bounds.size, options: options))
        guard next != drawn else { return }
        drawn = next
        self.history = history
        self.now = now
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    /// Passar para uma tela com outra densidade.
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let drawn else { return }
        BlockRenderer.draw(drawn.item, history: history, now: now, in: bounds, look: drawn.look, options: drawn.options)
    }

    override func accessibilityLabel() -> String? {
        drawn.map { Texts($0.options.language).blockTitle(of: $0.item) }
    }

    override func accessibilityValue() -> Any? {
        drawn.map { ItemRenderer.valueText(of: $0.item, history: history, networkUnit: $0.options.networkUnit) }
    }
}
