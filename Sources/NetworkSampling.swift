import Darwin
import Foundation
import CoreWLAN

// Passive link signal only. Never scan for access points or read their names.
struct WiFiWindow {
    private var readings: [(Date, Int)] = []
    var current: Int? { readings.last?.1 }
    var swing: Int? {
        guard readings.count >= 2 else { return nil }
        let readings = readings.map(\.1)
        return (readings.max() ?? 0) - (readings.min() ?? 0)
    }

    mutating func add(_ rssi: Int?, now: Date) {
        readings.removeAll { $0.0 >= now || now.timeIntervalSince($0.0) > 120 }
        guard let rssi, (-126 ... -1).contains(rssi) else { readings.removeAll(); return }
        readings.append((now, rssi))
    }

    static func readSignal() -> Int? {
        guard let device = CWWiFiClient.shared().interface(), device.powerOn() else { return nil }
        return device.rssiValue()
    }
}

struct InterfaceTraffic {
    let index: UInt32
    var lastChange: Int64 = 0
    let down: UInt64
    let up: UInt64

    typealias Snapshot = [String: InterfaceTraffic]

    // getifaddrs' if_data only has 32-bit counters on Darwin. NET_RT_IFLIST2
    // returns if_data64; never reinterpret the former as the latter.
    static func snapshot() -> Snapshot? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var size = 0
        guard sysctl(&mib, 6, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var data = Data(count: size)
        let status = data.withUnsafeMutableBytes { buffer in
            sysctl(&mib, 6, buffer.baseAddress, &size, nil, 0)
        }
        guard status == 0, size > 0, size <= data.count else { return nil }
        return data.withUnsafeBytes { parse(UnsafeRawBufferPointer(rebasing: $0.prefix(size))) }
    }

    static func parse(_ bytes: UnsafeRawBufferPointer) -> Snapshot? {
        var snapshot: Snapshot = [:]
        var offset = 0
        while offset < bytes.count {
            // Route records share a length, version and type, but their
            // payload size varies. Do not read a full header from a short one.
            guard bytes.count - offset >= 4 else { return nil }
            let length = Int(bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
            guard length >= 4, length <= bytes.count - offset else { return nil }
            defer { offset += length }
            guard bytes[offset + 3] == RTM_IFINFO2 else { continue }
            guard bytes[offset + 2] == RTM_VERSION, length >= MemoryLayout<if_msghdr2>.size else { return nil }
            let message = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
            guard message.ifm_flags & IFF_UP != 0, message.ifm_flags & IFF_LOOPBACK == 0 else { continue }
            let index = UInt32(message.ifm_index)
            var buffer = [CChar](repeating: 0, count: Int(IFNAMSIZ))
            guard if_indextoname(index, &buffer) != nil else { continue }
            let name = String(cString: buffer)
            guard name.hasPrefix("en") || name.hasPrefix("pdp_ip") else { continue }
            let stats = message.ifm_data
            let change = stats.ifi_lastchange
            snapshot[name] = InterfaceTraffic(index: index,
                                              lastChange: Int64(change.tv_sec) * 1_000_000 + Int64(change.tv_usec),
                                              down: stats.ifi_ibytes, up: stats.ifi_obytes)
        }
        return snapshot
    }
}

/// Advance both on path transitions and on usage ticks. Time before the first
/// known status (and time spent suspended) is not offline time.
struct NetworkPathSampler {
    private(set) var available: Bool?
    private var last: Date?
    private var fraction = 0.0

    mutating func observe(_ current: Bool, at now: Date, recording: Bool,
                          into ledger: inout LocalActivityLedger) {
        defer { available = current; last = now }
        guard recording else { return }
        if let last, available == false {
            let elapsed = now.timeIntervalSince(last)
            if elapsed >= 0, elapsed <= 10 {
                let midnight = Calendar.current.startOfDay(for: now)
                if last < midnight {
                    credit(midnight.timeIntervalSince(last), at: last, ending: now, into: &ledger)
                    fraction = 0
                }
                credit(now.timeIntervalSince(max(last, midnight)), at: now, ending: now, into: &ledger)
            } else {
                fraction = 0
            }
        } else if let last, !Calendar.current.isDate(last, inSameDayAs: now) {
            fraction = 0
        }
        if available == true, !current {
            ledger.recordPath(available: false, elapsed: 0, changed: true, now: now)
        }
    }

    private mutating func credit(_ duration: Double, at date: Date, ending now: Date,
                                 into ledger: inout LocalActivityLedger) {
        fraction += duration
        let elapsed = Int(fraction)
        fraction -= Double(elapsed)
        ledger.recordPath(available: false, elapsed: elapsed, changed: false, now: date, trimAt: now)
    }
}
