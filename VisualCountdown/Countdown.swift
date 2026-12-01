import Foundation

struct Countdown: Codable {
    enum Phase: String, Codable { case ready, running, paused, finished }
    private(set) var minutes = 25
    private(set) var remaining: TimeInterval = 1500
    private(set) var deadline: Date?
    private(set) var phase: Phase = .ready

    mutating func select(_ value: Int) {
        guard phase == .ready || phase == .finished else { return }
        minutes = min(60, max(1, value)); reset()
    }
    mutating func start(now: Date) {
        guard phase != .running else { return }
        if phase == .finished { remaining = Double(minutes * 60) }
        deadline = now.addingTimeInterval(remaining); phase = .running
    }
    @discardableResult mutating func update(now: Date) -> Bool {
        guard phase == .running, let deadline else { return false }
        remaining = max(0, deadline.timeIntervalSince(now))
        if remaining == 0 { phase = .finished; self.deadline = nil; return true }
        return false
    }
    mutating func pause(now: Date) {
        guard phase == .running else { return }
        update(now: now)
        if phase == .running { phase = .paused; deadline = nil }
    }
    mutating func reset() {
        remaining = Double(minutes * 60); deadline = nil; phase = .ready
    }
    var fraction: Double { min(1, max(0, remaining / 3600)) }
    var display: String {
        let seconds = Int(ceil(remaining))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

/// Clockwise from twelve o'clock; the top seam selects a full 60 minutes.
enum DialSelection {
    static func minutes(x: Double, y: Double) -> Int {
        let angle = (atan2(x, -y) + 2 * Double.pi).truncatingRemainder(dividingBy: 2 * Double.pi)
        let minute = Int((angle / (2 * Double.pi) * 60).rounded())
        return minute == 0 ? 60 : min(60, max(1, minute))
    }
}
