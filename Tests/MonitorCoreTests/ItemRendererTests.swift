import AppKit
import Testing
@testable import MonitorCore

private let options = DisplayOptions(networkUnit: .bytes, language: .ptBR)

private func history(_ metric: MetricID, level: Double = 0.6) -> History {
    var history = History()
    for step in 0..<60 {
        let wave = level * (0.7 + 0.3 * sin(Double(step) / 5))
        let reading: Reading = switch metric {
        case .cpuPerCore: Reading(values: (0..<12).map { wave * Double($0 + 1) / 12 }, maximum: 1)
        case .memoryComposition: Reading(values: [6e9 * wave, 3e9, 3e9], maximum: 18e9)
        case .memoryUsed: Reading(values: [18e9 * wave], maximum: 18e9)
        case .memorySwap: Reading(values: [2e9 * wave], maximum: nil)
        case .networkDownload, .networkUpload: Reading(values: [5e6 * wave], maximum: nil)
        case .networkBoth: Reading(values: [5e6 * wave, 1e6 * wave], maximum: nil)
        default: Reading(values: [wave], maximum: 1)
        }
        history.append(reading, at: Double(step))
    }
    return history
}

@MainActor private func inkedPixels(_ item: DisplayItem, _ history: History) -> Int {
    let width = ItemRenderer.width(of: item, options: options)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width.rounded(.up)), pixelsHigh: 22,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    ItemRenderer.draw(item, history: history, now: 59, in: CGRect(x: 0, y: 0, width: width, height: 22),
                      foreground: .black, options: options)
    NSGraphicsContext.restoreGraphicsState()
    var count = 0
    for x in 0..<bitmap.pixelsWide {
        for y in 0..<22 where (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.05 { count += 1 }
    }
    return count
}

@MainActor @Test func everyAllowedChartDrawsWithAndWithoutData() {
    for metric in MetricID.allCases {
        for chart in metric.allowedCharts {
            var style = ItemStyle.standard(for: metric)
            style.chart = chart
            style.label = .none
            style.showValue = false
            let item = DisplayItem(metric: metric, style: style)
            #expect(inkedPixels(item, history(metric)) > 0, "\(metric) \(chart)")
            #expect(inkedPixels(item, History()) > 0, "\(metric) \(chart) sem dados")
        }
    }
}

@MainActor @Test func labelAndValueChangeWidth() {
    var item = DisplayItem(metric: .cpuTotal)
    item.style.label = .none
    item.style.showValue = false
    let bare = ItemRenderer.width(of: item, options: options)
    item.style.showValue = true
    let withValue = ItemRenderer.width(of: item, options: options)
    item.style.label = .text
    #expect(bare < withValue && withValue < ItemRenderer.width(of: item, options: options))
}

@MainActor @Test func reservedWidthFitsEveryValue() {
    for metric in MetricID.allCases {
        for format in ValueFormat.allCases {
            for unit in NetworkUnit.allCases {
                let reserved = ItemRenderer.textWidth(ValueFormatter.widest(metric: metric, format: format, networkUnit: unit))
                for value in [0, 0.01, 0.42, 1.0] {
                    let reading: Reading = switch metric.unit {
                    case .fraction: Reading(values: [value], maximum: 1)
                    case .bytes: Reading(values: [value * 18 * 1_073_741_824], maximum: 18 * 1_073_741_824)
                    case .bytesPerSecond:
                        Reading(values: Array(repeating: value * 1.2e9, count: metric == .networkBoth ? 2 : 1), maximum: nil)
                    case .celsius: Reading(values: [value * 110], maximum: 100)
                    case .watts: Reading(values: [value * 140], maximum: nil)
                    case .minutes: Reading(values: [value * 1500], maximum: nil)
                    }
                    let text = ValueFormatter.string(reading, metric: metric, format: format, networkUnit: unit)
                    #expect(ItemRenderer.textWidth(text) <= reserved, "\(metric): \(text)")
                }
            }
        }
    }
}

@Test func levelColorFollowsThresholds() {
    let style = ColorStyle.level(warning: 0.7, critical: 0.9)
    #expect(style.level(for: Reading(values: [0.5], maximum: 1), metric: .memoryUsed) == .normal)
    #expect(style.level(for: Reading(values: [0.8], maximum: 1), metric: .memoryUsed) == .warning)
    #expect(style.level(for: Reading(values: [19], maximum: 20), metric: .memoryUsed) == .critical)
    #expect(style.level(for: Reading(values: [5], maximum: nil), metric: .memoryUsed) == nil)
    #expect(style.level(for: nil, metric: .memoryUsed) == nil)
}

@Test func hexColors() {
    #expect(NSColor(hex: "#FF8000")?.hexString == "#FF8000")
    #expect(NSColor(hex: "banana") == nil)
}

/// Gera a folha de contato para conferência visual quando CONTACT_SHEET aponta para um arquivo.
@MainActor @Test func contactSheet() throws {
    guard let path = ProcessInfo.processInfo.environment["CONTACT_SHEET"] else { return }
    var items: [DisplayItem] = []
    for metric in MetricID.allCases {
        for chart in metric.allowedCharts {
            for label in LabelStyle.allCases {
                var item = DisplayItem(metric: metric)
                item.style.chart = chart
                item.style.label = label
                if label == .icon { item.style.color = .level(warning: 0.4, critical: 0.9) }
                if label == .text { item.style.color = .fixed(hex: "#0A84FF") }
                items.append(item)
            }
        }
    }
    let rows = (items.count + 2) / 3
    let size = CGSize(width: 520, height: CGFloat(rows) * 28)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = size
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSColor(white: 0.12, alpha: 1).setFill()
    CGRect(origin: .zero, size: size).fill()
    for (index, item) in items.enumerated() {
        let origin = CGPoint(x: CGFloat(index % 3) * 173 + 6, y: size.height - CGFloat(index / 3 + 1) * 28 + 3)
        let width = ItemRenderer.width(of: item, options: options)
        ItemRenderer.draw(item, history: history(item.metric), now: 59,
                          in: CGRect(origin: origin, size: CGSize(width: width, height: 22)),
                          foreground: .white, options: options)
    }
    NSGraphicsContext.current = nil
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: path))
}

@MainActor @Test func twoLinesAreNarrowerThanOne() {
    var item = DisplayItem(metric: .networkBoth)
    #expect(item.style.twoLines)
    let two = ItemRenderer.width(of: item, options: options)
    item.style.twoLines = false
    #expect(two < ItemRenderer.width(of: item, options: options))
}

/// Medido neste Mac: acima de uns 270 pt o macOS esconde o ícone na tela com notch.
@MainActor @Test func standardTrayFitsBesideTheNotch() {
    let settings = AppSettings.standard
    let widths = settings.tray.items.map { ItemRenderer.width(of: $0, options: options) }
    let total = TrayLayout(widths: widths, spacing: settings.tray.spacing).totalWidth
    #expect(total <= 250, "largura \(total), partes \(widths)")
}
