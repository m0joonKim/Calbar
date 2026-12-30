import Foundation

/// A month in whole weeks, with what to draw under each day.
public struct MonthGrid: Sendable {
    /// One day's piece of a line.
    public struct Bar: Hashable, Sendable {
        public let event: Event
        /// Whether the event starts or ends here, so the line's end is round.
        public let starts, ends: Bool
    }

    public struct Day: Identifiable, Sendable {
        public let date: Date
        public let isInMonth: Bool
        public let events: [Event]
        /// Top to bottom; nil where a line of another day needs the place.
        public let bars: [Bar?]
        /// The events with a time, in order.
        public var timed: [Event] { events.filter { !$0.isBar } }
        public var id: Date { date }
    }

    public static let maxBars = 2
    public let weeks: [[Day]]

    /// As many weeks as the month needs, or more of what follows it.
    public init(month: Date, events: [Event], calendar: Calendar, minWeeks: Int = 1) {
        let interval = Self.interval(month: month, calendar: calendar, minWeeks: minWeeks)
        var weeks: [[Day]] = []
        var first = interval.start
        while first < interval.end {
            let dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
            weeks.append(Self.week(dates, month: month, events: events, calendar: calendar))
            guard let next = calendar.date(byAdding: .day, value: 7, to: first) else { break }
            first = next
        }
        self.weeks = weeks
    }

    /// The whole weeks that hold the month.
    public static func interval(month: Date, calendar: Calendar, minWeeks: Int = 1) -> DateInterval {
        let days = calendar.dateInterval(of: .month, for: month)!
        let start = calendar.dateInterval(of: .weekOfMonth, for: days.start)?.start ?? days.start
        // `weekOfMonth` can stop at the month's edge; go by the weekday.
        let lead = (calendar.component(.weekday, from: days.start) - calendar.firstWeekday + 7) % 7
        let first = calendar.date(byAdding: .day, value: -lead, to: days.start) ?? start
        let count = lead + (calendar.dateComponents([.day], from: days.start, to: days.end).day ?? 31)
        let end = calendar.date(byAdding: .day, value: max((count + 6) / 7, minWeeks) * 7, to: first) ?? days.end
        return DateInterval(start: first, end: end)
    }

    private static func week(_ dates: [Date], month: Date, events: [Event], calendar: Calendar) -> [Day] {
        let daily = dates.map { events.on($0, calendar: calendar) }
        // Each line keeps its place through the week, so it doesn't break.
        var lanes = [[Bar?]](repeating: Array(repeating: nil, count: 7), count: maxBars)
        var seen = Set<Event>()
        let bars = daily.flatMap { $0 }.filter { $0.isBar && seen.insert($0).inserted }
            .sorted { ($0.start, $1.end) < ($1.start, $0.end) }
        for event in bars {
            let covered = (0..<7).filter { daily[$0].contains(event) }
            guard let lane = lanes.indices.first(where: { lane in covered.allSatisfy { lanes[lane][$0] == nil } })
            else { continue }
            for index in covered {
                let next = calendar.date(byAdding: .day, value: 1, to: dates[index])!
                lanes[lane][index] = Bar(event: event, starts: event.start >= dates[index], ends: event.end <= next)
            }
        }
        return dates.indices.map { index in
            var column = lanes.map { $0[index] }
            while let last = column.last, last == nil { column.removeLast() }
            return Day(date: dates[index],
                       isInMonth: calendar.isDate(dates[index], equalTo: month, toGranularity: .month),
                       events: daily[index], bars: column)
        }
    }
}
