import Foundation

enum ValueFormatter {
    static let missing = "--"
    /// Segue a região do Mac, não o idioma do app.
    static let decimalSeparator = Locale.current.decimalSeparator ?? "."

    static func string(_ reading: Reading?, metric: MetricID, format: ValueFormat, networkUnit: NetworkUnit) -> String {
        guard let reading, let first = reading.values.first else { return missing }
        let networkUnit = metric.group == .network ? networkUnit : .bytes
        switch metric.unit {
        case .bytesPerSecond:
            let numbers = reading.values.map { rate($0, networkUnit) }
            return metric == .networkBoth && numbers.count == 2
                ? "↓\(numbers[0]) ↑\(numbers[1]) \(networkUnit.title)"
                : "\(rate(first, networkUnit)) \(networkUnit.title)"
        case .bytes where format == .absolute || reading.maximum == nil:
            // Como no macOS: memória em base 1024, armazenamento em base 1000.
            let gigabyte: Double = metric.group == .disk ? 1_000_000_000 : 1_073_741_824
            return "\(compact(reading.values.reduce(0, +) / gigabyte)) GB"
        case .celsius:
            return "\(Int(bounded: first.rounded()))°"
        case .watts:
            return "\(compact(first)) W"
        case .minutes:
            return String(format: "%d:%02d", Int(bounded: first) / 60, Int(bounded: first) % 60)
        case .bytes, .fraction:
            guard let fraction = reading.fraction else { return missing }
            return "\(Int(bounded: (fraction * 100).rounded()))%"
        }
    }

    /// Download em cima, upload embaixo.
    static func lines(_ reading: Reading?, networkUnit: NetworkUnit) -> [String] {
        guard let values = reading?.values, values.count == 2 else { return ["↓\(missing)", "↑\(missing)"] }
        return zip(["↓", "↑"], values).map { "\($0)\(rate($1, networkUnit)) \(networkUnit.title)" }
    }

    static func widestLine(networkUnit: NetworkUnit) -> String { "↓8888 \(networkUnit.title)" }

    /// Texto mais largo que o item pode mostrar; reserva o espaço para o tray não "dançar".
    static func widest(metric: MetricID, format: ValueFormat, networkUnit: NetworkUnit) -> String {
        let networkUnit = metric.group == .network ? networkUnit : .bytes
        return switch metric.unit {
        case .bytesPerSecond:
            metric == .networkBoth ? "↓8888 ↑8888 \(networkUnit.title)" : "8888 \(networkUnit.title)"
        case .bytes where format == .absolute || !metric.hasNaturalMaximum: metric.group == .disk ? "8888 GB" : "88,8 GB"
        case .celsius: "188°"
        case .watts: "88,8 W"
        case .minutes: "88:88"
        case .bytes, .fraction: "100%"
        }
    }

    private static func rate(_ bytesPerSecond: Double, _ unit: NetworkUnit) -> String {
        let value = (unit == .bits ? bytesPerSecond * 8 : bytesPerSecond) / 1_000_000
        return compact(value)
    }

    /// A partir de 100, sem casa decimal.
    private static func compact(_ value: Double) -> String {
        value >= 99.95 ? String(Int(bounded: value.rounded())) : decimal(value)
    }

    /// Uma casa decimal.
    private static func decimal(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: decimalSeparator)
    }
}

extension Int {
    /// A conversão comum derruba o app com um número absurdo, que um sensor ou um arquivo estragado pode trazer.
    init(bounded value: Double) { self = value.isNaN ? 0 : Int(Swift.min(1e15, Swift.max(-1e15, value))) }
}
