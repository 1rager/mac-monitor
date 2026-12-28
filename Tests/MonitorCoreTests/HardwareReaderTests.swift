import Foundation
import IOKit
import Testing
@testable import MonitorCore

@Test func temperatureIgnoresAbsurdValues() {
    let readings = TemperatureReader.readings([
        ("PMU tdie1", 40), ("PMU tdie2", 60), ("PMU tdie3", -127), ("PMU tdie4", 900), ("PMU tdev1", 99),
        ("gas gauge battery", 30), ("gas gauge battery", 32), ("NAND CH0 temp", 35),
    ])
    #expect(readings[.temperatureChip] == Reading(values: [50], maximum: 100))
    #expect(readings[.temperatureChipMax] == Reading(values: [60], maximum: 100))
    #expect(readings[.temperatureBattery] == Reading(values: [31], maximum: 100))
    #expect(readings[.temperatureSSD] == Reading(values: [35], maximum: 100))
}

@Test func missingSensorsLeaveMetricOut() {
    #expect(TemperatureReader.readings([("PMU tdie1", 0)]).isEmpty)
}

@Test func batteryReadings() {
    let info: [String: Any] = ["CurrentCapacity": 85, "MaxCapacity": 100, "ExternalConnected": false, "AvgTimeToEmpty": 200,
                               "PowerTelemetryData": ["SystemLoad": 15_970]]
    let readings = BatteryReader.readings(info)
    #expect(readings[.batteryCharge] == Reading(values: [0.85], maximum: 1))
    #expect(readings[.batteryPower] == Reading(values: [15.97], maximum: nil))
    #expect(readings[.batteryTime] == Reading(values: [200], maximum: nil))
}

@Test func remainingTimeOnlyExistsWhenKnownAndUnplugged() {
    #expect(BatteryReader.readings(["ExternalConnected": false, "AvgTimeToEmpty": 65535])[.batteryTime] == nil)
    #expect(BatteryReader.readings(["ExternalConnected": true, "AvgTimeToEmpty": 200])[.batteryTime] == nil)
    #expect(BatteryReader.readings([:]).isEmpty)
}

@Test func batteryHealthComesFromSystemReport() {
    let json = #"{"SPPowerDataType":[{"_name":"spbattery_information","sppower_battery_health_info":{"sppower_battery_health_maximum_capacity":"89%"}}]}"#
    #expect(BatteryReader.health(fromReport: Data(json.utf8)) == 0.89)
    #expect(BatteryReader.health(fromReport: Data("{}".utf8)) == nil)
}

@Test func slowValueIsNotReadBeforeItsTime() {
    var value = SlowValue<Int>(interval: 5)
    var reads = 0
    func read() -> Int { reads += 1; return reads }
    #expect(value.current(at: 100, read) == 1)
    #expect(value.current(at: 104, read) == 1)
    #expect(value.current(at: 105, read) == 2)
    value.reset()
    #expect(value.current(at: 105.1, read) == 3)
}

@Test func invertedLevelsTurnRedWhenLow() {
    let style = ColorStyle.standardLevel(for: .batteryCharge)
    #expect(style.level(for: Reading(values: [0.8], maximum: 1), metric: .batteryCharge) == .normal)
    #expect(style.level(for: Reading(values: [0.25], maximum: 1), metric: .batteryCharge) == .warning)
    #expect(style.level(for: Reading(values: [0.1], maximum: 1), metric: .batteryCharge) == .critical)
    #expect(MetricID.diskFree.lowerIsWorse && !MetricID.cpuTotal.lowerIsWorse)
}

// O instalador roda estes testes em qualquer Mac: o que depende de uma peça só vale onde ela existe.

private let hasBattery: Bool = {
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
    defer { IOObjectRelease(service) }
    return service != 0
}()

/// Os nomes dos sensores mudam de um chip para outro; este é o conferido.
private let hasKnownSensors: Bool = {
    var size = 0
    sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
    var name = [UInt8](repeating: 0, count: size)
    sysctlbyname("machdep.cpu.brand_string", &name, &size, nil, 0)
    return String(decoding: name.prefix { $0 != 0 }, as: UTF8.self) == "Apple M3 Pro"
}()

@Test func hardwareOfThisMac() async throws {
    let sampler = Sampler()
    var groups: Set<MetricGroup> = [.gpu, .disk]
    if hasBattery { groups.insert(.battery) }
    if hasKnownSensors { groups.insert(.temperature) }
    let wanted = Set(MetricID.allCases.filter { groups.contains($0.group) && (hasBattery || $0 != .temperatureBattery) })
    _ = await sampler.sample(wanted, at: 0)
    try await Task.sleep(for: .milliseconds(600))
    var result = await sampler.sample(wanted, at: 0.6)
    // A saúde da bateria é lida à parte, sem segurar as outras.
    for _ in 0..<50 where hasBattery && result[.batteryHealth] == nil {
        try await Task.sleep(for: .milliseconds(100))
        result[.batteryHealth] = await sampler.sample([.batteryHealth], at: 0.7)[.batteryHealth]
    }
    let missing = wanted.subtracting(result.keys).subtracting([.batteryTime])
    #expect(missing.isEmpty, "\(missing)")
    if ProcessInfo.processInfo.environment["LIVE"] != nil {
        for metric in MetricID.allCases where wanted.contains(metric) {
            print("LIVE", metric, ValueFormatter.string(result[metric], metric: metric, format: .absolute, networkUnit: .bytes))
        }
    }
}

@Test func onlySensorsInUseAreRead() async {
    #expect(TemperatureReader.isNeeded("PMU tdie1", for: [.temperatureChipMax]))
    #expect(!TemperatureReader.isNeeded("PMU tdie1", for: [.temperatureSSD]))
    #expect(!TemperatureReader.isNeeded("PMU tcal", for: [.temperatureChip, .temperatureSSD]))
}

/// Uma métrica nova não espera o intervalo da anterior.
@Test(.enabled(if: hasKnownSensors)) func newSensorIsReadAtOnce() async {
    let sampler = Sampler()
    let first = await sampler.sample([.temperatureSSD], at: 0)
    let second = await sampler.sample([.temperatureSSD, .temperatureChip], at: 1)
    #expect(first[.temperatureSSD] != nil && first[.temperatureChip] == nil)
    #expect(second[.temperatureSSD] != nil && second[.temperatureChip] != nil)
}

@Test func slowOrFailedHealthReadNeverBlocksTheRest() async throws {
    let calls = Counter()
    let sampler = Sampler(readHealth: {
        let call = calls.next()
        if call == 1 { Thread.sleep(forTimeInterval: 0.5) }
        return call == 1 ? nil : Reading(values: [0.89], maximum: 1)
    })
    func health(at time: Double) async throws -> Reading? {
        _ = await sampler.sample([.batteryHealth], at: time)
        try await Task.sleep(for: .milliseconds(100))
        return await sampler.sample([.batteryHealth], at: time)[.batteryHealth]
    }
    let start = ContinuousClock.now
    let first = await sampler.sample([.batteryHealth, .memoryUsed], at: 0)
    #expect(ContinuousClock.now - start < .milliseconds(400))
    #expect(first[.memoryUsed] != nil && first[.batteryHealth] == nil)
    try await Task.sleep(for: .milliseconds(700))
    // A falha é tentada de novo em um minuto, não em 6 horas.
    #expect(try await health(at: 30) == nil && calls.value == 1)
    #expect(try await health(at: 61) != nil && calls.value == 2)
    #expect(try await health(at: 3600) != nil && calls.value == 2)
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.withLock { count } }
    func next() -> Int { lock.withLock { count += 1; return count } }
}
