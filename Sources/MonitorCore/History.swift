import Foundation

public struct Sample: Equatable, Sendable {
    public var time: TimeInterval
    /// `nil` é uma lacuna: não houve leitura.
    public var reading: Reading?
}

/// Leituras recentes de uma métrica; 15 minutos, salvo outra escolha.
public struct History: Sendable {
    public static let standardCapacity: TimeInterval = 900
    private let capacitySeconds: TimeInterval
    private var samples: [Sample] = []

    public init(capacitySeconds: TimeInterval = standardCapacity) { self.capacitySeconds = capacitySeconds }

    public var count: Int { samples.count }
    public var latest: Reading? { samples.last?.reading }

    public mutating func append(_ reading: Reading?, at time: TimeInterval) {
        samples.append(Sample(time: time, reading: reading))
        let cutoff = time - capacitySeconds
        if let first = samples.firstIndex(where: { $0.time >= cutoff }), first > 0 {
            samples.removeFirst(first)
        }
    }

    public func samples(last seconds: TimeInterval, now: TimeInterval) -> [Sample] {
        guard let first = samples.firstIndex(where: { $0.time >= now - seconds }) else { return [] }
        return Array(samples[first...])
    }
}
