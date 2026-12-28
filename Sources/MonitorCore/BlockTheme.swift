import AppKit
import SwiftUI

/// Cores prontas para os blocos do desktop e os widgets.
public enum BlockTheme: String, Codable, CaseIterable, Sendable {
    case automatic, light, dark, black, graphite, ocean, forest, sunset, grape, rose

    /// `nil` acompanha o modo claro ou escuro do Mac.
    public var isDark: Bool? {
        switch self {
        case .automatic: nil
        case .light: false
        default: true
        }
    }

    public var appearance: NSAppearance? { isDark.flatMap { NSAppearance(named: $0 ? .darkAqua : .aqua) } }
    public var colorScheme: ColorScheme? { isDark.map { $0 ? .dark : .light } }

    /// Fundo, de cima para baixo.
    public var colors: [NSColor] {
        switch self {
        case .automatic: [.textBackgroundColor, .textBackgroundColor]
        case .light: Self.colors("#FFFFFF", "#F2F2F5")
        case .dark: Self.colors("#262628", "#1A1A1C")
        case .black: Self.colors("#000000", "#000000")
        case .graphite: Self.colors("#4A4D52", "#2B2D31")
        case .ocean: Self.colors("#1F6FB2", "#0B2F5E")
        case .forest: Self.colors("#2B7549", "#10382A")
        case .sunset: Self.colors("#AD432C", "#4E1B3E")
        case .grape: Self.colors("#6D3FB0", "#2C1655")
        case .rose: Self.colors("#B03A6B", "#4F1536")
        }
    }

    public var gradient: LinearGradient {
        LinearGradient(colors: colors.map(Color.init(nsColor:)), startPoint: .top, endPoint: .bottom)
    }

    public var foreground: NSColor {
        switch isDark {
        case nil: .labelColor
        case false?: .black.withAlphaComponent(0.85)
        case true?: .white
        }
    }

    /// Nos temas coloridos, a cor de cada grupo sumiria no fundo; todos usam o tom claro do tema.
    var hasOwnAccent: Bool { ownAccent != nil }

    private var ownAccent: String? {
        switch self {
        case .ocean: "#A6DBFF"
        case .forest: "#B5F0C0"
        case .sunset: "#FFD2A1"
        case .grape: "#DCC4FF"
        case .rose: "#FFC2DA"
        case .automatic, .light, .dark, .black, .graphite: nil
        }
    }

    /// Cor do ícone e do gráfico quando a pessoa não escolheu outra.
    public func accent(for group: MetricGroup) -> NSColor { ownAccent.flatMap(NSColor.init(hex:)) ?? NSColor(group.tint) }

    private static func colors(_ top: String, _ bottom: String) -> [NSColor] { [top, bottom].compactMap(NSColor.init(hex:)) }
}

extension DesktopSettings {
    /// Cores de um bloco com as escolhas atuais.
    public func look(for group: MetricGroup) -> BlockLook {
        let isSeeThrough = background == .none || (background == .solid && opacity < 0.6 && theme.isDark == true)
        return BlockLook(foreground: background == .none ? .white : theme.foreground, accent: theme.accent(for: group), hasShadow: isSeeThrough)
    }
}
