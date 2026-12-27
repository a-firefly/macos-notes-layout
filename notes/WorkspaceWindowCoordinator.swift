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
    private(set) var availableFrameWidth: CGFloat?

    init(screenFrame: @escaping @MainActor (NSWindow) -> NSRect?) {
        self.screenFrame = screenFrame
    }

    func attach(to window: NSWindow?, onContentLayout: @escaping @MainActor () -> Void,
                onWindowEvent: @escaping @MainActor (Notification.Name) -> Void) {
        unlockInteraction()
        let center = NotificationCenter.default
        center.removeObserver(self)
        contentObservation = nil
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
        let available = window.flatMap { window in
            screenFrame(window).map { screen in
                max(0, screen.maxX - max(screen.minX, window.frame.minX))
            }
        }
        if available != availableFrameWidth { availableFrameWidth = available }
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

    // Reserve room once at launch. Subsequent pane toggles keep the left edge fixed.
    func reserveSpaceForInspector(_ layout: WorkspaceLayout) {
        guard !layout.inspectorVisible, let window, !window.styleMask.contains(.fullScreen),
              let screen = screenFrame(window) else { return }
        let target = layout.toggling(.inspector)
        guard target.contentWidth > layout.contentWidth else { return }
        let x = screen.maxX - frameWidth(for: target, in: window)
        guard x >= screen.minX, x < window.frame.minX else { return }
        window.setFrameOrigin(NSPoint(x: x, y: window.frame.minY))
        refresh()
    }

    func fits(_ target: WorkspaceLayout) -> Bool {
        guard let window, let availableFrameWidth else { return true }
        return frameWidth(for: target, in: window) <= availableFrameWidth
    }

    private func frameWidth(for target: WorkspaceLayout, in window: NSWindow) -> CGFloat {
        let content = NSRect(x: 0, y: 0, width: target.contentWidth, height: 0)
        return window.frameRect(forContentRect: content).width
    }
}
