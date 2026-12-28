import Foundation
import IOKit.ps

/// Avisa quando o Mac sai da tomada ou volta para ela.
@MainActor
final class PowerSource {
    private(set) var isOnBattery = PowerSource.read()
    var onChange: (() -> Void)?
    private var source: CFRunLoopSource?

    init() {
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let power = Unmanaged<PowerSource>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { power.refresh() }
        }
        // Vive enquanto o app estiver aberto, por isso a referência sem retenção é segura.
        source = IOPSCreateLimitedPowerNotification(callback, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    private func refresh() {
        let now = Self.read()
        guard now != isOnBattery else { return }
        isOnBattery = now
        onChange?()
    }

    private static func read() -> Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else { return false }
        return type == kIOPMBatteryPowerKey
    }
}
