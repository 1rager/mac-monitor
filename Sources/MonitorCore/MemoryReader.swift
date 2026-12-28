import Darwin

struct MemorySnapshot {
    var app, wired, compressed, total: Double
    var swapUsed: Double?
    /// De 0 a 1.
    var pressure: Double?

    var readings: [MetricID: Reading] {
        var result: [MetricID: Reading] = [
            // Mesma conta do Monitor de Atividade.
            .memoryUsed: Reading(values: [app + wired + compressed], maximum: total),
            .memoryComposition: Reading(values: [app, wired, compressed], maximum: total),
        ]
        result[.memoryPressure] = pressure.map { Reading(values: [$0], maximum: 1) }
        result[.memorySwap] = swapUsed.map { Reading(values: [$0], maximum: nil) }
        return result
    }
}

enum MemoryReader {
    private static let host = mach_host_self()

    static func snapshot() -> MemorySnapshot? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS,
              let total: UInt64 = sysctlValue("hw.memsize") else { return nil }
        let free: Int32? = sysctlValue("kern.memorystatus_level")
        let swap: xsw_usage? = sysctlValue("vm.swapusage")
        let page = Double(getpagesize())
        let app = Double(stats.internal_page_count) - Double(stats.purgeable_count)
        return MemorySnapshot(
            app: max(0, app) * page,
            wired: Double(stats.wire_count) * page,
            compressed: Double(stats.compressor_page_count) * page,
            total: Double(total),
            swapUsed: swap.map { Double($0.xsu_used) },
            pressure: free.map { min(1, max(0, 1 - Double($0) / 100)) })
    }

    private static func sysctlValue<T: BitwiseCopyable>(_ name: String) -> T? {
        var size = MemoryLayout<T>.size
        return withUnsafeTemporaryAllocation(of: T.self, capacity: 1) { buffer in
            guard sysctlbyname(name, buffer.baseAddress, &size, nil, 0) == 0,
                  size == MemoryLayout<T>.size else { return nil }
            return buffer[0]
        }
    }
}
