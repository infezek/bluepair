import CoreBluetooth
import Foundation

/// Scans BLE advertisements for HID devices (service 0x1812) or Microsoft Swift Pair beacons,
/// and pairs them by connecting + reading characteristics (validated in the spike: macOS then
/// bonds the device as a system HID device).
final class BLEScanner: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    static let hidService = CBUUID(string: "1812")

    var onDiscover: ((Device) -> Void)?
    var onStateChange: ((String) -> Void)?

    private var central: CBCentralManager!
    private var wantScan = false
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var names: [UUID: String] = [:]
    private var lastReport: [UUID: Date] = [:]
    private var job: PairJob?

    private final class PairJob {
        let peripheral: CBPeripheral
        let completion: (Result<Void, Error>) -> Void
        var pendingServices = 0
        var pendingReads = 0
        var timeout: DispatchWorkItem?
        init(_ p: CBPeripheral, _ c: @escaping (Result<Void, Error>) -> Void) { peripheral = p; completion = c }
    }

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func start() {
        wantScan = true
        if central.state == .poweredOn, job == nil { scan() }
    }

    func stop() {
        wantScan = false
        if central.state == .poweredOn { central.stopScan() }
    }

    private func scan() {
        // Duplicates on: lets us track RSSI and pick up the name from a later scan response.
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    // MARK: Central

    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn:
            onStateChange?("ligado")
            if wantScan { scan() }
        case .poweredOff: onStateChange?("Bluetooth desligado")
        case .unauthorized: onStateChange?("sem permissão de Bluetooth")
        case .unsupported: onStateChange?("Bluetooth não suportado")
        default: onStateChange?("iniciando…")
        }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData ad: [String: Any], rssi: NSNumber) {
        if let n = p.name ?? (ad[CBAdvertisementDataLocalNameKey] as? String), !n.isEmpty {
            names[p.identifier] = n
        }
        let services = (ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        let isHID = services.contains(Self.hidService)
        let isSwiftPair = Self.isSwiftPairBeacon(ad[CBAdvertisementDataManufacturerDataKey] as? Data)
        guard isHID || isSwiftPair else { return }
        guard (ad[CBAdvertisementDataIsConnectable] as? Bool) ?? true else { return }

        // Throttle: at most one report per device per second.
        let now = Date()
        if let last = lastReport[p.identifier], now.timeIntervalSince(last) < 1 { return }
        lastReport[p.identifier] = now
        peripherals[p.identifier] = p

        let name = names[p.identifier]
        onDiscover?(Device(id: p.identifier.uuidString, transport: .ble, name: name,
                           kind: DeviceKind.guess(fromName: name), rssi: rssi.intValue))
    }

    /// Microsoft Swift Pair: company id 0x0006, beacon id 0x03, sub-scenario 0x00/0x01/0x02.
    static func isSwiftPairBeacon(_ d: Data?) -> Bool {
        guard let d, d.count >= 4 else { return false }
        let b = [UInt8](d)
        return b[0] == 0x06 && b[1] == 0x00 && b[2] == 0x03 && b[3] <= 0x02
    }

    /// True if the system already has this HID device connected (so no need to offer pairing).
    func isSystemConnected(_ id: String) -> Bool {
        guard central.state == .poweredOn else { return false }
        return central.retrieveConnectedPeripherals(withServices: [Self.hidService])
            .contains { $0.identifier.uuidString == id }
    }

    // MARK: Pairing
    //
    // macOS shows its own "pairing request" alert unless some process acts as the pairing agent.
    // While a pairing job runs we register as CoreBluetooth's (private) CBPairingAgent delegate
    // and auto-accept ONLY the peer the user clicked "Conectar" for. Anything else is rejected,
    // and the delegate is removed as soon as the job ends.

    private lazy var agent: PairingAgent? = {
        guard let obj = central.value(forKey: "sharedPairingAgent") as AnyObject?,
              obj.responds(to: #selector(PairingAgent.pairPeer(_:))),
              obj.responds(to: #selector(PairingAgent.respond(_:type:accept:data:)))
        else { return nil }
        return unsafeBitCast(obj, to: PairingAgent.self)
    }()
    private let agentDelegate = AgentDelegate()

    func pair(id: String, onPasskey: @escaping (String) -> Void,
              completion: @escaping (Result<Void, Error>) -> Void) {
        guard job == nil else { return completion(.failure(PairError.busy)) }
        guard let uuid = UUID(uuidString: id),
              let p = peripherals[uuid] ?? central.retrievePeripherals(withIdentifiers: [uuid]).first
        else { return completion(.failure(PairError.notFound)) }

        central.stopScan()
        let j = PairJob(p, completion)
        job = j
        p.delegate = self

        agentDelegate.onRequest = { [weak self] peer, type, passkey in
            guard let self, let agent = self.agent else { return }
            let isTarget = (peer as? CBPeer)?.identifier == p.identifier
            if isTarget, let pk = passkey?.uint32Value, pk > 0 {
                onPasskey(String(format: "%06u", pk)) // keyboard: user types this code
            }
            agent.respond(peer, type: type, accept: isTarget, data: isTarget ? passkey : nil)
        }
        agentDelegate.onComplete = { [weak self] peer in
            guard (peer as? CBPeer)?.identifier == p.identifier else { return }
            self?.succeedSoon()
        }
        agentDelegate.onFail = { [weak self] peer, error in
            guard (peer as? CBPeer)?.identifier == p.identifier else { return }
            self?.finish(.failure(error ?? PairError.connectFailed))
        }
        agent?.delegate = agentDelegate

        let t = DispatchWorkItem { [weak self] in self?.finish(.failure(PairError.timeout)) }
        j.timeout = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: t)
        central.connect(p)
    }

    private func finish(_ result: Result<Void, Error>) {
        guard let j = job else { return }
        job = nil
        j.timeout?.cancel()
        agent?.delegate = nil
        agentDelegate.onRequest = nil; agentDelegate.onComplete = nil; agentDelegate.onFail = nil
        // The system keeps its own HID link after bonding; our app-level connection can go.
        central.cancelPeripheralConnection(j.peripheral)
        j.completion(result)
        if wantScan { scan() }
    }

    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        guard job?.peripheral == p else { return }
        if let agent { agent.pairPeer(p) } // explicit pairing, answered by our agent delegate
        p.discoverServices(nil)            // fallback: encrypted reads also trigger bonding
    }

    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        guard job?.peripheral == p else { return }
        finish(.failure(error ?? PairError.connectFailed))
    }

    func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        guard job?.peripheral == p else { return }
        finish(.failure(error ?? PairError.disconnected))
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let j = job, j.peripheral == p else { return }
        if error != nil { return checkPairedSoon() }
        let services = p.services ?? []
        if services.isEmpty { return checkPairedSoon() }
        j.pendingServices = services.count
        services.forEach { p.discoverCharacteristics(nil, for: $0) }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        guard let j = job, j.peripheral == p else { return }
        for ch in s.characteristics ?? [] where ch.properties.contains(.read) {
            j.pendingReads += 1
            p.readValue(for: ch)
        }
        j.pendingServices -= 1
        checkDone()
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor ch: CBCharacteristic, error: Error?) {
        guard let j = job, j.peripheral == p else { return }
        j.pendingReads -= 1
        checkDone()
    }

    private func checkDone() {
        guard let j = job, j.pendingServices <= 0, j.pendingReads <= 0 else { return }
        checkPairedSoon()
    }

    /// Reads finished: succeed if the device is bonded by then, otherwise keep waiting
    /// for the agent's completion callback (or the timeout).
    private func checkPairedSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, let j = self.job else { return }
            if self.agent == nil || self.agent?.isPeerPaired(j.peripheral) == true { self.finish(.success(())) }
        }
    }

    private func succeedSoon() {
        // Short grace period so bonding settles before we drop our connection.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.finish(.success(())) }
    }
}

