import SwiftUI

@main
struct BluePairApp: App {
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContent(model: model)
        } label: {
            Image(systemName: model.scanning ? "dot.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash")
        }
        .menuBarExtraStyle(.menu)
    }
}

struct MenuContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Text(model.statusText)
        Toggle(L10n.Menu.scan, isOn: $model.scanning)

        Divider()

        if model.recent.isEmpty {
            Text(L10n.Menu.noneSeen)
        } else {
            Section(L10n.Menu.seenNow) {
                ForEach(model.recent) { d in
                    Button {
                        model.offer(d)
                    } label: {
                        Label(d.rssiKnown ? L10n.Menu.deviceRow(d.displayName, rssi: d.rssi) : d.displayName, systemImage: d.kind.icon)
                    }
                }
            }
        }

        Divider()

        Picker(L10n.Menu.range, selection: $model.range) {
            ForEach(RangeSetting.allCases) { Text($0.label).tag($0) }
        }
        Picker(L10n.Menu.popupPosition, selection: $model.corner) {
            ForEach(PopupCorner.allCases) { Text($0.label).tag($0) }
        }
        if model.oneClickEnabled {
            Label(L10n.Menu.oneClickActive, systemImage: "checkmark.circle")
        } else {
            Button(L10n.Menu.enableOneClick) { model.enableOneClick() }
        }
        Toggle(L10n.Menu.includeClassic, isOn: $model.classicEnabled)
        Toggle(L10n.Menu.launchAtLogin, isOn: $model.launchAtLogin)
        Button(L10n.Menu.showTest) { model.showTest() }
        Button(L10n.Menu.clearIgnored) { model.clearIgnored() }

        Divider()

        Button(L10n.Menu.quit) { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
