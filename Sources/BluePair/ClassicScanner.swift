import Foundation
import IOBluetooth

/// Periodic Bluetooth Classic inquiry for unpaired keyboards/mice, plus pairing via IOBluetoothDevicePair.
final class ClassicScanner: NSObject, IOBluetoothDeviceInquiryDelegate {
    var onDiscover: ((Device) -> Void)?

    /// Pause between inquiries. Inquiry briefly competes with BT audio, so keep it spaced out.
    var interval: TimeInterval = 15

    private var inquiry: IOBluetoothDeviceInquiry?
    private var running = false
    private var paused = false
    private var pairer: Pairer?

    func start() {
        guard !running else { return }
        running = true
        runInquiry()
    }

    func stop() {
        running = false
        inquiry?.stop()
    }

    private func runInquiry() {
        guard running, !paused else { return }
        let inq = inquiry ?? IOBluetoothDeviceInquiry(delegate: self)!
        inq.inquiryLength = 6
        inq.updateNewDeviceNames = true
        inq.clearFoundDevices()
        inquiry = inq
        inq.start()
    }

    private func report(_ d: IOBluetoothDevice) {
        guard let kind = DeviceKind.fromClassOfDevice(major: d.deviceClassMajor, minor: d.deviceClassMinor),
              !d.isPaired(), let addr = d.addressString else { return }
        onDiscover?(Device(id: addr, transport: .classic, name: d.name, kind: kind, rssi: Int(d.rawRSSI())))
    }

    func deviceInquiryDeviceFound(_ sender: IOBluetoothDeviceInquiry!, device: IOBluetoothDevice!) {
        report(device)
    }

    func deviceInquiryDeviceNameUpdated(_ sender: IOBluetoothDeviceInquiry!, device: IOBluetoothDevice!, devicesRemaining: UInt32) {
        report(device)
    }

    func deviceInquiryComplete(_ sender: IOBluetoothDeviceInquiry!, error: IOReturn, aborted: Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in self?.runInquiry() }
    }

    // MARK: Pairing

    func pair(address: String, onPasskey: @escaping (String) -> Void,
              completion: @escaping (Result<Void, Error>) -> Void) {
        guard pairer == nil else { return completion(.failure(PairError.busy)) }
        guard let dev = IOBluetoothDevice(addressString: address) else { return completion(.failure(PairError.notFound)) }
        paused = true
        inquiry?.stop()
        let p = Pairer(device: dev, onPasskey: onPasskey) { [weak self] result in
            self?.pairer = nil
            self?.paused = false
            self?.runInquiry()
            completion(result)
        }
        pairer = p
        p.start()
    }

    private final class Pairer: NSObject, IOBluetoothDevicePairDelegate {
        let device: IOBluetoothDevice
        let onPasskey: (String) -> Void
        let completion: (Result<Void, Error>) -> Void
        private var pair: IOBluetoothDevicePair?
        private var done = false

        init(device: IOBluetoothDevice, onPasskey: @escaping (String) -> Void,
             completion: @escaping (Result<Void, Error>) -> Void) {
            self.device = device; self.onPasskey = onPasskey; self.completion = completion
        }

        func start() {
            let p = IOBluetoothDevicePair(device: device)!
            p.delegate = self
            pair = p
            let r = p.start()
            if r != kIOReturnSuccess { finish(.failure(PairError.failed(r))) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
                self?.pair?.stop()
                self?.finish(.failure(PairError.timeout))
            }
        }

        private func finish(_ r: Result<Void, Error>) {
            guard !done else { return }
            done = true
            completion(r)
        }

        func devicePairingUserConfirmationRequest(_ sender: Any!, numericValue: BluetoothNumericValue) {
            (sender as? IOBluetoothDevicePair)?.replyUserConfirmation(true)
        }

        func devicePairingUserPasskeyNotification(_ sender: Any!, passkey: BluetoothPasskey) {
            onPasskey(String(format: "%06u", passkey))
        }

        func devicePairingPINCodeRequest(_ sender: Any!) {
            // Legacy pairing. Mice accept 0000; keyboards need the user to type it too.
            onPasskey("0000")
            var pin = BluetoothPINCode()
            withUnsafeMutableBytes(of: &pin.data) { buf in
                for (i, b) in "0000".utf8.enumerated() { buf[i] = b }
            }
            (sender as? IOBluetoothDevicePair)?.replyPINCode(4, pinCode: &pin)
        }

        func devicePairingFinished(_ sender: Any!, error: IOReturn) {
            guard error == kIOReturnSuccess else { return finish(.failure(PairError.failed(error))) }
            device.openConnection()
            finish(.success(()))
        }
    }
}
