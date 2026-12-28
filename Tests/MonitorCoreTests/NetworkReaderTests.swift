import Foundation
import Testing
@testable import MonitorCore

private func counters(_ received: UInt64, _ sent: UInt64) -> TransferCounters {
    TransferCounters(received: received, sent: sent)
}

@Test func firstReadingHasNoRate() {
    var calculator = RateCalculator()
    #expect(calculator.rates(counters: ["en0": counters(500, 500)], at: 0) == nil)
}

@Test func rateIsBytesPerSecond() {
    var calculator = RateCalculator()
    _ = calculator.rates(counters: ["en0": counters(0, 0)], at: 10)
    let rates = calculator.rates(counters: ["en0": counters(2_000_000, 1_000_000)], at: 12)
    #expect(rates == TransferRates(down: 1_000_000, up: 500_000))
}

@Test func onlyPhysicalInterfacesCount() {
    for name in ["en0", "en5", "en12"] { #expect(NetworkReader.isPhysical(name)) }
    for name in ["utun0", "awdl0", "llw0", "bridge0", "lo0", "ap1", "anpi0", "enc0"] {
        #expect(!NetworkReader.isPhysical(name))
    }
}

@Test func newInterfaceDoesNotAddItsAccumulatedTotal() {
    var calculator = RateCalculator()
    _ = calculator.rates(counters: ["en0": counters(0, 0)], at: 0)
    let rates = calculator.rates(counters: ["en0": counters(100, 0), "en7": counters(9_000_000_000, 0)], at: 1)
    #expect(rates == TransferRates(down: 100, up: 0))
}

@Test func counterResetCountsAsZero() {
    var calculator = RateCalculator()
    _ = calculator.rates(counters: ["en0": counters(5_000, 5_000)], at: 0)
    #expect(calculator.rates(counters: ["en0": counters(10, 6_000)], at: 1) == TransferRates(down: 0, up: 1_000))
}

@Test func longGapHasNoRate() {
    var calculator = RateCalculator()
    _ = calculator.rates(counters: ["en0": counters(0, 0)], at: 0)
    #expect(calculator.rates(counters: ["en0": counters(9_000_000, 0)], at: 16) == nil)
    #expect(calculator.rates(counters: ["en0": counters(9_000_100, 0)], at: 17) == TransferRates(down: 100, up: 0))
}

private let hasEn0 = if_nametoindex("en0") != 0

@Test(.enabled(if: hasEn0)) func realCountersIncludeWiFi() {
    #expect(NetworkReader.counters()["en0"] != nil)
}

/// O macOS corta em 32 bits os contadores de NET_RT_IFLIST2, o que daria uma queda falsa a cada 4 GB.
@Test(.enabled(if: hasEn0)) func countersMatchNetstatBeyond32Bits() throws {
    let netstat = Process()
    netstat.executableURL = URL(filePath: "/usr/sbin/netstat")
    netstat.arguments = ["-ib", "-I", "en0"]
    let pipe = Pipe()
    netstat.standardOutput = pipe
    try netstat.run()
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    let row = try #require(output.split(separator: "\n").dropFirst().first).split(separator: " ")
    let expected = try #require(Double(row[6]))
    let ours = Double(try #require(NetworkReader.counters()["en0"]).received)
    #expect(abs(ours - expected) < 50_000_000)
}
