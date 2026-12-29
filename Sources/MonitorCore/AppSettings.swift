import Foundation

public struct TraySettings: Codable, Equatable, Sendable {
    public static let spacingRange: ClosedRange<Double> = 4...24
    /// O macOS já soma 8 pt de cada lado do ícone; -8 é a borda dele, o limite sem cortar o desenho.
    public static let marginRange: ClosedRange<Double> = -8...8
    static let maximumItems = 50

    public var items: [DisplayItem]
    public var separators: Bool
    /// Entre os itens.
    public var spacing: Double
    /// Antes do primeiro item e depois do último, em pontos inteiros. O fim padrão é menor porque
    /// o último valor costuma ter sobra: a largura dele é a do maior número possível.
    public var leadingMargin: Double = 0
    public var trailingMargin: Double = -4

    /// Comprimento do ícone na barra; o conteúdo começa em `leadingMargin`.
    public func buttonLength(contentWidth: CGFloat) -> CGFloat {
        max(1, contentWidth + leadingMargin + trailingMargin)
    }
}

public struct GeneralSettings: Codable, Equatable, Sendable {
    public static let intervals: [Double] = [1, 2, 5]

    /// Segundos entre leituras.
    public var interval: Double
    public var networkUnit: NetworkUnit
    public var language: AppLanguage
    /// Fora da tomada, atualiza mais devagar.
    public var batterySaver: Bool

    public func interval(onBattery: Bool) -> Double { batterySaver && onBattery ? max(interval, 5) : interval }

    public var displayOptions: DisplayOptions { DisplayOptions(networkUnit: networkUnit, language: language) }
}

public struct AppSettings: Codable, Equatable, Sendable {
    /// 2: legenda padrão deixou de ser gravada como texto.
    static let currentVersion = 2

    public var version = currentVersion
    public var tray: TraySettings
    public var desktop: DesktopSettings
    public var general: GeneralSettings

    public static let standard: AppSettings = {
        var memory = DisplayItem(metric: .memoryUsed)
        memory.style.chart = .ring
        var network = DisplayItem(metric: .networkBoth)
        network.style.label = .none
        return AppSettings(
            tray: TraySettings(items: [DisplayItem(metric: .cpuTotal), memory, network], separators: false, spacing: 8),
            desktop: .standard,
            general: GeneralSettings(interval: 1, networkUnit: .bytes, language: .system, batterySaver: false))
    }()

    /// Só o que aparece é lido; `desktop` é o layout da tela em uso.
    /// Com a página do desktop aberta, os blocos escondidos também: ela mostra o valor deles.
    public func metricsInUse(desktop layout: DesktopLayout?, isConfiguring: Bool = false) -> Set<MetricID> {
        let blocks = desktop.isVisible || isConfiguring ? layout?.blocks ?? [] : []
        return Set(tray.items.map(\.metric) + blocks.map(\.item.metric))
    }
}

// MARK: Exportar e importar

extension AppSettings {
    public struct NotAnExport: Error {}
    /// Um arquivo exportado tem alguns KB.
    static let maximumImportSize = 1_000_000

    public func exported() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    /// A leitura comum aceita quase tudo; aqui, um arquivo qualquer não pode virar "configurações padrão".
    public static func imported(from data: Data) throws -> AppSettings {
        guard data.count <= maximumImportSize, let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any], fields["version"] is Int,
              (fields["tray"] as? [String: Any])?["items"] is [Any],
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data) else { throw NotAnExport() }
        return settings
    }
}

// MARK: Leitura tolerante
// Campo ausente ou inválido usa o padrão; item que esta versão não conhece é descartado sozinho.

private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: Decoder) { value = try? Value(from: decoder) }
}

extension KeyedDecodingContainer {
    func value<T: Decodable>(_ key: Key, or fallback: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? fallback
    }
}

extension AppSettings {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let savedVersion = container.value(.version, or: 1)
        version = Self.currentVersion
        tray = container.value(.tray, or: Self.standard.tray)
        desktop = container.value(.desktop, or: Self.standard.desktop)
        general = container.value(.general, or: Self.standard.general)
        if savedVersion < 2 {
            let portuguese = Texts(.ptBR)
            for index in tray.items.indices where tray.items[index].style.labelText == portuguese.defaultLabel(tray.items[index].metric) {
                tray.items[index].style.labelText = nil
            }
        }
    }
}

