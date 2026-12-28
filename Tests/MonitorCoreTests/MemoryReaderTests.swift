import Testing
@testable import MonitorCore

private let snapshot = MemorySnapshot(app: 6, wired: 3, compressed: 1, total: 20, swapUsed: 2, pressure: 0.4)

@Test func usedMemoryFollowsActivityMonitorFormula() {
    #expect(snapshot.readings[.memoryUsed] == Reading(values: [10], maximum: 20))
}

@Test func compositionIsAppWiredCompressed() {
    #expect(snapshot.readings[.memoryComposition] == Reading(values: [6, 3, 1], maximum: 20))
}

@Test func pressureAndSwapAreReported() {
    #expect(snapshot.readings[.memoryPressure] == Reading(values: [0.4], maximum: 1))
    #expect(snapshot.readings[.memorySwap] == Reading(values: [2], maximum: nil))
}

@Test func realMemoryIsPlausible() throws {
    let real = try #require(MemoryReader.snapshot())
    let used = real.app + real.wired + real.compressed
    #expect(used > 0 && used < real.total)
    #expect((0...1).contains(try #require(real.pressure)))
}

@Test func missingSourceHidesOnlyItsOwnMetric() {
    var partial = snapshot
    partial.pressure = nil
    partial.swapUsed = nil
    #expect(Set(partial.readings.keys) == [.memoryUsed, .memoryComposition])
}
