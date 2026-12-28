import Darwin
import Foundation

struct TransferCounters: Equatable {
    var received, sent: UInt64
}

struct TransferRates: Equatable {
    var down, up: Double
}

/// Transforma contadores acumulados em bytes por segundo.
struct RateCalculator {
    /// Acima disso houve pausa (Mac dormindo, por exemplo) e a média enganaria.
    private let longestGap: TimeInterval
    private var previous: (counters: [String: TransferCounters], time: TimeInterval)?

    init(longestGap: TimeInterval = 15) { self.longestGap = longestGap }

    mutating func rates(counters: [String: TransferCounters], at time: TimeInterval) -> TransferRates? {
        defer { previous = (counters, time) }
        guard let previous else { return nil }
        let elapsed = time - previous.time
        guard elapsed > 0, elapsed <= longestGap else { return nil }

        var down = 0.0, up = 0.0
        // Só interfaces presentes nas duas leituras: uma nova traria todo o seu acumulado.
        for (name, new) in counters {
            guard let old = previous.counters[name] else { continue }
            if new.received > old.received { down += Double(new.received - old.received) }
            if new.sent > old.sent { up += Double(new.sent - old.sent) }
        }
        return TransferRates(down: down / elapsed, up: up / elapsed)
    }

    mutating func reset() { previous = nil }
}

enum NetworkReader {
    /// `en*` são Wi-Fi e cabo. VPN (`utun`) passa por elas e contaria em dobro.
    static func isPhysical(_ name: String) -> Bool {
        name.hasPrefix("en") && name.count > 2 && name.dropFirst(2).allSatisfy(\.isNumber)
    }

    /// Usa IFMIB porque NET_RT_IFLIST2 devolve os contadores cortados em 32 bits.
    static func counters() -> [String: TransferCounters] {
        guard let list = if_nameindex() else { return [:] }
        defer { if_freenameindex(list) }
        var result: [String: TransferCounters] = [:]
        var entry = list
        while entry.pointee.if_index != 0, let rawName = entry.pointee.if_name {
            defer { entry += 1 }
            let name = String(cString: rawName)
            guard isPhysical(name) else { continue }
            var query: [Int32] = [CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA,
                                  Int32(entry.pointee.if_index), IFDATA_GENERAL]
            var data = ifmibdata()
            var size = MemoryLayout<ifmibdata>.size
            guard sysctl(&query, 6, &data, &size, nil, 0) == 0 else { continue }
            result[name] = TransferCounters(received: data.ifmd_data.ifi_ibytes, sent: data.ifmd_data.ifi_obytes)
        }
        return result
    }
}
