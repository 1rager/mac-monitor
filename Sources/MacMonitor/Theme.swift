import MonitorCore
import SwiftUI

/// Ícone branco sobre um quadrado colorido, como nos Ajustes do Sistema.
struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 26

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .rect(cornerRadius: size * 0.26))
            .accessibilityHidden(true)
    }
}

/// Um bloco do desktop com o fundo, para o editor e a prévia.
struct BlockPreview: View {
    let item: DisplayItem
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: MonitorEngine

    var body: some View {
        let desktop = store.settings.desktop
        AppKitCanvas {
            BlockRenderer.draw(item, history: engine.histories[item.metric] ?? History(), now: engine.now, in: $0,
                               look: desktop.look(for: item.metric.group), options: store.settings.general.displayOptions)
        }
        .background {
            if desktop.background == .translucent { Rectangle().fill(.regularMaterial) }
            if desktop.background != .none { desktop.theme.gradient.opacity(desktop.opacity) }
        }
        .overlay { if desktop.background != .none { BlockRim() } }
        .clipShape(BlockShape())
        .environment(\.colorScheme, desktop.theme.colorScheme ?? scheme)
        .accessibilityElement()
        .accessibilityLabel(store.texts.blockTitle(of: item))
    }
}

/// Um papel de parede inventado, para as prévias.
struct SampleWallpaper: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.16, green: 0.27, blue: 0.55), Color(red: 0.42, green: 0.25, blue: 0.58),
                                Color(red: 0.83, green: 0.42, blue: 0.42)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// O brilho do vidro na borda.
struct BlockRim: View {
    var body: some View {
        AppKitCanvas { rect in NSGraphicsContext.current.map { BlockShape.drawRim(in: rect, $0.cgContext) } }.allowsHitTesting(false)
    }
}

/// As métricas que este Mac tem, por grupo, dentro de um menu "Adicionar".
struct MetricMenuItems: View {
    let texts: Texts
    let add: (MetricID) -> Void

    var body: some View {
        let available = MetricID.allCases.filter { !ThisMac.missingMetrics.contains($0) }
        ForEach(MetricGroup.allCases.filter { group in available.contains { $0.group == group } }, id: \.self) { group in
            Section(texts.title(group)) {
                ForEach(available.filter { $0.group == group }, id: \.self) { metric in
                    Button(texts.title(metric), systemImage: metric.symbol) { add(metric) }
                }
            }
        }
    }
}

/// Fundo dos blocos da janela.
struct Panel<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { Text(title).font(.headline) }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
    }
}
