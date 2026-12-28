import AppIntents
import MonitorCore
import WidgetKit

// O macOS mostra estes textos na tela "Editar widget". Os fixos estão em inglês aqui e traduzidos nos .lproj.

/// Métrica escolhida na configuração; os nomes vêm da mesma tabela do app.
struct MetricEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Metric"
    static let defaultQuery = MetricQuery()

    let id: String
    var metric: MetricID? { MetricID(rawValue: id) }

    init(_ metric: MetricID) { id = metric.rawValue }

    var displayRepresentation: DisplayRepresentation {
        guard let metric else { return DisplayRepresentation(title: "\(id)") }
        return DisplayRepresentation(title: "\(Texts(.system).title(metric))", image: .init(systemName: metric.symbol))
    }
}

struct MetricQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [MetricEntity] {
        identifiers.compactMap { MetricID(rawValue: $0).map(MetricEntity.init) }
    }

    /// Agrupadas como no app.
    func suggestedEntities() async throws -> IntentItemCollection<MetricEntity> {
        let texts = Texts(.system), missing = WidgetFolder.missingMetrics
        return IntentItemCollection(sections: MetricGroup.allCases.compactMap { group in
            let metrics = MetricID.allCases.filter { $0.group == group && !missing.contains($0) }
            return metrics.isEmpty ? nil : IntentItemSection("\(texts.title(group))", items: metrics.map(MetricEntity.init))
        })
    }

    func defaultResult() async -> MetricEntity? { MetricEntity(.cpuTotal) }
}

enum ChartChoice: String, AppEnum {
    case automatic, line, bars, ring, number

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Chart"
    static let caseDisplayRepresentations: [ChartChoice: DisplayRepresentation] = [
        .automatic: "Automatic", .line: "Line", .bars: "Bars", .ring: "Ring", .number: "Number only",
    ]

    /// O gráfico pedido, se a métrica o aceita; senão, o padrão dela.
    func chart(for metric: MetricID) -> ChartKind {
        let wanted: ChartKind? = switch self {
        case .automatic: nil
        case .line: .line
        case .bars: .bars
        case .ring: .ring
        case .number: .number
        }
        if let wanted, wanted == .number || metric.allowedCharts.contains(wanted) { return wanted }
        // "Só número" é o padrão do tray para algumas métricas; aqui há espaço para o histórico.
        return metric.allowedCharts.first { $0 != .number } ?? .number
    }
}

enum PeriodChoice: String, AppEnum {
    case hour, sixHours, day

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Period"
    static let caseDisplayRepresentations: [PeriodChoice: DisplayRepresentation] = [
        .hour: "1 hour", .sixHours: "6 hours", .day: "24 hours",
    ]

    var minutes: Int {
        switch self {
        case .hour: 60
        case .sixHours: 360
        case .day: 1440
        }
    }
}

enum ColorChoice: String, AppEnum {
    case automatic, level, blue, green, yellow, orange, red, purple, lightBlue

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Color"
    static let caseDisplayRepresentations: [ColorChoice: DisplayRepresentation] = [
        .automatic: "Automatic", .level: "By level", .blue: "Blue", .green: "Green", .yellow: "Yellow",
        .orange: "Orange", .red: "Red", .purple: "Purple", .lightBlue: "Light blue",
    ]

    func style(for metric: MetricID) -> ColorStyle {
        switch self {
        case .automatic: .automatic
        case .level: metric.hasNaturalMaximum ? .standardLevel(for: metric) : .automatic
        case .blue: .fixed(hex: "#0A84FF")
        case .green: .fixed(hex: "#30D158")
        case .yellow: .fixed(hex: "#FFD60A")
        case .orange: .fixed(hex: "#FF9F0A")
        case .red: .fixed(hex: "#FF453A")
        case .purple: .fixed(hex: "#BF5AF2")
        case .lightBlue: .fixed(hex: "#64D2FF")
        }
    }
}

struct MetricIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Metric"

    @Parameter(title: "Metric") var metric: MetricEntity?
    @Parameter(title: "Chart", default: .automatic) var chart: ChartChoice
    @Parameter(title: "Period", default: .hour) var period: PeriodChoice
    @Parameter(title: "Color", default: .automatic) var color: ColorChoice

    var items: [DisplayItem] { [DisplayItem(metric?.metric ?? .cpuTotal, chart, period, color)] }
}

struct PanelIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Panel"

    @Parameter(title: "Metrics", size: [
        .systemMedium: .init(min: 1, max: 4), .systemLarge: .init(min: 1, max: 8), .systemExtraLarge: .init(min: 1, max: 12),
    ]) var metrics: [MetricEntity]?
    @Parameter(title: "Chart", default: .automatic) var chart: ChartChoice
    @Parameter(title: "Period", default: .hour) var period: PeriodChoice
    @Parameter(title: "Color", default: .automatic) var color: ColorChoice

    static let standard: [MetricID] = [.cpuTotal, .memoryUsed, .networkBoth, .diskFree, .gpuUsage, .temperatureChip, .batteryCharge, .batteryPower]

    func items(limit: Int) -> [DisplayItem] {
        let chosen = (metrics ?? []).compactMap(\.metric)
        let missing = WidgetFolder.missingMetrics
        return (chosen.isEmpty ? Self.standard.filter { !missing.contains($0) } : chosen).prefix(limit).map { DisplayItem($0, chart, period, color) }
    }
}

private extension DisplayItem {
    init(_ metric: MetricID, _ chart: ChartChoice, _ period: PeriodChoice, _ color: ColorChoice) {
        var style = ItemStyle.standard(for: metric)
        style.chart = chart.chart(for: metric)
        style.windowMinutes = period.minutes
        style.color = color.style(for: metric)
        self.init(metric: metric, style: style)
    }
}

/// Botão do widget. Ao terminar, o macOS sempre refaz a linha do tempo, sem gastar a cota diária.
struct RefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "Update now"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult { .result() }
}
