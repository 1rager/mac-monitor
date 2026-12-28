import AppKit
import Testing
@testable import MonitorCore

private let options = DisplayOptions(networkUnit: .bits, language: .ptBR)
private let sizes: [CGSize] = [CGSize(width: 104, height: 44), CGSize(width: 224, height: 44), CGSize(width: 104, height: 104),
                               CGSize(width: 224, height: 104), CGSize(width: 104, height: 224), CGSize(width: 464, height: 284),
                               CGSize(width: 164, height: 164), CGSize(width: 344, height: 164), CGSize(width: 344, height: 344)]

private func reading(_ metric: MetricID, _ share: Double) -> Reading {
    switch metric {
    case .cpuPerCore: Reading(values: Array(repeating: share, count: 12), maximum: 1)
    case .memoryComposition: Reading(values: [share * 6e9, share * 6e9, share * 6e9], maximum: 18e9)
    case .networkBoth: Reading(values: [share * 1.2e9, share * 1.2e9], maximum: nil)
    default:
        switch metric.unit {
        case .fraction: Reading(values: [share], maximum: 1)
        case .bytes: Reading(values: [share * 18e9], maximum: metric.hasNaturalMaximum ? 18e9 : nil)
        case .bytesPerSecond: Reading(values: [share * 1.2e9], maximum: nil)
        case .celsius: Reading(values: [share * 110], maximum: 100)
        case .watts: Reading(values: [share * 140], maximum: nil)
        case .minutes: Reading(values: [share * 1500], maximum: nil)
        }
    }
}

private var everyItem: [DisplayItem] {
    MetricID.allCases.flatMap { metric in
        metric.allowedCharts.flatMap { chart in
            LabelStyle.allCases.flatMap { label in
                [true, false].map { showValue in
                    var item = DisplayItem(metric: metric)
                    item.style.chart = chart
                    item.style.label = label
                    item.style.showValue = showValue
                    return item
                }
            }
        }
    }
}

