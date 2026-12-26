import AppKit
import Observation

/// Tracks the window hosting this workspace, including changes to its current display.
@MainActor
@Observable
final class WorkspaceWindowCoordinator: NSObject {
    @ObservationIgnored private(set) weak var window: NSWindow?
    @ObservationIgnored private var contentObservation: NSKeyValueObservation?
    private let screenFrame: @MainActor (NSWindow) -> NSRect?
    private(set) var visibleScreen: NSRect?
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
        for name in [NSWindow.didChangeScreenNotification, NSWindow.didEnterFullScreenNotification,
                     NSWindow.didExitFullScreenNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: window)
        }
        center.addObserver(self, selector: #selector(refresh),
                           name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc func refresh() {
        visibleScreen = window.flatMap(screenFrame)
        fullScreen = window?.styleMask.contains(.fullScreen) ?? false
    }

    func setMinimumWidth(_ width: CGFloat) {
        guard let window, window.contentMinSize.width != width else { return }
        window.contentMinSize.width = width
    }

    func frame(for target: WorkspaceLayout, pane: WorkspacePane, in window: NSWindow) -> NSRect {
        var frame = window.frame
        let oldWidth = frame.width
        let content = NSRect(x: 0, y: 0, width: target.contentWidth, height: 0)
        frame.size.width = window.frameRect(forContentRect: content).width
        if pane == .navigator { frame.origin.x -= frame.width - oldWidth }
        if let screen = visibleScreen {
            // During a multi-step collapse the window may still be wider than the display.
            frame.origin.x = max(screen.minX, min(frame.minX, screen.maxX - frame.width))
        }
        return frame
    }
}
