import CoreGraphics
import Testing
@testable import MonitorCore

@Test func placesSegmentsWithSpacing() {
    let layout = TrayLayout(widths: [30, 20, 50], spacing: 10)
    #expect(layout.frames == [0...30, 40...60, 70...120])
    #expect(layout.totalWidth == 120)
}

@Test func clickPicksSegmentOrNearest() {
    let layout = TrayLayout(widths: [30, 20], spacing: 10)
    #expect(layout.index(at: 5) == 0)
    #expect(layout.index(at: 50) == 1)
    #expect(layout.index(at: 33) == 0)
    #expect(layout.index(at: 38) == 1)
    #expect(layout.index(at: -4) == 0)
    #expect(layout.index(at: 500) == 1)
}

@Test func emptyLayout() {
    let layout = TrayLayout(widths: [], spacing: 10)
    #expect(layout.totalWidth == 0)
    #expect(layout.index(at: 5) == nil)
}

@Test func marginsSetTheButtonLength() {
    var tray = AppSettings.standard.tray
    tray.leadingMargin = 3
    tray.trailingMargin = -5
    #expect(tray.buttonLength(contentWidth: 100) == 98)
}

@Test func buttonLengthIsNeverNegative() {
    // Comprimento negativo tem outro significado para o NSStatusItem.
    var tray = AppSettings.standard.tray
    tray.leadingMargin = TraySettings.marginRange.lowerBound
    tray.trailingMargin = TraySettings.marginRange.lowerBound
    #expect(tray.buttonLength(contentWidth: 8) == 1)
}
