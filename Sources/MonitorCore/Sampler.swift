import Foundation

/// Lê os grupos das métricas pedidas. Métrica sem leitura fica fora do resultado.
public actor Sampler {
    private let cpu = CPUReader()
    private var previousTicks: [CPUTicks]?
    private var network: RateCalculator
    private var disk: RateCalculator
    private var temperatureReader: TemperatureReader?
    private var nextTemperatureSearch = -TimeInterval.infinity
    // O que muda devagar é lido com menos frequência.
    // 4,5 e não 5: a folga do relógio não pode empurrar a leitura para a vez seguinte.
    private var battery = SlowValue<[MetricID: Reading]>(interval: 4.5)
    private var temperature = SlowValue<[MetricID: Reading]>(interval: 4.5)
    private var temperatureMetrics: Set<MetricID> = []
    private var freeSpace = SlowValue<Reading?>(interval: 60)
    private let readHealth: @Sendable () -> Reading?
    private var health: Reading?
    private var nextHealthRead = -TimeInterval.infinity
    private var isReadingHealth = false

    /// `longestGap`: maior intervalo entre leituras em que uma taxa média ainda faz sentido.
    public init(longestGap: TimeInterval = 15) { self.init(longestGap: longestGap, readHealth: BatteryReader.health) }

    init(longestGap: TimeInterval = 15, readHealth: @escaping @Sendable () -> Reading?) {
        network = RateCalculator(longestGap: longestGap)
        disk = RateCalculator(longestGap: longestGap)
        self.readHealth = readHealth
    }

    public func sample(_ metrics: Set<MetricID>, at time: TimeInterval) -> [MetricID: Reading] {
        let groups = Set(metrics.map(\.group))
        var result: [MetricID: Reading] = [:]
        if groups.contains(.cpu) { result.merge(cpuReadings()) { $1 } } else { previousTicks = nil }
        if groups.contains(.memory), let memory = MemoryReader.snapshot() { result.merge(memory.readings) { $1 } }
        if groups.contains(.gpu) { result.merge(GPUReader.readings()) { $1 } }
        if groups.contains(.network) {
            if let rates = network.rates(counters: NetworkReader.counters(), at: time) {
                result[.networkDownload] = Reading(values: [rates.down], maximum: nil)
                result[.networkUpload] = Reading(values: [rates.up], maximum: nil)
                result[.networkBoth] = Reading(values: [rates.down, rates.up], maximum: nil)
            }
        } else {
            network.reset()
        }
        if metrics.contains(.diskRead) || metrics.contains(.diskWrite) {
            if let rates = disk.rates(counters: DiskReader.counters(), at: time) {
                result[.diskRead] = Reading(values: [rates.down], maximum: nil)
                result[.diskWrite] = Reading(values: [rates.up], maximum: nil)
            }
        } else {
            disk.reset()
        }
        if metrics.contains(.diskFree) { result[.diskFree] = freeSpace.current(at: time, DiskReader.free) }
        if groups.contains(.battery) { result.merge(battery.current(at: time, BatteryReader.readings)) { $1 } }
        if metrics.contains(.batteryHealth) {
            refreshHealth(at: time)
            result[.batteryHealth] = health
        }
        if groups.contains(.temperature) {
            // Logo depois do login os sensores podem ainda não ter aparecido.
            if temperatureReader == nil, time >= nextTemperatureSearch {
                nextTemperatureSearch = time + 60
                temperatureReader = TemperatureReader()
            }
            let wanted = metrics.filter { $0.group == .temperature }
            if wanted != temperatureMetrics {
                temperatureMetrics = wanted
                temperature.reset()
            }
            if let reader = temperatureReader { result.merge(temperature.current(at: time) { reader.readings(for: wanted) }) { $1 } }
        }
        return result
    }

    /// Depende de outro programa do sistema, então roda à parte: se ele demorar, as outras leituras seguem.
    private func refreshHealth(at time: TimeInterval) {
        guard !isReadingHealth, time >= nextHealthRead else { return }
        isReadingHealth = true
        let read = readHealth
        Task.detached(priority: .utility) { [weak self] in
            let reading = read()
            await self?.finishHealth(reading, startedAt: time)
        }
    }

    private func finishHealth(_ reading: Reading?, startedAt time: TimeInterval) {
        isReadingHealth = false
        if let reading { health = reading }
        nextHealthRead = time + (reading == nil ? 60 : 6 * 3600)
    }

    /// Esquece os contadores anteriores, para uma pausa não virar pico.
    public func reset() {
        previousTicks = nil
        network.reset()
        disk.reset()
        battery.reset()
        temperature.reset()
        freeSpace.reset()
    }

    private func cpuReadings() -> [MetricID: Reading] {
        guard let ticks = cpu.ticks() else { return [:] }
        defer { previousTicks = ticks }
        guard let previousTicks, let usage = CPUCalculator.usage(previous: previousTicks, current: ticks),
              !usage.isEmpty else { return [:] }

        func average(_ values: [Double]) -> Reading? {
            values.isEmpty ? nil : Reading(values: [values.reduce(0, +) / Double(values.count)], maximum: 1)
        }
        var result: [MetricID: Reading] = [.cpuPerCore: Reading(values: usage, maximum: 1)]
        result[.cpuTotal] = average(usage)
        if cpu.kinds.count == usage.count {
            let byKind = zip(cpu.kinds, usage)
            result[.cpuPerformance] = average(byKind.filter { $0.0 == .performance }.map(\.1))
            result[.cpuEfficiency] = average(byKind.filter { $0.0 == .efficiency }.map(\.1))
        }
        return result
    }
}
