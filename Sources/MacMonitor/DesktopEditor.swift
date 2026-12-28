import MonitorCore
import SwiftUI

/// Camada temporária sobre a tela, com a grade e os blocos soltos para mover.
final class DesktopEditorWindow: NSPanel {
    private let finish: () -> Void

    init(desktop: DesktopController, store: SettingsStore, engine: MonitorEngine, finish: @escaping () -> Void) {
        self.finish = finish
        // Sem isto o painel só receberia foco com o app ativo, e arrastar e Esc não responderiam.
        super.init(contentRect: desktop.screen?.area ?? .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        let content = NSHostingView(rootView: DesktopEditorView(finish: finish)
            .environmentObject(desktop).environmentObject(store).environmentObject(engine))
        content.sizingOptions = []
        contentView = content
    }

    override var canBecomeKey: Bool { true }
    /// Esc.
    override func cancelOperation(_ sender: Any?) { finish() }
}

private struct DesktopEditorView: View {
    let finish: () -> Void
    @EnvironmentObject private var desktop: DesktopController
    @EnvironmentObject private var store: SettingsStore
    @State private var isFull = false

    private var texts: Texts { store.texts }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.45)
            if let screen = desktop.screen {
                GridBackground(grid: screen.grid)
                ForEach(desktop.layout?.blocks ?? []) { EditableBlock(block: $0, grid: screen.grid) }
            }
        }
        .overlay(alignment: .bottom) { toolbar.padding(.bottom, 28) }
        .ignoresSafeArea()
        .onChange(of: desktop.layout) { isFull = false }
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            Text(texts[isFull ? .desktopFull : .editHint]).foregroundStyle(isFull ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            Menu(texts[.add], systemImage: "plus") {
                MetricMenuItems(texts: texts) { isFull = desktop.add($0) == nil }
            }
            .fixedSize()
            Button(texts[.done], action: finish).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .shadow(radius: 12)
    }
}

/// Um ponto em cada canto de célula.
private struct GridBackground: View {
    let grid: GridSize

    var body: some View {
        Canvas { context, _ in
            for row in 0...max(0, grid.rows) {
                for column in 0...max(0, grid.columns) {
                    let center = CGPoint(x: CGFloat(column) * DesktopScreen.cell + DesktopScreen.gap / 2,
                                         y: CGFloat(row) * DesktopScreen.cell + DesktopScreen.gap / 2)
                    context.fill(Path(ellipseIn: CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3)),
                                 with: .color(.white.opacity(0.35)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct EditableBlock: View {
    let block: DesktopBlock
    let grid: GridSize
    @EnvironmentObject private var desktop: DesktopController
    @EnvironmentObject private var store: SettingsStore
    @State private var moved = CGSize.zero
    @State private var stretched = CGSize.zero
    @State private var isConfiguring = false
    @State private var isHovered = false

    private var texts: Texts { store.texts }
    private var frame: CGRect { DesktopScreen.local(block.frame) }
    private var isDragging: Bool { moved != .zero || stretched != .zero }

    private func cells(_ distance: CGFloat) -> Int { Int((distance / DesktopScreen.cell).rounded()) }

    /// Onde o bloco ficaria se fosse solto agora.
    private var target: GridRect {
        GridRect(x: block.frame.x + cells(moved.width), y: block.frame.y + cells(moved.height),
                 width: max(DesktopBlock.minimumSize.columns, block.frame.width + cells(stretched.width)),
                 height: max(DesktopBlock.minimumSize.rows, block.frame.height + cells(stretched.height)))
    }

    /// `nil` se a posição é inválida.
    private var result: DesktopLayout? {
        moved != .zero
            ? desktop.layout?.moving(block.id, x: target.x, y: target.y, in: grid)
            : desktop.layout?.resizing(block.id, width: target.width, height: target.height, in: grid)
    }

    var body: some View {
        if isDragging {
            let place = DesktopScreen.local(target)
            BlockShape()
                .strokeBorder(result == nil ? Color.red : .accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .frame(width: place.width, height: place.height)
                .offset(x: place.minX, y: place.minY)
        }
        BlockPreview(item: block.item)
            .overlay {
                BlockShape().strokeBorder(.white.opacity(0.35))
            }
            .contentShape(.rect)
            .gesture(drag($moved))
            .overlay(alignment: .bottomTrailing) { resizeHandle }
            .overlay(alignment: .bottomLeading) { if isHovered || isConfiguring { buttons } }
            .frame(width: max(60, frame.width + stretched.width), height: max(40, frame.height + stretched.height))
            .offset(x: frame.minX + moved.width, y: frame.minY + moved.height)
            .onHover { isHovered = $0 }
            // A tela mudou no meio do arrasto: o gesto é cancelado sem aviso.
            .onChange(of: grid) { moved = .zero; stretched = .zero }
            .opacity(isDragging ? 0.8 : 1)
            .zIndex(isDragging ? 1 : 0)
            .contextMenu {
                Button(texts[.configure], systemImage: "slider.horizontal.3") { isConfiguring = true }
                Button(texts[.remove], systemImage: "trash", role: .destructive) { desktop.remove(block.id) }
            }
    }

    private func drag(_ distance: Binding<CGSize>) -> some Gesture {
        // Espaço global: o bloco anda junto com o ponteiro e mediria a si mesmo.
        DragGesture(minimumDistance: 3, coordinateSpace: .global)
            .onChanged { distance.wrappedValue = $0.translation }
            .onEnded { _ in
                let result = result
                withAnimation(.snappy(duration: 0.2)) {
                    if let result { desktop.save(result) }
                    distance.wrappedValue = .zero
                }
            }
    }

    private var resizeHandle: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(Color.accentColor, in: .circle)
            .padding(4)
            .contentShape(.rect)
            .gesture(drag($stretched))
            .accessibilityHidden(true)
    }

    private var buttons: some View {
        HStack(spacing: 0) {
            Button(texts[.configure], systemImage: "slider.horizontal.3") { isConfiguring = true }
                .popover(isPresented: $isConfiguring) {
                    ItemStyleEditor(item: Binding(get: { block.item }, set: { desktop.change($0) }), isBlock: true)
                        .frame(width: 500)
                        .padding(10)
                }
            Button(texts[.remove], systemImage: "xmark") { desktop.remove(block.id) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(EditorButtonStyle())
    }
}

private struct EditorButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(.black.opacity(configuration.isPressed ? 0.9 : 0.65), in: .circle)
            .padding(4)
            .contentShape(.rect)
    }
}
