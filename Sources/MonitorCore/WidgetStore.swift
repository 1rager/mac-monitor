import Foundation

/// Último dia de uma métrica, um ponto por minuto. Os horários são os do relógio, para valer em outro processo.
public struct WidgetRecord: Codable, Equatable, Sendable {
    public struct Point: Codable, Equatable, Sendable {
        public var time: TimeInterval
        /// `nil` é uma lacuna.
        public var reading: Reading?
    }

    public static let duration: TimeInterval = 86_400
    /// Intervalo maior que este entre dois pontos significa que o app ou o Mac estava parado.
    public static let longestStep: TimeInterval = 150

    public let metric: MetricID
    public private(set) var points: [Point] = []

    public init(metric: MetricID) { self.metric = metric }

    public var latest: Reading? { points.last?.reading }
    public var latestTime: Date? { points.last.map { Date(timeIntervalSince1970: $0.time) } }

    public mutating func append(_ reading: Reading?, at time: TimeInterval) {
        // O relógio do Mac foi atrasado: pontos no futuro impediriam qualquer leitura nova.
        points.removeAll { $0.time > time + 120 }
        if let last = points.last {
            guard time > last.time else { return }
            if time - last.time > Self.longestStep, last.reading != nil { points.append(Point(time: last.time + 60, reading: nil)) }
        }
        points.append(Point(time: time, reading: reading))
        // Por núcleo só existe o gráfico do momento.
        let cutoff = metric == .cpuPerCore ? time : time - Self.duration
        points.removeAll { $0.time < cutoff }
    }

    /// Onde o gráfico termina: agora ou, se o app parou de ler, na última leitura. Seguir até agora inventaria uma linha reta.
    public func chartEnd(at now: TimeInterval) -> TimeInterval {
        guard let last = points.last?.time, now - last > Self.longestStep else { return now }
        return last
    }

    /// Só a hora enganaria quando a leitura é de outro dia.
    public static func needsDate(_ reading: Date, at now: Date) -> Bool { !Calendar.current.isDate(reading, inSameDayAs: now) }

    public var history: History {
        var history = History(capacitySeconds: Self.duration)
        for point in points { history.append(point.reading, at: point.time) }
        return history
    }
}

/// Pasta que o app e os widgets enxergam. O widget pede métricas; o app grava as leituras.
public struct WidgetFolder: Sendable {
    /// Com o prefixo da equipe que assinou, o macOS libera a pasta para os dois sem pedir permissão.
    /// O instalador escreve o nome no Info.plist do app e no dos widgets; sem certificado não há widgets nem pasta.
    private static var group: String? { Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String }
    /// Aviso entre processos de que um widget quer leituras novas.
    public static let requestNotification = "local.macmonitor.widget-request"
    /// Um widget removido deixa de pedir; depois disso a métrica não é mais lida.
    private static let requestLifetime: TimeInterval = 86_400

    public struct Options: Codable, Equatable, Sendable {
        public var language: AppLanguage
        public var networkUnit: NetworkUnit
        public var theme: BlockTheme
        /// O que este Mac não tem. O app descobre; os widgets rodam isolados e só leem.
        public var missing: [MetricID]

        enum CodingKeys: String, CodingKey { case language, networkUnit, theme, missing }

        public init(language: AppLanguage, networkUnit: NetworkUnit, theme: BlockTheme, missing: [MetricID] = []) {
            self.language = language
            self.networkUnit = networkUnit
            self.theme = theme
            self.missing = missing
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            language = container.value(.language, or: .system)
            networkUnit = container.value(.networkUnit, or: .bytes)
            theme = container.value(.theme, or: .automatic)
            missing = container.value(.missing, or: [])
        }
    }

    public let url: URL

    public init(url: URL) { self.url = url }

    public static func shared() -> WidgetFolder? {
        group.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }.map { WidgetFolder(url: $0) }
    }

    /// Para os widgets, que não conseguem descobrir sozinhos.
    public static var missingMetrics: Set<MetricID> { Set(shared()?.options().missing ?? []) }

    // MARK: Leituras

    public func record(for metric: MetricID) -> WidgetRecord? {
        guard let data = try? Data(contentsOf: recordURL(metric)),
              let record = try? JSONDecoder().decode(WidgetRecord.self, from: data), record.metric == metric else { return nil }
        return record
    }

    public func save(_ record: WidgetRecord) throws { try write(record, to: recordURL(record.metric)) }

    func recordURL(_ metric: MetricID) -> URL { url.appending(path: "leituras/\(metric.rawValue).json") }

    /// Quando a leitura foi gravada, sem abrir o arquivo.
    public func savedAt(_ metric: MetricID) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: recordURL(metric).path(percentEncoded: false)))?[.modificationDate] as? Date
    }

    // MARK: Opções

    public func options() -> Options {
        (try? Data(contentsOf: optionsURL)).flatMap { try? JSONDecoder().decode(Options.self, from: $0) }
            ?? Options(language: .system, networkUnit: .bytes, theme: .automatic)
    }

    public func save(_ options: Options) throws { try write(options, to: optionsURL) }

    private var optionsURL: URL { url.appending(path: "opcoes.json") }

    // MARK: Pedidos
    // Um arquivo por métrica: pedidos simultâneos não se atropelam.

    public func request(_ metrics: [MetricID]) {
        try? FileManager.default.createDirectory(at: requests, withIntermediateDirectories: true)
        for metric in metrics { try? Data().write(to: requests.appending(path: metric.rawValue)) }
    }

    public func wanted(at now: Date) -> Set<MetricID> {
        let files = (try? FileManager.default.contentsOfDirectory(at: requests, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return Set(files.compactMap { file in
            guard let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  now.timeIntervalSince(date) < Self.requestLifetime else { return nil }
            return MetricID(rawValue: file.lastPathComponent)
        })
    }

    /// Nenhum widget na mesa. Um pedido recente fica: pode ser de um widget que acabou de chegar.
    public func dropRequests(olderThan age: TimeInterval, at now: Date) {
        for metric in MetricID.allCases {
            let file = requests.appending(path: metric.rawValue).path(percentEncoded: false)
            guard let date = (try? FileManager.default.attributesOfItem(atPath: file))?[.modificationDate] as? Date,
                  now.timeIntervalSince(date) > age else { continue }
            try? FileManager.default.removeItem(atPath: file)
        }
    }

    private var requests: URL { url.appending(path: "pedidos") }

    private func write(_ value: some Encodable, to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: file, options: .atomic)
    }
}

/// Link do widget: ele só pode abrir o próprio app, que então abre o Monitor de Atividade.
public enum ActivityLink {
    public static let scheme = "macmonitor"

    public static func url(for group: MetricGroup) -> URL { URL(string: "\(scheme)://activity/\(group.rawValue)")! }

    public static func group(in url: URL) -> MetricGroup? {
        guard url.scheme == scheme, url.host() == "activity" else { return nil }
        return MetricGroup(rawValue: url.lastPathComponent)
    }
}
