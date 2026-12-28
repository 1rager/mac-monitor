import AppKit

/// Mostra o tray dentro do botão da barra de menus.
///
/// Trocar `button.image` faz o macOS refazer a cópia do ícone para cada tela, e isso era quase todo o
/// consumo do app. Aqui a tela ativa recebe a imagem direto na camada, sem disparar a cópia.
/// O macOS só chama `draw` ao copiar para a tela inativa, quando `button.needsDisplay` é ligado.
@MainActor
final class TrayView: NSView {
    /// Mesmo tom que o macOS dá aos outros ícones na barra inativa.
    private static let inactiveOpacity: CGFloat = 0.45
    private var image: NSImage?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    func show(_ image: NSImage, scale: CGFloat) {
        self.image = image
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.contentsScale = scale
        layer?.contents = image.layerContents(forContentsScale: scale)
        CATransaction.commit()
    }

    override func draw(_ dirtyRect: NSRect) {
        image?.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: Self.inactiveOpacity)
    }

    /// Os cliques são do botão.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
