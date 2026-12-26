import AppKit
import Observation

/// Owns one transition. AppKit may round frames, so compare each new frame
/// with the last frame AppKit actually applied.
@MainActor
@Observable
final class WorkspacePaneAnimator {
    let original: WorkspaceLayout
    @ObservationIgnored private var targetFrame: NSRect
    @ObservationIgnored private var startFrame: NSRect
    @ObservationIgnored private var lastFrame: NSRect
    @ObservationIgnored private var timer: Timer?
    private var fraction: CGFloat = 0

    init(original: WorkspaceLayout, frame: NSRect, target: NSRect) {
        self.original = original
        startFrame = frame
        lastFrame = frame
        targetFrame = target
    }

    func start(duration: TimeInterval, tick: @escaping @MainActor (Double) -> Void) {
        let start = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard self != nil else {
                    timer.invalidate()
                    return
                }
                tick((ProcessInfo.processInfo.systemUptime - start) / duration)
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func interpolate(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        start + (end - start) * fraction
    }

    enum Result { case running, completed, resized, rejected }

    func advance(to progress: Double, window: NSWindow, targetWidth: CGFloat) -> Result {
        let current = window.frame
        guard current.width == lastFrame.width else { return .resized }

        // Preserve independent changes to position and height while animating width.
        let dx = current.minX - lastFrame.minX
        startFrame.origin.x += dx
        targetFrame.origin.x += dx
        startFrame.origin.y = current.minY
        startFrame.size.height = current.height
        let t = min(1, max(0, progress))
        fraction = t * t * (3 - 2 * t)
        var frame = startFrame
        frame.origin.x = interpolate(startFrame.minX, targetFrame.minX)
        frame.size.width = interpolate(startFrame.width, targetFrame.width)
        window.setFrame(frame, display: false, animate: false)
        lastFrame = window.frame
        guard t == 1 else { return .running }
        guard abs(window.contentRect(forFrameRect: lastFrame).width - targetWidth) <= 0.5 else {
            window.setFrame(startFrame, display: false, animate: false)
            return .rejected
        }
        return .completed
    }
}
