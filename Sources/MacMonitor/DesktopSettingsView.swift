import MonitorCore
import SwiftUI

/// Lista de blocos à esquerda; à direita, o escolhido em tamanho real e as opções dele.
/// Não observa as leituras: só a prévia e os valores da lista são refeitos a cada uma.
struct DesktopSettingsView: View {
    fileprivate enum Target: Hashable { case all, block(UUID) }
    /// Vale só para o layout em que apareceu: a próxima mudança o apaga.
    private struct Notice { var text: TextKey, isProblem: Bool, layout: DesktopLayout? }
    private struct Removal { var title: String, before: DesktopLayout, after: DesktopLayout? }

    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var desktop: DesktopController
    @State private var selection: Target?
    @State private var hovered: UUID?
    @State private var notice: Notice?
    @State private var removal: Removal?
    @State private var copySource: String?

    private var texts: Texts { store.texts }
    private var settings: DesktopSettings { store.settings.desktop }

    /// Na ordem em que aparecem na tela.
    private var blocks: [DesktopBlock] {
        (desktop.layout?.blocks ?? []).sorted { ($0.frame.y, $0.frame.x) < ($1.frame.y, $1.frame.x) }
    }

    private var selectedBlock: DesktopBlock? {
        guard case .block(let id) = selection else { return nil }
        return blocks.first { $0.id == id }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                sidebar.frame(width: 220)
                Divider()
                inspector
            }
        }
        .onAppear {
            desktop.isConfiguring = true
            if selection == nil { selection = blocks.first.map { .block($0.id) } ?? .all }
        }
        .onDisappear { desktop.isConfiguring = false }
        // O bloco escolhido pode sumir pelo editor ou pela troca de tela.
        .onChange(of: desktop.layout) { if selectedBlock == nil { selection = .all } }
        .onChange(of: selection) { notice = nil }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(texts[.showDesktop], isOn: $store.settings.desktop.isVisible).toggleStyle(.switch)
                Spacer()
                Menu(texts[.add], systemImage: "plus") { MetricMenuItems(texts: texts, add: add) }.fixedSize()
            }
            if let notice, notice.layout == desktop.layout {
                Label {
                    Text(texts[notice.text])
                } icon: {
                    Image(systemName: notice.isProblem ? "exclamationmark.triangle.fill" : "info.circle.fill")
                        .foregroundStyle(notice.isProblem ? .orange : .accentColor)
                }
                .font(.callout)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: Lista

    private var sidebar: some View {
        VStack(spacing: 8) {
            ScrollViewReader { proxy in
                List(selection: Binding(get: { selection }, set: { if let new = $0 { selection = new } })) {
                    BlockRow(symbol: "paintpalette.fill", color: .pink, title: texts[.allBlocks]) { Text(texts[.allBlocksDetail]) }
                        .tag(Target.all)
                    Section(texts[.blocks]) {
                        if blocks.isEmpty { Text(texts[.desktopEmpty]).font(.callout).foregroundStyle(.secondary) }
                        ForEach(blocks) { block in
                            BlockRow(symbol: block.item.metric.symbol, color: block.item.metric.group.tint, title: texts.blockTitle(of: block.item)) {
                                BlockValue(item: block.item, detail: isRepeated(block) ? sizeName(block) : nil)
                            }
                            .onHover { if $0 { hovered = block.id } else if hovered == block.id { hovered = nil } }
                            .contextMenu { actions(for: block) }
                            .tag(Target.block(block.id))
                            .id(block.id)
                        }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .onDeleteCommand { if let selectedBlock { remove(selectedBlock) } }
                .onChange(of: selection) { old, _ in if old != nil, let selectedBlock { proxy.scrollTo(selectedBlock.id) } }
                // Mudar de tamanho ou de lugar pode mudar a ordem da lista.
                .onChange(of: blocks.map(\.id)) { if let selectedBlock { proxy.scrollTo(selectedBlock.id, anchor: .center) } }
            }
            if let screen = desktop.screen {
                Button { desktop.edit() } label: { LocatorMap(screen: screen, blocks: blocks, selected: selectedBlock?.id, hovered: hovered) }
                    .buttonStyle(.plain)
                    .pointerStyle(.link)
                    .help(texts[.mapHint])
                    .accessibilityLabel(texts[.mapLabel])
                    .accessibilityHint(texts[.mapHint])
                    .padding(.horizontal, 12)
            }
            Button { desktop.edit() } label: { Label(texts[.editDesktop], systemImage: "square.grid.2x2").frame(maxWidth: .infinity) }
                .controlSize(.large)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
    }

    private func isRepeated(_ block: DesktopBlock) -> Bool {
        blocks.contains { $0.id != block.id && texts.blockTitle(of: $0.item) == texts.blockTitle(of: block.item) }
    }

    private func sizeName(_ block: DesktopBlock) -> String {
        if let size = BlockSize(block.frame) { return texts.title(size) }
        let size = DesktopScreen.local(block.frame).size
        return "\(Int(size.width)) × \(Int(size.height))"
    }

    @ViewBuilder private func actions(for block: DesktopBlock) -> some View {
        Picker(texts[.size], selection: size(of: block)) {
            ForEach(BlockSize.allCases, id: \.self) { Text(texts.title($0)).tag(BlockSize?.some($0)) }
        }
        Divider()
        move(block, .moveUp, "arrow.up", x: 0, y: -1)
        move(block, .moveDown, "arrow.down", x: 0, y: 1)
        move(block, .moveLeft, "arrow.left", x: -1, y: 0)
        move(block, .moveRight, "arrow.right", x: 1, y: 0)
        Divider()
        Button(texts[.remove], systemImage: "trash", role: .destructive) { remove(block) }
    }

    private func move(_ block: DesktopBlock, _ title: TextKey, _ symbol: String, x: Int, y: Int) -> some View {
        let result = desktop.moved(block, x: x, y: y)
        return Button(texts[title], systemImage: symbol) { if let result { desktop.save(result) } }.disabled(result == nil)
    }

    // MARK: Opções

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let block = selectedBlock { options(for: block) } else { sharedOptions }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            if let removal, removal.after == desktop.layout { undoBar(removal) }
        }
    }

    @ViewBuilder private func options(for block: DesktopBlock) -> some View {
        HStack {
            Text(texts.blockTitle(of: block.item)).font(.title3.weight(.semibold)).lineLimit(1)
            Spacer()
            Button(texts[.remove], systemImage: "trash", role: .destructive) { remove(block) }
        }
        LivePreview(item: block.item, size: DesktopScreen.local(block.frame).size)
        HStack(spacing: 8) {
            Text(texts[.size]).foregroundStyle(.secondary).frame(width: 96, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Picker(texts[.size], selection: size(of: block)) {
                    ForEach(BlockSize.allCases, id: \.self) { Text(texts.title($0)).tag(BlockSize?.some($0)) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
                if BlockSize(block.frame) == nil { Text(sizeName(block)).font(.caption).foregroundStyle(.secondary) }
            }
        }
        Divider()
        ItemStyleEditor(item: Binding(get: { block.item }, set: { desktop.change($0) }), isBlock: true, isBoxed: false).id(block.id)
    }

    /// `nil` quando o bloco tem um tamanho livre.
    private func size(of block: DesktopBlock) -> Binding<BlockSize?> {
        Binding(get: { BlockSize(block.frame) }, set: { size in
            guard let size else { return }
            switch desktop.resize(block.id, to: size.grid) {
            case .kept: notice = nil
            case .moved: notice = Notice(text: .sizeMoved, isProblem: false, layout: desktop.layout)
            case .noRoom: notice = Notice(text: .sizeNoRoom, isProblem: true, layout: desktop.layout)
            }
        })
    }

    @ViewBuilder private var sharedOptions: some View {
        let sample = blocks.first ?? DesktopBlock(item: DisplayItem(metric: .cpuTotal), frame: GridRect(x: 0, y: 0, width: 4, height: 2))
        Text(texts[.allBlocks]).font(.title3.weight(.semibold))
        LivePreview(item: sample.item, size: DesktopScreen.local(sample.frame).size)
        Text(texts[.theme]).font(.headline)
        ThemeGallery(selection: $store.settings.desktop.theme, texts: texts)
        Divider()
        Toggle(texts[.background], isOn: hasBackground)
        if settings.background != .none {
            LabeledContent(texts[.transparency]) {
                HStack {
                    Slider(value: transparency, in: 0...(1 - DesktopSettings.opacityRange.lowerBound)).frame(maxWidth: 220)
                    Text(transparency.wrappedValue, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
                }
            }
            Toggle(texts[.blurWallpaper], isOn: isBlurred).disabled(settings.opacity >= 1)
        }
        Text(texts[.themeNote]).font(.caption).foregroundStyle(.secondary)
        Divider()
        screens
    }

    private var hasBackground: Binding<Bool> {
        Binding(get: { settings.background != .none }, set: { store.settings.desktop.background = $0 ? .translucent : .none })
    }

    private var isBlurred: Binding<Bool> {
        Binding(get: { settings.background == .translucent }, set: { store.settings.desktop.background = $0 ? .translucent : .solid })
    }

    private var transparency: Binding<Double> {
        Binding(get: { 1 - settings.opacity }, set: { store.settings.desktop.opacity = 1 - $0 })
    }

    @ViewBuilder private var screens: some View {
        let connected = DesktopScreen.connected
        let known = settings.layouts.filter { $0.key != desktop.screen?.key }
            .map { (key: $0.key, name: $0.value.screenName ?? $0.key) }.sorted { $0.name < $1.name }
        Picker(texts[.screen], selection: $store.settings.desktop.screen) {
            Text(texts[.mainScreen]).tag(String?.none)
            Divider()
            ForEach(connected, id: \.key) { Text($0.name).tag(String?.some($0.key)) }
            if let chosen = settings.screen, !connected.contains(where: { $0.key == chosen }) {
                Text(texts.format(.disconnected, settings.layouts[chosen]?.screenName ?? texts[.screen])).tag(String?.some(chosen))
            }
        }
        .fixedSize()
        if !known.isEmpty {
            Menu(texts[.copyLayout]) {
                ForEach(known, id: \.key) { source in Button(source.name) { copySource = source.key } }
            }
            .fixedSize()
            .confirmationDialog(texts.format(.copyQuestion, copySource.flatMap { settings.layouts[$0]?.screenName } ?? ""),
                                isPresented: Binding(get: { copySource != nil }, set: { if !$0 { copySource = nil } })) {
                Button(texts[.replace], role: .destructive) { if let copySource { desktop.copyLayout(from: copySource) } }
                Button(texts[.cancel], role: .cancel) {}
            }
        }
    }

    // MARK: Mudanças

    private func add(_ metric: MetricID) {
        guard let id = desktop.add(metric) else {
            notice = Notice(text: .desktopFull, isProblem: true, layout: desktop.layout)
            return
        }
        selection = .block(id)
    }

    private func remove(_ block: DesktopBlock) {
        guard let before = desktop.layout, let index = blocks.firstIndex(where: { $0.id == block.id }) else { return }
        let others = blocks.filter { $0.id != block.id }
        if selection == .block(block.id) { selection = others.isEmpty ? .all : .block(others[min(index, others.count - 1)].id) }
        desktop.remove(block.id)
        removal = Removal(title: texts.blockTitle(of: block.item), before: before, after: desktop.layout)
    }

    private func undoBar(_ removal: Removal) -> some View {
        HStack {
            Text(texts.format(.blockRemoved, removal.title)).lineLimit(1)
            Spacer()
            Button(texts[.undo]) {
                desktop.save(removal.before)
                self.removal = nil
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: .rect(cornerRadius: 10))
        .padding(12)
    }
}

// MARK: Peças

private struct BlockRow<Detail: View>: View {
    let symbol: String
    let color: Color
    let title: String
    @ViewBuilder let detail: Detail

    var body: some View {
        HStack(spacing: 8) {
            IconTile(symbol: symbol, color: color, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                detail.font(.subheadline).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .frame(height: 38)
        .contentShape(.rect)
        .help(title)
        .accessibilityElement(children: .combine)
    }
}

/// Separado da lista para só este texto ser refeito a cada leitura.
private struct BlockValue: View {
    let item: DisplayItem
    let detail: String?
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: MonitorEngine

    var body: some View {
        let value = ItemRenderer.valueText(of: item, history: engine.histories[item.metric] ?? History(),
                                           networkUnit: store.settings.general.networkUnit)
        Text(verbatim: detail.map { "\(value) · \($0)" } ?? value)
    }
}

/// O bloco em tamanho real; só os muito grandes são reduzidos.
private struct LivePreview: View {
    let item: DisplayItem
    let size: CGSize
    @State private var width: CGFloat = 400

    var body: some View {
        let scale = min(1, 164 / size.height, (width - 24) / size.width)
        SampleWallpaper()
            .frame(height: size.height * scale + 24)
            .overlay {
                BlockPreview(item: item)
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(scale)
                    .frame(width: size.width * scale, height: size.height * scale)
            }
            .clipShape(.rect(cornerRadius: 12))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .accessibilityHidden(true)
    }
}

/// Mostra onde cada bloco está na tela. Não serve para escolher: nesta escala, eles são pequenos demais.
private struct LocatorMap: View {
    let screen: DesktopScreen
    let blocks: [DesktopBlock]
    let selected: UUID?
    let hovered: UUID?

    var body: some View {
        SampleWallpaper()
            .overlay {
                Canvas { context, size in
                    let scale = size.width / screen.area.width
                    for block in blocks {
                        let frame = DesktopScreen.local(block.frame)
                        let rect = CGRect(x: frame.minX * scale, y: frame.minY * scale,
                                          width: max(4, frame.width * scale), height: max(4, frame.height * scale))
                        let strength = block.id == selected ? 1 : block.id == hovered ? 0.6 : 0.35
                        context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(.white.opacity(strength)))
                    }
                }
            }
            .aspectRatio(screen.area.width / screen.area.height, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 8))
            .contentShape(.rect)
    }
}
