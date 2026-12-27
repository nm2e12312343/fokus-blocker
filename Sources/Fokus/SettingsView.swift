import ServiceManagement
import SwiftUI

/// Settings page. Not reachable while a session is running.
struct SettingsView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 4) {
                HeaderButton(symbol: "chevron.left", label: "Back") { model.page = .setup }
                Text("Settings").font(.title2.weight(.bold))
            }
            Card {
                Picker("Hold to end a session", selection: $model.holdSeconds) {
                    ForEach(FocusModel.holdChoices, id: \.self) { Text("\($0) s").tag($0) }
                }
                Text("Longer makes it harder to give in.").font(.caption).foregroundStyle(.secondary)
            }
            Card {
                row("Allow everything during breaks", $model.openBreaks)
                row("Play sounds", $model.sounds)
                row("Open at login", loginItem)
            }
            Button("Quit Fokus") { NSApp.terminate(nil) }.controlSize(.small)
        }
    }

    private func row(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(title).frame(maxWidth: .infinity, alignment: .leading) }
            .toggleStyle(.switch).controlSize(.small)
    }

    /// Reads and changes the login item directly, so it always matches System Settings.
    private var loginItem: Binding<Bool> {
        Binding(get: { SMAppService.mainApp.status == .enabled }, set: { on in
            do {
                if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSAlert(error: error).runModal()
            }
            model.objectWillChange.send()
        })
    }
}
