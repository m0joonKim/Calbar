import Foundation

public struct RGB: Hashable, Codable, Sendable {
    public var red, green, blue: Double
    public init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red; self.green = green; self.blue = blue
    }
}

public struct Event: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    public var calendarID: String
    public var color: RGB
    public var isHoliday: Bool

    public init(id: String, title: String, start: Date, end: Date, isAllDay: Bool = false,
                calendarID: String = "", color: RGB = RGB(0.5, 0.5, 0.5), isHoliday: Bool = false) {
        self.id = id; self.title = title; self.start = start; self.end = end
        self.isAllDay = isAllDay; self.calendarID = calendarID; self.color = color; self.isHoliday = isHoliday
    }

    /// Whether it's drawn as a line rather than a dot: it lasts all day, or
    /// for a day or longer.
    public var isBar: Bool { isAllDay || end.timeIntervalSince(start) >= 86_400 }

    /// A line is on every day it touches; a dot only on the day it starts,
    /// even if it runs past midnight.
    public func isOn(_ day: Date, calendar: Calendar) -> Bool {
        let from = calendar.startOfDay(for: day)
        guard let to = calendar.date(byAdding: .day, value: 1, to: from) else { return false }
        if start >= from && start < to { return true }
        return isBar && start < from && end > from
    }
}

extension Sequence where Element == Event {
    /// The day's events: lines first, then by time.
    public func on(_ day: Date, calendar: Calendar) -> [Event] {
        filter { $0.isOn(day, calendar: calendar) }.sorted {
            if $0.isBar != $1.isBar { return $0.isBar }
            return ($0.start, $0.title) < ($1.start, $1.title)
        }
    }
}
