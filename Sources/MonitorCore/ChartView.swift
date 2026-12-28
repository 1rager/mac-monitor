import SwiftUI

extension MetricGroup {
    /// Cor de identidade do grupo nas telas. O tray não usa: lá a cor é escolha da pessoa.
    public var tint: Color {
        switch self {
        case .cpu: .blue
        case .memory: .purple
        case .gpu: .orange
        case .network: .teal
        case .disk: .indigo
        case .battery: .green
        case .temperature: .red
        }
    }
}

/// Desenho do AppKit dentro de uma tela em SwiftUI.
public struct AppKitCanvas: View {
    private let draw: @MainActor (CGRect) -> Void
    @Environment(\.colorScheme) private var scheme

    public init(draw: @escaping @MainActor (CGRect) -> Void) { self.draw = draw }

    public var body: some View {
        Canvas { context, size in
            context.withCGContext { cg in
                // O Canvas tem o eixo vertical invertido em relação ao AppKit.
                cg.translateBy(x: 0, y: size.height)
                cg.scaleBy(x: 1, y: -1)
                NSGraphicsContext.saveGraphicsState()
                defer { NSGraphicsContext.restoreGraphicsState() }
                NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
                // Sem isto, as cores do sistema seguiriam o Mac, e não o tema.
                NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
                    MainActor.assumeIsolated { draw(CGRect(origin: .zero, size: size)) }
                }
            }
        }
    }
}

/// O mesmo gráfico do tray, em qualquer tamanho.
public struct ChartView: View {
    private let item: DisplayItem
    private let history: History
    private let now: TimeInterval
    private let color: Color
    private let track: NSColor

    public init(item: DisplayItem, history: History, now: TimeInterval, color: Color, track: NSColor = .labelColor) {
        self.item = item
        self.history = history
        self.now = now
        self.color = color
        self.track = track
    }

    public var body: some View {
        AppKitCanvas { ItemRenderer.drawChart(item, history: history, now: now, in: $0, color: NSColor(color), track: track) }
            .accessibilityHidden(true)
    }
}
