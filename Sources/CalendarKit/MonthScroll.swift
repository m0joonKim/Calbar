import Foundation

/// Turns scrolling into months: one for each swipe, however long it is, or
/// for each turn of a mouse's wheel.
public struct MonthScroll: Sendable {
    public enum Phase: Sendable {
        /// Fingers come down on the trackpad, move, and leave it.
        case began, moved, ended
        /// What rolls on after they've left.
        case momentum
        /// A wheel, which has no beginning or end.
        case wheel
    }

    /// How far fingers go, in points, before the month turns.
    static let distance = 30.0
    static let wheelPause = 0.2

    private var x = 0.0, y = 0.0
    private var hasTurned = false
    private var lastWheel = -Double.infinity

    public init() {}

    /// Takes in one event, and returns 1 for the next month, -1 for the one
    /// before, or 0. Content that moves up brings what's below it: the next.
    public mutating func turn(x dx: Double, y dy: Double, phase: Phase, time: Double) -> Int {
        switch phase {
        case .momentum: return 0
        case .wheel:
            // A quick turn sends several events.
            guard dy != 0, abs(dy) > abs(dx), time - lastWheel >= Self.wheelPause else { return 0 }
            lastWheel = time
            return dy < 0 ? 1 : -1
        case .began: (x, y, hasTurned) = (0, 0, false)
        case .moved, .ended: break
        }
        x += dx
        y += dy
        guard !hasTurned, abs(y) >= Self.distance, abs(y) > abs(x) else { return 0 }
        hasTurned = true
        return y < 0 ? 1 : -1
    }
}
