import Foundation

public struct GridSize: Equatable, Sendable {
    public var columns: Int
    public var rows: Int

    public init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
    }
}

/// Posição em células; a origem é o canto superior esquerdo.
public struct GridRect: Codable, Equatable, Sendable {
    public var x, y, width, height: Int

    enum CodingKeys: String, CodingKey { case x, y, width, height }

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    func intersects(_ other: GridRect) -> Bool {
        x < other.x + other.width && other.x < x + width && y < other.y + other.height && other.y < y + height
    }

    func isInside(_ grid: GridSize) -> Bool {
        x >= 0 && y >= 0 && x + width <= grid.columns && y + height <= grid.rows
    }
}

/// Tamanhos prontos. Os três últimos são os dos widgets da Apple.
public enum BlockSize: CaseIterable, Sendable {
    case compact, small, medium, large

    public var grid: GridSize {
        switch self {
        case .compact: GridSize(columns: 4, rows: 2)
        case .small: GridSize(columns: 3, rows: 3)
        case .medium: GridSize(columns: 6, rows: 3)
        case .large: GridSize(columns: 6, rows: 6)
        }
    }

    /// `nil` para um tamanho livre.
    public init?(_ frame: GridRect) {
        guard let size = Self.allCases.first(where: { $0.grid == GridSize(columns: frame.width, rows: frame.height) }) else { return nil }
        self = size
    }
}

/// Uma métrica num lugar do desktop.
public struct DesktopBlock: Codable, Equatable, Identifiable, Sendable {
    /// Vale para qualquer gráfico: o desenho se adapta ao espaço.
    public static let minimumSize = GridSize(columns: 2, rows: 1)
    /// O widget pequeno da Apple.
    static let standardSize = GridSize(columns: 3, rows: 3)

    public var item: DisplayItem
    public var frame: GridRect
    public var id: UUID { item.id }

    public init(item: DisplayItem, frame: GridRect) {
        self.item = item
        self.frame = frame
    }
}

/// Os blocos de uma tela. As mudanças que quebrariam a grade devolvem `nil`.
public struct DesktopLayout: Codable, Equatable, Sendable {
    /// Nome da tela, para reconhecê-la quando estiver desconectada.
    public var screenName: String?
    public var blocks: [DesktopBlock]
    /// Mais do que cabe em qualquer tela; protege de um arquivo feito para travar o app.
    static let maximumBlocks = 500

    enum CodingKeys: String, CodingKey { case screenName, blocks }

    public init(screenName: String? = nil, blocks: [DesktopBlock]) {
        self.screenName = screenName
        self.blocks = blocks
    }

    public func moving(_ id: UUID, x: Int, y: Int, in grid: GridSize) -> DesktopLayout? {
        changing(id, in: grid) { GridRect(x: x, y: y, width: $0.width, height: $0.height) }
    }

    public func resizing(_ id: UUID, width: Int, height: Int, in grid: GridSize) -> DesktopLayout? {
        changing(id, in: grid) {
            GridRect(x: $0.x, y: $0.y, width: max(DesktopBlock.minimumSize.columns, width),
                     height: max(DesktopBlock.minimumSize.rows, height))
        }
    }

    /// Muda o tamanho sem mexer nos outros: no mesmo canto se couber; senão, no lugar livre mais próximo. `nil` se não houver.
    public func placing(_ id: UUID, size: GridSize, in grid: GridSize) -> DesktopLayout? {
        if let kept = resizing(id, width: size.columns, height: size.rows, in: grid) { return kept }
        guard let index = blocks.firstIndex(where: { $0.id == id }), size.columns <= grid.columns, size.rows <= grid.rows else { return nil }
        let old = blocks[index].frame, taken = blocks.filter { $0.id != id }.map(\.frame)
        // Distância entre os centros, em meias células para ficar em números inteiros.
        func distance(_ frame: GridRect) -> Int {
            let x = 2 * frame.x + frame.width - 2 * old.x - old.width, y = 2 * frame.y + frame.height - 2 * old.y - old.height
            return x * x + y * y
        }
        var best: GridRect?
        for y in 0...(grid.rows - size.rows) {
            for x in 0...(grid.columns - size.columns) {
                let frame = GridRect(x: x, y: y, width: size.columns, height: size.rows)
                if let best, distance(best) <= distance(frame) { continue }
                if !taken.contains(where: frame.intersects) { best = frame }
            }
        }
        guard let best else { return nil }
        var layout = self
        layout.blocks[index].frame = best
        return layout
    }

    /// Usa o primeiro espaço livre, encolhendo o bloco se for preciso.
    public func adding(_ item: DisplayItem, in grid: GridSize) -> DesktopLayout? {
        guard let frame = Self.freeFrame(upTo: DesktopBlock.standardSize, avoiding: blocks.map(\.frame), in: grid) else { return nil }
        var layout = self
        layout.blocks.append(DesktopBlock(item: item, frame: frame))
        return layout
    }

    /// Encaixa numa grade de outro tamanho. O que já cabe fica onde está; o que não couber de jeito nenhum volta em `hidden`.
    public func fitted(to grid: GridSize) -> (layout: DesktopLayout, hidden: [DesktopBlock]) {
        var placed: [UUID: GridRect] = [:]
        // Primeiro quem não precisa sair do lugar, para um bloco deslocado não tomar a vaga de outro.
        for block in blocks where block.frame.isInside(grid) && !placed.values.contains(where: block.frame.intersects) {
            placed[block.id] = block.frame
        }
        var hidden: [DesktopBlock] = []
        for block in blocks where placed[block.id] == nil {
            var near = block.frame
            near.width = min(near.width, grid.columns)
            near.height = min(near.height, grid.rows)
            near.x = min(max(0, near.x), grid.columns - near.width)
            near.y = min(max(0, near.y), grid.rows - near.height)
            let taken = Array(placed.values)
            if Self.isLargeEnough(near), !taken.contains(where: near.intersects) {
                placed[block.id] = near
            } else if let free = Self.freeFrame(upTo: GridSize(columns: near.width, rows: near.height), avoiding: taken, in: grid) {
                placed[block.id] = free
            } else {
                hidden.append(block)
            }
        }
        var layout = self
        layout.blocks = blocks.compactMap { block in
            placed[block.id].map { DesktopBlock(item: block.item, frame: $0) }
        }
        return (layout, hidden)
    }