@MainActor @Test func blockPartsStayInsideAndApart() {
    for size in sizes {
        let rect = CGRect(origin: .zero, size: size)
        for item in everyItem {
            let parts = BlockRenderer.parts(of: item, in: rect, options: options)
            let frames = [parts.icon, parts.label, parts.chart, parts.value].compactMap(\.self)
            let name = "\(item.metric) \(item.style.chart) \(item.style.label) \(item.style.showValue) \(size)"
            #expect(!frames.isEmpty, "\(name)")
            for frame in frames {
                #expect(rect.insetBy(dx: 4, dy: 4).contains(frame) && frame.width >= 10 && frame.height >= 8, "\(name) \(frame)")
            }
            if let icon = parts.icon, let chart = parts.chart { #expect(!icon.intersects(chart), "\(name)") }
            if let icon = parts.icon, let value = parts.value { #expect(!icon.intersects(value), "\(name)") }
            if let chart = parts.chart, let label = parts.label { #expect(!chart.intersects(label), "\(name)") }
            if let value = parts.value, let label = parts.label { #expect(!value.intersects(label), "\(name)") }
            if let chart = parts.chart, let value = parts.value, !parts.valueInsideRing { #expect(!chart.intersects(value), "\(name)") }
        }
    }
}

@MainActor @Test func blocksNeverPaintOutside() throws {
    let margin: CGFloat = 8
    for size in sizes {
        for item in everyItem {
            var history = History()
            for second in 0...60 { history.append(reading(item.metric, second.isMultiple(of: 2) ? 1 : 0.3), at: Double(second)) }
            let full = CGSize(width: size.width + margin * 2, height: size.height + margin * 2)
            let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(full.width), pixelsHigh: Int(full.height),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
            BlockRenderer.draw(item, history: history, now: 60, in: CGRect(origin: CGPoint(x: margin, y: margin), size: size),
                               look: BlockLook(foreground: .white, accent: .systemBlue, hasShadow: false), options: options)
            NSGraphicsContext.restoreGraphicsState()
            let data = try #require(bitmap.bitmapData)
            let wide = bitmap.pixelsWide, high = bitmap.pixelsHigh, border = Int(margin), row = bitmap.bytesPerRow
            func painted(_ x: Int, _ y: Int) -> Bool { data[y * row + x * 4 + 3] > 8 }
            // Fora: toda a margem. Dentro: basta o primeiro pixel pintado.
            let outside = (0..<high).contains { y in
                let isEdgeRow = y < border || y >= high - border
                return (0..<(isEdgeRow ? wide : border)).contains { painted($0, y) || painted(wide - 1 - $0, y) }
            }
            let inside = (border..<high - border).contains { y in (border..<wide - border).contains { painted($0, y) } }
            #expect(inside && !outside, "\(item.metric) \(item.style.chart) \(item.style.label) \(size)")
        }
    }
}

@MainActor @Test func biggerBlocksNoticeSmallerChanges() {
    func print(_ value: Double, _ size: CGSize) -> ItemFingerprint {
        var item = DisplayItem(metric: .cpuTotal)
        item.style.chart = .line
        item.style.showValue = false
        var history = History()
        history.append(Reading(values: [value], maximum: 1), at: 0)
        return BlockRenderer.fingerprint(of: item, history: history, now: 0, size: size, options: options)
    }
    let small = sizes[0], large = sizes[5]
    #expect(print(0.500, small) == print(0.503, small))
    #expect(print(0.500, large) != print(0.503, large))
}

@MainActor @Test func longTitleGivesWayToShortLabel() {
    var item = DisplayItem(metric: .memoryComposition)
    #expect(BlockRenderer.title(of: item, fitting: 200, options: options) == "Composição da memória")
    #expect(BlockRenderer.title(of: item, fitting: 45, options: options) == "MEM")
    // O que a pessoa escreveu nunca é trocado.
    item.style.labelText = "Memória do meu Mac"
    #expect(BlockRenderer.title(of: item, fitting: 45, options: options) == "Memória do meu Mac")
}

/// A mesma disposição dos widgets da Apple: ícone e nome em cima, valor grande abaixo e o gráfico no resto.
@MainActor @Test func blocksAreLaidOutLikeAppleWidgets() throws {
    for size in sizes where size.height > 80 {
        for metric in [MetricID.cpuTotal, .networkBoth, .temperatureChip] {
            var item = DisplayItem(metric: metric)
            item.style.chart = .line
            item.style.label = .text
            let rect = CGRect(origin: .zero, size: size)
            let parts = BlockRenderer.parts(of: item, in: rect, options: options)
            let icon = try #require(parts.icon), label = try #require(parts.label)
            let value = try #require(parts.value), chart = try #require(parts.chart)
            #expect(icon.maxX <= label.minX && icon.midY == label.midY)
            #expect(value.maxY <= label.minY && chart.maxY <= value.minY, "\(metric) \(size)")
            #expect(value.minX == icon.minX && chart.minX == icon.minX && parts.valueAlignment == .left)
            #expect(chart.width == rect.width - 2 * chart.minX)
        }
    }
}

@MainActor @Test func ringSitsBesideItsValueWhenThereIsRoom() throws {
    var item = DisplayItem(metric: .memoryUsed)
    item.style.chart = .ring
    item.style.label = .text
    let small = BlockRenderer.parts(of: item, in: CGRect(x: 0, y: 0, width: 164, height: 164), options: options)
    let chart = try #require(small.chart), value = try #require(small.value), label = try #require(small.label)
    #expect(!small.valueInsideRing && chart.maxX < value.minX && chart.midY == value.midY && chart.maxY <= label.minY)
    #expect(BlockRenderer.parts(of: item, in: CGRect(x: 0, y: 0, width: 104, height: 104), options: options).valueInsideRing)
}
