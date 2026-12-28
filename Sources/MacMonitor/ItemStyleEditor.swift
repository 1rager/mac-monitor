import MonitorCore
import SwiftUI

/// Edita a aparência de um item. Só mostra as opções que têm efeito nele.
struct ItemStyleEditor: View {
    @Binding var item: DisplayItem
    /// No desktop, a legenda padrão é o nome inteiro e a cor automática é a do grupo.
    var isBlock = false
    /// Com moldura e título próprios.
    var isBoxed = true
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: MonitorEngine

    private var texts: Texts { store.texts }
    private var metric: MetricID { item.metric }
    private var tint: Color { metric.group.tint }
    private var hasHistory: Bool { item.style.chart == .line || (item.style.chart == .bars && metric != .cpuPerCore) }
    private var showsValue: Bool { item.style.showValue || item.style.chart == .number }

    var body: some View {
        if isBoxed { Panel(title: texts.title(metric)) { rows } } else { VStack(alignment: .leading, spacing: 10) { rows } }
    }

    @ViewBuilder private var rows: some View {
        row(texts[.chart]) {
            HStack(spacing: 8) { ForEach(metric.allowedCharts, id: \.self) { chartTile($0) } }
        }
        if hasHistory {
            row(texts[.period]) {
                segmented(texts[.period], selection: $item.style.windowMinutes) {
                    ForEach(ItemStyle.windowChoices, id: \.self) { Text("\($0) min").tag($0) }
                }
            }
        }
        Divider()
        row(texts[.legend]) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { legendChoices; legendField.frame(width: 170) }
                VStack(alignment: .leading, spacing: 8) { legendChoices; legendField.frame(maxWidth: 260) }
            }
        }
        row(texts[.value]) {
            if item.style.chart != .number {
                Toggle(texts[.showValue], isOn: $item.style.showValue).labelsHidden().toggleStyle(.switch)
            }
            if showsValue, metric.hasTwoFormats {
                segmented(texts[.format], selection: $item.style.valueFormat) {
                    Text("%").tag(ValueFormat.percent)
                    Text("GB").tag(ValueFormat.absolute)
                }
            }
            if showsValue, metric == .networkBoth { Toggle(texts[.twoLines], isOn: $item.style.twoLines) }
        }
        Divider()
        row(texts[.color]) { HStack(spacing: 0) { colorChoices } }
        if case .level(let warning, let critical) = item.style.color {
            if metric.lowerIsWorse {
                limit(texts[.yellowBelow], warning) { item.style.color = .level(warning: $0, critical: min($0, critical)) }
                limit(texts[.redBelow], critical) { item.style.color = .level(warning: max($0, warning), critical: $0) }
            } else {
                limit(texts[.yellowFrom], warning) { item.style.color = .level(warning: $0, critical: max($0, critical)) }
                limit(texts[.redFrom], critical) { item.style.color = .level(warning: min($0, warning), critical: $0) }
            }
        }
    }

    private var legendChoices: some View {
        segmented(texts[.legend], selection: $item.style.label) {
            ForEach(LabelStyle.allCases, id: \.self) { Text(texts.title($0)).tag($0) }
        }
    }

    @ViewBuilder private var legendField: some View {
        if item.style.label == .text { TextField(texts[.legendText], text: labelText).textFieldStyle(.roundedBorder) }
    }

    /// Voltar ao texto padrão faz a legenda acompanhar o idioma de novo.
    private var labelText: Binding<String> {
        Binding(
            get: { isBlock ? texts.blockTitle(of: item) : texts.label(of: item) },
            set: { item.style.labelText = $0 == (isBlock ? texts.title(metric) : texts.defaultLabel(metric)) ? nil : $0 })
    }

    // MARK: Gráfico

    private func chartTile(_ chart: ChartKind) -> some View {
        let selected = item.style.chart == chart
        let history = engine.histories[metric] ?? History()
        var sample = item
        sample.style.chart = chart
        return Button { item.style.chart = chart } label: {
            VStack(spacing: 6) {
                Group {
                    if chart == .number {
                        Text("42").font(.system(.title3, design: .rounded, weight: .semibold)).foregroundStyle(tint)
                    } else {
                        ChartView(item: sample, history: history, now: engine.now, color: tint)
                    }
                }
                .frame(width: chart == .ring ? 28 : 48, height: 28)
                Text(texts.title(chart)).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: 94)
            .background(selected ? AnyShapeStyle(Color.accentColor.opacity(0.16)) : AnyShapeStyle(.quaternary.opacity(0.5)), in: .rect(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1.5) }
            .contentShape(.rect(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(texts.title(chart))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Cor

    private var fixedHex: String? {
        if case .fixed(let hex) = item.style.color { hex } else { nil }
    }

    private var isLevel: Bool {
        if case .level = item.style.color { true } else { false }
    }

    @ViewBuilder private var colorChoices: some View {
        swatch(texts[.automatic], selected: item.style.color == .automatic, fill: isBlock ? AnyShapeStyle(tint) : AnyShapeStyle(
            LinearGradient(stops: [.init(color: .white, location: 0.5), .init(color: .black, location: 0.5)],
                           startPoint: .topLeading, endPoint: .bottomTrailing))) { item.style.color = .automatic }
        if metric.hasNaturalMaximum {
            swatch(texts[.byLevel], selected: isLevel, fill: AnyShapeStyle(
                AngularGradient(stops: [.init(color: .green, location: 0), .init(color: .green, location: 0.33),
                                        .init(color: .yellow, location: 0.33), .init(color: .yellow, location: 0.66),
                                        .init(color: .red, location: 0.66), .init(color: .red, location: 1)], center: .center))) {
                if !isLevel { item.style.color = .standardLevel(for: metric) }
            }
        }
        Divider().frame(height: 18).padding(.horizontal, 4)
        ForEach(Texts.swatches, id: \.self) { hex in
            swatch(texts.colorName(hex), selected: fixedHex == hex, fill: AnyShapeStyle(Color(nsColor: NSColor(hex: hex) ?? .gray))) {
                item.style.color = .fixed(hex: hex)
            }
        }
        ColorPicker(texts[.otherColor], selection: Binding(
            get: { Color(nsColor: fixedHex.flatMap { NSColor(hex: $0) } ?? NSColor(tint)) },
            set: { item.style.color = .fixed(hex: NSColor($0).hexString) }), supportsOpacity: false)
            .labelsHidden()
            // Sem o conta-gotas, o retângulo parece uma chave ligada.
            .overlay { Image(systemName: "eyedropper").font(.system(size: 10, weight: .bold)).foregroundStyle(.white).shadow(radius: 1).allowsHitTesting(false) }
            .padding(.leading, 6)
            .help(texts[.otherColor])
    }

    private func swatch(_ name: String, selected: Bool, fill: AnyShapeStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(fill).frame(width: 20, height: 20)
                .overlay { Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 1) }
                .padding(3)
                .overlay { Circle().strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2) }
                .frame(width: 28, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// O nome vai em cima do controle: em algumas línguas ele não cabe na coluna dos outros.
    private func limit(_ title: String, _ value: Double, _ change: @escaping (Double) -> Void) -> some View {
        row("") {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((value * 100).rounded()))%").monospacedDigit().foregroundStyle(.secondary)
                }
                Slider(value: Binding(get: { value }, set: { change(($0 * 20).rounded() / 20) }), in: 0.05...1).accessibilityLabel(title)
            }
            .frame(maxWidth: 300)
        }
    }

    // MARK: Peças

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 8) {
            Text(title).foregroundStyle(.secondary).frame(width: 96, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
    }

    private func segmented<Value: Hashable, Content: View>(_ title: String, selection: Binding<Value>,
                                                          @ViewBuilder content: () -> Content) -> some View {
        Picker(title, selection: selection, content: content).pickerStyle(.segmented).labelsHidden().fixedSize()
    }
}