    /// Aplica a este layout salvo as mudanças feitas sobre `shown`, a versão dele que coube na tela.
    /// Bloco que a pessoa não moveu mantém a posição salva, e o que não coube continua guardado.
    public func merging(_ edited: DesktopLayout, shown: DesktopLayout) -> DesktopLayout {
        func byID(_ layout: DesktopLayout) -> [UUID: DesktopBlock] {
            Dictionary(layout.blocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        }
        let before = byID(shown), after = byID(edited), known = Set(blocks.map(\.id))
        var layout = self
        layout.blocks = blocks.compactMap { block in
            guard let old = before[block.id] else { return block }
            guard let new = after[block.id] else { return nil }
            return DesktopBlock(item: new.item, frame: new.frame == old.frame ? block.frame : new.frame)
        } + edited.blocks.filter { !known.contains($0.id) }
        return layout
    }

    /// Ajustado à grade, com o que não coube no fim, para reaparecer quando houver espaço.
    fileprivate func adapted(to grid: GridSize) -> [DesktopBlock] {
        let result = fitted(to: grid)
        return result.layout.blocks + result.hidden
    }

    private func changing(_ id: UUID, in grid: GridSize, _ change: (GridRect) -> GridRect) -> DesktopLayout? {
        guard let index = blocks.firstIndex(where: { $0.id == id }) else { return nil }
        let frame = change(blocks[index].frame)
        guard frame.isInside(grid), !blocks.contains(where: { $0.id != id && $0.frame.intersects(frame) }) else { return nil }
        var layout = self
        layout.blocks[index].frame = frame
        return layout
    }

    private static func isLargeEnough(_ frame: GridRect) -> Bool {
        frame.width >= DesktopBlock.minimumSize.columns && frame.height >= DesktopBlock.minimumSize.rows
    }

    /// Do maior tamanho para o menor; em cada um, da esquerda para a direita e de cima para baixo.
    private static func freeFrame(upTo size: GridSize, avoiding taken: [GridRect], in grid: GridSize) -> GridRect? {
        let minimum = DesktopBlock.minimumSize
        let widths = stride(from: min(size.columns, grid.columns), through: minimum.columns, by: -1)
        let heights = stride(from: min(size.rows, grid.rows), through: minimum.rows, by: -1)
        let sizes = widths.flatMap { width in heights.map { GridSize(columns: width, rows: $0) } }
            .sorted { $0.columns * $0.rows > $1.columns * $1.rows }
        for size in sizes {
            for y in 0...(grid.rows - size.rows) {
                for x in 0...(grid.columns - size.columns) {
                    let frame = GridRect(x: x, y: y, width: size.columns, height: size.rows)
                    if !taken.contains(where: frame.intersects) { return frame }
                }
            }
        }
        return nil
    }
}

public enum BlockBackground: String, Codable, CaseIterable, Sendable { case translucent, solid, none }

public struct DesktopSettings: Codable, Equatable, Sendable {
    public static let opacityRange: ClosedRange<Double> = 0.2...1

    public var isVisible: Bool
    /// Identificador da tela escolhida; `nil` é a principal.
    public var screen: String?
    /// Última tela em que o desktop apareceu; é dela que uma tela nova copia o layout.
    var lastScreen: String?
    public var layouts: [String: DesktopLayout]
    public var theme: BlockTheme
    public var background: BlockBackground
    public var opacity: Double

    enum CodingKeys: String, CodingKey { case isVisible, screen, lastScreen, layouts, theme, background, opacity }

    static let standard = DesktopSettings(isVisible: true, screen: nil, lastScreen: nil, layouts: [:], theme: .automatic,
                                          background: .solid, opacity: 1)

    /// CPU, memória, rede, GPU e temperatura, em coluna no canto superior esquerdo.
    static var standardLayout: DesktopLayout {
        let metrics: [MetricID] = [.cpuTotal, .memoryUsed, .networkBoth, .gpuUsage, .temperatureChip]
        return DesktopLayout(blocks: metrics.enumerated().map { index, metric in
            var item = DisplayItem(metric: metric)
            if metric == .networkBoth { item.style.chart = .line }
            if metric == .memoryUsed { item.style.chart = .ring }
            let size = DesktopBlock.standardSize
            return DesktopBlock(item: item, frame: GridRect(x: 0, y: index * size.rows, width: size.columns, height: size.rows))
        })
    }

    /// Garante que a tela tem o próprio layout; na primeira vez, uma cópia ajustada do que estava em uso.
    public mutating func prepare(screen key: String, name: String, grid: GridSize) {
        if layouts[key] == nil {
            let current = lastScreen.flatMap { layouts[$0] } ?? Self.standardLayout
            layouts[key] = DesktopLayout(blocks: current.adapted(to: grid))
        }
        if layouts[key]?.screenName != name { layouts[key]?.screenName = name }
        lastScreen = key
    }

    public mutating func copyLayout(from source: String, to key: String, grid: GridSize) {
        guard source != key, let copied = layouts[source] else { return }
        layouts[key] = DesktopLayout(screenName: layouts[key]?.screenName, blocks: copied.adapted(to: grid))
    }
}
