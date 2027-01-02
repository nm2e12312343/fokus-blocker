import Blocker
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
                choice("Red border when idle", $model.idleWarning, FocusModel.idleChoices) {
                    $0 == 0 ? "Off" : "\(Int($0) / 60) minutes"
                }
                if model.idleWarning > 0 {
                    choice("Border on", $model.borderPlace, BorderPlace.allCases) {
                        switch $0 {
                        case .all: "All screens"
                        case .pointer: "Screen with pointer"
                        case .main: "Main screen"
                        }
                    }
                }
                choice("Hold to end", $model.holdSeconds, FocusModel.holdChoices, isLast: true) { "\($0) seconds" }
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

    /// A row with a pop-up menu.
    private func choice<Value: Hashable>(_ title: String, _ selection: Binding<Value>, _ values: [Value], isLast: Bool = false,
                                         name: @escaping (Value) -> String) -> some View {
        Row(isLast: isLast) {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                Picker(title, selection: selection) { ForEach(values, id: \.self) { Text(name($0)).tag($0) } }
                    .pickerStyle(.inline).labelsHidden()
            } label: {
                HStack(spacing: 5) {
                    Text(name(selection.wrappedValue))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.secondary).contentShape(Rectangle())
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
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