/// Private CoreBluetooth CBPairingAgent (macOS). Selectors verified at runtime before use.
@objc private protocol PairingAgent {
    var delegate: AnyObject? { get set }
    @objc(pairPeer:) func pairPeer(_ peer: AnyObject)
    @objc(isPeerPaired:) func isPeerPaired(_ peer: AnyObject) -> Bool
    @objc(respondToPairingRequest:type:accept:data:)
    func respond(_ peer: AnyObject, type: Int, accept: Bool, data: AnyObject?)
}

/// Implements the CBPairingAgentDelegate selectors (same ones IOBluetoothDevicePair implements).
private final class AgentDelegate: NSObject {
    var onRequest: ((AnyObject, Int, NSNumber?) -> Void)?
    var onComplete: ((AnyObject) -> Void)?
    var onFail: ((AnyObject, Error?) -> Void)?

    @objc(pairingAgent:peerDidRequestPairing:type:passkey:)
    func didRequest(_ agent: AnyObject, peer: AnyObject, type: Int, passkey: NSNumber?) {
        DispatchQueue.main.async { self.onRequest?(peer, type, passkey) }
    }

    @objc(pairingAgent:peerDidCompletePairing:)
    func didComplete(_ agent: AnyObject, peer: AnyObject) {
        DispatchQueue.main.async { self.onComplete?(peer) }
    }

    @objc(pairingAgent:peerDidFailToCompletePairing:error:)
    func didFail(_ agent: AnyObject, peer: AnyObject, error: NSError?) {
        DispatchQueue.main.async { self.onFail?(peer, error) }
    }
}

enum PairError: LocalizedError {
    case busy, notFound, timeout, connectFailed, disconnected, failed(Int32)

    var errorDescription: String? {
        switch self {
        case .busy: return "Já existe um pareamento em andamento."
        case .notFound: return "Dispositivo não está mais visível."
        case .timeout: return "Tempo esgotado. Coloque o dispositivo em modo pareamento de novo."
        case .connectFailed: return "Não foi possível conectar."
        case .disconnected: return "O dispositivo desconectou durante o pareamento."
        case .failed(let code): return String(format: "Pareamento falhou (0x%08x).", code)
        }
    }
}
