/// Uma leitura: um ou mais valores e, quando existe, o máximo natural da escala.
public struct Reading: Codable, Equatable, Sendable {
    public var values: [Double]
    public var maximum: Double?

    public init(values: [Double], maximum: Double?) {
        self.values = values
        self.maximum = maximum
    }
}

public enum MetricUnit: Sendable {
    case fraction, bytes, bytesPerSecond, celsius, watts, minutes

    /// Máximo que não depende da leitura.
    var fixedMaximum: Double? {
        switch self {
        case .fraction: 1
        case .celsius: 100
        case .bytes, .bytesPerSecond, .watts, .minutes: nil
        }
    }
}

public enum ChartKind: String, Codable, CaseIterable, Sendable {
    case line, bars, ring, stacked, number
}

public enum MetricID: String, Codable, CaseIterable, Sendable {
    case cpuTotal, cpuPerCore, cpuPerformance, cpuEfficiency
    case memoryUsed, memoryPressure, memorySwap, memoryComposition
    case networkDownload, networkUpload, networkBoth
    case gpuUsage, gpuMemory
    case diskRead, diskWrite, diskFree
    case batteryCharge, batteryPower, batteryHealth, batteryTime
    case temperatureChip, temperatureChipMax, temperatureBattery, temperatureSSD

    public var group: MetricGroup {
        switch self {
        case .cpuTotal, .cpuPerCore, .cpuPerformance, .cpuEfficiency: .cpu
        case .memoryUsed, .memoryPressure, .memorySwap, .memoryComposition: .memory
        case .networkDownload, .networkUpload, .networkBoth: .network
        case .gpuUsage, .gpuMemory: .gpu
        case .diskRead, .diskWrite, .diskFree: .disk
        case .batteryCharge, .batteryPower, .batteryHealth, .batteryTime: .battery
        case .temperatureChip, .temperatureChipMax, .temperatureBattery, .temperatureSSD: .temperature
        }
    }

    public var symbol: String {
        switch self {
        case .cpuTotal, .cpuPerCore: "cpu"
        case .cpuPerformance: "hare"
        case .cpuEfficiency: "leaf"
        case .memoryUsed, .memoryComposition: "memorychip"
        case .memoryPressure: "gauge.with.dots.needle.50percent"
        case .memorySwap: "arrow.left.arrow.right"
        case .networkDownload: "arrow.down"
        case .networkUpload: "arrow.up"
        case .networkBoth: "network"
        case .gpuUsage: "cube"
        case .gpuMemory: "square.stack.3d.up"
        case .diskRead: "arrow.down.doc"
        case .diskWrite: "square.and.pencil"
        case .diskFree: "internaldrive"
        case .batteryCharge: "battery.75percent"
        case .batteryPower: "bolt"
        case .batteryHealth: "heart"
        case .batteryTime: "clock"
        case .temperatureChip: "thermometer.medium"
        case .temperatureChipMax: "thermometer.high"
        case .temperatureBattery: "minus.plus.batteryblock"
        case .temperatureSSD: "externaldrive"
        }
    }

    public var unit: MetricUnit {
        switch self {
        case .memoryUsed, .memorySwap, .memoryComposition, .gpuMemory, .diskFree: .bytes
        case .networkDownload, .networkUpload, .networkBoth, .diskRead, .diskWrite: .bytesPerSecond
        case .temperatureChip, .temperatureChipMax, .temperatureBattery, .temperatureSSD: .celsius
        case .batteryPower: .watts
        case .batteryTime: .minutes
        default: .fraction
        }
    }

    /// O primeiro é o padrão da métrica.
    public var allowedCharts: [ChartKind] {
        switch self {
        case .cpuPerCore: [.bars]
        case .memoryComposition: [.stacked, .ring]
        case .networkBoth: [.number, .line]
        case .networkDownload, .networkUpload, .memorySwap, .diskRead, .diskWrite, .gpuMemory, .batteryPower: [.number, .line, .bars]
        case .diskFree, .batteryCharge, .batteryHealth: [.ring, .number, .line, .bars]
        case .batteryTime: [.number]
        default: [.line, .bars, .ring, .number]
        }
    }

    /// Tem máximo natural, então dá para pintar por nível e desenhar em anel.
    public var hasNaturalMaximum: Bool {
        switch self {
        case .memoryUsed, .memoryComposition, .diskFree: true
        default: unit.fixedMaximum != nil
        }
    }

    /// Métricas em que o problema é o valor baixo.
    public var lowerIsWorse: Bool {
        switch self {
        case .diskFree, .batteryCharge, .batteryHealth: true
        default: false
        }
    }

    /// Pode ser mostrada em % ou em GB.
    public var hasTwoFormats: Bool { unit == .bytes && hasNaturalMaximum }
}
