import Foundation
import Testing
@testable import MonitorCore

// Arquivos vindos de outra pessoa, ou estragados, não podem travar nem derrubar o app.

private func imported(_ change: (inout [String: Any]) -> Void) throws -> AppSettings {
    var fields = try #require(JSONSerialization.jsonObject(with: AppSettings.standard.exported()) as? [String: Any])
    change(&fields)
    return try AppSettings.imported(from: JSONSerialization.data(withJSONObject: fields))
}

private func item(_ style: [String: Any] = [:]) -> [String: Any] { ["metric": "cpuTotal", "id": UUID().uuidString, "style": style] }

@Test func importedLevelsStayBetweenZeroAndOne() throws {
    let settings = try imported { $0["tray"] = ["items": [item(["color": ["level": ["warning": 1e300, "critical": -5]]])]] }
    #expect(settings.tray.items.first?.style.color == .level(warning: 1, critical: 0))
}

@Test func importedListsHaveALimit() throws {
    let settings = try imported { fields in
        fields["tray"] = ["items": (0..<500).map { _ in item(["label": "text", "labelText": String(repeating: "x", count: 500)]) }]
        let blocks = (0..<2000).map { _ in ["item": item(), "frame": ["x": 0, "y": 0, "width": 2, "height": 2]] as [String: Any] }
        fields["desktop"] = ["layouts": ["tela": ["blocks": blocks]]]
    }
    #expect(settings.tray.items.count == TraySettings.maximumItems)
    #expect(settings.tray.items.first?.style.labelText?.count == ItemStyle.maximumLabelLength)
    #expect(settings.desktop.layouts["tela"]?.blocks.count == DesktopLayout.maximumBlocks)
}

@Test func hugeFileIsNotImported() throws {
    var data = try AppSettings.standard.exported()
    _ = try AppSettings.imported(from: data)
    data.append(Data(repeating: UInt8(ascii: " "), count: AppSettings.maximumImportSize))
    #expect(throws: AppSettings.NotAnExport.self) { try AppSettings.imported(from: data) }
}

@Test func absurdReadingsDoNotCrash() async {
    await #expect(processExitsWith: .success) {
        for value in [1e300, -1e300, .infinity, .nan] {
            for metric in MetricID.allCases {
                for format in [ValueFormat.absolute, .percent] {
                    _ = ValueFormatter.string(Reading(values: [value, value], maximum: 1), metric: metric, format: format, networkUnit: .bits)
                }
            }
            _ = ChartGeometry.buckets([Sample(time: value, reading: Reading(values: [1], maximum: 1))], component: 0, window: 60, now: value, count: 10)
        }
        exit(0)
    }
}
