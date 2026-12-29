import MonitorCore
import SwiftUI

struct TraySettingsView: View {
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: MonitorEngine
    @EnvironmentObject private var status: TrayStatus
    @State private var selection: UUID?
    @State private var dropTarget: UUID?
    @State private var hovered: UUID?

    private var items: [DisplayItem] { store.settings.tray.items }
    private var texts: Texts { store.texts }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                MenuBarPreview()
                advice
                HStack {
                    Text(texts[.items]).font(.headline)
                    Spacer()
                    Menu(texts[.add], systemImage: "plus") { MetricMenuItems(texts: texts, add: add) }.fixedSize()
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 215), spacing: 12)], spacing: 12) {
                    ForEach(items) { card($0) }
                }
                if let item = selectedItem {
                    // A ligação busca pelo id: a posição muda quando os cartões são reordenados.
                    ItemStyleEditor(item: binding(for: item)).id(item.id)
                }
                barOptions
            }
            .padding(20)
        }
        .onAppear { if selection == nil { selection = items.first?.id } }
    }

    // MARK: Cartões

    private func card(_ item: DisplayItem) -> some View {
        MetricCard(item: item, isSelected: selection == item.id, isDropTarget: dropTarget == item.id)
            .onTapGesture { selection = item.id }
            .accessibilityAction { selection = item.id }
            .focusable(interactions: .activate)
            .onKeyPress(keys: [.space, .return]) { _ in selection = item.id; return .handled }
            .onDeleteCommand { remove(item.id) }
            .onHover { if $0 { hovered = item.id } else if hovered == item.id { hovered = nil } }
            .draggable(item.id.uuidString)
            .dropDestination(for: String.self) { dropped, _ in
                guard let id = dropped.first.flatMap(UUID.init(uuidString:)) else { return false }
                return move(id, to: item.id)
            } isTargeted: { targeted in
                if targeted { dropTarget = item.id } else if dropTarget == item.id { dropTarget = nil }
            }
            .contextMenu {
                Button(texts[.moveLeft], systemImage: "arrow.left") { shift(item.id, by: -1) }
                    .disabled(items.first?.id == item.id)
                Button(texts[.moveRight], systemImage: "arrow.right") { shift(item.id, by: 1) }
                    .disabled(items.last?.id == item.id)
                Divider()
                Button(texts[.remove], systemImage: "trash", role: .destructive) { remove(item.id) }
            }
            .overlay(alignment: .topTrailing) {
                if selection == item.id || hovered == item.id {
                    Button { remove(item.id) } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 28, height: 28).contentShape(.rect)
                    }
                        .accessibilityLabel(texts[.remove])
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                        .foregroundStyle(.secondary)
                        .help(texts[.remove])
                        .padding(4)
                }
            }
    }

    // MARK: Avisos e opções gerais

    @ViewBuilder private var advice: some View {
        switch status.advice {
        case .fits: EmptyView()
        case .risky: warning(texts[.trayRisky])
        case .hidden: warning(texts[.trayHidden])
        }
    }

    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.orange.opacity(0.12), in: .rect(cornerRadius: 10))
    }

    private var barOptions: some View {
        Panel(title: texts[.bar]) {
            Toggle(texts[.separators], isOn: $store.settings.tray.separators)
            Grid(alignment: .leading, verticalSpacing: 10) {
                sliderRow(.spacing, $store.settings.tray.spacing, in: TraySettings.spacingRange)
                // Arredondado aqui, e não com `step`, que encheria o controle de marcas.
                sliderRow(.leadingMargin, rounded($store.settings.tray.leadingMargin), in: TraySettings.marginRange)
                sliderRow(.trailingMargin, rounded($store.settings.tray.trailingMargin), in: TraySettings.marginRange)
            }
        }
    }

    private func sliderRow(_ title: TextKey, _ value: Binding<Double>, in range: ClosedRange<Double>) -> some View {
        GridRow {
            Text(texts[title]).accessibilityHidden(true)
            Slider(value: value, in: range) { Text(texts[title]) }.labelsHidden().frame(maxWidth: 260)
        }
    }

    private func rounded(_ value: Binding<Double>) -> Binding<Double> {
        Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0.rounded() })
    }

    // MARK: Mudanças

    private var selectedItem: DisplayItem? { items.first { $0.id == selection } }

    private func binding(for item: DisplayItem) -> Binding<DisplayItem> {
        Binding(
            get: { items.first { $0.id == item.id } ?? item },
            set: { new in
                guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
                store.settings.tray.items[index] = new
            })
    }

    private func add(_ metric: MetricID) {
        let item = DisplayItem(metric: metric)
        withAnimation { store.settings.tray.items.append(item) }
        selection = item.id
    }

    private func remove(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation { _ = store.settings.tray.items.remove(at: index) }
        if selection == id { selection = items.isEmpty ? nil : items[min(index, items.count - 1)].id }
    }

    private func move(_ id: UUID, to target: UUID) -> Bool {
        guard id != target, let from = items.firstIndex(where: { $0.id == id }),
              let to = items.firstIndex(where: { $0.id == target }) else { return false }
        withAnimation {
            store.settings.tray.items.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
        return true
    }

    private func shift(_ id: UUID, by step: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }), items.indices.contains(index + step) else { return }
        _ = move(id, to: items[index + step].id)
    }
}

/// O tray como aparece na barra de menus.
private struct MenuBarPreview: View {
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: MonitorEngine

    var body: some View {
        // O conteúdo fica por cima do fundo: um tray largo é cortado à esquerda em vez de alargar a janela.
        SampleWallpaper()
        .overlay(alignment: .top) { Color.black.opacity(0.35).frame(height: 34) }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 14) {
                tray
                Image(systemName: "wifi")
                Image(systemName: "switch.2")
                Text(Date.now, format: .dateTime.hour().minute()).monospacedDigit()
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(height: 34)
        }
        .frame(height: 68)
        .clipShape(.rect(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(store.texts[.trayPreview])
    }

    @ViewBuilder private var tray: some View {
        if let image = TrayRenderer.image(store.settings, histories: engine.histories, now: engine.now, dark: true) {
            Image(nsImage: image)
                .padding(.leading, store.settings.tray.leadingMargin)
                .padding(.trailing, store.settings.tray.trailingMargin)
        } else {
            Image(systemName: "gauge.with.dots.needle.50percent")
        }
    }
}
