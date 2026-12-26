import AppKit
import Observation

/// Tracks the window hosting this workspace, including changes to its current display.
@MainActor
@Observable
final class WorkspaceWindowCoordinator: NSObject {
    @ObservationIgnored private(set) weak var window: NSWindow?
    @ObservationIgnored private var contentObservation: NSKeyValueObservation?
    private let screenFrame: @MainActor (NSWindow) -> NSRect?
    private(set) var availableFrameWidth: CGFloat?
    private(set) var fullScreen = false

    init(screenFrame: @escaping @MainActor (NSWindow) -> NSRect?) {
        self.screenFrame = screenFrame
    }

    func attach(to window: NSWindow?, onContentLayout: @escaping @MainActor () -> Void) {
        let center = NotificationCenter.default
        center.removeObserver(self)
        contentObservation = nil
        self.window = window
        defer { refresh() }
        guard let window else { return }

        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        contentObservation = window.observe(\.contentLayoutRect, options: [.new]) { _, _ in
            MainActor.assumeIsolated { onContentLayout() }
        }
        for name in [NSWindow.didMoveNotification, NSWindow.didChangeScreenNotification,
                     NSWindow.didEnterFullScreenNotification,
                     NSWindow.didExitFullScreenNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: window)
        }
        center.addObserver(self, selector: #selector(refresh),
                           name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc func refresh() {
        fullScreen = window?.styleMask.contains(.fullScreen) ?? false
        guard let window, let screen = screenFrame(window) else {
            availableFrameWidth = nil
            return
        }
        // Both panes grow to the right from the window's current left edge.
        availableFrameWidth = max(0, screen.maxX - max(screen.minX, window.frame.minX))
    }

    func setMinimumWidth(_ width: CGFloat) {
        guard let window, window.contentMinSize.width != width else { return }
        window.contentMinSize.width = width
    }

    func frameWidth(for target: WorkspaceLayout) -> CGFloat {
        let content = NSRect(x: 0, y: 0, width: target.contentWidth, height: 0)
        return window?.frameRect(forContentRect: content).width ?? target.contentWidth
    }
}
