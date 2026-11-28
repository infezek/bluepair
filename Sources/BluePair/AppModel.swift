import Foundation
import ServiceManagement
import SwiftUI

enum RangeSetting: Int, CaseIterable, Identifiable {
    case near = -60, normal = -70, far = -85
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .near: return L10n.Range.near
        case .normal: return L10n.Range.normal
        case .far: return L10n.Range.far
        }
    }
}

/// Glue between scanners, filtering rules and the popup.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    private let defaults = UserDefaults.standard

    @Published var scanning: Bool { didSet { defaults.set(scanning, forKey: "scanning"); applyScanning() } }
    @Published var classicEnabled: Bool { didSet { defaults.set(classicEnabled, forKey: "classic"); applyScanning() } }
    @Published var range: RangeSetting { didSet { defaults.set(range.rawValue, forKey: "range") } }
    @Published var corner: PopupCorner { didSet { defaults.set(corner.rawValue, forKey: "corner") } }
    @Published var launchAtLogin: Bool { didSet { setLaunchAtLogin(launchAtLogin) } }
    @Published private(set) var recent: [Device] = []
    @Published private(set) var bluetoothState: BluetoothState = .starting
    /// Accessibility granted → we can auto-press the macOS pairing alert.
    @Published private(set) var oneClickEnabled = AlertAccepter.isTrusted

    private let ble = BLEScanner()
    private let classic = ClassicScanner()
    private let popup = PopupController()
    private let accepter = AlertAccepter()

    private var current: Device?
    private var queue: [Device] = []
    private var snoozedUntil: [String: Date] = [:]
    private var never: Set<String> { didSet { defaults.set(Array(never), forKey: "never") } }
    private var autoDismiss: DispatchWorkItem?
    private var staleTimer: Timer?

    private init() {
        defaults.register(defaults: ["scanning": true, "classic": true,
                                     "range": RangeSetting.normal.rawValue, "corner": PopupCorner.bottomRight.rawValue])
        scanning = defaults.bool(forKey: "scanning")
        classicEnabled = defaults.bool(forKey: "classic")
        range = RangeSetting(rawValue: defaults.integer(forKey: "range")) ?? .normal
        corner = PopupCorner(rawValue: defaults.string(forKey: "corner") ?? "") ?? .bottomRight
        never = Set(defaults.stringArray(forKey: "never") ?? [])
        launchAtLogin = SMAppService.mainApp.status == .enabled

        ble.onDiscover = { [weak self] d in MainActor.assumeIsolated { self?.handle(d) } }
        ble.onStateChange = { [weak self] s in MainActor.assumeIsolated { self?.bluetoothState = s } }
        classic.onDiscover = { [weak self] d in MainActor.assumeIsolated { self?.handle(d) } }

        // Close the popup if the device stops advertising (e.g. pairing mode timed out).
        staleTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dropStale()
                if self?.oneClickEnabled != AlertAccepter.isTrusted { self?.oneClickEnabled = AlertAccepter.isTrusted }
            }
        }
        applyScanning()

        NSLog("BluePair: model init, args=\(CommandLine.arguments)")
        if CommandLine.arguments.contains("--demo") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showTest() }
        }
    }

    var statusText: String {
        switch bluetoothState {
        case .on: return scanning ? L10n.Status.searching : L10n.Status.paused
        case .starting: return L10n.Status.starting
        case .off: return L10n.Status.poweredOff
        case .unauthorized: return L10n.Status.unauthorized
        case .unsupported: return L10n.Status.unsupported
        }
    }

    // MARK: Scanning

    private func applyScanning() {
        if scanning { ble.start() } else { ble.stop() }
        if scanning && classicEnabled { classic.start() } else { classic.stop() }
    }

    private func handle(_ d: Device) {
        // Recent list (unfiltered by range) for the menu.
        if let i = recent.firstIndex(where: { $0.id == d.id }) {
            var merged = d
            if merged.name == nil { merged.name = recent[i].name; merged.kind = recent[i].kind }
            recent[i] = merged
        } else {
            recent.insert(d, at: 0)
            if recent.count > 10 { recent.removeLast() }
        }

        // Keep the visible popup fresh (name may arrive in a later scan response).
        if let cur = current, cur.id == d.id, let st = popup.state {
            var upd = d
            if upd.name == nil { upd.name = cur.name; upd.kind = cur.kind }
            current = upd
            if st.phase == .found { st.device = upd }
            return
        }
        if let i = queue.firstIndex(where: { $0.id == d.id }) { queue[i] = d; return }

        guard shouldOffer(d) else { return }
        if current == nil { present(d) } else { queue.append(d) }
    }

    private func shouldOffer(_ d: Device) -> Bool {
        if never.contains(d.id) { return false }
        if let until = snoozedUntil[d.id], until > Date() { return false }
        if d.rssiKnown && d.rssi < range.rawValue { return false }
        if d.transport == .ble && ble.isSystemConnected(d.id) { return false }
        return true
    }

    private func dropStale() {
        let cutoff = Date().addingTimeInterval(-30)
        queue.removeAll { $0.lastSeen < cutoff }
        if let cur = current, cur.transport != .test, cur.lastSeen < cutoff, popup.state?.phase == .found {
            closeCurrent(snooze: 0)
        }
    }

    // MARK: Popup flow

    private func present(_ d: Device) {
        current = d
        popup.show(device: d, corner: corner, actions: PopupActions(
            connect: { [weak self] in self?.connect() },
            ignore: { [weak self] in self?.closeCurrent(snooze: 600) },
            never: { [weak self] in self?.neverShowCurrent() },
            close: { [weak self] in self?.closeCurrent(snooze: 600) }
        ))
        scheduleAutoDismiss(after: 25, snooze: 120)
    }

    private func scheduleAutoDismiss(after seconds: TimeInterval, snooze: TimeInterval) {
        autoDismiss?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.closeCurrent(snooze: snooze) }
        autoDismiss = w
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }

    private func closeCurrent(snooze: TimeInterval) {
        autoDismiss?.cancel()
        if let cur = current, snooze > 0 { snoozedUntil[cur.id] = Date().addingTimeInterval(snooze) }
        current = nil
        popup.dismiss()
        // Show the next one after the dismiss animation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.presentNext() }
    }

    private func presentNext() {
        guard current == nil else { return }
        while !queue.isEmpty {
            let next = queue.removeFirst()
            if shouldOffer(next) { return present(next) }
        }
    }

    private func neverShowCurrent() {
        if let cur = current { never.insert(cur.id) }
        closeCurrent(snooze: 0)
    }

    private func connect() {
        guard let d = current, let st = popup.state else { return }
        autoDismiss?.cancel()
        st.phase = .pairing
        Log.write("connect: \(d.displayName) [\(d.transport)] id=\(d.id)")
        if d.transport != .test {
            if !AlertAccepter.isTrusted { AlertAccepter.requestPermission() }
            accepter.arm(deviceName: d.name)
        }

        let done: (Result<Void, Error>) -> Void = { [weak self] result in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.accepter.disarm()
                Log.write("connect result: \(d.displayName) -> \(result)")
                guard self.current?.id == d.id, let st = self.popup.state else { return }
                switch result {
                case .success:
                    st.phase = .success
                    self.recent.removeAll { $0.id == d.id }
                    self.scheduleAutoDismiss(after: 3, snooze: 600)
                case .failure(let e):
                    st.phase = .failure(e.localizedDescription)
                    self.scheduleAutoDismiss(after: 30, snooze: 120)
                }
            }
        }

        switch d.transport {
        case .ble:
            ble.pair(id: d.id, onPasskey: { code in
                MainActor.assumeIsolated { st.phase = .passkey(code) }
            }, completion: done)
        case .classic:
            classic.pair(address: d.id, onPasskey: { code in
                MainActor.assumeIsolated { st.phase = .passkey(code) }
            }, completion: done)
        case .test:
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { done(.success(())) }
        }
    }

    // MARK: Menu actions

    /// Re-offer a device from the "recent" list, bypassing snooze.
    func offer(_ d: Device) {
        snoozedUntil[d.id] = nil
        never.remove(d.id)
        if current?.id == d.id { return }
        if current == nil { present(d) } else { queue.insert(d, at: 0) }
    }

    func showTest() {
        NSLog("BluePair: showTest")
        offer(Device(id: "test-\(UUID().uuidString)", transport: .test, name: L10n.Device.testMouse,
                     kind: .mouse, rssi: -45))
    }

    func enableOneClick() {
        AlertAccepter.requestPermission()
    }

    func clearIgnored() {
        snoozedUntil.removeAll()
        never.removeAll()
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("BluePair: launch at login failed: \(error)")
        }
    }
}
