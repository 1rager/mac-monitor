import Darwin
import Foundation
import IOKit

/// Contadores acumulados de um núcleo. Dão a volta em 32 bits.
public struct CPUTicks: Equatable, Sendable {
    public var busy: UInt32
    public var total: UInt32
}

enum CPUCalculator {
    /// Fração ocupada de cada núcleo entre duas leituras, de 0 a 1.
    static func usage(previous: [CPUTicks], current: [CPUTicks]) -> [Double]? {
        guard previous.count == current.count else { return nil }
        return zip(previous, current).map { old, new in
            let total = new.total &- old.total
            guard total > 0 else { return 0 }
            return min(1, Double(new.busy &- old.busy) / Double(total))
        }
    }
}

public enum CoreKind: Sendable { case performance, efficiency }

struct CPUReader {
    /// Tipo de cada núcleo, na mesma ordem de `ticks()`. Vazio se o sistema não informar.
    let kinds: [CoreKind] = CPUReader.readKinds()
    private let host = mach_host_self()

    func ticks() -> [CPUTicks]? {
        var cores: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cores, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }
        return (0..<Int(cores)).map { core in
            func value(_ state: Int32) -> UInt32 {
                UInt32(bitPattern: info[core * Int(CPU_STATE_MAX) + Int(state)])
            }
            let busy = value(CPU_STATE_USER) &+ value(CPU_STATE_SYSTEM) &+ value(CPU_STATE_NICE)
            return CPUTicks(busy: busy, total: busy &+ value(CPU_STATE_IDLE))
        }
    }

    private static func readKinds() -> [CoreKind] {
        let cpus = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard cpus != 0 else { return [] }
        defer { IOObjectRelease(cpus) }
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(cpus, "IODeviceTree", &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var found: [Int: CoreKind] = [:]
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            func property(_ name: String) -> Any? {
                IORegistryEntryCreateCFProperty(entry, name as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            guard let id = property("logical-cpu-id") as? Int,
                  let type = property("cluster-type") as? Data, let letter = type.first else { continue }
            found[id] = letter == UInt8(ascii: "E") ? .efficiency : .performance
        }
        let ordered = (0..<found.count).compactMap { found[$0] }
        return ordered.count == found.count ? ordered : []
    }
}
