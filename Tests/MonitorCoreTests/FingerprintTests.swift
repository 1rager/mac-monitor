import Testing
@testable import MonitorCore

private let options = DisplayOptions(networkUnit: .bytes, language: .ptBR)

@MainActor private func print(_ values: [Double?], _ item: DisplayItem, now: Double? = nil,
                              options: DisplayOptions = options) -> ItemFingerprint {
    var history = History()
    for (time, value) in values.enumerated() {
        history.append(value.map { Reading(values: [$0], maximum: 1) }, at: Double(time))
    }
    return ItemRenderer.fingerprint(of: item, history: history, now: now ?? Double(values.count - 1), options: options)
}

@MainActor private func item(_ chart: ChartKind) -> DisplayItem {
    var item = DisplayItem(metric: .cpuTotal)
    item.style.chart = chart
    return item
}

@MainActor @Test func invisibleChangesKeepTheFingerprint() {
    #expect(print([0.421], item(.ring)) == print([0.4212], item(.ring)))
    #expect(print([0.421], item(.number)) == print([0.4249], item(.number)))
    #expect(print([0.2, 0.2], item(.line)) == print([0.2, 0.2, 0.2], item(.line)))
}

@MainActor @Test func visibleChangesAlterTheFingerprint() {
    #expect(print([0.42], item(.ring)) != print([0.44], item(.ring)))
    #expect(print([0.42], item(.number)) != print([nil], item(.number)))
    #expect(print([0, 0, 0], item(.line)) != print([0, 1, 0], item(.line)))
    // Sem leitura nova, a linha ainda anda com o tempo.
    #expect(print([0.9, 0.1], item(.line), now: 1) != print([0.9, 0.1], item(.line), now: 30))
}

@MainActor @Test func levelAndLanguageAlterTheFingerprint() {
    var level = item(.bars)
    level.style.showValue = false
    level.style.color = .level(warning: 0.5, critical: 0.9)
    #expect(print([0.499], level).level == .normal)
    #expect(print([0.501], level).level == .warning)

    let network = DisplayItem(metric: .networkBoth)
    let english = DisplayOptions(networkUnit: .bytes, language: .en)
    #expect(print([nil], network) != print([nil], network, options: english))
}
