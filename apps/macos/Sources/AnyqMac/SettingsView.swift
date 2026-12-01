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
            PanelScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 10) {
                        BrandMark(size: 26)
                        Text(store.text("settings")).font(PanelStyle.sans(22, medium: true))
                    }.padding(.bottom, 4)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(store.text("database")).font(PanelStyle.heading)
                        Toggle(store.text("automatic"), isOn: $automatic).toggleStyle(.checkbox)
                            .accessibilityIdentifier("automatic-source")
                        HStack(spacing: 8) {
                            TextField(store.text("path"), text: $path)
                                .modifier(PanelFieldStyle(font: PanelStyle.metadata))
                                .disabled(automatic).accessibilityIdentifier("database-path")
                            Button(store.text("choose"), action: choose).disabled(automatic)
                                .buttonStyle(PanelButtonStyle()).accessibilityIdentifier("choose-database")
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(store.text("effective") + " · " + store.text("source_" + (store.state?.source ?? "default")))
                                .font(PanelStyle.small)
                            Text(store.state?.path ?? "").font(PanelStyle.metadata)
                                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        }.foregroundStyle(PanelStyle.muted).padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(PanelStyle.sidebar, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(PanelStyle.line))
                    }
                    PanelStyle.divider
                    VStack(alignment: .leading, spacing: 12) {
                        Text(store.text("appearance")).font(PanelStyle.heading)
                        HStack(spacing: 16) {
                            choice("theme", selection: $theme, options: ["system", "light", "dark"])
                                .accessibilityIdentifier("theme-choice")
                            choice("language", selection: $language, options: ["en", "ru"])
                                .accessibilityIdentifier("language-choice")
                        }
                    }
                    PanelStyle.divider
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(store.text("login"), isOn: Binding(get: { store.autolaunch ?? false }, set: store.setAutolaunch))
                            .toggleStyle(.checkbox).disabled(store.autolaunchPending || store.autolaunch == nil)
                            .accessibilityIdentifier("launch-at-login")
                        Text(store.text("login_hint")).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
                        if let error = store.autolaunchError {
                            Text(store.text("login_error") + ": " + error).font(PanelStyle.small).foregroundStyle(PanelStyle.warning)
                            HStack {
                                Button(store.text("retry")) { store.readAutolaunch() }.buttonStyle(PanelButtonStyle())
                                Button(store.text("remove_login")) { store.setAutolaunch(false) }
                                    .buttonStyle(PanelButtonStyle()).disabled(store.autolaunchPending)
                                    .accessibilityIdentifier("remove-login-registration")
                            }
                        }
                    }
                    if let error = store.actionError {
                        Text(store.text("save_error") + ": " + error).font(PanelStyle.small).foregroundStyle(PanelStyle.warning)
                    }
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                    .font(PanelStyle.body).foregroundStyle(PanelStyle.text).tint(PanelStyle.accent)
            }
            PanelStyle.divider
            HStack(spacing: 8) {
                Spacer()
                Button(store.text("cancel"), action: close).keyboardShortcut(.cancelAction).buttonStyle(PanelButtonStyle())
                Button(store.text("save")) {
                    saving = true
                    store.save(PanelPreferences(databaseOverride: automatic ? nil : path, theme: theme, language: language)) { saved in
                        saving = false
                        if saved { close() }
                    }
                }.keyboardShortcut(.defaultAction).buttonStyle(PanelButtonStyle(primary: true))
                    .disabled(saving || (!automatic && path.isEmpty)).accessibilityIdentifier("save-preferences")
            }.padding(.horizontal, 24).padding(.vertical, 16).background(PanelStyle.background)
        }.background(PanelStyle.background).tint(PanelStyle.accent)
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

    private func choice(_ key: String, selection: Binding<String>, options: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(store.text(key)).font(PanelStyle.small).foregroundStyle(PanelStyle.muted)
            Menu {
                ForEach(options, id: \.self) { value in
                    Button { selection.wrappedValue = value } label: {
                        if selection.wrappedValue == value {
                            Label(store.text(key == "language" ? "language_" + value : value), systemImage: "checkmark")
                        } else { Text(store.text(key == "language" ? "language_" + value : value)) }
                    }
                }
            } label: {
                HStack {
                    Text(store.text(key == "language" ? "language_" + selection.wrappedValue : selection.wrappedValue))
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 10))
                }.frame(maxWidth: .infinity)
            }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).frame(height: 36)
                .background(PanelStyle.panel, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(PanelStyle.line))
                .foregroundStyle(PanelStyle.text).tint(PanelStyle.text)
        }.frame(maxWidth: .infinity, alignment: .leading)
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
