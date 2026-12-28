import Foundation
import Testing
@testable import MonitorCore

private let grid = GridSize(columns: 10, rows: 6)

private func block(_ x: Int, _ y: Int, _ width: Int = 2, _ height: Int = 2, _ metric: MetricID = .cpuTotal) -> DesktopBlock {
    DesktopBlock(item: DisplayItem(metric: metric), frame: GridRect(x: x, y: y, width: width, height: height))
}

private func isValid(_ layout: DesktopLayout, in grid: GridSize) -> Bool {
    let frames = layout.blocks.map(\.frame)
    return frames.allSatisfy { $0.isInside(grid) } && frames.indices.allSatisfy { i in
        frames.indices.allSatisfy { $0 == i || !frames[i].intersects(frames[$0]) }
    }
}

@Test func movingToFreeSpaceKeepsSize() {
    let a = block(0, 0, 3, 2), layout = DesktopLayout(blocks: [a])
    #expect(layout.moving(a.id, x: 7, y: 4, in: grid)?.blocks[0].frame == GridRect(x: 7, y: 4, width: 3, height: 2))
}

@Test func movingOverAnotherBlockOrOutsideIsRefused() {
    let a = block(0, 0), b = block(4, 0), layout = DesktopLayout(blocks: [a, b])
    #expect(layout.moving(a.id, x: 3, y: 1, in: grid) == nil)
    #expect(layout.moving(a.id, x: 9, y: 0, in: grid) == nil)
    #expect(layout.moving(a.id, x: -1, y: 0, in: grid) == nil)
    // Encostar pode, e sobrepor a própria posição antiga também.
    #expect(layout.moving(a.id, x: 2, y: 0, in: grid) != nil)
    #expect(layout.moving(a.id, x: 1, y: 0, in: grid) != nil)
    #expect(layout.moving(UUID(), x: 0, y: 4, in: grid) == nil)
}

@Test func resizingRespectsMinimumNeighborsAndScreen() {
    let a = block(0, 0), b = block(4, 0), layout = DesktopLayout(blocks: [a, b])
    #expect(layout.resizing(a.id, width: 4, height: 6, in: grid)?.blocks[0].frame == GridRect(x: 0, y: 0, width: 4, height: 6))
    #expect(layout.resizing(a.id, width: 5, height: 2, in: grid) == nil)
    #expect(layout.resizing(a.id, width: 2, height: 7, in: grid) == nil)
    #expect(layout.resizing(a.id, width: 0, height: -3, in: grid)?.blocks[0].frame.width == DesktopBlock.minimumSize.columns)
}

@Test func addingUsesFirstFreeSpaceAndShrinksWhenNeeded() {
    let layout = DesktopLayout(blocks: [block(0, 0, 4, 2)])
    let added = layout.adding(DisplayItem(metric: .gpuUsage), in: grid)
    #expect(added?.blocks.last?.frame == GridRect(x: 4, y: 0, width: 3, height: 3))
    // Sobra só uma coluna dupla: entra menor.
    let narrow = DesktopLayout(blocks: [block(0, 0, 8, 6)]).adding(DisplayItem(metric: .gpuUsage), in: grid)
    #expect(narrow?.blocks.last?.frame == GridRect(x: 8, y: 0, width: 2, height: 3))
    #expect(DesktopLayout(blocks: [block(0, 0, 10, 6)]).adding(DisplayItem(metric: .gpuUsage), in: grid) == nil)
}

@Test func layoutThatFitsIsNotTouched() {
    let layout = DesktopLayout(blocks: [block(0, 0), block(8, 4)])
    #expect(layout.fitted(to: grid).layout == layout)
}

@Test func smallerScreenKeepsEveryBlockWithoutOverlap() {
    let layout = DesktopLayout(blocks: [block(0, 0, 4, 2), block(20, 10, 4, 4), block(28, 0, 4, 2), block(28, 2, 12, 9)])
    let small = GridSize(columns: 12, rows: 9)
    let result = layout.fitted(to: small)
    #expect(isValid(result.layout, in: small))
    #expect(result.layout.blocks.map(\.id) == layout.blocks.map(\.id))
    #expect(result.hidden.isEmpty)
    #expect(result.layout.blocks[0] == layout.blocks[0])
}

@Test func overlappingBlocksFromAFileAreSeparated() {
    let layout = DesktopLayout(blocks: [block(0, 0, 4, 2), block(1, 1, 4, 2)])
    let result = layout.fitted(to: grid)
    #expect(isValid(result.layout, in: grid) && result.layout.blocks.count == 2)
}

@Test func blocksThatCannotFitAreReportedNotLost() {
    let layout = DesktopLayout(blocks: (0..<5).map { block($0 * 2, 0) })
    let tiny = GridSize(columns: 4, rows: 1)
    let result = layout.fitted(to: tiny)
    #expect(isValid(result.layout, in: tiny))
    #expect(Set(result.layout.blocks.map(\.id) + result.hidden.map(\.id)) == Set(layout.blocks.map(\.id)))
    #expect(!result.hidden.isEmpty)
    #expect(layout.fitted(to: GridSize(columns: 0, rows: 0)).hidden.count == 5)
}

