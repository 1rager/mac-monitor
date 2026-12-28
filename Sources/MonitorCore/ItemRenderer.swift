import AppKit

/// O que se vê de um item no tray. Iguais, não há por que redesenhar.
public struct ItemFingerprint: Equatable, Sendable {
    var label: String
    var value: [String]
    var level: UsageLevel?
    /// Alturas ou ângulos em meio ponto, a menor diferença visível; -1 é lacuna.
    var chart: [Int]
}

/// Desenha um item (legenda, gráfico e valor). Usado no tray, na prévia e no desktop.
@MainActor
public enum ItemRenderer {
    private static let gap: CGFloat = 4
    private static let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    private static let smallValueFont = NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium)
    private static let labelFont = NSFont.systemFont(ofSize: 9, weight: .semibold)
    private static let iconWidth: CGFloat = 15
    /// Cada parte de uma métrica com vários valores usa a mesma cor, mais fraca.
    private static let componentAlphas: [CGFloat] = [1, 0.6, 0.35]

    // MARK: Item

    public static func width(of item: DisplayItem, options: DisplayOptions) -> CGFloat {
        let parts = partWidths(item, options)
        let visible = [parts.label, parts.chart, parts.value].filter { $0 > 0 }
        return max(8, visible.reduce(0, +) + gap * CGFloat(max(0, visible.count - 1))).rounded(.up)
    }

    public static func draw(_ item: DisplayItem, history: History, now: TimeInterval, in rect: CGRect,
                            foreground: NSColor, options: DisplayOptions) {
        let networkUnit = options.networkUnit
        let parts = partWidths(item, options)
        let color = self.color(item, reading: history.latest, foreground: foreground)
        var x = rect.minX

        if parts.label > 0 {
            if item.style.label == .icon {
                drawIcon(item.metric.symbol, in: CGRect(x: x, y: rect.minY, width: parts.label, height: rect.height), foreground)
            } else {
                drawText(Texts(options.language).label(of: item), labelFont, foreground.withAlphaComponent(0.8), x: x, in: rect)
            }
            x += parts.label + gap
        }
        if parts.chart > 0 {
            let height = min(rect.height - 6, 16)
            let chartRect = CGRect(x: x, y: rect.midY - height / 2, width: parts.chart, height: height)
            drawChart(item, history: history, now: now, in: chartRect, color: color, track: foreground)
            x += parts.chart + gap
        }
        if parts.value > 0, usesTwoLines(item) {
            let lines = ValueFormatter.lines(history.latest, networkUnit: networkUnit)
            let middle = CGRect(x: x, y: rect.midY - 10, width: parts.value, height: 20)
            let (top, bottom) = middle.divided(atDistance: 10, from: .maxYEdge)
            drawText(lines[0], smallValueFont, color, x: x, in: top)
            drawText(lines[1], smallValueFont, color, x: x, in: bottom)
        } else if parts.value > 0 {
            let text = ValueFormatter.string(history.latest, metric: item.metric,
                                             format: item.style.valueFormat, networkUnit: networkUnit)
            drawText(text, valueFont, color, x: x, in: rect)
        }
    }

    public static func fingerprint(of item: DisplayItem, history: History, now: TimeInterval,
                                   options: DisplayOptions) -> ItemFingerprint {
        let latest = history.latest
        let showsValue = item.style.showValue || item.style.chart == .number
        let value = !showsValue ? [] : usesTwoLines(item)
            ? ValueFormatter.lines(latest, networkUnit: options.networkUnit)
            : [valueText(of: item, history: history, networkUnit: options.networkUnit)]
        return ItemFingerprint(label: item.style.label == .text ? Texts(options.language).label(of: item) : "",
                               value: value, level: item.style.color.level(for: latest, metric: item.metric),
                               chart: chartSteps(item, history: history, now: now, size: CGSize(width: chartWidth(item), height: 16)))
    }

    static func chartSteps(_ item: DisplayItem, history: History, now: TimeInterval, size: CGSize) -> [Int] {
        let latest = history.latest
        let height = size.height * 2
        func steps(_ values: [Double?], _ maximum: Double, _ count: CGFloat) -> [Int] {
            values.map { $0.map { Int((ChartGeometry.share($0, of: maximum) * count).rounded()) } ?? -1 }
        }
        switch item.style.chart {
        case .number: return []
        // Perímetro do anel e largura da barra, em meios pontos.
        case .ring: return latest.map { steps($0.values, $0.maximum ?? 0, .pi * min(size.width, size.height) * 2) } ?? [-1]
        case .stacked: return latest.map { steps($0.values, $0.maximum ?? 0, size.width * 2) } ?? [-1]
        case .bars where item.metric == .cpuPerCore: return latest.map { steps($0.values, 1, height) } ?? [-1]
        case .bars, .line:
            let count = item.style.chart == .line ? lineBuckets(size.width) : barColumns(size.width)
            let components = item.style.chart == .line ? seriesCount(item) : 1
            let series = (0..<components).map { buckets(item, history, now, component: $0, count: count) }
            let maximum = scale(item, latest, series)
            return series.flatMap { steps($0, maximum, height) }
        }
    }

    private static func lineBuckets(_ width: CGFloat) -> Int { max(2, Int(width / 2)) }
    private static func barColumns(_ width: CGFloat) -> Int { max(1, Int((width + 1) / 4)) }
    private static func seriesCount(_ item: DisplayItem) -> Int { item.metric == .networkBoth ? 2 : 1 }

    /// Texto do valor, para telas que o mostram fora do tray.
    public static func valueText(of item: DisplayItem, history: History, networkUnit: NetworkUnit) -> String {
        ValueFormatter.string(history.latest, metric: item.metric, format: item.style.valueFormat, networkUnit: networkUnit)
    }

    /// Valor em uma linha ou, para download e upload, em duas.
    public static func valueLines(of item: DisplayItem, reading: Reading?, networkUnit: NetworkUnit) -> [String] {
        usesTwoLines(item)
            ? ValueFormatter.lines(reading, networkUnit: networkUnit)
            : [ValueFormatter.string(reading, metric: item.metric, format: item.style.valueFormat, networkUnit: networkUnit)]
    }

    static func textWidth(_ text: String) -> CGFloat { width(text, valueFont) }

    private static func partWidths(_ item: DisplayItem, _ options: DisplayOptions) -> (label: CGFloat, chart: CGFloat, value: CGFloat) {
        let unit = options.networkUnit
        let labelText = Texts(options.language).label(of: item)
        let label: CGFloat = switch item.style.label {
        case .none: 0
        case .icon: iconWidth
        case .text: labelText.isEmpty ? 0 : width(labelText, labelFont)
        }
        // "Só número" sem número não mostraria nada.
        let showValue = item.style.showValue || item.style.chart == .number
        let widest = ValueFormatter.widest(metric: item.metric, format: item.style.valueFormat, networkUnit: unit)
        let value = usesTwoLines(item) ? width(ValueFormatter.widestLine(networkUnit: unit), smallValueFont) : textWidth(widest)
        return (label, chartWidth(item), showValue ? value : 0)
    }

    private static func chartWidth(_ item: DisplayItem) -> CGFloat {
        switch item.style.chart {
        case .number: 0
        case .ring: 16
        case .line, .stacked: 32
        case .bars: item.metric == .cpuPerCore ? CGFloat(ProcessInfo.processInfo.processorCount) * 4 - 1 : 35
        }
    }

    static func usesTwoLines(_ item: DisplayItem) -> Bool { item.metric == .networkBoth && item.style.twoLines }

    // MARK: Gráficos

    /// Desenha só o gráfico, ocupando todo o retângulo.
    public static func drawChart(_ item: DisplayItem, history: History, now: TimeInterval, in rect: CGRect,
                                 color: NSColor, track: NSColor) {
        let latest = history.latest
        let trackColor = track.withAlphaComponent(0.18)
        switch item.style.chart {
        case .number:
            break
        case .ring:
            drawRing(latest, in: rect, color: color, track: trackColor)
        case .stacked:
            drawStacked(latest, in: rect, color: color, track: trackColor)
        case .bars where item.metric == .cpuPerCore:
            let count = latest?.values.count ?? ProcessInfo.processInfo.processorCount
            let values: [Double?] = latest?.values ?? Array(repeating: nil, count: count)
            drawBars(values, maximum: 1, in: rect, color: color, track: trackColor)
        case .bars:
            let values = buckets(item, history, now, component: 0, count: barColumns(rect.width))
            let maximum = scale(item, latest, [values])
            drawBars(values, maximum: maximum, in: rect, color: color, track: trackColor)
        case .line:
            let series = (0..<seriesCount(item)).map {
                buckets(item, history, now, component: $0, count: lineBuckets(rect.width))
            }
            drawLines(series, maximum: scale(item, latest, series), in: rect, color: color, track: trackColor)
        }
    }

    private static func buckets(_ item: DisplayItem, _ history: History, _ now: TimeInterval,
                                component: Int, count: Int) -> [Double?] {
        let window = Double(item.style.windowMinutes) * 60
        return ChartGeometry.buckets(history.samples(last: window, now: now), component: component,
                                     window: window, now: now, count: count)
    }

    private static func scale(_ item: DisplayItem, _ latest: Reading?, _ series: [[Double?]]) -> Double {
        ChartGeometry.scaleMaximum(natural: item.metric.unit.fixedMaximum ?? latest?.maximum,
                                   unit: item.metric.unit, visible: series.flatMap(\.self))
    }

    private static func drawLines(_ series: [[Double?]], maximum: Double, in rect: CGRect, color: NSColor, track: NSColor) {
        track.setFill()
        CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 1).fill()
        // A linha não pode ser cortada na borda.
        let plot = rect.insetBy(dx: 0.5, dy: 1)
        for (index, values) in series.enumerated() {
            let tone = color.withAlphaComponent(componentAlphas[min(index, 2)])
            for points in ChartGeometry.lineSegments(values, maximum: maximum, in: plot) {
                let line = NSBezierPath()
                line.move(to: points[0])
                if points.count == 1 { line.line(to: CGPoint(x: points[0].x + 1, y: points[0].y)) }
                for point in points.dropFirst() { line.line(to: point) }
                if index == 0, points.count > 1, let area = line.copy() as? NSBezierPath {
                    area.line(to: CGPoint(x: points[points.count - 1].x, y: plot.minY))
                    area.line(to: CGPoint(x: points[0].x, y: plot.minY))
                    area.close()
                    color.withAlphaComponent(0.25).setFill()
                    area.fill()
                }
                line.lineWidth = 1.2
                line.lineJoinStyle = .round
                tone.setStroke()
                line.stroke()
            }
        }
    }

    private static func drawBars(_ values: [Double?], maximum: Double, in rect: CGRect, color: NSColor, track: NSColor) {
        guard !values.isEmpty else { return }
        let slot = (rect.width + 1) / CGFloat(values.count)
        for (index, value) in values.enumerated() {
            let column = CGRect(x: rect.minX + CGFloat(index) * slot, y: rect.minY, width: max(1, slot - 1), height: rect.height)
            track.setFill()
            column.fill(using: .sourceOver)
            guard let value else { continue }
            color.setFill()
            CGRect(x: column.minX, y: column.minY, width: column.width,
                   height: max(1, column.height * ChartGeometry.share(value, of: maximum))).fill(using: .sourceOver)
        }
    }

    private static func drawRing(_ reading: Reading?, in rect: CGRect, color: NSColor, track: NSColor) {
        let diameter = min(rect.width, rect.height)
        let line = max(2.5, diameter * 0.16)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = (diameter - line) / 2

        func arc(from start: CGFloat, to end: CGFloat, _ stroke: NSColor) {
            let path = NSBezierPath()
            path.appendArc(withCenter: center, radius: radius, startAngle: 90 - start * 360, endAngle: 90 - end * 360, clockwise: true)
            path.lineWidth = line
            stroke.setStroke()
            path.stroke()
        }
        let circle = NSBezierPath(ovalIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        circle.lineWidth = line
        track.setStroke()
        circle.stroke()

        guard let reading, let maximum = reading.maximum else { return }
        var start: CGFloat = 0
        for (index, value) in reading.values.enumerated() {
            let end = min(1, start + ChartGeometry.share(value, of: maximum))
            if end > start { arc(from: start, to: end, color.withAlphaComponent(componentAlphas[min(index, 2)])) }
            start = end
        }
    }

    private static func drawStacked(_ reading: Reading?, in rect: CGRect, color: NSColor, track: NSColor) {
        let height = min(rect.height, max(8, rect.height * 0.5))
        let bar = CGRect(x: rect.minX, y: rect.midY - height / 2, width: rect.width, height: height)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(roundedRect: bar, xRadius: 2.5, yRadius: 2.5).addClip()
        track.setFill()
        bar.fill(using: .sourceOver)
        guard let reading, let maximum = reading.maximum else { return }
        var x = bar.minX
        for (index, value) in reading.values.enumerated() {
            let width = min(bar.maxX - x, bar.width * ChartGeometry.share(value, of: maximum))
            color.withAlphaComponent(componentAlphas[min(index, 2)]).setFill()
            CGRect(x: x, y: bar.minY, width: width, height: bar.height).fill(using: .sourceOver)
            x += width
        }
    }

    // MARK: Cor, texto e ícone

    public static func color(_ item: DisplayItem, reading: Reading?, foreground: NSColor) -> NSColor {
        if case .fixed(let hex) = item.style.color { return NSColor(hex: hex) ?? foreground }
        return switch item.style.color.level(for: reading, metric: item.metric) {
        case .normal: .systemGreen
        case .warning: .systemYellow
        case .critical: .systemRed
        case nil: foreground
        }
    }

    private static func width(_ text: String, _ font: NSFont) -> CGFloat {
        TextMeasure.width(text, font)
    }

    private static func drawText(_ text: String, _ font: NSFont, _ color: NSColor, x: CGFloat, in rect: CGRect) {
        let y = rect.midY - font.capHeight / 2 + font.descender
        (text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [.font: font, .foregroundColor: color])
    }

    static func drawIcon(_ symbol: String, in rect: CGRect, _ color: NSColor) {
        let configuration = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) else { return }
        let scale = min(1, rect.width / image.size.width)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        image.draw(in: CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height))
    }
}
