import Foundation

let arguments = CommandLine.arguments
if let controller = FanSMC() {
    if arguments.count == 2, arguments[1] == "auto" {
        print(controller.restore() ? "finished" : "restore-failed")
    } else if arguments.count == 4, arguments[1] == "hold", let owner = Int32(arguments[2]) {
        print(controller.hold(owner: owner, controlFile: arguments[3]))
    } else {
        print("refused")
    }
} else {
    print("failed")
}