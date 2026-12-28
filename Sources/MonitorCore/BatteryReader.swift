import Foundation

enum BatteryReader {
    static func readings() -> [MetricID: Reading] {
        var info: [String: Any] = [:]
        IORegistry.forEach("AppleSmartBattery") { entry in
            for key in ["CurrentCapacity", "MaxCapacity", "ExternalConnected", "AvgTimeToEmpty", "PowerTelemetryData"] {
                info[key] = IORegistry.property(entry, key)
            }
        }
        return readings(info)
    }

    static func readings(_ info: [String: Any]) -> [MetricID: Reading] {
        var result: [MetricID: Reading] = [:]
        if let current = info["CurrentCapacity"] as? Int, let maximum = info["MaxCapacity"] as? Int, maximum > 0 {
            result[.batteryCharge] = Reading(values: [min(1, Double(current) / Double(maximum))], maximum: 1)
        }
        // Consumo do Mac inteiro, em miliwatts, na bateria ou na tomada.
        if let load = (info["PowerTelemetryData"] as? [String: Any])?["SystemLoad"] as? Int, load > 0, load < 1_000_000 {
            result[.batteryPower] = Reading(values: [Double(load) / 1000], maximum: nil)
        }
        // 65535 significa "ainda calculando".
        if info["ExternalConnected"] as? Bool == false, let minutes = info["AvgTimeToEmpty"] as? Int, minutes > 0, minutes < 65535 {
            result[.batteryTime] = Reading(values: [Double(minutes)], maximum: nil)
        }
        return result
    }

    /// Capacidade máxima como nos Ajustes do Sistema. Só o relatório do sistema traz o mesmo número.
    static func health() -> Reading? {
        guard ThisMac.hasBattery else { return nil }
        let process = Process()
        process.executableURL = URL(filePath: "/usr/sbin/system_profiler")
        process.arguments = ["SPPowerDataType", "-json"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        // Normalmente leva menos de 0,1 s; travado, é encerrado.
        DispatchQueue.global().asyncAfter(deadline: .now() + 10) { if process.isRunning { process.terminate() } }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return health(fromReport: data).map { Reading(values: [$0], maximum: 1) }
    }

    static func health(fromReport data: Data) -> Double? {
        guard let report = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = report["SPPowerDataType"] as? [[String: Any]] else { return nil }
        for section in sections {
            if let health = section["sppower_battery_health_info"] as? [String: Any],
               let text = health["sppower_battery_health_maximum_capacity"] as? String,
               let percent = Double(text.filter(\.isNumber)), percent > 0, percent <= 100 {
                return percent / 100
            }
        }
        return nil
    }
}
