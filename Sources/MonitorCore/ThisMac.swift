import Foundation

/// O que este Mac tem. Oferecer uma métrica de uma peça que não existe daria um "--" eterno.
public enum ThisMac {
    static let hasBattery: Bool = {
        var found = false
        IORegistry.forEach("AppleSmartBattery") { _ in found = true }
        return found
    }()

    public static let missingMetrics: Set<MetricID> = missingMetrics(hasBattery: hasBattery, cores: CPUReader().kinds)

    static func missingMetrics(hasBattery: Bool, cores: [CoreKind]) -> Set<MetricID> {
        var missing: Set<MetricID> = []
        if !hasBattery { missing.formUnion(MetricID.allCases.filter { $0.group == .battery || $0 == .temperatureBattery }) }
        if !cores.contains(.performance) { missing.insert(.cpuPerformance) }
        if !cores.contains(.efficiency) { missing.insert(.cpuEfficiency) }
        return missing
    }
}
