import AppKit

/// Run only against an isolated preview window, after the app's event loop has started.
@MainActor
enum PondUIAudit {
    enum Key: String {
        case tab = "Tab", backTab = "Shift-Tab"
        case left = "←", right = "→", up = "↑", down = "↓"
        case space = "Space", `return` = "Return"
        case theme = "⌘D", enterGrid = "⌘⇧H"

        fileprivate var eventFields: (code: UInt16, characters: String, flags: NSEvent.ModifierFlags) {
            // Virtual key codes from HIToolbox, with AppKit's arrow function characters.
            let arrowFlags: NSEvent.ModifierFlags = [.numericPad, .function]
            switch self {
            case .tab: return (0x30, "\t", [])
            case .backTab: return (0x30, "\u{19}", .shift)
            case .left: return (0x7B, "\u{F702}", arrowFlags)
            case .right: return (0x7C, "\u{F703}", arrowFlags)
            case .up: return (0x7E, "\u{F700}", arrowFlags)
            case .down: return (0x7D, "\u{F701}", arrowFlags)
            case .space: return (0x31, " ", [])
            case .return: return (0x24, "\r", [])
            case .theme: return (0x02, "d", .command)
            case .enterGrid: return (0x04, "h", [.command, .shift])
            }
        }
    }

    struct Step {
        let key: Key
        let from: String
        let to: String
        /// Read-only: return a fixture focus ID or an action counter, not user content.
        let watch: @MainActor () -> String?
    }

    struct Evidence: CustomStringConvertible {
        let key: Key
        let before: String
        let after: String

        var description: String { "\(key.rawValue): \(before) -> \(after)" }
    }

    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// The caller presents the window. `afterSetup` may seed the starting focus once.
    /// Keep the fixture idle apart from the tested input, and run one audit at a time.
    static func run(
        in window: NSWindow,
        steps: [Step],
        afterSetup: (@MainActor () -> Void)? = nil
    ) async throws -> [Evidence] {
        guard !steps.isEmpty else { throw Failure(message: "No keyboard assertions supplied.") }
        for (index, step) in steps.enumerated() where step.from == step.to {
            throw Failure(message: "Step \(index + 1) (\(step.key.rawValue)) must expect a change.")
        }
        guard try await wait(until: { canDispatch(in: window) }) else {
            throw Failure(message: "Preview window never became visible and key in the active app.")
        }
        afterSetup?()

        var evidence: [Evidence] = []
        for (index, step) in steps.enumerated() {
            let label = "Step \(index + 1) (\(step.key.rawValue))"
            let before = try await verify(step.from, step: step, in: window, phase: "\(label) before")
            try send(step.key, in: window)
            let after = try await verify(step.to, step: step, in: window, phase: "\(label) after")
            evidence.append(Evidence(key: step.key, before: before, after: after))
        }
        return evidence
    }

    /// Best effort, using only the supplied window's in-process AppKit element.
    /// SwiftUI can leave this nil even with logical focus; use a fixture callback then.
    static func focusedIdentifier(in window: NSWindow) -> String? {
        let element = window.accessibilityFocusedUIElement
        if let id = (element as? NSAccessibilityProtocol)?.accessibilityIdentifier(), !id.isEmpty {
            return id
        }
        if let id = (element as? NSAccessibilityElementProtocol)?.accessibilityIdentifier?(), !id.isEmpty {
            return id
        }
        return nil
    }

