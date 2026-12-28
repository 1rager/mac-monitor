import MonitorCore
import SwiftUI

/// Cartão de um item do layout, com o gráfico ao vivo.
struct MetricCard: View {
    let item: DisplayItem
    let isSelected: Bool
    let isDropTarget: Bool
    @EnvironmentObject private var store: SettingsStore
    @EnvironmentObject private var engine: MonitorEngine

    private var tint: Color { item.metric.group.tint }
    private var history: History { engine.histories[item.metric] ?? History() }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                IconTile(symbol: item.metric.symbol, color: tint, size: 22)
                Text(store.texts.title(item.metric)).font(.callout.weight(.medium)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .padding(.trailing, 18) // lugar do botão de remover
            HStack(spacing: 10) {
                if item.style.chart != .number {
                    ChartView(item: item, history: history, now: engine.now, color: tint)
                        .frame(maxWidth: item.style.chart == .ring ? 36 : .infinity)
                }
                if item.style.showValue || item.style.chart == .number {
                    Text(ItemRenderer.valueText(of: item, history: history, networkUnit: store.settings.general.networkUnit))
                        .font(.system(item.metric == .networkBoth ? .callout : .title3, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .frame(height: 36)
        }
        .padding(12)
        .background(isSelected ? AnyShapeStyle(Color.accentColor.opacity(0.14)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                    in: .rect(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isDropTarget || isSelected ? Color.accentColor : .clear, lineWidth: 2)
        }
        .contentShape(.rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