extension TraySettings {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = AppSettings.standard.tray
        var seen = Set<UUID>()
        items = (try? container.decode([Lossy<DisplayItem>].self, forKey: .items))?.compactMap(\.value).prefix(Self.maximumItems).map { item in
            var item = item
            if !seen.insert(item.id).inserted { item.id = UUID() }
            return item
        } ?? standard.items
        separators = container.value(.separators, or: standard.separators)
        let spacing = container.value(.spacing, or: standard.spacing)
        self.spacing = min(Self.spacingRange.upperBound, max(Self.spacingRange.lowerBound, spacing))
        func margin(_ key: CodingKeys, or standard: Double) -> Double {
            min(Self.marginRange.upperBound, max(Self.marginRange.lowerBound, container.value(key, or: standard))).rounded()
        }
        leadingMargin = margin(.leadingMargin, or: standard.leadingMargin)
        trailingMargin = margin(.trailingMargin, or: standard.trailingMargin)
    }
}

extension DesktopSettings {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = Self.standard
        isVisible = container.value(.isVisible, or: standard.isVisible)
        screen = try? container.decodeIfPresent(String.self, forKey: .screen)
        lastScreen = try? container.decodeIfPresent(String.self, forKey: .lastScreen)
        layouts = ((try? container.decode([String: Lossy<DesktopLayout>].self, forKey: .layouts)) ?? [:]).compactMapValues(\.value)
        theme = container.value(.theme, or: standard.theme)
        background = container.value(.background, or: standard.background)
        opacity = min(Self.opacityRange.upperBound, max(Self.opacityRange.lowerBound, container.value(.opacity, or: standard.opacity)))
    }
}

extension DesktopLayout {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        screenName = try? container.decodeIfPresent(String.self, forKey: .screenName)
        var seen = Set<UUID>()
        blocks = try container.decode([Lossy<DesktopBlock>].self, forKey: .blocks).compactMap(\.value).prefix(Self.maximumBlocks).map { block in
            var block = block
            if !seen.insert(block.id).inserted { block.item.id = UUID() }
            return block
        }
    }
}

extension GridRect {
    /// Valores absurdos são trazidos para perto; quem encaixa na tela é `fitted(to:)`.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func number(_ key: CodingKeys, from minimum: Int) throws -> Int {
            min(1000, max(minimum, try container.decode(Int.self, forKey: key)))
        }
        x = try number(.x, from: 0)
        y = try number(.y, from: 0)
        width = try number(.width, from: DesktopBlock.minimumSize.columns)
        height = try number(.height, from: DesktopBlock.minimumSize.rows)
    }
}

extension GeneralSettings {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = AppSettings.standard.general
        let interval = container.value(.interval, or: standard.interval)
        self.interval = Self.intervals.contains(interval) ? interval : standard.interval
        networkUnit = container.value(.networkUnit, or: standard.networkUnit)
        language = container.value(.language, or: standard.language)
        batterySaver = container.value(.batterySaver, or: standard.batterySaver)
    }
}

extension DisplayItem {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        metric = try container.decode(MetricID.self, forKey: .metric)
        id = container.value(.id, or: UUID())
        style = .standard(for: metric)
        guard let fields = try? container.nestedContainer(keyedBy: ItemStyle.CodingKeys.self, forKey: .style) else { return }
        let chart = fields.value(.chart, or: style.chart)
        if metric.allowedCharts.contains(chart) { style.chart = chart }
        style.label = fields.value(.label, or: style.label)
        style.labelText = (try? fields.decodeIfPresent(String.self, forKey: .labelText)).map { String($0.prefix(ItemStyle.maximumLabelLength)) }
        style.showValue = fields.value(.showValue, or: style.showValue)
        style.valueFormat = fields.value(.valueFormat, or: style.valueFormat)
        style.twoLines = fields.value(.twoLines, or: style.twoLines)
        style.color = fields.value(.color, or: style.color)
        if case .level(let warning, let critical) = style.color {
            style.color = .level(warning: min(1, max(0, warning)), critical: min(1, max(0, critical)))
        }
        let minutes = fields.value(.windowMinutes, or: style.windowMinutes)
        if ItemStyle.windowChoices.contains(minutes) { style.windowMinutes = minutes }
    }
}