    /// Real Tab events, not programmatic focus assignment. Controls before the grid can vary with keyboard settings.
    static func tabInto(in window: NSWindow, limit: Int = 32, reached: () -> Bool) async throws -> Int {
        // The first activation request can precede SwiftUI's launch completion.
        if !canDispatch(in: window) {
            try await Task.sleep(for: .milliseconds(150))
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
        guard try await wait(milliseconds: 2_000, until: { canDispatch(in: window) }) else {
            throw Failure(message: "Keyboard focus unavailable: active=\(NSApp.isActive), key=\(window.isKeyWindow), visible=\(window.isVisible).")
        }
        if reached() { return 0 }
        for count in 1...max(1, limit) {
            try send(.tab, in: window)
            try await Task.sleep(for: .milliseconds(52))
            if reached() { return count }
        }
        throw Failure(message: "The heatmap grid did not accept a real Tab within \(limit) steps.")
    }

    /// Verify a real new native desktop card: drag moves only the non-key panel,
    /// and releasing near a screen edge snaps it without writing autosave state.
    static func desktop(in panel: NSWindow, owner: NSWindow, model: Monitor, popup: NSPopover, reopen: () -> Void) async throws {
        guard model.pond.isPreview, !model.pond.enabled else { throw Failure(message: "Refusing real-data desktop test.") }
        guard let card = panel as? WidgetPanel, card.kind == .resources else {
            throw Failure(message: "Desktop fixture is not the new native WidgetPanel.")
        }
        guard try await wait(milliseconds: 1_500, until: { owner.isVisible && panel.isVisible }) else {
            throw Failure(message: "Desktop fixture did not appear (owner=\(owner.isVisible), panel=\(panel.isVisible), active=\(NSApp.isActive)).")
        }
        guard panel.styleMask.contains(.nonactivatingPanel), !panel.canBecomeKey, panel.frameAutosaveName.isEmpty else {
            throw Failure(message: "Desktop fixture could take focus or write a saved frame.")
        }
        guard let host = panel.contentView,
              let drag = descendant(in: host, type: WidgetDragSurface.Surface.self) else {
            throw Failure(message: "Native drag surface is missing from the desktop card.")
        }
        let dragPoint = drag.convert(NSPoint(x: drag.bounds.midX, y: drag.bounds.midY), to: nil)
        let old = panel.frame.origin
        let keyBefore = NSApp.keyWindow
        let vector = NSPoint(x: -24, y: -11)
        let destination = NSPoint(x: dragPoint.x + vector.x, y: dragPoint.y + vector.y)
        panel.sendEvent(try mouse(.leftMouseDown, panel, dragPoint))
        panel.sendEvent(try mouse(.leftMouseDragged, panel, destination))
        panel.sendEvent(try mouse(.leftMouseUp, panel, destination))
        try await Task.sleep(for: .milliseconds(80))
        guard abs(panel.frame.origin.x - (old.x + vector.x)) <= 0.5,
              abs(panel.frame.origin.y - (old.y + vector.y)) <= 0.5,
              NSApp.keyWindow === keyBefore, !panel.isKeyWindow, !popup.isShown else {
            throw Failure(message: "Mouse drag did not move just the non-key card (\(old) → \(panel.frame.origin)).")
        }
        print("PASS: desktop mouse drag moved the new card without changing focus or opening the popup")

        if let visible = NSScreen.main?.visibleFrame {
            let dx = dragPoint.x + ((visible.maxX - 12) - panel.frame.maxX)
            let dy = dragPoint.y
            panel.sendEvent(try mouse(.leftMouseDown, panel, dragPoint))
            panel.sendEvent(try mouse(.leftMouseDragged, panel, NSPoint(x: dx, y: dy)))
            panel.sendEvent(try mouse(.leftMouseUp, panel, NSPoint(x: dx, y: dy)))
            try await Task.sleep(for: .milliseconds(100))
            guard abs(panel.frame.maxX - visible.maxX) <= 0.5 else {
                throw Failure(message: "Edge snap did not align the card to the visible screen edge (maxX \(panel.frame.maxX), expected \(visible.maxX)).")
            }
        }
        guard !panel.isKeyWindow, !popup.isShown else { throw Failure(message: "Desktop snapping stole focus or opened the popup.") }
        print("PASS: desktop edge snap aligned the card while keeping it non-key")
        _ = reopen
    }

    private static func descendant<V: NSView>(in root: NSView, type: V.Type) -> V? {
        if let view = root as? V { return view }
        for child in root.subviews {
            if let found = descendant(in: child, type: type) { return found }
        }
        return nil
    }

    private static func mouse(_ type: NSEvent.EventType, _ window: NSWindow, _ point: NSPoint) throws -> NSEvent {
        guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else {
            throw Failure(message: "AppKit could not create the fixture mouse event.")
        }
        return event
    }

    private static func canDispatch(in window: NSWindow) -> Bool {
        guard let app = NSApp else { return false }
        return app.isActive && app.keyWindow === window && window.isVisible && window.windowNumber > 0
    }

    private static func send(_ key: Key, in window: NSWindow) throws {
        try Task.checkCancellation()
        guard let app = NSApp, canDispatch(in: window) else {
            throw Failure(message: "Cannot send \(key.rawValue): preview window lost key status.")
        }
        let (code, characters, flags) = key.eventFields
        let timestamp = ProcessInfo.processInfo.systemUptime
        func event(_ type: NSEvent.EventType) -> NSEvent? {
            NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: timestamp,
                             windowNumber: window.windowNumber, context: nil, characters: characters,
                             charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)
        }
        guard let down = event(.keyDown), let up = event(.keyUp) else {
            throw Failure(message: "AppKit could not construct the \(key.rawValue) event pair.")
        }

        // Queue the release first: a control handling keyDown may enter a nested tracking loop.
        // It can dequeue keyUp there; otherwise the app's normal event loop dispatches it.
        app.postEvent(up, atStart: true)
        app.sendEvent(down)
    }

    private static func verify(
        _ expected: String, step: Step, in window: NSWindow, phase: String
    ) async throws -> String {
        var last: String?
        let matched = try await wait {
            guard canDispatch(in: window) else {
                throw Failure(message: "\(phase): preview window lost key status.")
            }
            let current = step.watch()
            defer { last = current }
            return last == expected && current == expected
        }
        guard matched, let last else {
            let observed = last.map { String(reflecting: $0) } ?? "unavailable (try a fixture callback)"
            // A hosting view may remain first responder across multiple SwiftUI focus targets.
            let responder = window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
            throw Failure(message: "\(phase): expected \(String(reflecting: expected)), observed \(observed); firstResponder=\(responder).")
        }
        return last
    }

    private static func wait(milliseconds: Int = 500, until check: () throws -> Bool) async throws -> Bool {
        let deadline = ContinuousClock.now + .milliseconds(milliseconds)
        repeat {
            // Suspend, rather than spin a nested run loop. SwiftUI can apply deferred updates.
            try await Task.sleep(for: .milliseconds(16))
            if try check() { return true }
        } while ContinuousClock.now < deadline
        return false
    }
}
