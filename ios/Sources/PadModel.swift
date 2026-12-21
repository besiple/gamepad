import Foundation
import Network
import SwiftUI

enum PadButton {
    static let a: UInt32     = 1 << 0
    static let b: UInt32     = 1 << 1
    static let x: UInt32     = 1 << 2
    static let y: UInt32     = 1 << 3
    static let lb: UInt32    = 1 << 4
    static let rb: UInt32    = 1 << 5
    static let lt: UInt32    = 1 << 6
    static let rt: UInt32    = 1 << 7
    static let back: UInt32  = 1 << 8
    static let start: UInt32 = 1 << 9
    static let guide: UInt32 = 1 << 10
    static let l3: UInt32    = 1 << 11
    static let r3: UInt32    = 1 << 12
    static let up: UInt32    = 1 << 13
    static let down: UInt32  = 1 << 14
    static let left: UInt32  = 1 << 15
    static let right: UInt32 = 1 << 16
}

private func appendU32(_ d: inout Data, _ v: UInt32) {
    var x = v.littleEndian
    withUnsafeBytes(of: &x) { d.append(contentsOf: $0) }
}

private func appendI16(_ d: inout Data, _ v: Int16) {
    var x = v.littleEndian
    withUnsafeBytes(of: &x) { d.append(contentsOf: $0) }
}

struct PadPosition: Codable, Equatable {
    var x: Double
    var y: Double
}

enum PadItemNames {
    static func title(_ id: String) -> String {
        switch id {
        case "lstick": return "Левый стик"
        case "rstick": return "Правый стик"
        case "dpad":   return "D-pad"
        case "a":      return "Кнопка A"
        case "b":      return "Кнопка B"
        case "x":      return "Кнопка X"
        case "y":      return "Кнопка Y"
        case "lb":     return "LB"
        case "lt":     return "LT"
        case "rb":     return "RB"
        case "rt":     return "RT"
        case "back":   return "Back"
        case "guide":  return "Guide"
        case "start":  return "Start"
        default:       return id
        }
    }
}

final class PadModel: ObservableObject {
    static let inputPort: UInt16 = 53534
    static let beaconPort: UInt16 = 53536

    @Published var serverIP: String {
        didSet {
            UserDefaults.standard.set(serverIP, forKey: "serverIP")
            reconnect()
        }
    }

    @Published var autoDiscover: Bool {
        didSet {
            UserDefaults.standard.set(autoDiscover, forKey: "autoDiscover")
            if autoDiscover && serverIP != beaconIP && !beaconIP.isEmpty {
                serverIP = beaconIP
            }
        }
    }

    @Published var beaconIP: String = ""
    @Published var beaconAlive: Bool = false
    @Published var ackAlive: Bool = false

    @Published var editMode = false {
        didSet { if !editMode { selectedItem = nil } }
    }

    @Published var selectedItem: String?

    @Published var background: PadBackground {
        didSet { UserDefaults.standard.set(background.rawValue, forKey: "backgroundStyle") }
    }

    @Published var controlOpacity: Double {
        didSet { UserDefaults.standard.set(controlOpacity, forKey: "controlOpacity") }
    }

