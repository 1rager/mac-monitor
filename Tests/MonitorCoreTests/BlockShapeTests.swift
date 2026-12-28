import AppKit
import Testing
@testable import MonitorCore

/// Medido num widget da Apple sobre fundo preto, do topo para dentro, em pixels de tela Retina.
private let appleRim = [0.40, 0.25, 0.08, 0.05, 0.035, 0.02, 0.016, 0.016, 0.012, 0.008]

@MainActor @Test func rimMatchesAppleWidgets() throws {
    let size = CGSize(width: 164, height: 164), scale = 2, side = Int(size.width) * scale
    let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    let context = try #require(NSGraphicsContext(bitmapImageRep: bitmap)).cgContext
    context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    BlockShape.drawRim(in: CGRect(origin: .zero, size: size), context)
    let data = try #require(bitmap.bitmapData)
    func alpha(_ x: Int, _ y: Int) -> Double { Double(data[y * bitmap.bytesPerRow + x * 4 + 3]) / 255 }

    for (depth, expected) in appleRim.enumerated() {
        #expect(abs(alpha(side / 2, depth) - expected) < 0.012, "topo \(depth): \(alpha(side / 2, depth))")
        #expect(abs(alpha(side / 2, side - 1 - depth) - expected) < 0.012, "base \(depth)")
    }
    // Some nos lados, no meio e fora do contorno.
    #expect(alpha(0, side / 2) < 0.01 && alpha(side - 1, side / 2) < 0.01 && alpha(side / 2, side / 2) == 0)
    #expect(alpha(0, 0) == 0 && alpha(side - 1, side - 1) == 0)
}

@Test func lowBlocksAreNotPills() {
    #expect(BlockShape.cornerRadius(height: 164) == 27)
    #expect(BlockShape.cornerRadius(height: 44) < 22)
}
