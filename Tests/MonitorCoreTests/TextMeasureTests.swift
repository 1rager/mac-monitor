import AppKit
import Testing
@testable import MonitorCore

@MainActor @Test func rememberedWidthMatchesRealOne() {
    for size in [9.0, 12, 34] {
        let font = TextMeasure.rounded(size, .semibold)
        let real = ("88,8 GB" as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
        #expect(TextMeasure.width("88,8 GB", font) == real)
        #expect(TextMeasure.width("88,8 GB", font) == real)
    }
    #expect(TextMeasure.rounded(12, .semibold) === TextMeasure.rounded(12, .semibold))
    #expect(TextMeasure.rounded(12, .semibold) != TextMeasure.rounded(12, .bold))
}

@MainActor @Test func measureMemoryIsLimited() {
    let font = TextMeasure.rounded(11, .regular)
    for number in 0..<2000 { _ = TextMeasure.width("valor \(number)", font) }
    #expect(TextMeasure.count <= TextMeasure.limit)
}
