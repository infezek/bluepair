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
        Toggle("Procurar dispositivos", isOn: $model.scanning)

        Divider()

        if model.recent.isEmpty {
            Text("Nenhum mouse ou teclado visto ainda")
        } else {
            Section("Vistos agora (clique para conectar)") {
                ForEach(model.recent) { d in
                    Button {
                        model.offer(d)
                    } label: {
                        Label("\(d.displayName)\(d.rssiKnown ? "  ·  \(d.rssi) dBm" : "")", systemImage: d.kind.icon)
                    }
                }
            }
        }

        Divider()

        Picker("Alcance", selection: $model.range) {
            ForEach(RangeSetting.allCases) { Text($0.label).tag($0) }
        }
        Picker("Posição do aviso", selection: $model.corner) {
            ForEach(PopupCorner.allCases) { Text($0.label).tag($0) }
        }
        if model.oneClickEnabled {
            Label("Conexão com 1 clique ativa", systemImage: "checkmark.circle")
        } else {
            Button("Ativar conexão com 1 clique…") { model.enableOneClick() }
        }
        Toggle("Incluir Bluetooth clássico", isOn: $model.classicEnabled)
        Toggle("Abrir ao iniciar sessão", isOn: $model.launchAtLogin)
        Button("Mostrar aviso de teste") { model.showTest() }
        Button("Limpar dispositivos ignorados") { model.clearIgnored() }

        Divider()

        Button("Sair do BluePair") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
