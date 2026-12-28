import AppKit

/// Medir texto e criar fontes era a maior parte do custo de desenhar um bloco,
/// e quase sempre com os mesmos textos; por isso as medidas são guardadas.
@MainActor
enum TextMeasure {
    static let limit = 500

    private struct FontKey: Hashable { var size: CGFloat, weight: CGFloat, isRounded: Bool }
    private struct Key: Hashable { var text: String, font: ObjectIdentifier }

    private static var fonts: [FontKey: NSFont] = [:]
    /// A fonte vai junto para continuar viva: sem ela, outra poderia ocupar o mesmo endereço.
    private static var widths: [Key: (width: CGFloat, font: NSFont)] = [:]
    static var count: Int { widths.count }

    /// Fonte arredondada com algarismos de mesma largura.
    static func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let key = FontKey(size: size, weight: weight.rawValue, isRounded: true)
        if let font = fonts[key] { return font }
        let plain = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        let font = plain.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? plain
        fonts[key] = font
        return font
    }

    static func standard(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let key = FontKey(size: size, weight: weight.rawValue, isRounded: false)
        if let font = fonts[key] { return font }
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        fonts[key] = font
        return font
    }

    static func width(_ text: String, _ font: NSFont) -> CGFloat {
        let key = Key(text: text, font: ObjectIdentifier(font))
        if let known = widths[key] { return known.width }
        if widths.count >= limit { widths.removeAll(keepingCapacity: true) }
        let width = (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
        widths[key] = (width, font)
        return width
    }
}
