import Foundation

/// All user-facing strings. English is the built-in default (`defaultValue`); other languages live in
/// `Resources/<lang>.lproj/Localizable.strings`, keyed by the stable identifiers below.
/// macOS picks the language from System Settings → General → Language & Region; any language without
/// a translation falls back to English (CFBundleDevelopmentRegion = en).
///
/// Keys must be string literals here: `scripts/check-l10n.sh` reads them from this file and fails CI
/// if a translation is missing or stale.
enum L10n {
    private static func tr(_ s: String, _ args: CVarArg...) -> String {
        String(format: s, locale: .current, arguments: args)
    }

    // MARK: Menu
    enum Menu {
        static var scan: String { String(localized: "menu.scan", defaultValue: "Search for devices") }
        static var noneSeen: String { String(localized: "menu.noneSeen", defaultValue: "No mouse or keyboard seen yet") }
        static var seenNow: String { String(localized: "menu.seenNow", defaultValue: "Seen now (click to connect)") }
        static var range: String { String(localized: "menu.range", defaultValue: "Range") }
        static var popupPosition: String { String(localized: "menu.popupPosition", defaultValue: "Popup position") }
        static var oneClickActive: String { String(localized: "menu.oneClickActive", defaultValue: "One-click connect is on") }
        static var enableOneClick: String { String(localized: "menu.enableOneClick", defaultValue: "Enable one-click connect…") }
        static var includeClassic: String { String(localized: "menu.includeClassic", defaultValue: "Include classic Bluetooth") }
        static var launchAtLogin: String { String(localized: "menu.launchAtLogin", defaultValue: "Open at login") }
        static var showTest: String { String(localized: "menu.showTest", defaultValue: "Show test popup") }
        static var clearIgnored: String { String(localized: "menu.clearIgnored", defaultValue: "Clear ignored devices") }
        static var quit: String { String(localized: "menu.quit", defaultValue: "Quit BluePair") }
        static func deviceRow(_ name: String, rssi: Int) -> String {
            tr(String(localized: "menu.deviceRow", defaultValue: "%@  ·  %d dBm"), name, rssi)
        }
    }

    // MARK: Status line
    enum Status {
        static var searching: String { String(localized: "status.searching", defaultValue: "Searching for mice and keyboards…") }
        static var paused: String { String(localized: "status.paused", defaultValue: "Search paused") }
        static var starting: String { String(localized: "status.starting", defaultValue: "Bluetooth: starting…") }
        static var poweredOff: String { String(localized: "status.poweredOff", defaultValue: "Bluetooth: turned off") }
        static var unauthorized: String { String(localized: "status.unauthorized", defaultValue: "Bluetooth: no permission") }
        static var unsupported: String { String(localized: "status.unsupported", defaultValue: "Bluetooth: not supported") }
    }

    // MARK: Settings values
    enum Range {
        static var near: String { String(localized: "range.near", defaultValue: "Very close (-60 dBm)") }
        static var normal: String { String(localized: "range.normal", defaultValue: "Normal (-70 dBm)") }
        static var far: String { String(localized: "range.far", defaultValue: "Far (-85 dBm)") }
    }

    enum Corner {
        static var bottomRight: String { String(localized: "corner.bottomRight", defaultValue: "Bottom right corner") }
        static var topRight: String { String(localized: "corner.topRight", defaultValue: "Top right corner") }
    }

    // MARK: Devices
    enum Kind {
        static var keyboard: String { String(localized: "kind.keyboard", defaultValue: "Keyboard") }
        static var mouse: String { String(localized: "kind.mouse", defaultValue: "Mouse") }
        static var combo: String { String(localized: "kind.combo", defaultValue: "Keyboard and mouse") }
        static var input: String { String(localized: "kind.input", defaultValue: "Input device") }
    }

    enum Device {
        static var unnamedKeyboard: String { String(localized: "device.unnamed.keyboard", defaultValue: "Unnamed keyboard") }
        static var unnamedMouse: String { String(localized: "device.unnamed.mouse", defaultValue: "Unnamed mouse") }
        static var unnamedCombo: String { String(localized: "device.unnamed.combo", defaultValue: "Unnamed keyboard and mouse") }
        static var unnamedInput: String { String(localized: "device.unnamed.input", defaultValue: "Unnamed input device") }
        static var testMouse: String { String(localized: "device.testMouse", defaultValue: "Test mouse") }
    }

    // MARK: Popup
    enum Popup {
        static var foundKeyboard: String { String(localized: "popup.found.keyboard", defaultValue: "New keyboard found") }
        static var foundMouse: String { String(localized: "popup.found.mouse", defaultValue: "New mouse found") }
        static var foundCombo: String { String(localized: "popup.found.combo", defaultValue: "New keyboard and mouse found") }
        static var foundInput: String { String(localized: "popup.found.input", defaultValue: "New input device found") }
        static var connecting: String { String(localized: "popup.connecting", defaultValue: "Connecting…") }
        static var connected: String { String(localized: "popup.connected", defaultValue: "Connected") }
        static var couldNotConnect: String { String(localized: "popup.couldNotConnect", defaultValue: "Couldn't connect") }
        static var bluetooth: String { String(localized: "popup.bluetooth", defaultValue: "Bluetooth") }
        static func signal(_ rssi: Int) -> String {
            tr(String(localized: "popup.signal", defaultValue: "Signal %d dBm · Bluetooth"), rssi)
        }
        static var readyToUse: String { String(localized: "popup.readyToUse", defaultValue: "Ready to use.") }
        static var close: String { String(localized: "popup.close", defaultValue: "Close") }
        static var ignore: String { String(localized: "popup.ignore", defaultValue: "Ignore") }
        static var ignore10Min: String { String(localized: "popup.ignore10Min", defaultValue: "Ignore for 10 minutes") }
        static var neverShow: String { String(localized: "popup.neverShow", defaultValue: "Never show for this one") }
        static var connect: String { String(localized: "popup.connect", defaultValue: "Connect") }
        static var pairingHint: String { String(localized: "popup.pairingHint", defaultValue: "Pairing, keep the device close") }
        static var typePasskey: String { String(localized: "popup.typePasskey", defaultValue: "Type on the keyboard and press Enter:") }
        static var paired: String { String(localized: "popup.paired", defaultValue: "Device paired") }
        static var openBluetoothSettings: String { String(localized: "popup.openBluetoothSettings", defaultValue: "Open Bluetooth Settings") }
        static var tryAgain: String { String(localized: "popup.tryAgain", defaultValue: "Try again") }
    }

    // MARK: Errors
    enum Error {
        static var busy: String { String(localized: "error.busy", defaultValue: "A pairing is already in progress.") }
        static var notFound: String { String(localized: "error.notFound", defaultValue: "The device is no longer visible.") }
        static var timeout: String { String(localized: "error.timeout", defaultValue: "Timed out. Put the device in pairing mode again.") }
        static var connectFailed: String { String(localized: "error.connectFailed", defaultValue: "Couldn't connect.") }
        static var disconnected: String { String(localized: "error.disconnected", defaultValue: "The device disconnected while pairing.") }
        static func failed(_ code: Int32) -> String {
            tr(String(localized: "error.failed", defaultValue: "Pairing failed (0x%08x)."), code)
        }
    }
}
