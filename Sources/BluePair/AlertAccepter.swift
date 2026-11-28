import AppKit
import ApplicationServices

/// File log at ~/Library/Logs/BluePair.log (handy for debugging pairing on real devices).
enum Log {
    private static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/BluePair.log")

    static func write(_ msg: String) {
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(msg)\n"
        NSLog("BluePair: %@", msg)
        guard let data = line.data(using: .utf8) else { return }
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(data); try? h.close()
        } else {
            try? data.write(to: url)
        }
    }
}

/// macOS only lets Apple-entitled processes answer BLE pairing requests programmatically
/// ("programmatic pairing disabled" in bluetoothd), so it shows its own "pairing request" alert.
/// Right after the user clicks "Conectar" in our popup, this presses the alert's connect button
/// via the Accessibility API. It is armed only for a short window per pairing job.
final class AlertAccepter {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system "allow Accessibility" prompt if not yet trusted.
    @discardableResult
    static func requestPermission() -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private static let alertOwners = ["com.apple.BluetoothUIServer", "com.apple.UserNotificationCenter"]
    private static let acceptTitles = ["conectar", "connect", "parear", "pair", "emparelhar", "aceitar", "accept", "permitir", "allow"]
    private static let rejectWords = ["não", "nao", "don't", "dont", "cancel", "recusar", "decline", "ignore", "ignorar", "deny", "negar"]

    private var timer: Timer?
    private var deadline = Date()
    private var deviceName: String?
    private var loggedWindows = Set<String>()

    /// Watches for the system pairing alert for `seconds` and presses its accept button once.
    func arm(deviceName: String?, seconds: TimeInterval = 20) {
        guard Self.isTrusted else {
            Log.write("accepter: Accessibility not granted; system alert must be clicked manually")
            return
        }
        disarm()
        self.deviceName = deviceName
        deadline = Date().addingTimeInterval(seconds)
        loggedWindows.removeAll()
        Log.write("accepter: armed for \(deviceName ?? "unnamed device")")
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
    }

    func disarm() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard Date() < deadline else {
            Log.write("accepter: window expired without finding the alert")
            return disarm()
        }
        for bundleID in Self.alertOwners {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) {
                let axApp = AXUIElementCreateApplication(app.processIdentifier)
                for window in Self.children(of: axApp, attribute: kAXWindowsAttribute) {
                    if tryAccept(window: window, owner: bundleID) { return disarm() }
                }
            }
        }
    }

    private func tryAccept(window: AXUIElement, owner: String) -> Bool {
        var texts: [String] = []
        var buttons: [(AXUIElement, String)] = []
        Self.walk(window, depth: 0, texts: &texts, buttons: &buttons)

        let summary = "\(owner) texts=\(texts) buttons=\(buttons.map(\.1))"
        if loggedWindows.insert(summary).inserted { Log.write("accepter: saw window \(summary)") }

        // Must look like a Bluetooth pairing alert.
        let allText = texts.joined(separator: " ").lowercased()
        let mentionsDevice = deviceName.map { allText.contains($0.lowercased()) } ?? false
        guard allText.contains("bluetooth") || mentionsDevice else { return false }

        for (button, title) in buttons {
            let t = title.lowercased()
            guard Self.acceptTitles.contains(where: t.contains),
                  !Self.rejectWords.contains(where: t.contains) else { continue }
            let r = AXUIElementPerformAction(button, kAXPressAction as CFString)
            Log.write("accepter: pressed '\(title)' -> \(r == .success ? "ok" : "AXError \(r.rawValue)")")
            return r == .success
        }
        return false
    }

    // MARK: AX helpers

    private static func children(of el: AXUIElement, attribute: String) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attribute as CFString, &value) == .success else { return [] }
        return (value as? [AXUIElement]) ?? []
    }

    private static func string(_ el: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private static func walk(_ el: AXUIElement, depth: Int, texts: inout [String], buttons: inout [(AXUIElement, String)]) {
        guard depth < 10 else { return }
        let role = string(el, kAXRoleAttribute) ?? ""
        let label = string(el, kAXTitleAttribute).flatMap { $0.isEmpty ? nil : $0 }
            ?? string(el, kAXDescriptionAttribute).flatMap { $0.isEmpty ? nil : $0 }
        if role == kAXButtonRole, let label {
            buttons.append((el, label))
        } else if let v = string(el, kAXValueAttribute), !v.isEmpty {
            texts.append(v)
        } else if let label {
            texts.append(label)
        }
        for child in children(of: el, attribute: kAXChildrenAttribute) {
            walk(child, depth: depth + 1, texts: &texts, buttons: &buttons)
        }
    }
}
