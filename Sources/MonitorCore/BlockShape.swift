import SwiftUI

/// O contorno de um bloco do desktop, com as medidas dos widgets da Apple.
public struct BlockShape: InsettableShape {
    private var inset: CGFloat = 0

    public init() {}

    /// Menor nos blocos baixos, para não virarem uma pílula.
    public static func cornerRadius(height: CGFloat) -> CGFloat { min(27, (height * 0.3).rounded()) }

    public func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: Self.cornerRadius(height: rect.height), style: .continuous).inset(by: inset).path(in: rect)
    }

    public func inset(by amount: CGFloat) -> BlockShape {
        var shape = self
        shape.inset += amount
        return shape
    }

    // MARK: Brilho do vidro

    /// Quanto de branco há em cada meio ponto, da borda para dentro.
    private static let rim: [CGFloat] = [0.40, 0.25, 0.08, 0.05, 0.035, 0.02, 0.016, 0.016, 0.012, 0.008]
    private static let step: CGFloat = 0.5

    /// O fio de luz do Liquid Glass: forte em cima e embaixo, some ao longo dos cantos.
    /// Não depende das leituras: quem chama desenha uma vez só.
    public static func drawRim(in rect: CGRect, _ context: CGContext) {
        let reach = cornerRadius(height: rect.height) / rect.height
        for (index, strength) in rim.enumerated() {
            let outer = BlockShape().inset(by: CGFloat(index) * step).path(in: rect).cgPath
            let inner = BlockShape().inset(by: CGFloat(index + 1) * step).path(in: rect).cgPath
            let light = CGColor(gray: 1, alpha: strength), none = CGColor(gray: 1, alpha: 0)
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(), colors: [light, none, none, light] as CFArray,
                                            locations: [0, reach, 1 - reach, 1]) else { return }
            context.saveGState()
            context.addPath(outer)
            context.addPath(inner)
            context.clip(using: .evenOdd)
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: rect.minY), end: CGPoint(x: 0, y: rect.maxY), options: [])
            context.restoreGState()
        }
    }
}
