import AppKit
import MonitorCore

/// Uma tela conectada e a grade que cabe nela.
@MainActor
struct DesktopScreen: Equatable {
    /// A mesma grade dos widgets da Apple no Mac, para ficarem alinhados: 3×3 células dão um pequeno (164×164),
    /// 6×3 um médio (344×164) e 6×6 um grande (344×344).
    static let cell: CGFloat = 60
    static let gap: CGFloat = 16

    let key: String
    let name: String
    /// Área livre da barra de menus e do Dock.
    let area: CGRect

    init?(_ screen: NSScreen) {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue() else { return nil }
        key = CFUUIDCreateString(nil, uuid) as String
        name = screen.localizedName
        area = screen.visibleFrame
    }

    static var connected: [DesktopScreen] { NSScreen.screens.compactMap(DesktopScreen.init) }

    /// A escolhida ou, se ela não estiver conectada, a principal.
    static func current(chosen: String?) -> DesktopScreen? {
        let connected = connected
        return connected.first { $0.key == chosen } ?? connected.first
    }

    var grid: GridSize {
        GridSize(columns: Int((area.width - Self.gap) / Self.cell), rows: Int((area.height - Self.gap) / Self.cell))
    }

    /// Retângulo do bloco com origem no canto superior esquerdo da área.
    static func local(_ frame: GridRect) -> CGRect {
        CGRect(x: CGFloat(frame.x) * cell + gap, y: CGFloat(frame.y) * cell + gap,
               width: CGFloat(frame.width) * cell - gap, height: CGFloat(frame.height) * cell - gap)
    }

    /// O mesmo retângulo nas coordenadas do macOS, que crescem para cima.
    func global(_ frame: GridRect) -> CGRect {
        let local = Self.local(frame)
        return CGRect(x: area.minX + local.minX, y: area.maxY - local.maxY, width: local.width, height: local.height)
    }
}
