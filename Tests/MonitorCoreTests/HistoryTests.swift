import Testing
@testable import MonitorCore

private let reading = Reading(values: [0.5], maximum: 1)

@Test func dropsSamplesOlderThanFifteenMinutes() {
    var history = History()
    history.append(reading, at: 0)
    history.append(reading, at: 100)
    history.append(reading, at: 901)
    #expect(history.samples(last: 900, now: 901).map(\.time) == [100, 901])
    #expect(history.count == 2)
}

@Test func windowKeepsOnlyRequestedPeriod() {
    var history = History()
    for time in stride(from: 0.0, through: 120, by: 10) { history.append(reading, at: time) }
    #expect(history.samples(last: 60, now: 120).first?.time == 60)
}

@Test func gapsAreKept() {
    var history = History()
    history.append(reading, at: 0)
    history.append(nil, at: 1)
    #expect(history.samples(last: 60, now: 1).map { $0.reading == nil } == [false, true])
    #expect(history.latest == nil)
}
