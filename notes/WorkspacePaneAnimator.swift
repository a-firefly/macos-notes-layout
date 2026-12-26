import AppKit
import Observation

/// Owns one transition. AppKit may round frames, so compare each new frame
/// with the last frame AppKit actually applied.
@MainActor
@Observable
final class WorkspacePaneAnimator {
    let original: WorkspaceLayout
    private let startWidth: CGFloat
    private let endWidth: CGFloat
    @ObservationIgnored private var lastWidth: CGFloat
    @ObservationIgnored private var timer: Timer?
    private var fraction: CGFloat = 0

    init(original: WorkspaceLayout, startWidth: CGFloat, endWidth: CGFloat) {
        self.original = original
        self.startWidth = startWidth
        self.endWidth = endWidth
        lastWidth = startWidth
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
        // Only animate width. A user move or height change remains in effect.
        var frame = window.frame
        guard frame.width == lastWidth else { return .resized }

        let t = min(1, max(0, progress))
        fraction = t * t * (3 - 2 * t)
        frame.size.width = interpolate(startWidth, endWidth)
        window.setFrame(frame, display: false, animate: false)
        lastWidth = window.frame.width
        guard t == 1 else { return .running }
        guard abs(window.contentRect(forFrameRect: window.frame).width - targetWidth) <= 0.5 else {
            frame.size.width = startWidth
            window.setFrame(frame, display: false, animate: false)
            return .rejected
        }
        return .completed
    }
}
