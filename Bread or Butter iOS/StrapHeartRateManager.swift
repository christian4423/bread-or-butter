//
//  StrapHeartRateManager.swift
//  Bread or Butter (iOS companion)
//
//  Live heart rate from a Bluetooth LE chest strap (e.g. Polar H10) over the
//  standard Heart Rate Service (0x180D / measurement char 0x2A37). Central role
//  only — we just read the strap; no workout session is started, so Activity
//  rings are never inflated. The H10 supports two simultaneous connections, so
//  the watch and the iPhone companion can each read the same strap at once.
//
//  Runs on the main actor (the project's default isolation). CoreBluetooth is
//  created with `queue: nil`, so every delegate callback arrives on the main
//  thread and can touch @Published state directly — no cross-actor hops.
//
//  NOTE: keep this file in sync with the watch copy in "burnzone-ui Watch App/".
//

import Foundation
import CoreBluetooth
import Combine

final class StrapHeartRateManager: NSObject, ObservableObject {

    enum Status: Equatable {
        case unsupported
        case unauthorized
        case poweredOff
        case idle        // powered on, not scanning
        case scanning
        case connecting
        case connected

        var isBusy: Bool { self == .scanning || self == .connecting }
    }

    /// Most recent strap reading (bpm) and when it arrived.
    @Published private(set) var heartRate: Double?
    @Published private(set) var sampleDate: Date?
    @Published private(set) var status: Status = .idle
    @Published private(set) var deviceName: String?

    /// Whether the user wants to use a strap (persisted). Flipping it on starts
    /// scanning; off tears the connection down. This is also what gates the
    /// first Bluetooth permission prompt, so we never ask users without a strap.
    @Published var wantsStrap: Bool {
        didSet {
            guard wantsStrap != oldValue else { return }
            UserDefaults.standard.set(wantsStrap, forKey: Self.wantsKey)
            if wantsStrap { start() } else { stop() }
        }
    }

    static let wantsKey = "strapEnabled"

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?

    private let hrService = CBUUID(string: "180D")
    private let hrMeasurement = CBUUID(string: "2A37")

    var isConnected: Bool { status == .connected }

    override init() {
        wantsStrap = UserDefaults.standard.bool(forKey: Self.wantsKey)
        super.init()
        central = CBCentralManager(delegate: self, queue: nil)
    }

    /// A strap reading is stale after 5s (the H10 streams roughly once a second).
    func isStale(asOf now: Date) -> Bool {
        guard let sampleDate else { return true }
        return now.timeIntervalSince(sampleDate) > 5
    }

    // MARK: - Control

    func start() {
        guard central.state == .poweredOn, peripheral == nil else { return }
        status = .scanning
        central.scanForPeripherals(withServices: [hrService], options: nil)
    }

    func stop() {
        central.stopScan()
        if let peripheral { central.cancelPeripheralConnection(peripheral) }
        clearConnection()
        status = central.state == .poweredOn ? .idle : status
    }

    private func clearConnection() {
        peripheral = nil
        deviceName = nil
        heartRate = nil
        sampleDate = nil
    }

    // MARK: - Parsing

    /// Parse a Heart Rate Measurement packet (0x2A37): flags byte then either a
    /// UInt8 or little-endian UInt16 BPM depending on flag bit 0.
    private func parse(_ data: Data) {
        let bytes = [UInt8](data)
        guard bytes.count >= 2 else { return }

        let hrIs16Bit = (bytes[0] & 0x01) == 1
        let bpm: Int
        if hrIs16Bit {
            guard bytes.count >= 3 else { return }
            bpm = Int(UInt16(bytes[1]) | (UInt16(bytes[2]) << 8))
        } else {
            bpm = Int(bytes[1])
        }

        guard bpm > 0 else { return }
        heartRate = Double(bpm)
        sampleDate = Date()
    }
}

// MARK: - CBCentralManagerDelegate

extension StrapHeartRateManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            status = .idle
            if wantsStrap { start() }
        case .poweredOff:
            clearConnection()
            status = .poweredOff
        case .unauthorized:
            status = .unauthorized
        case .unsupported:
            status = .unsupported
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        // Connect to the first heart-rate strap we find.
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        deviceName = peripheral.name
        status = .connecting
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = .connected
        peripheral.discoverServices([hrService])
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        clearConnection()
        if wantsStrap { start() } else { status = central.state == .poweredOn ? .idle : status }
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        clearConnection()
        if wantsStrap { start() }
    }
}

// MARK: - CBPeripheralDelegate

extension StrapHeartRateManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == hrService {
            peripheral.discoverCharacteristics([hrMeasurement], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        guard let characteristics = service.characteristics else { return }
        for characteristic in characteristics where characteristic.uuid == hrMeasurement {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard characteristic.uuid == hrMeasurement, let data = characteristic.value else { return }
        parse(data)
    }
}
