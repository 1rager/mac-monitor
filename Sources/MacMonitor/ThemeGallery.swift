import MonitorCore
import SwiftUI

/// Miniaturas dos temas; clicar aplica na hora.
struct ThemeGallery: View {
    @Binding var selection: BlockTheme
    let texts: Texts

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76, maximum: 140), spacing: 10)], spacing: 10) {
            ForEach(BlockTheme.allCases, id: \.self) { theme in
                Button { selection = theme } label: { ThemeCard(theme: theme, name: texts.title(theme), isSelected: selection == theme) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(texts.title(theme))
                    .accessibilityAddTraits(selection == theme ? .isSelected : [])
            }
        }
    }
}

private struct ThemeCard: View {
    let theme: BlockTheme
    let name: String
    let isSelected: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 6) {
            Text(verbatim: "42%")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(Color(nsColor: theme.foreground))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    // Um traço na cor dos gráficos do tema.
                    Capsule().fill(Color(nsColor: theme.accent(for: .cpu))).frame(width: 28, height: 3).padding(.bottom, 7)
                }
                .frame(height: 48)
            .background { theme.gradient }
            .overlay { BlockRim() }
            .clipShape(BlockShape())
            .environment(\.colorScheme, theme.colorScheme ?? scheme)
            .padding(3)
            .overlay { RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2.5) }
            Text(name).font(.caption).fontWeight(isSelected ? .semibold : .regular).lineLimit(1)
        }
        .contentShape(.rect)
    }
}
