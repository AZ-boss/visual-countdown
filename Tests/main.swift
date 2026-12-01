import Foundation
var checks = 0
func check(_ value: @autoclosure () -> Bool, _ message: String) {
    precondition(value(), message); checks += 1
}
let now = Date(timeIntervalSince1970: 10000)
var timer = Countdown()
check(timer.display == "25:00", "default")
timer.select(0); check(timer.minutes == 1, "lower bound")
timer.select(61); check(timer.minutes == 60 && timer.fraction == 1, "upper bound/full circle")
timer.select(15); check(timer.fraction == 0.25, "quarter dial")
timer.start(now: now)
timer.select(50); check(timer.minutes == 15, "selection locked while running")
timer.update(now: now.addingTimeInterval(30.25))
check(timer.display == "14:30", "round display upward")
timer.pause(now: now.addingTimeInterval(60)); check(timer.remaining == 840 && timer.phase == .paused, "pause")
timer.update(now: now.addingTimeInterval(500)); check(timer.remaining == 840, "paused time stable")
timer.start(now: now.addingTimeInterval(600))
check(timer.deadline == now.addingTimeInterval(1440), "resume deadline")
let data = try JSONEncoder().encode(timer)
var restored = try JSONDecoder().decode(Countdown.self, from: data)
check(restored.update(now: now.addingTimeInterval(1500)), "background/relaunch expiry")
check(restored.phase == .finished && restored.display == "00:00", "finished state")
check(!restored.update(now: now.addingTimeInterval(1600)), "completion once")
restored.start(now: now); check(restored.remaining == 900, "restart after expiry")
restored.reset(); check(restored.phase == .ready && restored.deadline == nil && restored.remaining == 900, "reset")
restored.select(1); restored.start(now: now)
restored.pause(now: now.addingTimeInterval(70)); check(restored.phase == .finished, "pause at expiry")
for minute in 1...60 {
    var sample = Countdown(); sample.select(minute)
    check(sample.remaining == Double(minute*60), "minute selection")
    sample.start(now: now); sample.update(now: now.addingTimeInterval(0.5))
    check(sample.remaining == Double(minute*60)-0.5, "accurate elapsed time")
}
print("Passed \(checks) countdown checks")

check(DialSelection.minutes(x: 0, y: -1) == 60, "top seam")
check(DialSelection.minutes(x: 1, y: 0) == 15, "right")
check(DialSelection.minutes(x: 0, y: 1) == 30, "bottom")
check(DialSelection.minutes(x: -1, y: 0) == 45, "left")
for minute in 1...60 {
    let angle = Double(minute) * .pi / 30
    check(DialSelection.minutes(x: sin(angle), y: -cos(angle)) == minute, "dial minute mapping")
}
print("Passed \(checks) total checks including dial selection")
