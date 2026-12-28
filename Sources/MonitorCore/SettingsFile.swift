import CryptoKit
import Foundation

public enum LoadResult: Equatable, Sendable {
    case firstRun
    case loaded(AppSettings)
    /// O arquivo não era legível; o conteúdo original está na cópia.
    case recovered(backup: URL)
}

public struct SettingsFile: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public static let standard = SettingsFile(
        url: .applicationSupportDirectory.appending(path: "MacMonitor/settings.json"))

    /// Lança erro se o arquivo existe mas não dá para ler ou mover; nesse caso não se deve gravar por cima.
    public func load() throws -> LoadResult {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            return .firstRun
        }
        if let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            if let kept = try? settings.exported(), Self.loses(data, whenSavedAs: kept) { try copyOriginal(data) }
            return .loaded(settings)
        }

        let stamp = Date.now.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
                                                 timeZone: .current, calendar: .init(identifier: .gregorian)))
        let backup = url.deletingLastPathComponent()
            .appending(path: "settings-corrompido-\(stamp)-\(UUID().uuidString.prefix(4)).json")
        // Move em vez de copiar: senão o aviso voltaria a cada abertura.
        try FileManager.default.moveItem(at: url, to: backup)
        return .recovered(backup: backup)
    }

    /// Uma parte estragada, ou de uma versão mais nova do app, sumiria na próxima gravação.
    static func loses(_ original: Data, whenSavedAs saved: Data) -> Bool {
        func isKept(_ old: Any, _ new: Any?) -> Bool {
            switch old {
            case is NSNull: return true
            case let old as [String: Any]:
                guard let new = new as? [String: Any] else { return false }
                return old.allSatisfy { isKept($0.value, new[$0.key]) }
            case let old as [Any]:
                guard let new = new as? [Any], new.count == old.count else { return false }
                return zip(old, new).allSatisfy { isKept($0, $1) }
            default: return (old as? NSObject) == (new as? NSObject)
            }
        }
        guard let old = try? JSONSerialization.jsonObject(with: original), let new = try? JSONSerialization.jsonObject(with: saved) else { return true }
        return !isKept(old, new)
    }

    /// O nome vem do conteúdo: abrir o app de novo não faz outra cópia.
    private func copyOriginal(_ data: Data) throws {
        let digest = SHA256.hash(data: data).prefix(4).map { String(format: "%02x", $0) }.joined()
        let copy = url.deletingLastPathComponent().appending(path: "settings-original-\(digest).json")
        if !FileManager.default.fileExists(atPath: copy.path(percentEncoded: false)) { try data.write(to: copy, options: .atomic) }
    }

    public func save(_ settings: AppSettings) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try settings.exported().write(to: url, options: .atomic)
    }
}
