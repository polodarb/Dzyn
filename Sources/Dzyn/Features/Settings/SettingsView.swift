import DzynCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @ObservedObject var history: History
    @State private var isConfirmingClear = false

    var body: some View {
        Form {
            dictation
            historySection
            permissions
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete all saved dictations?", isPresented: $isConfirmingClear) {
            Button("Delete All", role: .destructive) { history.clear() }
        } message: {
            Text("This cannot be undone.")
        }
    }

    private var dictation: some View {
        Section {
            Picker("Language", selection: $model.language) {
                ForEach(LanguageChoice.menuOrder, id: \.self) { Text($0.title).tag($0) }
            }
            Picker("Dictation key", selection: $model.key) {
                ForEach(DictationKey.allCases, id: \.self) { Text($0.title).tag($0) }
            }
        } header: {
            Text("Dictation")
        } footer: {
            Text(model.key.usage).foregroundStyle(.secondary)
        }
    }

    private var historySection: some View {
        Section("App and History") {
            Toggle("Launch at login", isOn: Binding(get: { model.launchesAtLogin }, set: model.setLaunchesAtLogin))
            Toggle("Save history", isOn: $model.keepsHistory)
            Picker("Keep history", selection: $model.retention) {
                ForEach(Retention.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .disabled(!model.keepsHistory)
            LabeledContent("Saved dictations: \(history.entries.count)") {
                Button("Clear History…", role: .destructive) { isConfirmingClear = true }
                    .disabled(history.entries.isEmpty)
            }
            if let failure = history.failure {
                Text(failure).foregroundStyle(.orange)
            }
        }
    }

    private var permissions: some View {
        Section("Permissions") {
            ForEach(Permission.all) { permission in
                LabeledContent {
                    if model.grantedPermissions.contains(permission.id) {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Open System Settings") { permission.openSystemSettings() }
                    }
                } label: {
                    Text(permission.id)
                    Text(permission.purpose)
                }
            }
        }
    }
}
