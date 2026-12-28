enum GPUReader {
    static func readings() -> [MetricID: Reading] {
        var result: [MetricID: Reading] = [:]
        IORegistry.forEach("IOAccelerator") { entry in
            guard result.isEmpty, let stats = IORegistry.property(entry, "PerformanceStatistics") as? [String: Any] else { return }
            if let usage = stats["Device Utilization %"] as? Double {
                result[.gpuUsage] = Reading(values: [min(1, max(0, usage / 100))], maximum: 1)
            }
            if let memory = stats["In use system memory"] as? Double {
                result[.gpuMemory] = Reading(values: [memory], maximum: nil)
            }
        }
        return result
    }
}
