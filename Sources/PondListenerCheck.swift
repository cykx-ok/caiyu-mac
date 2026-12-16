import AppKit
import CoreGraphics

enum PondListenerCheck {
    static func run() {
        let command: CGEventFlags = [.maskCommand]
        let plain = Pond.acceptedKey(code: 0, flagsChanged: false, flags: [], isRepeat: false)
        precondition(plain?.code == 0 && plain?.shortcut == false)
        let shortcut = Pond.acceptedKey(code: 0, flagsChanged: false, flags: command, isRepeat: false)
        precondition(shortcut?.shortcut == true)
        precondition(Pond.acceptedKey(code: 0, flagsChanged: false, flags: command, isRepeat: true) == nil)
        precondition(Pond.acceptedKey(code: 0, flagsChanged: false, flags: [], isRepeat: false, secureInput: true) == nil)
        precondition(Pond.acceptedKey(code: -1, flagsChanged: false, flags: [], isRepeat: false) == nil)
        precondition(Pond.acceptedKey(code: 70_000, flagsChanged: false, flags: [], isRepeat: false) == nil)
        precondition(Pond.acceptedKey(code: 10, flagsChanged: true, flags: .maskShift, isRepeat: false) == nil)
        precondition(Pond.acceptedKey(code: 56, flagsChanged: true, flags: .maskShift, isRepeat: false)?.code == 56)
        precondition(Pond.acceptedKey(code: 56, flagsChanged: true, flags: [], isRepeat: false) == nil)
        precondition(Pond.acceptedKey(code: 58, flagsChanged: true, flags: .maskAlternate, isRepeat: false)?.code == 58)
        precondition(Pond.acceptedKey(code: 59, flagsChanged: true, flags: .maskControl, isRepeat: false)?.code == 59)
        precondition(Pond.acceptedKey(code: 55, flagsChanged: true, flags: .maskCommand, isRepeat: false)?.code == 55)
        precondition(Pond.acceptedKey(code: 63, flagsChanged: true, flags: .maskSecondaryFn, isRepeat: false)?.code == 63)
        precondition(Pond.acceptedKey(code: 57, flagsChanged: true, flags: .maskAlphaShift, isRepeat: false)?.code == 57)
        precondition(Pond.acceptedKey(code: 57, flagsChanged: true, flags: [], isRepeat: false)?.code == 57)
        precondition(Pond.modifierFlag(for: 54) == .maskCommand && Pond.modifierFlag(for: 62) == .maskControl)
        precondition(Pond.modifierFlag(for: 3) == nil)

        let suite = "io.github.cykx-ok.caiyu-mac.listener-check.\(UUID())"
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        store.set(true, forKey: "caiyu.pond.auto")
        let pond = Pond(preview: false, storageDefaults: store, schedulesSaves: false)
        precondition(!pond.enabled && !pond.isListeningSystemWide)
        var exercisedTap = false
        if CGPreflightListenEventAccess() {
            pond.resume()
            precondition(pond.enabled && pond.isListeningSystemWide, "Passive event tap should arm with Input Monitoring")
            precondition(pond.tapIsEnabledForCheck() == true)
            exercisedTap = true
            pond.pause()
            precondition(!pond.enabled && !pond.isListeningSystemWide && pond.tapIsEnabledForCheck() == nil)
            precondition(store.bool(forKey: "caiyu.pond.auto") == false)
        } else {
            pond.resume()
            precondition(pond.needsPermission && !pond.enabled && !pond.isListeningSystemWide)
        }
        print("Pond listener checks passed: \(exercisedTap ? "passive session tap armed" : "permission-restricted fallback"), modifiers, repeats, secure input")
    }
}
