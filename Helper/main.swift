import Foundation

let arguments = CommandLine.arguments
if let controller = FanSMC() {
    if arguments.count == 2, arguments[1] == "auto" {
        print(controller.restore() ? "finished" : "restore-failed")
    } else if arguments.count == 4, let rpm = Int(arguments[1]), let owner = Int32(arguments[2]), let lease = Int32(arguments[3]) {
        print(controller.boost(rpm, owner: owner, lease: lease))
    } else {
        print("refused")
    }
} else {
    print("failed")
}
