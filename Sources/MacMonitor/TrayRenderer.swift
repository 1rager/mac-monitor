import AppKit
import MonitorCore

/// Monta a imagem do tray a partir das configurações e do histórico.
@MainActor
enum TrayRenderer {
    static let height: CGFloat = 22

    static func layout(_ settings: AppSettings) -> TrayLayout {
        let options = settings.general.displayOptions
        return TrayLayout(widths: settings.tray.items.map { ItemRenderer.width(of: $0, options: options) },
                   spacing: settings.tray.spacing)
    }

    /// `nil` sem segmentos.
    static func image(_ settings: AppSettings, histories: [MetricID: History], now: TimeInterval, dark: Bool) -> NSImage? {
        let items = settings.tray.items
        guard !items.isEmpty else { return nil }
        let layout = layout(settings)
        let foreground: NSColor = dark ? .white : .black

        return NSImage(size: CGSize(width: layout.totalWidth, height: height), flipped: false) { _ in
            MainActor.assumeIsolated {
                for (index, item) in items.enumerated() {
                    let frame = layout.frames[index]
                    if settings.tray.separators, index > 0 {
                        foreground.withAlphaComponent(0.3).setFill()
                        CGRect(x: (frame.lowerBound - settings.tray.spacing / 2).rounded(), y: 5, width: 1, height: height - 10)
                            .fill(using: .sourceOver)
                    }
                    ItemRenderer.draw(item, history: histories[item.metric] ?? History(), now: now,
                                      in: CGRect(x: frame.lowerBound, y: 0, width: frame.upperBound - frame.lowerBound, height: height),
                                      foreground: foreground, options: settings.general.displayOptions)
                }
            }
            return true
        }
    }
}
