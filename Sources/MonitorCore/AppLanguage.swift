import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system, ptBR, en, es, fr, de, it

    /// Idiomas com tradução, na ordem das colunas de `Texts`.
    public static let translated: [AppLanguage] = [.ptBR, .en, .es, .fr, .de, .it]

    /// Nome do idioma no próprio idioma. "Igual ao sistema" vem de `Texts`.
    public var ownName: String? {
        switch self {
        case .system: nil
        case .ptBR: "Português (Brasil)"
        case .en: "English"
        case .es: "Español"
        case .fr: "Français"
        case .de: "Deutsch"
        case .it: "Italiano"
        }
    }

    /// Troca `system` pelo primeiro idioma do Mac que tem tradução, ou inglês.
    public func resolved(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        for identifier in preferred {
            let code = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? ""
            if let match = Self.translated.first(where: { $0.rawValue.prefix(2) == code }) { return match }
        }
        return .en
    }
}
