import Foundation
import Testing
@testable import MonitorCore

@Test func systemLanguageFollowsMacOrder() {
    #expect(AppLanguage.system.resolved(preferred: ["en-BR", "pt-BR"]) == .en)
    #expect(AppLanguage.system.resolved(preferred: ["pt-PT"]) == .ptBR)
    #expect(AppLanguage.system.resolved(preferred: ["ja-JP", "de-CH", "en"]) == .de)
    #expect(AppLanguage.system.resolved(preferred: ["ja-JP"]) == .en)
    #expect(AppLanguage.fr.resolved(preferred: ["en"]) == .fr)
}

@Test func everyTextExistsInEveryLanguage() {
    #expect(AppLanguage.translated.count == 6)
    for rows in Texts.allRows {
        for (name, row) in rows {
            #expect(row.count == 6, "\(name)")
            #expect(row.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }, "\(name)")
            let placeholders = Set(row.map { $0.components(separatedBy: "%@").count })
            #expect(placeholders.count == 1, "\(name)")
        }
    }
    for metric in MetricID.allCases {
        #expect(Texts.metricTitles[metric] != nil && Texts.metricLabels[metric] != nil, "\(metric)")
    }
    #expect(Texts.table.count == TextKey.allCases.count)
    #expect(Texts.groupTitles.count == MetricGroup.allCases.count)
    #expect(Texts.chartTitles.count == ChartKind.allCases.count)
    #expect(Texts.labelTitles.count == LabelStyle.allCases.count)
}

@Test func textsUseTheChosenLanguage() {
    #expect(Texts(.ptBR)[.quit] == "Sair do Mac Monitor")
    #expect(Texts(.en)[.quit] == "Quit Mac Monitor")
    #expect(Texts(.de).title(.memoryUsed) == "Belegter Speicher")
}

@Test func defaultLabelFollowsLanguageAndOwnLabelDoesNot() {
    var item = DisplayItem(metric: .networkBoth)
    #expect(Texts(.ptBR).label(of: item) == "REDE")
    #expect(Texts(.en).label(of: item) == "NET")
    item.style.labelText = "Minha rede"
    #expect(Texts(.en).label(of: item) == "Minha rede")
    item.style.labelText = ""
    #expect(Texts(.en).label(of: item) == "")
}

@MainActor @Test func standardTrayFitsInEveryLanguage() {
    let settings = AppSettings.standard
    for language in AppLanguage.translated {
        let options = DisplayOptions(networkUnit: .bits, language: language)
        let widths = settings.tray.items.map { ItemRenderer.width(of: $0, options: options) }
        let total = TrayLayout(widths: widths, spacing: settings.tray.spacing).totalWidth
        #expect(total <= 255, "\(language): \(total)")
    }
}

/// Todo texto da interface passa por `Texts`; um texto fixo ficaria sem tradução.
@Test func interfaceHasNoFixedTexts() throws {
    let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/MacMonitor").standardized
    let allowed: Set<String> = ["Mac Monitor", "MacMonitor", "Powered by OMNIZE", "SelectedTab", "NSScreenNumber", "GB", "Z"]
    for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where file.pathExtension == "swift" {
        for line in try String(contentsOf: file, encoding: .utf8).split(separator: "\n") where !line.contains("//") {
            for match in line.matches(of: /"([A-ZÀ-Ú][^"]*)"/) where !allowed.contains(String(match.1)) && !match.1.hasPrefix("MACMONITOR") && !match.1.hasPrefix("MacMonitor-dev") {
                Issue.record("\(file.lastPathComponent): \(match.1)")
            }
        }
    }
}

@Test func hiddenWarningDoesNotSoundLikeTheScreen() {
    // "O monitor sumiu" se confunde com a tela; quem sumiu foi o app.
    for language in AppLanguage.translated where language != .ptBR {
        #expect(Texts(language)[.trayHidden].contains("Mac Monitor"), "\(language)")
    }
}

@Test func swatchesHaveTranslatedNames() {
    #expect(Texts.swatches.count == 7)
    #expect(Texts(.ptBR).colorName("#0A84FF") == "Azul")
    #expect(Texts(.fr).colorName("#FF453A") == "Rouge")
}

@Test func bundleDeclaresEveryLanguage() throws {
    // Sem isto, os textos do próprio macOS (erros, seletor de cor) saem sempre em português.
    let url = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Support/Info.plist").standardized
    let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any]
    #expect(Set(plist?["CFBundleLocalizations"] as? [String] ?? []) == ["pt-BR", "en", "es", "fr", "de", "it"])
}
