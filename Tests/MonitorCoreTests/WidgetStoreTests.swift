import Foundation
import Testing
@testable import MonitorCore

private func reading(_ value: Double) -> Reading { Reading(values: [value], maximum: 1) }
private func temporaryFolder() -> WidgetFolder {
    WidgetFolder(url: FileManager.default.temporaryDirectory.appending(path: "widgets-\(UUID().uuidString)"))
}

@Test func recordKeepsOneDay() {
    var record = WidgetRecord(metric: .cpuTotal)
    for minute in 0..<2000 { record.append(reading(0.5), at: Double(minute) * 60) }
    #expect(record.points.count == 1441)
    #expect(record.points.last?.time == 119_940.0)
}

@Test func pauseBecomesAGap() {
    var record = WidgetRecord(metric: .cpuTotal)
    record.append(reading(0.2), at: 0)
    record.append(reading(0.2), at: 65)
    #expect(record.points.count == 2)
    record.append(reading(0.9), at: 3600)
    #expect(record.points.map { $0.reading == nil } == [false, false, true, false])
    // A linha para no começo da pausa e recomeça depois.
    let samples = record.history.samples(last: 3600, now: 3600)
    let line = ChartGeometry.buckets(samples, component: 0, window: 3600, now: 3600, count: 60)
    #expect(line[30] == nil && line.last == 0.9)
}

@Test func outOfOrderOrRepeatedReadingIsIgnored() {
    var record = WidgetRecord(metric: .cpuTotal)
    record.append(reading(0.2), at: 100)
    record.append(reading(0.7), at: 100)
    record.append(reading(0.9), at: 40)
    #expect(record.points.map(\.time) == [100])
}

@Test func clockSetBackDoesNotFreezeTheRecord() {
    var record = WidgetRecord(metric: .cpuTotal)
    record.append(reading(0.2), at: 1_000_000)
    record.append(reading(0.4), at: 5_000)
    #expect(record.points.map(\.time) == [5_000])
}

@Test func perCoreKeepsOnlyTheLatest() {
    var record = WidgetRecord(metric: .cpuPerCore)
    for minute in 0..<10 { record.append(Reading(values: [0.1, 0.2], maximum: 1), at: Double(minute) * 60) }
    #expect(record.points.count == 1 && record.latest?.values == [0.1, 0.2])
}

@Test func recordSurvivesTheSharedFolder() throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder.url) }
    var record = WidgetRecord(metric: .networkBoth)
    record.append(Reading(values: [123_456.789, 2], maximum: nil), at: 60)
    record.append(nil, at: 120)
    try folder.save(record)
    let copy = try #require(folder.record(for: .networkBoth))
    #expect(copy.points.count == 2 && copy.points[1].reading == nil)
    #expect(abs(copy.points[0].reading!.values[0] - 123_456.789) < 100)
    #expect(folder.record(for: .cpuTotal) == nil)
}

@Test func damagedFilesMeanNoData() throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder.url) }
    #expect(folder.record(for: .cpuTotal) == nil)
    #expect(folder.options() == WidgetFolder.Options(language: .system, networkUnit: .bytes, theme: .automatic))
    try folder.save(WidgetRecord(metric: .cpuTotal))
    try Data(#"{"metric":"cpuTotal","poi"#.utf8).write(to: folder.recordURL(.cpuTotal))
    #expect(folder.record(for: .cpuTotal) == nil)
    let options = WidgetFolder.Options(language: .de, networkUnit: .bits, theme: .ocean)
    try folder.save(options)
    #expect(folder.options() == options)
}

@Test func simultaneousRequestsAreAllKeptAndExpire() async throws {
    let folder = temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder.url) }
    #expect(folder.wanted(at: .now).isEmpty)
    await withTaskGroup(of: Void.self) { group in
        for metric in MetricID.allCases { group.addTask { folder.request([metric]) } }
    }
    #expect(folder.wanted(at: .now) == Set(MetricID.allCases))
    #expect(folder.wanted(at: .now.addingTimeInterval(20 * 3600)) == Set(MetricID.allCases))
    #expect(folder.wanted(at: .now.addingTimeInterval(25 * 3600)).isEmpty)
    folder.dropRequests(olderThan: 600, at: .now)
    #expect(folder.wanted(at: .now) == Set(MetricID.allCases))
    folder.dropRequests(olderThan: 600, at: .now.addingTimeInterval(700))
    #expect(folder.wanted(at: .now).isEmpty)
}

@Test func linkOpensTheRightGroup() {
    for group in MetricGroup.allCases { #expect(ActivityLink.group(in: ActivityLink.url(for: group)) == group) }
    #expect(ActivityLink.group(in: URL(string: "macmonitor://activity/nada")!) == nil)
    #expect(ActivityLink.group(in: URL(string: "https://activity/cpu")!) == nil)
}

/// O ritmo dos widgets é de um minuto; as taxas precisam continuar existindo.
@Test func ratesExistAtTheWidgetPace() async {
    let rates: Set<MetricID> = [.networkBoth, .networkDownload, .networkUpload, .diskRead, .diskWrite, .cpuTotal]
    let sampler = Sampler(longestGap: WidgetRecord.longestStep)
    _ = await sampler.sample(rates, at: 0)
    for minute in 1...3 {
        let result = await sampler.sample(rates, at: Double(minute) * 60)
        #expect(rates.subtracting(result.keys).subtracting([.cpuTotal]).isEmpty, "minuto \(minute)")
    }
    // Depois de uma pausa longa, a média não diria nada.
    #expect(await sampler.sample(rates, at: 1000)[.networkBoth] == nil)
}

@Test func closedAppDoesNotInventHistory() {
    var record = WidgetRecord(metric: .cpuTotal)
    for minute in 0...240 { record.append(reading(0.8), at: Double(minute) * 60) }
    let last = 240.0 * 60
    #expect(record.chartEnd(at: last + 30) == last + 30)
    // Fechado há 2 h: o gráfico termina na última leitura, não se estende até agora.
    #expect(record.chartEnd(at: last + 7200) == last)
    #expect(WidgetRecord(metric: .cpuTotal).chartEnd(at: 50) == 50)
}

@Test func readingsFromAnotherDayShowTheDate() {
    let calendar = Calendar.current, noon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 12))!
    #expect(!WidgetRecord.needsDate(noon.addingTimeInterval(-3600), at: noon))
    #expect(WidgetRecord.needsDate(noon.addingTimeInterval(-86_400), at: noon))
}