    @Published var hapticsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hapticsEnabled, forKey: "hapticsEnabled")
            if !hapticsEnabled { rumble.stop() }
        }
    }

    @Published var layout: [String: PadPosition] {
        didSet {
            if let data = try? JSONEncoder().encode(layout) {
                UserDefaults.standard.set(data, forKey: "padLayout")
            }
        }
    }

    /// Per-control size multiplier (1.0 = default, 0.5...2.0).
    @Published var scales: [String: Double] {
        didSet {
            if let data = try? JSONEncoder().encode(scales) {
                UserDefaults.standard.set(data, forKey: "padScales")
            }
        }
    }

    let rumble = RumblePlayer()

    private let lock = NSLock()
    private var buttons: UInt32 = 0
    private var lx: Int16 = 0
    private var ly: Int16 = 0
    private var rx: Int16 = 0
    private var ry: Int16 = 0
    private var lt: UInt8 = 0
    private var rt: UInt8 = 0
    private var dirty = true
    private var seq: UInt32 = 0

    private let netQueue = DispatchQueue(label: "igamepad.net")
    private var sender: NWConnection?
    private var listener: NWListener?
    private var timer: DispatchSourceTimer?
    private var lastSend = Date.distantPast
    private var lastBeacon = Date.distantPast
    private var lastAck = Date.distantPast
    private var started = false

    init() {
        let d = UserDefaults.standard
        serverIP = d.string(forKey: "serverIP") ?? ""
        autoDiscover = d.object(forKey: "autoDiscover") as? Bool ?? true
        background = d.string(forKey: "backgroundStyle")
            .flatMap(PadBackground.init(rawValue:)) ?? .black
        controlOpacity = d.object(forKey: "controlOpacity") as? Double ?? 0.92
        hapticsEnabled = d.object(forKey: "hapticsEnabled") as? Bool ?? true
        if let data = d.data(forKey: "padLayout"),
           let saved = try? JSONDecoder().decode([String: PadPosition].self, from: data) {
            layout = saved
        } else {
            layout = [:]
        }
        if let data = d.data(forKey: "padScales"),
           let saved = try? JSONDecoder().decode([String: Double].self, from: data) {
            scales = saved
        } else {
            scales = [:]
        }
    }

    // MARK: - Layout

    var hasCustomLayout: Bool {
        !layout.isEmpty || scales.values.contains { abs($0 - 1.0) > 0.001 }
    }

    func setPosition(_ id: String, x: Double, y: Double) {
        var next = layout
        next[id] = PadPosition(x: min(max(x, 0.02), 0.98), y: min(max(y, 0.02), 0.98))
        layout = next
    }

    func scale(for id: String) -> CGFloat {
        CGFloat(scales[id] ?? 1.0)
    }

    func setScale(_ id: String, _ value: Double) {
        var next = scales
        let clamped = min(max(value, 0.5), 2.0)
        if abs(clamped - 1.0) < 0.001 {
            next.removeValue(forKey: id)
        } else {
            next[id] = (clamped * 100).rounded() / 100
        }
        scales = next
    }

    func resetLayout() {
        layout = [:]
        scales = [:]
        selectedItem = nil
    }

    func start() {
        if started { return }
        started = true
        startBeaconListener()
        reconnect()
        startTimer()
    }

    /// Called when the app returns to the foreground: re-arm listener and socket.
    func becameActive() {
        guard started else { return }
        startBeaconListener()
        reconnect()
    }

    // MARK: - Input state

    func press(_ bit: UInt32) {
        lock.lock()
        buttons |= bit
        if bit == PadButton.lt { lt = 255 }
        if bit == PadButton.rt { rt = 255 }
        dirty = true
        lock.unlock()
    }

    func release(_ bit: UInt32) {
        lock.lock()
        buttons &= ~bit
        if bit == PadButton.lt { lt = 0 }
        if bit == PadButton.rt { rt = 0 }
        dirty = true
        lock.unlock()
    }

    func setLeftStick(_ x: CGFloat, _ y: CGFloat) {
        let cx = max(-1.0, min(1.0, Double(x)))
        let cy = max(-1.0, min(1.0, Double(y)))
        lock.lock()
        lx = Int16(max(-32767.0, min(32767.0, cx * 32767.0)))
        ly = Int16(max(-32767.0, min(32767.0, cy * 32767.0)))
        dirty = true
        lock.unlock()
    }

    func setRightStick(_ x: CGFloat, _ y: CGFloat) {
        let cx = max(-1.0, min(1.0, Double(x)))
        let cy = max(-1.0, min(1.0, Double(y)))
        lock.lock()
        rx = Int16(max(-32767.0, min(32767.0, cx * 32767.0)))
        ry = Int16(max(-32767.0, min(32767.0, cy * 32767.0)))
        dirty = true
        lock.unlock()
    }

    // MARK: - Sending

    func reconnect() {
        let ip = serverIP.trimmingCharacters(in: .whitespacesAndNewlines)
        netQueue.async { [weak self] in
            guard let self = self else { return }
            self.sender?.cancel()
            self.sender = nil
            DispatchQueue.main.async {
                if self.ackAlive { self.ackAlive = false }
            }
            guard !ip.isEmpty, let port = NWEndpoint.Port(rawValue: PadModel.inputPort) else { return }
            let params = NWParameters.udp
            params.allowLocalEndpointReuse = true
            let conn = NWConnection(host: NWEndpoint.Host(ip), port: port, using: params)
            conn.start(queue: self.netQueue)
            self.sender = conn
            self.receiveAck(conn)
        }
    }

    private func receiveAck(_ conn: NWConnection) {
        conn.receiveMessage { [weak self, weak conn] data, _, _, error in
            guard let self = self, let conn = conn, error == nil else { return }
            if let data = data, let text = String(data: data, encoding: .utf8) {
                DispatchQueue.main.async { self.handleServerText(text) }
            }
            if self.sender === conn {
                self.receiveAck(conn)
            }
        }
    }

    private func handleServerText(_ text: String) {
        if text.hasPrefix("IGP2") {
            handleAck()
            return
        }
        if text.hasPrefix("IGP3") {
            let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ")
            guard parts.count >= 3,
                  let strong = Double(parts[1]),
                  let weak = Double(parts[2]) else { return }
            guard hapticsEnabled else {
                rumble.stop()
                return
            }
            let level = Float(max(strong, weak) / 255.0)
            rumble.setLevel(level)
        }
    }

    /// Called when the app goes to background: stop any running rumble.
    func suspend() {
        rumble.stop()
    }

    private func handleAck() {
        lastAck = Date()
        if !ackAlive { ackAlive = true }
        let stamp = lastAck
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self = self else { return }
            if self.lastAck == stamp {
                self.ackAlive = false
            }
        }
    }

    private func startTimer() {
        let t = DispatchSource.makeTimerSource(queue: netQueue)
        t.schedule(deadline: .now(), repeating: .milliseconds(16), leeway: .milliseconds(2))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    private func tick() {
        guard let sender = sender else { return }
        let now = Date()
        lock.lock()
        let due = dirty || now.timeIntervalSince(lastSend) > 0.5
        if due {
            dirty = false
            lastSend = now
            seq &+= 1
        }
        let snapshot = (seq, buttons, lx, ly, rx, ry, lt, rt)
        lock.unlock()
        guard due else { return }

        var data = Data(capacity: 22)
        data.append(contentsOf: [0x49, 0x47, 0x50, 0x31]) // "IGP1"
        appendU32(&data, snapshot.0)
        appendU32(&data, snapshot.1)
        appendI16(&data, snapshot.2)
        appendI16(&data, snapshot.3)
        appendI16(&data, snapshot.4)
        appendI16(&data, snapshot.5)
        data.append(snapshot.6)
        data.append(snapshot.7)
        sender.send(content: data, completion: .contentProcessed { _ in })
    }

    // MARK: - Beacon discovery

    private func startBeaconListener() {
        netQueue.async { [weak self] in
            guard let self = self else { return }
            self.listener?.cancel()
            self.listener = nil
            guard let port = NWEndpoint.Port(rawValue: PadModel.beaconPort) else { return }
            do {
                let params = NWParameters.udp
                params.allowLocalEndpointReuse = true
                let l = try NWListener(using: params, on: port)
                l.newConnectionHandler = { [weak self] conn in
                    guard let self = self else {
                        conn.cancel()
                        return
                    }
                    conn.start(queue: self.netQueue)
                    self.receiveBeacon(conn)
                }
                l.start(queue: self.netQueue)
                self.listener = l
            } catch {
                NSLog("iGamepad: beacon listener failed: \(error)")
            }
        }
    }

    private func receiveBeacon(_ conn: NWConnection) {
        conn.receiveMessage { [weak self] data, _, _, error in
            guard let self = self else {
                conn.cancel()
                return
            }
            if error != nil {
                conn.cancel()
                return
            }
            if let data = data, let text = String(data: data, encoding: .utf8) {
                let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ")
                if parts.count >= 2 && parts[0] == "IGP1" {
                    let ip = String(parts[1])
                    DispatchQueue.main.async {
                        self.handleBeacon(ip: ip)
                    }
                }
            }
            self.receiveBeacon(conn)
        }
    }

    private func handleBeacon(ip: String) {
        lastBeacon = Date()
        beaconIP = ip
        if autoDiscover && serverIP != ip {
            serverIP = ip // didSet -> reconnect()
        }
        let alive = (serverIP == ip)
        if beaconAlive != alive {
            beaconAlive = alive
        }
        let stamp = lastBeacon
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            guard let self = self else { return }
            if self.lastBeacon == stamp {
                self.beaconAlive = false
            }
        }
    }
}
