import AppKit
import Testing
@testable import MonitorCore

/// Contraste da WCAG entre duas cores opacas.
private func contrast(_ a: NSColor, _ b: NSColor) -> Double {
    func luminance(_ color: NSColor) -> Double {
        let rgb = color.usingColorSpace(.sRGB)!
        func linear(_ v: CGFloat) -> Double { v <= 0.04045 ? Double(v) / 12.92 : pow((Double(v) + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
    }
    let x = luminance(a), y = luminance(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}

@Test func textIsReadableInEveryTheme() {
    for name in [NSAppearance.Name.aqua, .darkAqua] {
        NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
            for theme in BlockTheme.allCases {
                for color in theme.colors {
                    let text = theme.foreground.usingColorSpace(.sRGB)!
                    let solid = color.usingColorSpace(.sRGB)!.blended(withFraction: text.alphaComponent, of: text.withAlphaComponent(1))!
                    #expect(contrast(solid, color) >= 4.5, "\(theme) \(name.rawValue)")
                    for group in MetricGroup.allCases where theme.hasOwnAccent {
                        #expect(contrast(theme.accent(for: group), color) >= 3, "\(theme) \(group)")
                    }
                }
            }
        }
    }
}

@Test func onlyAutomaticFollowsTheMac() {
    #expect(BlockTheme.allCases.filter { $0.isDark == nil } == [.automatic])
    #expect(BlockTheme.light.isDark == false && BlockTheme.ocean.isDark == true)
    #expect(BlockTheme.allCases.count >= 8)
}

/// Sem fundo, ou quase sem, a sombra é o que mantém o texto legível sobre o papel de parede.
@Test func seeThroughBlocksGetShadow() {
    var desktop = AppSettings.standard.desktop
    #expect(!desktop.look(for: .cpu).hasShadow)
    desktop.background = .none
    #expect(desktop.look(for: .cpu).hasShadow && desktop.look(for: .cpu).foreground == .white)
    desktop.theme = .ocean
    desktop.background = .solid
    desktop.opacity = 0.2
    #expect(desktop.look(for: .cpu).hasShadow)
    // Com o desfoque, o texto claro já se destaca.
    desktop.background = .translucent
    #expect(!desktop.look(for: .cpu).hasShadow)
    // Sombra escura atrás de texto escuro só atrapalha.
    desktop.theme = .light
    desktop.background = .solid
    #expect(!desktop.look(for: .cpu).hasShadow)
}

@Test func themeIsSavedAndUnknownThemeFallsBack() throws {
    var settings = AppSettings.standard
    #expect(settings.desktop.theme == .automatic)
    settings.desktop.theme = .forest
    #expect(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings)) == settings)
    let old = #"{"version":2,"desktop":{"isVisible":true,"theme":"neon","background":"translucent","opacity":0.5}}"#
    let desktop = try JSONDecoder().decode(AppSettings.self, from: Data(old.utf8)).desktop
    #expect(desktop.theme == .automatic && desktop.background == .translucent && desktop.opacity == 0.5)
}

/// O arquivo gravado antes dos temas não pode fazer os widgets perderem o idioma escolhido.
@Test func widgetOptionsFromBeforeThemesKeepLanguage() throws {
    let old = Data(#"{"language":"de","networkUnit":"bits"}"#.utf8)
    let options = try JSONDecoder().decode(WidgetFolder.Options.self, from: old)
    #expect(options == WidgetFolder.Options(language: .de, networkUnit: .bits, theme: .automatic))
}

@Test func everyThemeHasAName() {
    #expect(Texts.themeTitles.count == BlockTheme.allCases.count)
}
