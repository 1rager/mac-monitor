import Testing
@testable import MonitorCore

private func metrics(in groups: Set<MetricGroup>) -> Set<MetricID> {
    Set(MetricID.allCases.filter { groups.contains($0.group) })
}

@Test func samplesOnlyRequestedGroups() async throws {
    let sampler = Sampler()
    let result = await sampler.sample(metrics(in: [.memory]), at: 0)
    #expect(Set(result.keys) == [.memoryUsed, .memoryPressure, .memorySwap, .memoryComposition])
}

@Test func cpuAppearsFromSecondSample() async throws {
    let sampler = Sampler()
    #expect(await sampler.sample(metrics(in: [.cpu]), at: 0).isEmpty)
    try await Task.sleep(for: .milliseconds(200))
    let result = await sampler.sample(metrics(in: [.cpu]), at: 0.2)
    let total = try #require(result[.cpuTotal]?.values.first)
    #expect((0...1).contains(total))
    #expect(result[.cpuPerCore]?.values.count == result[.cpuPerCore].map { _ in CPUReader().kinds.count })
    // Nem todo chip tem os dois tipos de núcleo.
    let kinds = CPUReader().kinds
    #expect((result[.cpuPerformance] != nil) == kinds.contains(.performance))
    #expect((result[.cpuEfficiency] != nil) == kinds.contains(.efficiency))
}

@Test func resetForgetsPreviousCounters() async {
    let sampler = Sampler()
    _ = await sampler.sample(metrics(in: [.cpu, .network]), at: 0)
    await sampler.reset()
    #expect(await sampler.sample(metrics(in: [.cpu, .network]), at: 1).isEmpty)
}

@Test func everyMetricHasChartsAndTexts() {
    for metric in MetricID.allCases {
        #expect(!metric.allowedCharts.isEmpty)
        #expect(!metric.symbol.isEmpty)
    }
    #expect(MetricID.cpuPerCore.allowedCharts == [.bars])
    #expect(!MetricID.networkDownload.allowedCharts.contains(.ring))
    #expect(MetricID.memoryComposition.allowedCharts == [.stacked, .ring])
}
