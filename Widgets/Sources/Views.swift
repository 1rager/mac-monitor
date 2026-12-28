import MonitorCore
import SwiftUI
import WidgetKit

@main
struct MacMonitorWidgets: WidgetBundle {
    var body: some Widget {
        MetricWidget()
        PanelWidget()
    }
}

struct MetricWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "metric", intent: MetricIntent.self, provider: MetricProvider()) { entry in
            MetricView(entry: entry)
                .themed(entry.options.theme)
                .widgetURL(entry.items.first.map { ActivityLink.url(for: $0.metric.group) })
        }
        .configurationDisplayName("Metric")
        .description("One metric with its recent history.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct PanelWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "panel", intent: PanelIntent.self, provider: PanelProvider()) { entry in
            PanelView(entry: entry)
                .themed(entry.options.theme)
                .widgetURL(entry.items.first.map { ActivityLink.url(for: $0.metric.group) })
        }
        .configurationDisplayName("Panel")
        .description("Several metrics, in the order you choose.")
        .supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge])
    }
}

private extension View {
    /// Fundo e cores do tema escolhido no app; no automático, os do sistema.
    @ViewBuilder func themed(_ theme: BlockTheme) -> some View {
        if let scheme = theme.colorScheme {
            environment(\.colorScheme, scheme).containerBackground(for: .widget) { theme.gradient }
        } else {
            containerBackground(.background, for: .widget)
        }
    }
}

struct MetricView: View {
    let entry: Entry

    var body: some View {
        if let item = entry.items.first {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    MetricIcon(metric: item.metric, theme: entry.options.theme)
                    Text(Texts(entry.options.language).title(item.metric)).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                }
                MetricContent(item: item, entry: entry, valueSize: 26)
                Footer(entry: entry)
            }
        }
    }
}

/// Valor e gráfico, lado a lado no anel e empilhados nos demais.
private struct MetricContent: View {
    let item: DisplayItem
    let entry: Entry
    let valueSize: CGFloat

    var body: some View {
        if item.style.chart == .ring {
            HStack(spacing: 10) {
                MetricChart(item: item, entry: entry).aspectRatio(1, contentMode: .fit)
                MetricValue(item: item, entry: entry, size: valueSize)
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                MetricValue(item: item, entry: entry, size: valueSize)
                if item.style.chart == .number { Spacer(minLength: 0) } else { MetricChart(item: item, entry: entry) }
            }
        }
    }
}

struct PanelView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    nonisolated static func capacity(_ family: WidgetFamily) -> Int {
        switch family {
        case .systemMedium: 4
        case .systemLarge: 8
        default: 12
        }
    }

    /// Poucas métricas num widget grande: uma por linha, com o gráfico largo.
    private var isRoomy: Bool { family != .systemMedium && entry.items.count <= 4 }

    private var columns: Int {
        if isRoomy { return 1 }
        return family == .systemExtraLarge ? min(4, (entry.items.count + 1) / 2) : 2
    }

    private var rows: [[DisplayItem]] {
        stride(from: 0, to: entry.items.count, by: columns).map { Array(entry.items[$0..<min($0 + columns, entry.items.count)]) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 14) {
                    ForEach(row) { item in
                        Link(destination: ActivityLink.url(for: item.metric.group)) { cell(item) }
                    }
                }
            }
            Footer(entry: entry)
        }
    }

    private func cell(_ item: DisplayItem) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(Texts(entry.options.language).title(item.metric))
                    .font(.system(size: isRoomy ? 12 : 10, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                MetricValue(item: item, entry: entry, size: isRoomy ? 24 : 16)
            }
            .frame(width: isRoomy ? 130 : nil, alignment: .leading)
            .layoutPriority(1)
            Spacer(minLength: 0)
            if item.style.chart != .number {
                MetricChart(item: item, entry: entry)
                    .frame(maxWidth: item.style.chart == .ring ? (isRoomy ? 64 : 32) : (isRoomy ? .infinity : 64), maxHeight: isRoomy ? 64 : 32)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
    }
}

// MARK: Peças

private struct MetricIcon: View {
    let metric: MetricID
    let theme: BlockTheme

    var body: some View {
        Image(systemName: metric.symbol).font(.caption.weight(.semibold)).foregroundStyle(Color(nsColor: theme.accent(for: metric.group))).widgetAccentable()
    }
}

private struct MetricValue: View {
    let item: DisplayItem
    let entry: Entry
    let size: CGFloat

    var body: some View {
        let lines = ItemRenderer.valueLines(of: item, reading: entry.records[item.metric]?.latest, networkUnit: entry.options.networkUnit)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines, id: \.self) { line in
                Text(line).font(.system(size: lines.count > 1 ? size * 0.62 : size, weight: .semibold, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .contentTransition(.numericText())
    }
}

private struct MetricChart: View {
    let item: DisplayItem
    let entry: Entry
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        let record = entry.records[item.metric] ?? WidgetRecord(metric: item.metric)
        let history = record.history
        // Com uma janela na frente, o macOS mostra os widgets numa cor só.
        let base = mode == .fullColor ? entry.options.theme.accent(for: item.metric.group) : .white
        let color = mode == .fullColor ? ItemRenderer.color(item, reading: history.latest, foreground: base) : base
        ChartView(item: item, history: history, now: record.chartEnd(at: entry.date.timeIntervalSince1970), color: Color(nsColor: color),
                  track: scheme == .dark || mode != .fullColor ? .white : .black)
            .widgetAccentable()
    }
}

/// Hora da leitura e botão de atualizar.
private struct Footer: View {
    let entry: Entry

    var body: some View {
        HStack(spacing: 4) {
            if let time = entry.readAt {
                if WidgetRecord.needsDate(time, at: entry.date) {
                    Text(time, format: .dateTime.day().month(.abbreviated).hour().minute())
                } else {
                    Text(time, style: .time)
                }
            } else {
                Text(Texts(entry.options.language)[.widgetNoData])
            }
            Spacer(minLength: 0)
            Button(intent: RefreshIntent()) { Image(systemName: "arrow.clockwise").font(.system(size: 10, weight: .bold)) }
                .buttonStyle(.plain)
                .padding(3)
                .contentShape(.rect)
                .accessibilityLabel(Text(Texts(entry.options.language)[.updateNow]))
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(.secondary)
    }
}
