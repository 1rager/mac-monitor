import Foundation
import IOKit

/// Leitura de propriedades do registro de hardware do macOS.
enum IORegistry {
    /// Chama `body` para cada serviço da classe; o objeto só vale durante a chamada.
    static func forEach(_ className: String, _ body: (io_registry_entry_t) -> Void) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS else { return }
        defer { IOObjectRelease(iterator) }
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            body(entry)
            IOObjectRelease(entry)
        }
    }

    static func property(_ entry: io_registry_entry_t, _ name: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, name as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }
}

/// Valor que muda devagar: relido só depois do intervalo.
struct SlowValue<Value> {
    let interval: TimeInterval
    private var last: (value: Value, time: TimeInterval)?

    init(interval: TimeInterval) { self.interval = interval }

    mutating func current(at time: TimeInterval, _ read: () -> Value) -> Value {
        if let last, time - last.time < interval { return last.value }
        let value = read()
        last = (value, time)
        return value
    }

    mutating func reset() { last = nil }
}
