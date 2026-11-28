import AppKit
import SwiftUI

enum PopupCorner: String, CaseIterable, Identifiable {
    case bottomRight, topRight
    var id: String { rawValue }
    var label: String { self == .bottomRight ? L10n.Corner.bottomRight : L10n.Corner.topRight }
}

@MainActor
final class PopupState: ObservableObject {
    enum Phase: Equatable { case found, pairing, passkey(String), success, failure(String) }
    @Published var device: Device
    @Published var phase: Phase = .found
    init(device: Device) { self.device = device }
}

struct PopupActions {
    var connect: () -> Void
    var ignore: () -> Void
    var never: () -> Void
    var close: () -> Void
}

// MARK: - View

struct PopupView: View {
    static let size = NSSize(width: 360, height: 120)
    @ObservedObject var state: PopupState
    let actions: PopupActions

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.15))
                    Image(systemName: state.device.kind.icon)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(state.device.displayName)
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    if let detail { Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                }
                Spacer(minLength: 0)
                Button(action: actions.close) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L10n.Popup.close)
            }

            bottom
        }
        .padding(16)
        .frame(width: PopupView.size.width, height: PopupView.size.height, alignment: .top)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.12)))
    }

    private var title: String {
        switch state.phase {
        case .found:
            switch state.device.kind {
            case .keyboard: return L10n.Popup.foundKeyboard
            case .mouse: return L10n.Popup.foundMouse
            case .combo: return L10n.Popup.foundCombo
            case .input: return L10n.Popup.foundInput
            }
        case .pairing, .passkey: return L10n.Popup.connecting
        case .success: return L10n.Popup.connected
        case .failure: return L10n.Popup.couldNotConnect
        }
    }

    private var detail: String? {
        switch state.phase {
        case .found: return state.device.rssiKnown ? L10n.Popup.signal(state.device.rssi) : L10n.Popup.bluetooth
        case .failure(let msg): return msg
        case .success: return L10n.Popup.readyToUse
        default: return nil
        }
    }

    @ViewBuilder private var bottom: some View {
        switch state.phase {
        case .found:
            HStack {
                Menu(L10n.Popup.ignore) {
                    Button(L10n.Popup.ignore10Min, action: actions.ignore)
                    Button(L10n.Popup.neverShow, action: actions.never)
                } primaryAction: { actions.ignore() }
                .menuStyle(.borderlessButton)
                .fixedSize()
                Spacer()
                Button(L10n.Popup.connect, action: actions.connect)
                    .buttonStyle(PrimaryButtonStyle())
            }
        case .pairing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(L10n.Popup.pairingHint).font(.callout).foregroundStyle(.secondary)
            }
        case .passkey(let code):
            HStack {
                Text(L10n.Popup.typePasskey).font(.callout)
                Spacer()
                Text(code).font(.system(.title2, design: .monospaced).weight(.semibold))
            }
        case .success:
            Label(L10n.Popup.paired, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green).font(.callout)
        case .failure:
            HStack {
                Button(L10n.Popup.openBluetoothSettings) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
                        NSWorkspace.shared.open(url)
                    }
                    actions.close()
                }
                Spacer()
                Button(L10n.Popup.tryAgain, action: actions.connect).buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

/// Always-blue button: the panel is non-activating, so system prominent buttons render gray.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 5)
            .background(Color.blue.opacity(configuration.isPressed ? 0.75 : 1),
                        in: RoundedRectangle(cornerRadius: 7))
    }
}

// MARK: - Panel

private final class PopupPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private final class FirstMouseHostingView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Floating, non-activating panel in a screen corner — like the Windows Swift Pair toast.
@MainActor
final class PopupController {
    private var panel: NSPanel?
    private(set) var state: PopupState?
    private let margin: CGFloat = 16

    var isShowing: Bool { panel != nil }

    func show(device: Device, corner: PopupCorner, actions: PopupActions) {
        dismiss(animated: false)
        let st = PopupState(device: device)
        state = st

        let host = FirstMouseHostingView(rootView: PopupView(state: st, actions: actions))
        let size = PopupView.size
        host.frame = NSRect(origin: .zero, size: size)

        let p = PopupPanel(contentRect: host.frame,
                           styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        p.contentView = host
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .floating
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        p.isMovableByWindowBackground = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        let screen = NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        let x = vf.maxX - size.width - margin
        let y = corner == .bottomRight ? vf.minY + margin : vf.maxY - size.height - margin
        let final = NSRect(x: x, y: y, width: size.width, height: size.height)

        p.setFrame(final.offsetBy(dx: 40, dy: 0), display: false)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            p.animator().setFrame(final, display: true)
            p.animator().alphaValue = 1
        }
        panel = p
        NSSound(named: "Glass")?.play()
    }

    func dismiss(animated: Bool = true) {
        guard let p = panel else { return }
        panel = nil
        state = nil
        guard animated else { return p.orderOut(nil) }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            p.animator().alphaValue = 0
            p.animator().setFrame(p.frame.offsetBy(dx: 40, dy: 0), display: true)
        }, completionHandler: { p.orderOut(nil) })
    }
}
