import Foundation

public enum Countdown {
    /// How long until a time, to the minute: "5d 15h 40m". Seconds don't
    /// count, so that it turns together with the clock.
    public static func text(from now: Date, to date: Date, calendar: Calendar) -> String {
        let minute = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        let parts = calendar.dateComponents([.day, .hour, .minute], from: minute, to: date)
        let days = parts.day ?? 0, hours = parts.hour ?? 0, minutes = parts.minute ?? 0
        let text = [(days, "d"), (hours, "h"), (minutes, "m")].filter { $0.0 > 0 }.map { "\($0.0)\($0.1)" }
        return text.isEmpty ? "0m" : text.joined(separator: " ")
    }
}
