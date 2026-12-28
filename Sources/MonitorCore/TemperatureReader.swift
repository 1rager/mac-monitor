import Foundation

/// Sensores de temperatura. A Apple não documenta esta interface: se ela mudar numa
/// atualização do macOS, `init` devolve `nil` e só estas métricas ficam sem leitura.
final class TemperatureReader {
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias FloatValue = @convention(c) (AnyObject, Int32) -> Double

    private static let temperatureEvent: Int64 = 15
    private let client: AnyObject
    private let sensors: [(name: String, service: AnyObject)]
    private let copyEvent: CopyEvent
    private let floatValue: FloatValue

    init?() {
        guard let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else { return nil }
        func function<T>(_ name: String, _ type: T.Type) -> T? { dlsym(library, name).map { unsafeBitCast($0, to: type) } }
        guard let create = function("IOHIDEventSystemClientCreate", Create.self),
              let setMatching = function("IOHIDEventSystemClientSetMatching", SetMatching.self),
              let copyServices = function("IOHIDEventSystemClientCopyServices", CopyServices.self),
              let copyProperty = function("IOHIDServiceClientCopyProperty", CopyProperty.self),
              let copyEvent = function("IOHIDServiceClientCopyEvent", CopyEvent.self),
              let floatValue = function("IOHIDEventGetFloatValue", FloatValue.self),
              let client = create(kCFAllocatorDefault)?.takeRetainedValue() else { return nil }
        _ = setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let services = copyServices(client)?.takeRetainedValue() as? [AnyObject] ?? []
        sensors = services.compactMap { service in
            guard let name = copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String,
                  Self.metrics(for: name) != nil else { return nil }
            return (name, service)
        }
        guard !sensors.isEmpty else { return nil }
        self.client = client
        self.copyEvent = copyEvent
        self.floatValue = floatValue
    }

    /// Ler um sensor é das leituras mais caras do app; só os que alimentam estas métricas são lidos.
    func readings(for metrics: Set<MetricID>) -> [MetricID: Reading] {
        Self.readings(sensors.filter { Self.isNeeded($0.name, for: metrics) }.compactMap { sensor in
            guard let event = copyEvent(sensor.service, Self.temperatureEvent, 0, 0)?.takeRetainedValue() else { return nil }
            return (sensor.name, floatValue(event, Int32(Self.temperatureEvent << 16)))
        })
    }

    static func readings(_ sensors: [(name: String, value: Double)]) -> [MetricID: Reading] {
        var values: [MetricID: [Double]] = [:]
        for sensor in sensors where (1...130).contains(sensor.value) {
            if let metric = metrics(for: sensor.name) { values[metric, default: []].append(sensor.value) }
        }
        var result = values.mapValues { Reading(values: [$0.reduce(0, +) / Double($0.count)], maximum: 100) }
        result[.temperatureChipMax] = values[.temperatureChip]?.max().map { Reading(values: [$0], maximum: 100) }
        return result
    }

    static func isNeeded(_ sensor: String, for metrics: Set<MetricID>) -> Bool {
        guard let metric = self.metrics(for: sensor) else { return false }
        return metrics.contains(metric) || (metric == .temperatureChip && metrics.contains(.temperatureChipMax))
    }

    private static func metrics(for sensor: String) -> MetricID? {
        // Os nomes mudam com o chip. "PMU tdie" foi conferido num M3 Pro; os outros vêm de listas públicas.
        if ["PMU tdie", "PMU2 tdie", "pACC MTR Temp", "eACC MTR Temp"].contains(where: sensor.hasPrefix) { return .temperatureChip }
        if sensor.hasPrefix("gas gauge battery") { return .temperatureBattery }
        if sensor.hasPrefix("NAND") { return .temperatureSSD }
        return nil
    }
}