// MARK: Um layout por tela

@Test func newScreenReceivesFittedCopyAndStaysIndependent() {
    var desktop = AppSettings.standard.desktop
    let big = GridSize(columns: 30, rows: 16)
    desktop.prepare(screen: "A", name: "Interna", grid: big)
    let far = desktop.layouts["A"]!.adding(DisplayItem(metric: .diskFree), in: big)!
    desktop.layouts["A"] = far.moving(far.blocks.last!.id, x: 26, y: 13, in: big)!
    let original = desktop.layouts["A"]!

    let small = GridSize(columns: 14, rows: 10)
    desktop.prepare(screen: "B", name: "Externa", grid: small)
    #expect(desktop.layouts["B"]!.blocks.count == original.blocks.count)
    #expect(isValid(desktop.layouts["B"]!, in: small))
    #expect(desktop.layouts["B"]!.screenName == "Externa")
    desktop.layouts["B"]!.blocks.removeAll()
    #expect(desktop.layouts["A"] == original)

    // Voltar à primeira tela não a sobrescreve, mesmo com a segunda vazia.
    desktop.prepare(screen: "A", name: "Interna", grid: big)
    #expect(desktop.layouts["A"] == original)
}

@Test func copyingLayoutBetweenScreens() {
    var desktop = AppSettings.standard.desktop
    desktop.prepare(screen: "A", name: "A", grid: grid)
    desktop.prepare(screen: "B", name: "B", grid: grid)
    desktop.layouts["B"]!.blocks = [block(0, 0)]
    desktop.copyLayout(from: "B", to: "A", grid: grid)
    #expect(desktop.layouts["A"]!.blocks.map(\.frame) == [GridRect(x: 0, y: 0, width: 2, height: 2)])
    #expect(desktop.layouts["A"]!.screenName == "A")
    let before = desktop
    desktop.copyLayout(from: "sumiu", to: "A", grid: grid)
    #expect(desktop == before)
}

// MARK: Leitura das configurações

@Test func settingsFromPartOneReceiveStandardDesktop() throws {
    let old = #"{"version":2,"tray":{"items":[{"metric":"cpuTotal"}],"separators":true,"spacing":4},"general":{"interval":1,"networkUnit":"bits","language":"ptBR"}}"#
    let settings = try JSONDecoder().decode(AppSettings.self, from: Data(old.utf8))
    #expect(settings.desktop == AppSettings.standard.desktop)
    #expect(settings.tray.items.count == 1 && settings.tray.separators)
}

