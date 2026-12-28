import CoreGraphics
import Foundation

/// Contas dos gráficos, sem desenho.
enum ChartGeometry {
    /// Média por período. As divisões seguem o relógio, não o "agora", para o gráfico não tremer.
    /// Período sem amostra repete o anterior; lacuna (`nil`) dura até a próxima leitura.
    static func buckets(_ samples: [Sample], component: Int, window: TimeInterval,
                        now: TimeInterval, count: Int) -> [Double?] {
        guard count > 0, window > 0 else { return [] }
        let duration = window / Double(count)
        let last = Int(bounded: (now / duration).rounded(.down))
        let first = last - count + 1
        var sums = [Double](repeating: 0, count: count)
        var counts = [Int](repeating: 0, count: count)
        var sampled = [Bool](repeating: false, count: count)
        var endsInGap = [Bool](repeating: false, count: count)
        for sample in samples {
            let index = Int(bounded: (sample.time / duration).rounded(.down)) - first
            guard index >= 0, index < count else { continue }
            sampled[index] = true
            endsInGap[index] = sample.reading == nil
            if let values = sample.reading?.values, component < values.count {
                sums[index] += values[component]
                counts[index] += 1
            }
        }
        var result: [Double?] = []
        var previous: Double?
        for index in 0..<count {
            if sampled[index] { previous = counts[index] > 0 ? sums[index] / Double(counts[index]) : nil }
            result.append(previous)
            // A pausa começou nesta coluna: as seguintes, sem amostra, não repetem o valor.
            if endsInGap[index] { previous = nil }
        }
        return result
    }

    /// Pontos da linha, um trecho por sequência sem lacunas.
    static func lineSegments(_ buckets: [Double?], maximum: Double, in rect: CGRect) -> [[CGPoint]] {
        guard buckets.count > 1 else { return [] }
        let step = rect.width / CGFloat(buckets.count - 1)
        var segments: [[CGPoint]] = []
        var current: [CGPoint] = []
        for (index, value) in buckets.enumerated() {
            if let value {
                current.append(CGPoint(x: rect.minX + CGFloat(index) * step,
                                       y: rect.minY + rect.height * share(value, of: maximum)))
            } else if !current.isEmpty {
                segments.append(current)
                current = []
            }
        }
        if !current.isEmpty { segments.append(current) }
        return segments
    }

    /// Máximo natural, ou o pico visível com um piso para ruído não parecer pico.
    static func scaleMaximum(natural: Double?, unit: MetricUnit, visible: [Double?]) -> Double {
        if let natural, natural > 0 { return natural }
        let floor: Double = switch unit {
        case .fraction: 1
        case .celsius: 100
        case .watts: 10
        case .minutes: 60
        case .bytes: 1_073_741_824
        case .bytesPerSecond: 100_000
        }
        return max(floor, visible.compactMap(\.self).max() ?? 0)
    }

    /// Parcela do máximo, sempre entre 0 e 1.
    static func share(_ value: Double, of maximum: Double) -> CGFloat {
        maximum > 0 ? CGFloat(min(1, max(0, value / maximum))) : 0
    }
}
