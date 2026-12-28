import MonitorCore
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    var items: [DisplayItem]
    var records: [MetricID: WidgetRecord]
    var options: WidgetFolder.Options

    /// Hora da leitura mais antiga à vista; `nil` sem nenhuma leitura.
    var readAt: Date? { items.compactMap { records[$0.metric]?.latestTime }.min() }
}

enum Readings {
    /// O sistema escolhe a hora exata; a Apple fala em 15 a 60 minutos.
    static let interval: TimeInterval = 15 * 60

    /// Pede leituras ao app e espera um pouco. Com o app fechado, valem as últimas gravadas.
    static func entry(for items: [DisplayItem]) async -> Entry {
        // Sem a pasta não há leituras; números de exemplo pareceriam reais.
        guard let folder = WidgetFolder.shared() else {
            return Entry(date: .now, items: items, records: [:], options: .init(language: .system, networkUnit: .bytes, theme: .automatic))
        }
        let metrics = Array(Set(items.map(\.metric)))
        let start = Date.now
        folder.request(metrics)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(WidgetFolder.requestNotification as CFString), nil, nil, true)
        var records: [MetricID: WidgetRecord] = [:]
        var loaded: [MetricID: Date] = [:]
        for attempt in 0..<16 {
            if attempt > 0 { try? await Task.sleep(for: .milliseconds(200)) }
            // Só abre de novo o arquivo que mudou.
            for metric in metrics {
                guard let saved = folder.savedAt(metric), saved != loaded[metric] else { continue }
                loaded[metric] = saved
                records[metric] = folder.record(for: metric)
            }
            if metrics.allSatisfy({ isFresh(records[$0], since: start) }) { break }
        }
        return Entry(date: .now, items: items, records: records, options: folder.options())
    }

    private static func isFresh(_ record: WidgetRecord?, since start: Date) -> Bool {
        record?.latestTime.map { $0 > start.addingTimeInterval(-6) } ?? false
    }

    /// Dados de exemplo para a galeria, onde a Apple pede uma prévia imediata.
    static func sample(_ items: [DisplayItem]) -> Entry {
        let now = Date.now, start = now.timeIntervalSince1970
        var records: [MetricID: WidgetRecord] = [:]
        for metric in Set(items.map(\.metric)) {
            var record = WidgetRecord(metric: metric)
            for minute in 0..<360 {
                let wave = 0.4 + 0.22 * sin(Double(minute) / 9) + 0.1 * sin(Double(minute) / 2.3)
                record.append(reading(metric, wave), at: start - Double(359 - minute) * 60)
            }
            records[metric] = record
        }
        return Entry(date: now, items: items, records: records,
                     options: WidgetFolder.shared()?.options() ?? .init(language: .system, networkUnit: .bytes, theme: .automatic))
    }

    private static func reading(_ metric: MetricID, _ share: Double) -> Reading {
        switch metric {
        case .cpuPerCore: Reading(values: (0..<10).map { abs(sin(Double($0) + share)) }, maximum: 1)
        case .memoryComposition: Reading(values: [5e9, 3e9, 2e9], maximum: 17e9)
        case .networkBoth: Reading(values: [share * 9e6, share * share * 4e6], maximum: nil)
        case .batteryTime: Reading(values: [320], maximum: nil)
        default:
            switch metric.unit {
            case .fraction: Reading(values: [share], maximum: 1)
            case .bytes: Reading(values: [share * 17e9], maximum: metric.hasNaturalMaximum ? 17e9 : nil)
            case .bytesPerSecond: Reading(values: [share * 9e6], maximum: nil)
            case .celsius: Reading(values: [30 + share * 30], maximum: 100)
            case .watts: Reading(values: [share * 30], maximum: nil)
            case .minutes: Reading(values: [share * 600], maximum: nil)
            }
        }
    }
}

struct MetricProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry { Readings.sample([DisplayItem(metric: .cpuTotal)]) }

    func snapshot(for intent: MetricIntent, in context: Context) async -> Entry {
        context.isPreview ? Readings.sample(intent.items) : await Readings.entry(for: intent.items)
    }

    func timeline(for intent: MetricIntent, in context: Context) async -> Timeline<Entry> {
        Timeline(entries: [await Readings.entry(for: intent.items)], policy: .after(.now.addingTimeInterval(Readings.interval)))
    }
}

struct PanelProvider: AppIntentTimelineProvider {
    private func items(_ intent: PanelIntent, _ context: Context) -> [DisplayItem] {
        intent.items(limit: PanelView.capacity(context.family))
    }

    func placeholder(in context: Context) -> Entry { Readings.sample(items(PanelIntent(), context)) }

    func snapshot(for intent: PanelIntent, in context: Context) async -> Entry {
        context.isPreview ? Readings.sample(items(intent, context)) : await Readings.entry(for: items(intent, context))
    }

    func timeline(for intent: PanelIntent, in context: Context) async -> Timeline<Entry> {
        Timeline(entries: [await Readings.entry(for: items(intent, context))], policy: .after(.now.addingTimeInterval(Readings.interval)))
    }
}
