import Testing
@testable import MonitorCore

@Test func usageIsBusyShareOfElapsedTicks() {
    let usage = CPUCalculator.usage(previous: [CPUTicks(busy: 100, total: 1000)],
                                    current: [CPUTicks(busy: 125, total: 1100)])
    #expect(usage == [0.25])
}

@Test func usageSurvivesCounterWraparound() {
    let usage = CPUCalculator.usage(previous: [CPUTicks(busy: .max - 9, total: .max - 9)],
                                    current: [CPUTicks(busy: 15, total: 40)])
    #expect(usage == [0.5])
}

@Test func usageIsZeroWhenNoTimeElapsed() {
    let same = [CPUTicks(busy: 5, total: 10)]
    #expect(CPUCalculator.usage(previous: same, current: same) == [0])
}

@Test func usageIsNilWhenCoreCountChanges() {
    #expect(CPUCalculator.usage(previous: [CPUTicks(busy: 1, total: 2)], current: []) == nil)
}

@Test func readerSeesAllCoresOfThisMac() throws {
    let reader = CPUReader()
    let ticks = try #require(reader.ticks())
    #expect(ticks.count == reader.kinds.count)
    #expect(!reader.kinds.isEmpty)
}
