import CoreGraphics

/// Posição dos segmentos dentro do ícone do tray.
public struct TrayLayout: Equatable, Sendable {
    public let frames: [ClosedRange<CGFloat>]

    public init(widths: [CGFloat], spacing: CGFloat) {
        var x: CGFloat = 0
        frames = widths.map { width in
            defer { x += width + spacing }
            return x...(x + width)
        }
    }

    public var totalWidth: CGFloat { frames.last?.upperBound ?? 0 }

    /// Segmento sob o ponto; num vão ou fora, o mais próximo.
    public func index(at x: CGFloat) -> Int? {
        func distance(_ frame: ClosedRange<CGFloat>) -> CGFloat {
            max(frame.lowerBound - x, x - frame.upperBound, 0)
        }
        return frames.indices.min { distance(frames[$0]) < distance(frames[$1]) }
    }
}
