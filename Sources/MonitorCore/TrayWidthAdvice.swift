import CoreGraphics

/// Diz se o tray cabe ao lado do notch. Quando falta espaço, o macOS o esconde.
public enum TrayWidthAdvice: Equatable, Sendable {
    case fits, risky, hidden

    /// - Parameter notchSideWidth: largura à direita do notch; `nil` sem notch.
    public init(trayWidth: CGFloat, notchSideWidth: CGFloat?, isHidden: Bool) {
        if isHidden {
            self = .hidden
        } else if let notchSideWidth, trayWidth > notchSideWidth * 0.3 {
            self = .risky
        } else {
            self = .fits
        }
    }
}
