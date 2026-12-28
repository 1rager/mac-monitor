import Foundation
import Testing
@testable import MonitorCore

/// Os números seguem a região do Mac.
private func local(_ text: String) -> String {
    text.replacingOccurrences(of: ",", with: ValueFormatter.decimalSeparator)
}

private func text(_ values: [Double]?, _ maximum: Double? = nil, _ metric: MetricID,
                  _ format: ValueFormat = .percent, _ unit: NetworkUnit = .bytes) -> String {
    ValueFormatter.string(values.map { Reading(values: $0, maximum: maximum) },
                          metric: metric, format: format, networkUnit: unit)
}

@Test func percentages() {
    #expect(text([0.42], 1, .cpuTotal) == "42%")
    #expect(text([0.2, 0.4], 1, .cpuPerCore) == "30%")
    #expect(text([6, 3, 1], 20, .memoryComposition) == "50%")
}

@Test func missingReadingShowsDashes() {
    #expect(text(nil, nil, .cpuTotal) == "--")
    #expect(text(nil, nil, .networkBoth) == "--")
}

@Test func networkRates() {
    #expect(text([2_100_000], nil, .networkDownload) == local("2,1 MB/s"))
    #expect(text([2_100_000], nil, .networkDownload, .percent, .bits) == local("16,8 Mbps"))
    #expect(text([125_400_000], nil, .networkDownload) == "125 MB/s")
    #expect(text([2_100_000, 300_000], nil, .networkBoth) == local("↓2,1 ↑0,3 MB/s"))
}

@Test func absoluteMemory() {
    #expect(text([12 * 1_073_741_824], 18 * 1_073_741_824, .memoryUsed, .absolute) == local("12,0 GB"))
    #expect(text([1_073_741_824 / 2], nil, .memorySwap) == local("0,5 GB"))
}

@Test func bothRatesInTwoLines() {
    let reading = Reading(values: [2_100_000, 300_000], maximum: nil)
    #expect(ValueFormatter.lines(reading, networkUnit: .bytes) == [local("↓2,1 MB/s"), local("↑0,3 MB/s")])
    #expect(ValueFormatter.lines(nil, networkUnit: .bits) == ["↓--", "↑--"])
}

@Test func hardwareUnits() {
    #expect(text([53.6], 100, .temperatureChip) == "54°")
    #expect(text([15.97], nil, .batteryPower) == local("16,0 W"))
    #expect(text([200], nil, .batteryTime) == "3:20")
    #expect(text([255_300_000_000], 494_000_000_000, .diskFree, .absolute) == "255 GB")
    #expect(text([247_000_000_000], 494_000_000_000, .diskFree) == "50%")
    // Disco é sempre em bytes, mesmo com a rede em Mbps.
    #expect(text([2_100_000], nil, .diskRead, .percent, .bits) == local("2,1 MB/s"))
}
