import AppKit
import Observation

/// Tracks the window hosting this workspace, including changes to its current display.
@MainActor
@Observable
final class WorkspaceWindowCoordinator: NSObject {
    @ObservationIgnored private(set) weak var window: NSWindow?
    @ObservationIgnored private var contentObservation: NSKeyValueObservation?
    @ObservationIgnored private var onWindowEvent: ((Notification.Name) -> Void)?
    @ObservationIgnored private var interaction: (movable: Bool, resizable: Bool)?
    private let screenFrame: @MainActor (NSWindow) -> NSRect?
    private var visibleFrame: NSRect?
    // Keep one preferred left edge across mixed open/close sequences. A manual
    // move or resize establishes a new anchor instead of undoing the user's edit.
    private var placement: (preferredX: CGFloat, frame: NSRect)?

    init(screenFrame: @escaping @MainActor (NSWindow) -> NSRect?) {
        self.screenFrame = screenFrame
    }

    func attach(to window: NSWindow?, onContentLayout: @escaping @MainActor () -> Void,
                onWindowEvent: @escaping @MainActor (Notification.Name) -> Void) {
        unlockInteraction()
        let center = NotificationCenter.default
        center.removeObserver(self)
        contentObservation = nil
        placement = nil
        self.window = window
        self.onWindowEvent = onWindowEvent
        defer { refresh() }
        guard let window else { return }

        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        contentObservation = window.observe(\.contentLayoutRect, options: [.new]) { _, _ in
            MainActor.assumeIsolated { onContentLayout() }
        }
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification,
                     NSWindow.didChangeScreenNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: window)
        }
        center.addObserver(self, selector: #selector(refresh),
                           name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for name in [NSWindow.willEnterFullScreenNotification, NSWindow.didEnterFullScreenNotification,
                     NSWindow.willExitFullScreenNotification, NSWindow.didExitFullScreenNotification,
                     NSWindow.willCloseNotification] {
            center.addObserver(self, selector: #selector(handleWindowEvent), name: name, object: window)
        }
    }

    @objc private func handleWindowEvent(_ event: Notification) {
        onWindowEvent?(event.name)
    }

    @objc func refresh() {
        let frame = window.flatMap(screenFrame)
        if frame != visibleFrame { visibleFrame = frame }
    }

    func lockInteraction() {
        guard let window, interaction == nil, !window.styleMask.contains(.fullScreen) else { return }
        interaction = (window.isMovable, window.styleMask.contains(.resizable))
        window.isMovable = false
        if window.styleMask.contains(.resizable) { window.styleMask.remove(.resizable) }
    }

    func unlockInteraction() {
        guard let interaction else { return }
        self.interaction = nil
        guard let window else { return }
        if interaction.resizable { window.styleMask.insert(.resizable) }
        window.isMovable = interaction.movable
    }

    func setMinimumWidth(_ width: CGFloat) {
        guard let window, window.contentMinSize.width != width else { return }
        window.contentMinSize.width = width
    }

    private func preferredX(for frame: NSRect) -> CGFloat {
        guard let placement, placement.frame.minX == frame.minX,
              placement.frame.width == frame.width else { return frame.minX }
        return placement.preferredX
    }

    func originX(for target: WorkspaceLayout) -> CGFloat {
        guard let window else { return 0 }
        let frame = window.frame
        guard let visibleFrame, target.fullScreenNoteWidth == nil else { return frame.minX }
        let width = frameWidth(for: target, in: window)
        guard width != frame.width, width <= visibleFrame.width else { return frame.minX }
        let preferred = preferredX(for: frame)
        return max(visibleFrame.minX, min(preferred, visibleFrame.maxX - width))
    }

    func recordPlacement(from start: NSRect, movedExternally: Bool) {
        guard let window, !movedExternally else {
            placement = nil
            return
        }
        let preferred = preferredX(for: start)
        placement = window.frame.minX == preferred ? nil : (preferred, window.frame)
    }

    func fits(_ target: WorkspaceLayout, at x: CGFloat? = nil) -> Bool {
        guard let window, let visibleFrame else { return true }
        let width = frameWidth(for: target, in: window)
        guard let x else { return width <= visibleFrame.width }
        return x >= visibleFrame.minX && x + width <= visibleFrame.maxX
    }

    private func frameWidth(for target: WorkspaceLayout, in window: NSWindow) -> CGFloat {
        let content = NSRect(x: 0, y: 0, width: target.contentWidth, height: 0)
        return window.frameRect(forContentRect: content).width
    }
}
