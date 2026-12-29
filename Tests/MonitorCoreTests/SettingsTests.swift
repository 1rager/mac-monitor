import Foundation
import Testing
@testable import MonitorCore

/// Uma pasta por execução, apagada no fim.
private let testFolder: URL = {
    atexit { try? FileManager.default.removeItem(at: testFolder) }
    return FileManager.default.temporaryDirectory.appending(path: "macmonitor-tests-\(getpid())")
}()

private func temporaryFile() -> SettingsFile { SettingsFile(url: testFolder.appending(path: "\(UUID().uuidString)/settings.json")) }

private func write(_ text: String, to file: SettingsFile) throws {
    try FileManager.default.createDirectory(at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file.url)
}

private func loaded(_ json: String) throws -> AppSettings {
    let file = temporaryFile()
    try write(json, to: file)
    guard case .loaded(let settings) = try file.load() else {
        Issue.record("deveria carregar")
        return .standard
    }
    return settings
}

@Test func standardTrayFollowsSpec() {
    let items = AppSettings.standard.tray.items
    #expect(items.map(\.metric) == [.cpuTotal, .memoryUsed, .networkBoth])
    #expect(items.map(\.style.chart) == [.line, .ring, .number])
    #expect(AppSettings.standard.general.interval == 1)
}

@Test func roundTripKeepsEverything() throws {
    let file = temporaryFile()
    var settings = AppSettings.standard
    settings.tray.items[0].style.color = .level(warning: 0.6, critical: 0.8)
    settings.tray.items[1].style.color = .fixed(hex: "#123456")
    settings.tray.items[1].style.valueFormat = .absolute
    settings.tray.items[2].style.windowMinutes = 15
    settings.tray.separators.toggle()
    settings.general = GeneralSettings(interval: 5, networkUnit: .bits, language: .it, batterySaver: true)
    try file.save(settings)
    #expect(try file.load() == .loaded(settings))
}

@Test func missingFileIsFirstRun() throws {
    #expect(try temporaryFile().load() == .firstRun)
}

@Test(arguments: ["{ nada disso", "", "[1, 2]", "\"texto\""])
func corruptedFileIsBackedUp(content: String) throws {
    let file = temporaryFile()
    try write(content, to: file)
    guard case .recovered(let backup) = try file.load() else {
        Issue.record("deveria recuperar")
        return
    }
    #expect(backup != file.url)
    #expect(try Data(contentsOf: backup) == Data(content.utf8))
    // O aviso não pode se repetir a cada abertura.
    #expect(try file.load() == .firstRun)
}

@Test func unknownMetricDropsOnlyThatItem() throws {
    let settings = try loaded("""
    {"tray": {"items": [{"metric": "cpuTotal"}, {"metric": "metricaDoFuturo"}, {"metric": "memoryUsed"}]}}
    """)
    #expect(settings.tray.items.map(\.metric) == [.cpuTotal, .memoryUsed])
}