@Test func damagedDesktopKeepsWhatIsReadable() throws {
    let json = #"""
    {"version":2,"desktop":{"isVisible":false,"background":"fumaça","opacity":9,"layouts":{
      "A":{"screenName":"Interna","blocks":[
        {"item":{"metric":"cpuTotal"},"frame":{"x":1,"y":1,"width":4,"height":2}},
        {"item":{"metric":"metricaDoFuturo"},"frame":{"x":5,"y":1,"width":4,"height":2}},
        {"item":{"metric":"gpuUsage"},"frame":{"x":-5,"y":9223372036854775807,"width":0,"height":9223372036854775807}}]},
      "B":7}}}
    """#
    let desktop = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).desktop
    #expect(!desktop.isVisible && desktop.background == .solid && desktop.opacity == 1)
    #expect(desktop.layouts.keys.sorted() == ["A"])
    #expect(desktop.layouts["A"]?.blocks.map(\.item.metric) == [.cpuTotal, .gpuUsage])
    #expect(isValid(desktop.layouts["A"]!.fitted(to: grid).layout, in: grid))
}

@Test func desktopSurvivesSaving() throws {
    var settings = AppSettings.standard
    settings.desktop.prepare(screen: "A", name: "Interna", grid: grid)
    settings.desktop.opacity = 0.5
    let copy = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
    #expect(copy == settings)
}

@Test func onlyVisibleBlocksAreRead() {
    var settings = AppSettings.standard
    settings.tray.items = [DisplayItem(metric: .cpuTotal)]
    let layout = DesktopLayout(blocks: [block(0, 0, 2, 2, .gpuUsage)])
    #expect(settings.metricsInUse(desktop: layout) == [.cpuTotal, .gpuUsage])
    settings.desktop.isVisible = false
    #expect(settings.metricsInUse(desktop: layout) == [.cpuTotal])
}

// MARK: Tela temporariamente menor

@Test func editingOnASmallerGridKeepsUntouchedPositions() {
    let low = block(0, 14, 4, 2), top = block(0, 0, 4, 2, .gpuUsage)
    let saved = DesktopLayout(screenName: "A", blocks: [low, top])
    let small = GridSize(columns: 10, rows: 12), shown = saved.fitted(to: small).layout
    #expect(shown.blocks[0].frame != low.frame)

    var recolored = shown
    recolored.blocks[0].item.style.color = .fixed(hex: "#FF0000")
    let afterColor = saved.merging(recolored, shown: shown)
    #expect(afterColor.blocks.map(\.frame) == saved.blocks.map(\.frame))
    #expect(afterColor.blocks[0].item.style.color == .fixed(hex: "#FF0000"))

    let moved = shown.moving(top.id, x: 6, y: 6, in: small)!
    let afterMove = saved.merging(moved, shown: shown)
    #expect(afterMove.blocks.map(\.frame) == [low.frame, GridRect(x: 6, y: 6, width: 4, height: 2)])

    var removed = shown
    removed.blocks.removeFirst()
    #expect(saved.merging(removed, shown: shown).blocks == [top])
    let added = shown.adding(DisplayItem(metric: .diskFree), in: small)!
    #expect(saved.merging(added, shown: shown).blocks.map(\.frame) == saved.blocks.map(\.frame) + [added.blocks[2].frame])
}

@Test func editingKeepsBlocksThatDidNotFit() {
    let saved = DesktopLayout(blocks: (0..<5).map { block($0 * 2, 0) })
    let shown = saved.fitted(to: GridSize(columns: 4, rows: 1)).layout
    #expect(shown.blocks.count < 5)
    #expect(saved.merging(shown, shown: shown) == saved)
}

@Test func tinyNewScreenDoesNotLoseBlocks() {
    var desktop = AppSettings.standard.desktop
    desktop.prepare(screen: "A", name: "A", grid: GridSize(columns: 30, rows: 16))
    let tiny = GridSize(columns: 4, rows: 2)
    desktop.prepare(screen: "B", name: "B", grid: tiny)
    #expect(desktop.layouts["B"]!.blocks.count == 5)
    desktop.layouts["B"]!.blocks = []
    desktop.copyLayout(from: "A", to: "B", grid: tiny)
    #expect(desktop.layouts["B"]!.blocks.count == 5)
}

// MARK: Tamanhos prontos

private let wide = GridSize(columns: 34, rows: 21)
/// Seis blocos compactos em coluna, encostados na borda direita.
private let column = DesktopLayout(blocks: (0..<6).map { block(30, $0 * 2, 4, 2) })

@Test func presetKeepsTheCornerWhenItFits() {
    let a = block(0, 0, 4, 2), layout = DesktopLayout(blocks: [a, block(8, 0)])
    #expect(layout.placing(a.id, size: BlockSize.small.grid, in: grid)?.blocks[0].frame == GridRect(x: 0, y: 0, width: 3, height: 3))
}

@Test func presetMovesToTheNearestFreePlace() throws {
    let top = column.blocks[0]
    #expect(column.placing(top.id, size: BlockSize.small.grid, in: wide)?.blocks[0].frame == GridRect(x: 27, y: 0, width: 3, height: 3))
    for size in BlockSize.allCases {
        for chosen in column.blocks {
            let result = try #require(column.placing(chosen.id, size: size.grid, in: wide), "\(size)")
            #expect(isValid(result, in: wide))
            #expect(result.blocks.first { $0.id == chosen.id }.flatMap { BlockSize($0.frame) } == size)
            // Os outros não saem do lugar.
            #expect(result.blocks.filter { $0.id != chosen.id } == column.blocks.filter { $0.id != chosen.id })
        }
    }
}

@Test func presetWithoutRoomChangesNothing() {
    let a = block(0, 0), full = DesktopLayout(blocks: [a, block(2, 0, 8, 6)])
    #expect(full.placing(a.id, size: BlockSize.large.grid, in: grid) == nil)
    #expect(full.placing(a.id, size: GridSize(columns: 40, rows: 40), in: grid) == nil)
    #expect(full.placing(UUID(), size: BlockSize.small.grid, in: grid) == nil)
}

@Test func freeSizeIsNotAPreset() {
    #expect(BlockSize(GridRect(x: 5, y: 5, width: 5, height: 3)) == nil)
    #expect(BlockSize(GridRect(x: 5, y: 5, width: 6, height: 3)) == .medium)
}

/// Desfazer uma remoção devolve o bloco ao mesmo lugar.
@Test func removedBlockComesBack() {
    let before = column
    var after = before
    after.blocks.remove(at: 2)
    let restored = after.merging(before, shown: after)
    #expect(Set(restored.blocks.map(\.id)) == Set(before.blocks.map(\.id)))
    #expect(restored.blocks.first { $0.id == before.blocks[2].id } == before.blocks[2])
}

@Test func hiddenBlocksAreReadOnlyWhileBeingConfigured() {
    var settings = AppSettings.standard
    settings.tray.items = [DisplayItem(metric: .cpuTotal)]
    settings.desktop.isVisible = false
    let layout = DesktopLayout(blocks: [block(0, 0, 2, 2, .gpuUsage)])
    #expect(settings.metricsInUse(desktop: layout, isConfiguring: true) == [.cpuTotal, .gpuUsage])
    #expect(settings.metricsInUse(desktop: layout) == [.cpuTotal])
}
