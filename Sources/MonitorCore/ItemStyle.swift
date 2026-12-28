import AppKit

public enum LabelStyle: String, Codable, CaseIterable, Sendable {
    case none, icon, text
}

public enum ValueFormat: String, Codable, CaseIterable, Sendable { case percent, absolute }

public enum NetworkUnit: String, Codable, CaseIterable, Sendable {
    case bytes, bits

    public var title: String { self == .bytes ? "MB/s" : "Mbps" }
}

public enum UsageLevel: Sendable { case normal, warning, critical }

public enum ColorStyle: Codable, Equatable, Sendable {
    /// Acompanha a barra de menus (claro ou escuro).
    case automatic
    case fixed(hex: String)
    /// Verde, amarelo e vermelho; limites de 0 a 1.
    case level(warning: Double, critical: Double)

    /// `nil` quando não se aplica: outro estilo, sem leitura ou sem máximo.
    func level(for reading: Reading?, metric: MetricID) -> UsageLevel? {
        guard case .level(let warning, let critical) = self, let fraction = reading?.fraction else { return nil }
        if metric.lowerIsWorse {
            if fraction <= critical { return .critical }
            return fraction <= warning ? .warning : .normal
        }
        if fraction >= critical { return .critical }
        return fraction >= warning ? .warning : .normal
    }

    /// Limites iniciais; invertidos quando o problema é o valor baixo.
    public static func standardLevel(for metric: MetricID) -> ColorStyle {
        switch metric {
        case .batteryHealth: .level(warning: 0.8, critical: 0.6)
        case .diskFree, .batteryCharge: .level(warning: 0.25, critical: 0.1)
        default: .level(warning: 0.7, critical: 0.9)
        }
    }
}

extension Reading {
    /// Parcela do máximo: média para valores já em fração, soma para partes de um todo.
    var fraction: Double? {
        guard let maximum, maximum > 0, !values.isEmpty else { return nil }
        let sum = values.reduce(0, +)
        return maximum == 1 ? sum / Double(values.count) : sum / maximum
    }
}

public struct ItemStyle: Codable, Equatable, Sendable {
    public var chart: ChartKind
    public var label: LabelStyle
    /// `nil` usa a legenda padrão, no idioma do app.
    public var labelText: String?
    public var showValue: Bool
    public var valueFormat: ValueFormat
    /// Só para métricas com dois valores (download e upload).
    public var twoLines: Bool
    public var color: ColorStyle
    /// Um dos valores de `windowChoices`.
    public var windowMinutes: Int

    public static let windowChoices = [1, 5, 15]
    static let maximumLabelLength = 100

    enum CodingKeys: String, CodingKey {
        case chart, label, labelText, showValue, valueFormat, twoLines, color, windowMinutes
    }

    public static func standard(for metric: MetricID) -> ItemStyle {
        ItemStyle(chart: metric.allowedCharts[0], label: .text, labelText: nil,
                  showValue: metric != .cpuPerCore, valueFormat: metric == .diskFree ? .absolute : .percent, twoLines: metric == .networkBoth, color: .automatic, windowMinutes: 1)
    }
}

/// O que vale para todos os itens na hora de desenhar.
public struct DisplayOptions: Equatable, Sendable {
    public var networkUnit: NetworkUnit
    public var language: AppLanguage

    public init(networkUnit: NetworkUnit, language: AppLanguage) {
        self.networkUnit = networkUnit
        self.language = language
    }
}

/// Uma métrica com a sua aparência. A mesma métrica pode aparecer em vários itens.
public struct DisplayItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var metric: MetricID
    public var style: ItemStyle

    enum CodingKeys: String, CodingKey { case id, metric, style }

    public init(id: UUID = UUID(), metric: MetricID, style: ItemStyle? = nil) {
        self.id = id
        self.metric = metric
        self.style = style ?? .standard(for: metric)
    }
}

extension NSColor {
    /// Aceita "#RRGGBB".
    public convenience init?(hex: String) {
        guard hex.count == 7, hex.hasPrefix("#"), let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        self.init(srgbRed: CGFloat(value >> 16 & 0xFF) / 255, green: CGFloat(value >> 8 & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }

    public var hexString: String {
        guard let color = usingColorSpace(.sRGB) else { return "#000000" }
        func byte(_ component: CGFloat) -> Int { Int((min(1, max(0, component)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(color.redComponent), byte(color.greenComponent), byte(color.blueComponent))
    }
}