@Test func missingFieldsUseDefaults() throws {
    let settings = try loaded(#"{"tray": {"items": [{"metric": "cpuTotal", "style": {"showValue": false}}]}}"#)
    var expected = ItemStyle.standard(for: .cpuTotal)
    expected.showValue = false
    #expect(settings.tray.items.first?.style == expected)
    #expect(settings.general == AppSettings.standard.general)
}

@Test func emptyTrayStaysEmpty() throws {
    #expect(try loaded(#"{"tray": {"items": []}}"#).tray.items.isEmpty)
}

@Test func invalidValuesAreFixed() throws {
    let settings = try loaded("""
    {"tray": {"spacing": 900, "leadingMargin": -900, "trailingMargin": 900, "items": [
      {"id": "7B0E3C0E-0000-0000-0000-000000000001", "metric": "networkDownload", "style": {"chart": "ring", "windowMinutes": 7}},
      {"id": "7B0E3C0E-0000-0000-0000-000000000001", "metric": "cpuTotal"}]},
     "general": {"interval": 0}}
    """)
    #expect(settings.general.interval == 1)
    #expect(settings.tray.items[0].style.chart == MetricID.networkDownload.allowedCharts[0])
    #expect(settings.tray.items[0].style.windowMinutes == 1)
    #expect(TraySettings.spacingRange.contains(settings.tray.spacing))
    #expect(settings.tray.leadingMargin == TraySettings.marginRange.lowerBound)
    #expect(settings.tray.trailingMargin == TraySettings.marginRange.upperBound)
    #expect(Set(settings.tray.items.map(\.id)).count == 2)
}

@Test func fileWithoutMarginsGetsTheStandardOnes() throws {
    let tray = try loaded(#"{"tray": {"spacing": 4, "items": []}}"#).tray
    #expect(tray.spacing == 4)
    #expect(tray.leadingMargin == AppSettings.standard.tray.leadingMargin)
    #expect(tray.trailingMargin == AppSettings.standard.tray.trailingMargin)
}

@Test func metricsInUse() {
    #expect(AppSettings.standard.metricsInUse(desktop: nil) == [.cpuTotal, .memoryUsed, .networkBoth])
}

@Test func labelsFromFirstVersionFollowTheLanguage() throws {
    // Na versão 1 a legenda padrão era gravada em português.
    let settings = try loaded("""
    {"version": 1, "tray": {"items": [
      {"metric": "networkBoth", "style": {"labelText": "REDE"}},
      {"metric": "networkBoth", "style": {"labelText": "Minha rede"}}]}}
    """)
    #expect(settings.tray.items.map(\.style.labelText) == [nil, "Minha rede"])
}

@Test func ownLabelEqualToAnotherLanguageIsKept() throws {
    let file = temporaryFile()
    var settings = AppSettings.standard
    settings.tray.items[2].style.labelText = "REDE"
    settings.general.language = .en
    try file.save(settings)
    #expect(try file.load() == .loaded(settings))
}

@Test func unknownLanguageFallsBackToSystem() throws {
    #expect(try loaded(#"{"general": {"language": "klingon"}}"#).general.language == .system)
    #expect(AppSettings.standard.general.language == .system)
}

// MARK: Exportar, importar e economia

@Test func exportedSettingsComeBackEqual() throws {
    var settings = AppSettings.standard
    settings.desktop.prepare(screen: "A", name: "Interna", grid: GridSize(columns: 20, rows: 12))
    settings.desktop.prepare(screen: "B", name: "Externa", grid: GridSize(columns: 28, rows: 16))
    settings.general.language = .de
    settings.general.batterySaver = true
    let copy = try AppSettings.imported(from: settings.exported())
    #expect(copy == settings && copy.desktop.layouts.count == 2)
}

@Test(arguments: ["", "texto", "[]", "{}", #"{"version":2}"#, #"{"tray":{"items":[]}}"#,
                  #"{"version":2,"tray":{"items":"x"}}"#, #"{"version":"2","tray":{"items":[]}}"#])
func fileThatIsNotAnExportIsRefused(_ text: String) {
    #expect(throws: AppSettings.NotAnExport.self) { try AppSettings.imported(from: Data(text.utf8)) }
}

@Test func batterySaverOnlySlowsDownOnBattery() {
    var general = AppSettings.standard.general
    #expect(!general.batterySaver)
    #expect(general.interval(onBattery: true) == 1)
    general.batterySaver = true
    #expect(general.interval(onBattery: false) == 1)
    #expect(general.interval(onBattery: true) == 5)
}

// MARK: Nada se perde em silêncio

private func copies(of file: SettingsFile) throws -> [Data] {
    let folder = file.url.deletingLastPathComponent()
    return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        .filter { $0.lastPathComponent != file.url.lastPathComponent }.map { try Data(contentsOf: $0) }
}

/// O que esta versão não entende sumiria na próxima gravação.
@Test(arguments: [
    #"{"version":2,"desktop":{"layouts":{"tela":{"blocks":"estragado"}}}}"#,
    #"{"version":2,"tray":{"items":[{"metric":"metricaDoFuturo"}]}}"#,
    #"{"version":3,"secaoNova":{"a":1}}"#,
])
func partlyUnderstoodFileIsCopiedOnce(content: String) throws {
    let file = temporaryFile()
    try write(content, to: file)
    for _ in 0..<2 {
        guard case .loaded = try file.load() else { Issue.record("deveria carregar"); return }
    }
    #expect(try copies(of: file) == [Data(content.utf8)])
}

@Test func understoodFileIsNotCopied() throws {
    let file = temporaryFile()
    var settings = AppSettings.standard
    settings.desktop.opacity = 0.49645312500000005
    settings.tray.items[0].style.color = .level(warning: 0.6, critical: 0.8)
    settings.tray.items[1].style.labelText = "Memória"
    try file.save(settings)
    _ = try file.load()
    #expect(try copies(of: file).isEmpty)
    // Campos ausentes não são perda.
    try write(#"{"version":2,"general":{"interval":5}}"#, to: file)
    _ = try file.load()
    #expect(try copies(of: file).isEmpty)
}
