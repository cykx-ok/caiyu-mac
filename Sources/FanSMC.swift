import Foundation
import IOKit
import Darwin

struct FanReading {
    let actual: Int
    let minimum: Int
    let maximum: Int
    let mode: Int
    let target: Int
    let count: Int
    let override: Int?
    var automatic: Bool { (mode == 0 || mode == 3) && override != 1 }
    var floorRPM: Int { max(3000, minimum, target, actual) }
    func allows(_ rpm: Int) -> Bool {
        count == 1 && automatic && rpm >= floorRPM && rpm <= maximum
    }
}

final class FanSMC {
    private var connection: io_connect_t = 0
    private typealias Packet = [UInt8]

    init?() {
        let device = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard device != 0 else { return nil }
        defer { IOObjectRelease(device) }
        guard IOServiceOpen(device, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
    }

    deinit { if connection != 0 { IOServiceClose(connection) } }

    private func request(_ input: Packet, operation: UInt8) -> Packet? {
        var request = input
        request[42] = operation
        var reply = Packet(repeating: 0, count: 80)
        var size = reply.count
        let result = IOConnectCallStructMethod(connection, 2, request, request.count, &reply, &size)
        guard result == KERN_SUCCESS, size == 80, reply[40] == 0 else { return nil }
        return reply
    }

    private func packet(_ key: String) -> Packet? {
        var input = Packet(repeating: 0, count: 80)
        input.replaceSubrange(0..<4, with: key.utf8.reversed())
        guard let info = request(input, operation: 9), (1...4).contains(info[28]) else { return nil }
        input[28...39] = info[28...39]
        return input
    }

    private func read(_ key: String) -> Int? {
        guard let input = packet(key), let output = request(input, operation: 5) else { return nil }
        switch String(decoding: input[32...35].reversed(), as: UTF8.self) {
        case "ui8 ": return Int(output[48])
        case "fpe2": return (Int(output[48]) * 256 + Int(output[49])) / 4
        case "flt ":
            let value = output.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 48, as: Float.self) }
            guard value.isFinite, (0...30000).contains(value) else { return nil }
            return Int(value.rounded())
        default: return nil
        }
    }

    private var modeKey: String { read("F0md") != nil ? "F0md" : "F0Md" }

    func sample() -> FanReading? {
        guard let count = read("FNum"), count > 0, let actual = read("F0Ac"),
              let minimum = read("F0Mn"), let maximum = read("F0Mx"), maximum > minimum,
              let mode = read(modeKey), let target = read("F0Tg") else { return nil }
        return FanReading(actual: actual, minimum: minimum, maximum: maximum, mode: mode, target: target, count: count, override: read("Ftst"))
    }

    private func setMode(_ manual: Bool) -> Bool {
        guard var input = packet(modeKey), input[28] == 1,
              String(decoding: input[32...35].reversed(), as: UTF8.self) == "ui8 " else { return false }
        input[48] = manual ? 1 : 0
        return request(input, operation: 6) != nil
    }

    private func setRPM(_ rpm: Int) -> Bool {
        guard var input = packet("F0Tg"), input[28] == 4,
              String(decoding: input[32...35].reversed(), as: UTF8.self) == "flt " else { return false }
        withUnsafeBytes(of: Float(rpm)) { input.replaceSubrange(48..<52, with: $0) }
        return request(input, operation: 6) != nil
    }

    func restore() -> Bool {
        guard geteuid() == 0, let initial = sample(), initial.count == 1 else { return false }
        if initial.automatic { return true }
        for _ in 0..<8 {
            _ = setMode(false)
            usleep(150000)
            if sample()?.automatic == true { return true }
        }
        return false
    }

    func boost(_ rpm: Int, owner: pid_t, lease: pid_t) -> String {
        let deadline = Date().addingTimeInterval(300)
        func valid() -> Bool {
            owner > 1 && lease > 1 && kill(owner, 0) == 0 && kill(lease, 0) == 0 && Date() < deadline && ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue
        }
        guard geteuid() == 0, valid(), let current = sample(), current.allows(rpm) else { return "refused" }
        var result = "failed"
        if setMode(true), setRPM(rpm) {
            usleep(300000)
            if let reading = sample(), reading.mode == 1, abs(reading.target - rpm) <= 2 {
                result = "finished"
                while valid() {
                    sleep(1)
                    guard let status = sample(), status.mode == 1, abs(status.target - rpm) <= 2 else { break }
                }
            }
        }
        return restore() ? result : "restore-failed"
    }
}
