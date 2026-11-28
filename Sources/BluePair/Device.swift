import Foundation

enum DeviceKind: String {
    case keyboard, mouse, combo, input

    var label: String {
        switch self {
        case .keyboard: return L10n.Kind.keyboard
        case .mouse: return L10n.Kind.mouse
        case .combo: return L10n.Kind.combo
        case .input: return L10n.Kind.input
        }
    }

    var icon: String {
        switch self {
        case .keyboard, .combo: return "keyboard"
        case .mouse: return "computermouse"
        case .input: return "dot.radiowaves.left.and.right"
        }
    }

    /// Classic Bluetooth: major class Peripheral (0x05); minor bits 5-4 = 01 keyboard, 10 pointing, 11 combo.
    static func fromClassOfDevice(major: UInt32, minor: UInt32) -> DeviceKind? {
        guard major == 0x05 else { return nil }
        switch minor & 0x30 {
        case 0x10: return .keyboard
        case 0x20: return .mouse
        case 0x30: return .combo
        default: return .input
        }
    }

    /// BLE advertising rarely carries the GAP appearance through CoreBluetooth, so guess from the name.
    static func guess(fromName name: String?) -> DeviceKind {
        guard let n = name?.lowercased() else { return .input }
        if ["keyboard", "teclado", "keys", " kb", "k380", "k780", "mx keys"].contains(where: n.contains) { return .keyboard }
        if ["mouse", "trackball", "mx master", "mx anywhere", "m720", "m590"].contains(where: n.contains) { return .mouse }
        return .input
    }
}

enum Transport { case ble, classic, test }

struct Device: Identifiable, Equatable {
    /// Peripheral UUID for BLE, address string for classic.
    let id: String
    let transport: Transport
    var name: String?
    var kind: DeviceKind
    /// dBm; 127 means unknown (classic inquiry sometimes reports that).
    var rssi: Int
    var lastSeen: Date = Date()

    var displayName: String {
        if let name { return name }
        switch kind {
        case .keyboard: return L10n.Device.unnamedKeyboard
        case .mouse: return L10n.Device.unnamedMouse
        case .combo: return L10n.Device.unnamedCombo
        case .input: return L10n.Device.unnamedInput
        }
    }
    var rssiKnown: Bool { rssi != 127 && rssi != 0 }
}
