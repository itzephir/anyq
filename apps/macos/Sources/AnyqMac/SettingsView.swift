import AppKit
import Combine
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: PanelStore
    let close: () -> Void
    @State private var automatic = true
    @State private var path = ""
    @State private var theme = "system"
    @State private var language = "en"
    @State private var saving = false
    private let timer = Timer.publish(every: 4, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section(store.text("database")) {
                    Toggle(store.text("automatic"), isOn: $automatic).toggleStyle(.checkbox).accessibilityIdentifier("automatic-source")
                    HStack {
                        TextField(store.text("path"), text: $path).font(PanelStyle.mono)
                            .disabled(automatic).accessibilityIdentifier("database-path")
                        Button(store.text("choose"), action: choose).disabled(automatic)
                            .accessibilityIdentifier("choose-database")
                    }
                    LabeledContent(store.text("effective")) {
                        Text(store.text("source_" + (store.state?.source ?? "default"))).foregroundStyle(.secondary)
                    }
                    Text(store.state?.path ?? "").font(PanelStyle.mono).foregroundStyle(.secondary)
                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
                Section(store.text("appearance")) {
                    Picker(store.text("theme"), selection: $theme) {
                        ForEach(["system", "light", "dark"], id: \.self) { Text(store.text($0)).tag($0) }
                    }.accessibilityIdentifier("theme-choice")
                    Picker(store.text("language"), selection: $language) {
                        Text(store.text("language_en")).tag("en")
                        Text(store.text("language_ru")).tag("ru")
                    }.accessibilityIdentifier("language-choice")
                }
                Section {
                    Toggle(store.text("login"), isOn: Binding(get: { store.autolaunch ?? false }, set: store.setAutolaunch))
                        .disabled(store.autolaunchPending || store.autolaunch == nil)
                        .accessibilityIdentifier("launch-at-login")
                    Text(store.text("login_hint")).font(.caption).foregroundStyle(.secondary)
                    if let error = store.autolaunchError {
                        Text(store.text("login_error") + ": " + error).font(.caption).foregroundStyle(.red)
                        HStack {
                            Button(store.text("retry")) { store.readAutolaunch() }
                            Button(store.text("remove_login")) { store.setAutolaunch(false) }
                                .disabled(store.autolaunchPending).accessibilityIdentifier("remove-login-registration")
                        }
                    }
                }
                if let error = store.actionError {
                    Text(store.text("save_error") + ": " + error).font(.caption).foregroundStyle(.red)
                }
            }.formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button(store.text("cancel"), action: close).keyboardShortcut(.cancelAction)
                Button(store.text("save")) {
                    saving = true
                    store.save(PanelPreferences(databaseOverride: automatic ? nil : path, theme: theme, language: language)) { saved in
                        saving = false
                        if saved { close() }
                    }
                }.keyboardShortcut(.defaultAction).disabled(saving || (!automatic && path.isEmpty))
                    .accessibilityIdentifier("save-preferences")
            }.padding(16)
        }.font(PanelStyle.body).tint(PanelStyle.accent)
            .onAppear {
                automatic = store.preferences.databaseOverride == nil
                path = store.preferences.databaseOverride ?? ""
                theme = store.preferences.theme
                language = store.preferences.language
                store.actionError = nil
                store.readAutolaunch()
            }
            .onReceive(timer) { _ in store.readAutolaunch() }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = store.text("choose")
        if panel.runModal() == .OK, let url = panel.url { path = url.path }
    }
}
