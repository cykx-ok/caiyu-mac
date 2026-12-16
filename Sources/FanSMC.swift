import Foundation
import IOKit
import Darwin

struct FanReading: Equatable {
    let index: Int
    let actual: Int
    let minimum: Int
    let maximum: Int
    let mode: Int
    let target: Int
    let override: Int?

    var automatic: Bool { (mode == 0 || mode == 3) && override != 1 }
    var manual: Bool { !automatic && mode == 1 }
    var name: String { "风扇 \(index + 1)" }
    var hasRange: Bool { maximum > minimum }
    func clamped(_ rpm: Int) -> Int { min(maximum, max(minimum, rpm)) }
    func allows(_ rpm: Int) -> Bool { hasRange && rpm >= minimum && rpm <= maximum }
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

    private func modeKey(_ index: Int) -> String { read("F\(index)md") != nil ? "F\(index)md" : "F\(index)Md" }

    private func fanIndexes() -> [Int] {
        guard let count = read("FNum"), count > 0 else { return [] }
        return Array(0..<min(count, 8))
    }

    func sample() -> [FanReading] {
        fanIndexes().compactMap { index in
            guard let actual = read("F\(index)Ac"),
                  let minimum = read("F\(index)Mn"), let maximum = read("F\(index)Mx"), maximum > minimum,
                  let mode = read(modeKey(index)), let target = read("F\(index)Tg") else { return nil }
            return FanReading(index: index, actual: actual, minimum: minimum, maximum: maximum, mode: mode, target: target, override: read("Ftst"))
        }
    }

    private func setMode(index: Int, manual: Bool) -> Bool {
        let key = modeKey(index)
        guard var input = packet(key), input[28] == 1,
              String(decoding: input[32...35].reversed(), as: UTF8.self) == "ui8 " else { return false }
        input[48] = manual ? 1 : 0
        return request(input, operation: 6) != nil
    }

    private func setRPM(index: Int, rpm: Int) -> Bool {
        guard var input = packet("F\(index)Tg"), input[28] == 4,
              String(decoding: input[32...35].reversed(), as: UTF8.self) == "flt " else { return false }
        withUnsafeBytes(of: Float(rpm)) { input.replaceSubrange(48..<52, with: $0) }
        return request(input, operation: 6) != nil
    }

    /// 把所有处于手动模式的风扇恢复为系统自动。
    func restore() -> Bool {
        guard geteuid() == 0 else { return false }
        let fans = sample()
        guard !fans.isEmpty else { return false }
        var allRestored = true
        for fan in fans where !fan.automatic {
            var restored = false
            for _ in 0..<8 {
                _ = setMode(index: fan.index, manual: false)
                usleep(150_000)
                if sample().first(where: { $0.index == fan.index })?.automatic == true {
                    restored = true
                    break
                }
            }
            allRestored = allRestored && restored
        }
        return allRestored
    }

    /// 持续手动调速：助手以 root 常驻，持续读取控制文件里的目标转速。
    /// 主人进程退出、系统进入深度睡眠或机身过热时自动恢复系统自动调速。
    func hold(owner: pid_t, controlFile: String) -> String {
        guard geteuid() == 0, owner > 1 else { return "refused" }
        let url = URL(fileURLWithPath: controlFile)
        func ownerAlive() -> Bool { kill(owner, 0) == 0 }
        func thermalSafe() -> Bool {
            ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue
        }
        guard ownerAlive(), thermalSafe(), !sample().isEmpty else { return "refused" }
        var result = "finished"
        var appliedTarget: Int?
        while ownerAlive() {
            if !thermalSafe() { result = "thermal"; break }
            let command = (try? String(contentsOf: url, encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? "auto"
            if command == "auto" || command.isEmpty { result = "finished"; break }
            guard let rpm = Int(command) else { usleep(300_000); continue }
            if appliedTarget != rpm {
                let fans = sample()
                guard !fans.isEmpty else { break }
                var ok = true
                for fan in fans {
                    if !setMode(index: fan.index, manual: true) { ok = false }
                    usleep(60_000)
                    if !setRPM(index: fan.index, rpm: fan.clamped(rpm)) { ok = false }
                }
                if ok {
                    usleep(250_000)
                    if sample().contains(where: { $0.manual }) { appliedTarget = rpm } else { appliedTarget = nil }
                } else {
                    appliedTarget = nil
                }
            }
            usleep(350_000)
        }
        return restore() ? result : "restore-failed"
    }
}