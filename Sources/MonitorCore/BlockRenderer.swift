import AppKit

/// Cores de um bloco, conforme o fundo e o modo claro ou escuro.
public struct BlockLook: Equatable {
    public var foreground: NSColor
    /// Cor do gráfico quando a pessoa não escolheu outra.
    public var accent: NSColor
    /// Sem fundo, a sombra mantém o texto legível sobre qualquer papel de parede.
    public var hasShadow: Bool

    public init(foreground: NSColor, accent: NSColor, hasShadow: Bool) {
        self.foreground = foreground
        self.accent = accent
        self.hasShadow = hasShadow
    }
}

/// Desenha um item no tamanho de um bloco do desktop.
@MainActor
public enum BlockRenderer {
    struct Parts {
        var icon: CGRect?
        var label: CGRect?
        var chart: CGRect?
        var value: CGRect?
        var valueSize: CGFloat = 17
        var valueAlignment = NSTextAlignment.left
        var valueInsideRing = false
    }

    private static let gap: CGFloat = 8
    private static let labelSize: CGFloat = 11
    private static let iconSize: CGFloat = 14
    private static let smallestSize: CGFloat = 8

    public static func draw(_ item: DisplayItem, history: History, now: TimeInterval, in rect: CGRect,
                            look: BlockLook, options: DisplayOptions) {
        let parts = parts(of: item, in: rect, options: options)
        let color = ItemRenderer.color(item, reading: history.latest, foreground: look.accent)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: rect).addClip()
        if look.hasShadow {
            let shadow = NSShadow()
            shadow.shadowColor = .black.withAlphaComponent(0.6)
            shadow.shadowBlurRadius = 2
            shadow.shadowOffset = CGSize(width: 0, height: -0.5)
            shadow.set()
        }
        if let chart = parts.chart {
            ItemRenderer.drawChart(item, history: history, now: now, in: chart, color: color, track: look.foreground)
        }
        if let icon = parts.icon { ItemRenderer.drawIcon(item.metric.symbol, in: icon, look.accent) }
        if let label = parts.label {
            drawText([title(of: item, fitting: label.width, options: options)], size: labelSize, titleFont, look.foreground, in: label, .left)
        }
        if let value = parts.value {
            // Só número: a cor escolhida vai no próprio valor.
            let tone = item.style.chart == .number && item.style.color != .automatic ? color : look.foreground
            drawText(lines(of: item, history.latest, options), size: parts.valueSize, { TextMeasure.rounded($0, .semibold) }, tone, in: value, parts.valueAlignment)
        }
    }

    public static func fingerprint(of item: DisplayItem, history: History, now: TimeInterval, size: CGSize,
                                   options: DisplayOptions) -> ItemFingerprint {
        let parts = parts(of: item, in: CGRect(origin: .zero, size: size), options: options)
        return ItemFingerprint(
            label: parts.label == nil ? "" : Texts(options.language).blockTitle(of: item),
            value: parts.value == nil ? [] : lines(of: item, history.latest, options),
            level: item.style.color.level(for: history.latest, metric: item.metric),
            chart: parts.chart.map { ItemRenderer.chartSteps(item, history: history, now: now, size: $0.size) } ?? [])
    }

    /// Nome inteiro ou, se nem com a menor letra ele couber, a legenda curta.
    static func title(of item: DisplayItem, fitting available: CGFloat, options: DisplayOptions) -> String {
        let texts = Texts(options.language)
        let full = texts.blockTitle(of: item)
        guard item.style.labelText == nil, width([full], titleFont(smallestSize)) > available else { return full }
        return texts.defaultLabel(item.metric)
    }

    // MARK: Disposição

    /// A dos widgets da Apple: ícone e nome em cima, valor grande abaixo e o gráfico no resto.
    static func parts(of item: DisplayItem, in rect: CGRect, options: DisplayOptions) -> Parts {
        let title = Texts(options.language).blockTitle(of: item)
        let hasTitle = item.style.label == .text && !title.isEmpty
        let hasIcon = hasTitle || item.style.label == .icon
        let hasValue = item.style.showValue || item.style.chart == .number
        let widest = !hasValue ? nil : ItemRenderer.usesTwoLines(item)
            ? ValueFormatter.widestLine(networkUnit: options.networkUnit)
            : ValueFormatter.widest(metric: item.metric, format: item.style.valueFormat, networkUnit: options.networkUnit)

        if rect.height < 80 {
            let area = rect.insetBy(dx: 10, dy: 6)
            guard hasIcon || hasValue else { return Parts(chart: area) }
            let titleWidth = hasTitle ? width([title], titleFont(labelSize)) : nil
            return compactParts(item, area, titleWidth: titleWidth, hasIcon: hasIcon, widest: widest)
        }
        let isRoomy = rect.height >= 150
        let area = rect.insetBy(dx: isRoomy ? 16 : 12, dy: isRoomy ? 16 : 12)
        var parts = Parts(), rest = area
        if hasIcon {
            let (header, below) = area.divided(atDistance: iconSize, from: .maxYEdge)
            parts.icon = header.divided(atDistance: iconSize, from: .minXEdge).slice
            if hasTitle { parts.label = header.divided(atDistance: iconSize + 5, from: .minXEdge).remainder }
            rest = below.divided(atDistance: isRoomy ? 6 : 3, from: .maxYEdge).remainder
        }
        if item.style.chart == .ring { return ringParts(parts, rest, widest: widest) }
        guard widest != nil else {
            parts.chart = rest
            return parts
        }
        let twoLines = ItemRenderer.usesTwoLines(item)
        parts.valueSize = twoLines ? (isRoomy ? 16 : 13) : 26
        let (value, below) = rest.divided(atDistance: twoLines ? (isRoomy ? 38 : 31) : 29, from: .maxYEdge)
        parts.value = value
        if item.style.chart != .number { parts.chart = below.divided(atDistance: isRoomy ? 6 : 4, from: .maxYEdge).remainder }
        return parts
    }

    /// Uma linha de altura: texto à esquerda e gráfico no resto.
    private static func compactParts(_ item: DisplayItem, _ area: CGRect, titleWidth: CGFloat?, hasIcon: Bool, widest: String?) -> Parts {
        let size: CGFloat = 15
        let twoLines = widest != nil && ItemRenderer.usesTwoLines(item)
        let hasChart = item.style.chart != .number
        let minimumChart = !hasChart ? -gap : item.style.chart == .ring ? area.height : 30
        // Com duas linhas de valor, não sobra altura para o nome.
        let title = twoLines ? nil : titleWidth, showsIcon = hasIcon && !twoLines
        let valueWidth = widest.map { width([$0], TextMeasure.rounded(size, .semibold)) } ?? 0
        let needed = max(valueWidth, showsIcon ? iconSize + (title.map { $0 + 5 } ?? 0) : 0)
        let textWidth = min(needed.rounded(.up), area.width - minimumChart - gap)
        let (text, rest) = area.divided(atDistance: hasChart ? textWidth : area.width, from: .minXEdge)
        var parts = Parts(valueSize: size)
        if hasChart {
            let chart = rest.divided(atDistance: gap, from: .minXEdge).remainder
            parts.chart = item.style.chart == .ring
                ? CGRect(x: chart.maxX - area.height, y: chart.minY, width: area.height, height: area.height) : chart
        }
        let header: CGRect
        if showsIcon, widest != nil {
            let (top, bottom) = text.divided(atDistance: iconSize, from: .maxYEdge)
            header = top
            parts.value = bottom
        } else {
            header = CGRect(x: text.minX, y: text.midY - iconSize / 2, width: text.width, height: iconSize)
            if widest != nil { parts.value = text }
        }
        if showsIcon {
            parts.icon = header.divided(atDistance: iconSize, from: .minXEdge).slice
            // Sem espaço para ao menos um pedaço do nome, o ícone basta.
            if title != nil, header.width >= iconSize + 5 + 20 {
                parts.label = header.divided(atDistance: iconSize + 5, from: .minXEdge).remainder
            }
        }
        return parts
    }

    /// Valor ao lado do anel ou, em bloco estreito, no meio dele.
    private static func ringParts(_ start: Parts, _ rest: CGRect, widest: String?) -> Parts {
        var parts = start
        guard let widest else {
            parts.chart = rest
            return parts
        }
        let spacing: CGFloat = 12
        let side = min(rest.height, rest.width - spacing - width([widest], TextMeasure.rounded(26, .semibold)))
        if side >= 44 {
            parts.chart = CGRect(x: rest.minX, y: rest.midY - side / 2, width: side, height: side)
            parts.value = CGRect(x: rest.minX + side + spacing, y: rest.midY - 16, width: rest.width - side - spacing, height: 32)
            parts.valueSize = 26
            return parts
        }
        let inner = min(rest.width, rest.height) * 0.6
        parts.chart = rest
        parts.value = CGRect(x: rest.midX - inner / 2, y: rest.midY - inner / 4, width: inner, height: inner / 2)
        parts.valueSize = 17
        parts.valueAlignment = .center
        parts.valueInsideRing = true
        return parts
    }

    // MARK: Texto

    private static func lines(of item: DisplayItem, _ reading: Reading?, _ options: DisplayOptions) -> [String] {
        ItemRenderer.valueLines(of: item, reading: reading, networkUnit: options.networkUnit)
    }

    /// Nome na fonte normal e valor na arredondada, como nos widgets da Apple.
    private static func titleFont(_ size: CGFloat) -> NSFont { TextMeasure.standard(size, .semibold) }

    private static func width(_ lines: [String], _ font: NSFont) -> CGFloat {
        lines.map { TextMeasure.width($0, font) }.max() ?? 0
    }

    /// Diminui a letra até caber; no mínimo, corta com reticências.
    private static func drawText(_ lines: [String], size: CGFloat, _ makeFont: (CGFloat) -> NSFont, _ color: NSColor, in rect: CGRect,
                                 _ alignment: NSTextAlignment) {
        let lineHeight = rect.height / CGFloat(lines.count)
        var size = max(smallestSize, min(size, (lineHeight * 0.95).rounded(.down)))
        while size > smallestSize, width(lines, makeFont(size)) > rect.width { size -= 1 }
        let font = makeFont(size)
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byTruncatingTail
        for (index, line) in lines.enumerated() {
            let middle = rect.maxY - lineHeight * (CGFloat(index) + 0.5)
            let height = (font.ascender - font.descender).rounded(.up)
            let baseline = middle - font.capHeight / 2
            (line as NSString).draw(with: CGRect(x: rect.minX, y: baseline, width: rect.width, height: height),
                                    options: [.truncatesLastVisibleLine],
                                    attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
        }
    }
}
