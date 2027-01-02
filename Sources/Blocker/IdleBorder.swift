import AppKit

/// Which screens get the border.
public enum BorderPlace: String, CaseIterable, Sendable {
    case all, pointer, main

    /// `screens` starts with the main one, like `NSScreen.screens`.
    func pick(from screens: [NSRect], pointer: NSPoint) -> [NSRect] {
        switch self {
        case .pointer: screens.first { NSMouseInRect(pointer, $0, false) }.map { [$0] } ?? Array(screens.prefix(1))
        case .main: Array(screens.prefix(1))
        case .all: screens
        }
    }
}

/// A pulsing red border around the screen. Clicks and keys pass through it.
@MainActor
public final class IdleBorder {
    private let frames: @MainActor () -> [NSRect]
    private let pointer: @MainActor () -> NSPoint
    public var place = BorderPlace.all
    private(set) var windows: [NSPanel] = []
    private var observer: NSObjectProtocol?
    public var isVisible: Bool { !windows.isEmpty }

    /// `frames` are the screens, `pointer` is the mouse position. Tests move them out of sight.
    public init(frames: @escaping @MainActor () -> [NSRect] = { NSScreen.screens.map(\.frame) },
                pointer: @escaping @MainActor () -> NSPoint = { NSEvent.mouseLocation }) {
        self.frames = frames
        self.pointer = pointer
    }

    public func show(_ on: Bool) {
        guard on != isVisible else { return }
        if on {
            windows = place.pick(from: frames(), pointer: pointer()).map(makePanel)
            // Follows when a display is connected or removed meanwhile.
            observer = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.show(false); self?.show(true) }
            }
        } else {
            observer.map(NotificationCenter.default.removeObserver)
            observer = nil
            windows.forEach { $0.orderOut(nil) }
            windows = []
        }
    }

    /// Builds a see-through window above the menu bar and full-screen apps that never takes the focus.
    private func makePanel(_ frame: NSRect) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        let view = IdleBorderView(frame: NSRect(origin: .zero, size: frame.size))
        panel.contentView = view
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { view.pulse() }
        return panel
    }
}

/// A solid red edge with a glow towards the middle of the screen.
public final class IdleBorderView: NSView {
    private static let edge: CGFloat = 6
    private static let glow: CGFloat = 44

    public override init(frame: NSRect) {
        super.init(frame: frame)
        layer = CALayer()
        wantsLayer = true
        let size = frame.size
        let sides: [(CGRect, CGPoint, CGPoint)] = [
            (CGRect(x: 0, y: 0, width: Self.glow, height: size.height), CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5)),
            (CGRect(x: size.width - Self.glow, y: 0, width: Self.glow, height: size.height), CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 0.5)),
            (CGRect(x: 0, y: 0, width: size.width, height: Self.glow), CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 1)),
            (CGRect(x: 0, y: size.height - Self.glow, width: size.width, height: Self.glow), CGPoint(x: 0.5, y: 1), CGPoint(x: 0.5, y: 0)),
        ]
        for (frame, start, end) in sides {
            let side = CAGradientLayer()
            side.frame = frame
            side.startPoint = start
            side.endPoint = end
            side.colors = [0.55, 0.18, 0].map { NSColor.systemRed.withAlphaComponent($0).cgColor }
            layer?.addSublayer(side)
        }
        let line = CALayer()
        line.frame = CGRect(origin: .zero, size: size)
        line.borderWidth = Self.edge
        line.borderColor = NSColor.systemRed.cgColor
        layer?.addSublayer(line)
    }

    required init?(coder: NSCoder) { nil }

    /// Slowly fades in and out until the window closes. Runs on the GPU, not in the app.
    func pulse() {
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.2
        pulse.toValue = 1
        pulse.duration = 0.9
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer?.add(pulse, forKey: "pulse")
    }
}
