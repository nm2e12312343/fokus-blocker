import ServiceManagement
import SwiftUI

/// Settings page. Not reachable while a session is running.
struct SettingsView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        VStack(spacing: 14) {
            PageHeader(title: "Settings") { model.page = .setup }
            RowGroup {
                toggle("Open apps in breaks and pauses", $model.openBreaks)
                toggle("Sound at the end of a phase", $model.sounds)
                toggle("Open Fokus at login", loginItem)
                Row(isLast: true) {
                    Text("Hold to end").frame(maxWidth: .infinity, alignment: .leading)
                    Menu {
                        Picker("Hold to end", selection: $model.holdSeconds) {
                            ForEach(FocusModel.holdChoices, id: \.self) { Text("\($0) seconds").tag($0) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                    } label: {
                        HStack(spacing: 5) {
                            Text("\(model.holdSeconds) seconds")
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .medium))
                        }
                        .foregroundStyle(.secondary).contentShape(Rectangle())
                    }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                }
            }
            RowGroup {
                Row(isLast: true) {
                    Button { NSApp.terminate(nil) } label: {
                        Text("Quit Fokus").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func toggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Row {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
            Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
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
