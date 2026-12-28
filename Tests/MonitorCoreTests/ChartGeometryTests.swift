import CoreGraphics
import Testing
@testable import MonitorCore

private func sample(_ time: Double, _ value: Double?) -> Sample {
    Sample(time: time, reading: value.map { Reading(values: [$0], maximum: 1) })
}

@Test func bucketsAverageSamplesOfTheSamePeriod() {
    let buckets = ChartGeometry.buckets([sample(1, 0.2), sample(3, 0.4), sample(11, 1)],
                                        component: 0, window: 20, now: 19, count: 2)
    #expect(buckets.count == 2)
    #expect(abs((buckets[0] ?? 0) - 0.3) < 1e-9 && buckets[1] == 1)
}

@Test func bucketWithoutSamplesRepeatsPreviousValue() {
    // Intervalo de 5 s num gráfico com colunas de 2 s não pode parecer uma lacuna.
    let buckets = ChartGeometry.buckets([sample(1, 0.5), sample(6, 0.7)], component: 0, window: 8, now: 7, count: 4)
    #expect(buckets == [0.5, 0.5, 0.5, 0.7])
}

@Test func gapLastsUntilNextReading() {
    let buckets = ChartGeometry.buckets([sample(1, 0.5), sample(2, nil), sample(7, 0.7)],
                                        component: 0, window: 8, now: 7, count: 4)
    #expect(buckets == [0.5, nil, nil, 0.7])
}

@Test func gapSplitsTheLine() {
    let segments = ChartGeometry.lineSegments([0, 0.5, nil, 1, 1], maximum: 1,
                                              in: CGRect(x: 0, y: 0, width: 40, height: 10))
    #expect(segments == [
        [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 5)],
        [CGPoint(x: 30, y: 10), CGPoint(x: 40, y: 10)],
    ])
}

@Test func valuesAboveMaximumAreClamped() {
    let segments = ChartGeometry.lineSegments([3, 3], maximum: 1, in: CGRect(x: 0, y: 0, width: 10, height: 10))
    #expect(segments == [[CGPoint(x: 0, y: 10), CGPoint(x: 10, y: 10)]])
}

@Test func scaleFollowsUnit() {
    #expect(ChartGeometry.scaleMaximum(natural: 1, unit: .fraction, visible: [0.1]) == 1)
    #expect(ChartGeometry.scaleMaximum(natural: nil, unit: .bytesPerSecond, visible: [5_000_000, nil]) == 5_000_000)
    #expect(ChartGeometry.scaleMaximum(natural: nil, unit: .bytesPerSecond, visible: [200]) == 100_000)
}

@Test func pauseInsideABucketWithReadingsStillLeavesAGap() {
    // Leitura e pausa caem na mesma coluna; o período dormindo não pode repetir o último valor.
    let buckets = ChartGeometry.buckets([sample(0, 0.8), sample(1, nil), sample(7, 0.2)],
                                        component: 0, window: 8, now: 7, count: 4)
    #expect(buckets == [0.8, nil, nil, 0.2])
}
