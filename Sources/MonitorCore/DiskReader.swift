import Foundation
import IOKit

enum DiskReader {
    /// Bytes lidos e gravados desde a inicialização, por disco físico.
    static func counters() -> [String: TransferCounters] {
        var result: [String: TransferCounters] = [:]
        IORegistry.forEach("IOBlockStorageDriver") { entry in
            guard !isVirtual(entry), let stats = IORegistry.property(entry, "Statistics") as? [String: Any],
                  let read = stats["Bytes (Read)"] as? UInt64, let written = stats["Bytes (Write)"] as? UInt64 else { return }
            var id: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(entry, &id)
            result[String(id)] = TransferCounters(received: read, sent: written)
        }
        return result
    }

    /// Espaço que o Finder mostra como disponível.
    static func free() -> Reading? {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
        guard let values = try? URL(filePath: "/System/Volumes/Data").resourceValues(forKeys: keys),
              let free = values.volumeAvailableCapacityForImportantUsage, let total = values.volumeTotalCapacity,
              free > 0, total > 0 else { return nil }
        return Reading(values: [Double(free)], maximum: Double(total))
    }

    /// Imagens de disco (.dmg) usam o disco físico e contariam em dobro.
    private static func isVirtual(_ entry: io_registry_entry_t) -> Bool {
        let options = IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
        let protocolInfo = IORegistryEntrySearchCFProperty(entry, kIOServicePlane, "Protocol Characteristics" as CFString,
                                                           kCFAllocatorDefault, options) as? [String: Any]
        return protocolInfo?["Physical Interconnect"] as? String == "Virtual Interface"
    }
}
