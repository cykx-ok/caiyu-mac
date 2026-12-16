import AppKit
import SwiftUI

protocol WidgetPanelMoveHandler: AnyObject {
    var placingWidgets: Bool { get }
    func panelDidMove(_ panel: WidgetPanel)
}

final class WidgetPanel: NSPanel {
    let kind: WidgetKind
    weak var moveHandler: WidgetPanelMoveHandler?

    init(kind: WidgetKind) {
        self.kind = kind
        super.init(contentRect: NSRect(origin: .zero, size: kind.size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        backgroundColor = .clear
        isOpaque = false
        hidesOnDeactivate = false
        isMovable = true
        isMovableByWindowBackground = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func setFrameOrigin(_ point: NSPoint) {
        super.setFrameOrigin(point)
        moveHandler?.panelDidMove(self)
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        super.setFrame(frameRect, display: flag)
        moveHandler?.panelDidMove(self)
    }
}

/// Explicit AppKit drag surface so the whole desktop card is easy to grab, works
/// without making the panel key, and produces real events for the desktop audit.
struct WidgetDragSurface: NSViewRepresentable {
    final class Surface: NSView {
        private var start: (pointer: NSPoint, origin: NSPoint)?
        var onEnd: (() -> Void)?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard let window, window.isMovable else { return }
            start = (window.convertPoint(toScreen: event.locationInWindow), window.frame.origin)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window, let start else { return }
            let pointer = window.convertPoint(toScreen: event.locationInWindow)
            window.setFrameOrigin(NSPoint(x: start.origin.x + pointer.x - start.pointer.x,
                                          y: start.origin.y + pointer.y - start.pointer.y))
        }

        override func mouseUp(with event: NSEvent) {
            start = nil
            onEnd?()
        }
    }

    let onEnd: () -> Void

    func makeNSView(context: Context) -> Surface {
        let surface = Surface()
        surface.onEnd = onEnd
        return surface
    }

    func updateNSView(_ nsView: Surface, context: Context) {
        nsView.onEnd = onEnd
    }
}
