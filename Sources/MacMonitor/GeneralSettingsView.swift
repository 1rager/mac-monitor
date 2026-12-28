import MonitorCore
import SwiftUI

struct GeneralSettingsView: View {
    @EnvironmentObject private var store: SettingsStore
    @StateObject private var loginItem = LoginItem()
    @State private var confirmingReset = false

    private var texts: Texts { store.texts }

    var body: some View {
        Form {
            Section {
                Toggle(texts[.openAtLogin], isOn: Binding(get: { loginItem.isEnabled }, set: { loginItem.set($0) }))
                switch loginItem.problem {
                case .needsApproval: note(texts[.loginNeedsApproval])
                case .failed(let reason): note(texts.format(.loginFailed, reason))
                case nil: EmptyView()
                }
            }
            Section {
                Picker(texts[.language], selection: $store.settings.general.language) {
                    Text(texts.name(.system)).tag(AppLanguage.system)
                    Divider()
                    ForEach(AppLanguage.translated, id: \.self) { Text(texts.name($0)).tag($0) }
                }
            }
            Section {
                Picker(texts[.updateEvery], selection: $store.settings.general.interval) {
                    ForEach(GeneralSettings.intervals, id: \.self) { Text("\(Int($0)) s").tag($0) }
                }
                Toggle(isOn: $store.settings.general.batterySaver) {
                    Text(texts[.batterySaver])
                    Text(texts[.batterySaverDetail])
                }
                Picker(texts[.networkUnit], selection: $store.settings.general.networkUnit) {
                    ForEach(NetworkUnit.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            Section {
                LabeledContent(texts[.backup]) {
                    Button(texts[.exportSettings]) { SettingsTransfer.export(store) }
                    Button(texts[.importSettings]) { SettingsTransfer.importFile(into: store) }
                }
                Button(texts[.restoreDefaults], role: .destructive) { confirmingReset = true }
            }
        }
        .formStyle(.grouped)
        .onAppear { loginItem.refresh() }
        .confirmationDialog(texts[.restoreQuestion], isPresented: $confirmingReset) {
            Button(texts[.restore], role: .destructive) { restoreDefaults() }
            Button(texts[.cancel], role: .cancel) {}
        } message: {
            Text(texts[.restoreDetail])
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary)
    }

    /// O idioma fica: trocá-lo junto deixaria a janela em outra língua sem a pessoa pedir.
    private func restoreDefaults() {
        var settings = AppSettings.standard
        settings.general.language = store.settings.general.language
        store.settings = settings
    }
}
