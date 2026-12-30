import CalendarKit
import SwiftUI

extension Color {
    public init(_ rgb: RGB) { self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue) }
}

private struct HollowCalendarsKey: EnvironmentKey {
    static let defaultValue: Set<String>? = nil
}

extension EnvironmentValues {
    /// Set where macOS takes the colors away, as from widgets behind a window:
    /// the calendars whose marks are then hollow, to tell them apart.
    public var hollowCalendars: Set<String>? {
        get { self[HollowCalendarsKey.self] }
        set { self[HollowCalendarsKey.self] = newValue }
    }
}

/// One mark, filled with its calendar's color, or in one color, hollow or grey.
private struct Mark: View {
    @Environment(\.hollowCalendars) private var hollow
    let event: Event
    let width, height: CGFloat

    var body: some View {
        Group {
            if let hollow {
                if event.isHoliday {
                    Capsule().fill(.white.opacity(0.5))
                } else if hollow.contains(event.calendarID) {
                    Capsule().strokeBorder(.white, lineWidth: 1)
                } else {
                    Capsule().fill(.white)
                }
            } else {
                Capsule().fill(Color(event.color))
            }
        }
        .frame(width: width, height: height)
    }
}

/// A line for an event that lasts all day, a dot for one with a time.
public struct EventMark: View {
    let event: Event

    public init(_ event: Event) { self.event = event }

    public var body: some View {
        Mark(event: event, width: event.isBar ? 14 : 7, height: event.isBar ? 3 : 7)
            .frame(width: 14)
    }
}

/// A day's number with its lines and dots.
public struct DayCell: View {
    @Environment(\.hollowCalendars) private var hollow
    let day: MonthGrid.Day
    let isToday: Bool
    let height: CGFloat

    public init(day: MonthGrid.Day, isToday: Bool, height: CGFloat) {
        self.day = day; self.isToday = isToday; self.height = height
    }

    public var body: some View {
        VStack(spacing: 1) {
            Text(verbatim: "\(Calendar.current.component(.day, from: day.date))")
                .font(.system(size: 13, weight: isToday ? .bold : .medium))
                .foregroundStyle(isToday ? AnyShapeStyle(hollow == nil ? .white : .black) : day.isInMonth ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                .frame(width: 22, height: 22)
                .background { if isToday { Circle().fill(hollow == nil ? Color.accentColor : .white) } }
            if !day.bars.isEmpty {
                VStack(spacing: 1) {
                    ForEach(Array(day.bars.enumerated()), id: \.offset) { _, bar in line(bar) }
                }
            }
            if !day.timed.isEmpty { dots(day.timed).frame(height: 5) }
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    @ViewBuilder private func line(_ bar: MonthGrid.Bar?) -> some View {
        let start: CGFloat = bar?.starts == true ? 1.5 : 0, end: CGFloat = bar?.ends == true ? 1.5 : 0
        UnevenRoundedRectangle(topLeadingRadius: start, bottomLeadingRadius: start, bottomTrailingRadius: end, topTrailingRadius: end)
            .fill(color(bar?.event))
            .frame(height: isThin(bar?.event) ? 1 : 3)
            .frame(height: 3)
            .padding(.leading, bar?.starts == true ? 7 : 0)
            .padding(.trailing, bar?.ends == true ? 7 : 0)
    }

    private func color(_ event: Event?) -> Color {
        guard let event else { return .clear }
        return hollow == nil ? Color(event.color) : .white.opacity(event.isHoliday ? 0.5 : 1)
    }

    /// A hollow line would show seams between the days, so it's thin instead.
    private func isThin(_ event: Event?) -> Bool {
        guard let event, let hollow else { return false }
        return !event.isHoliday && hollow.contains(event.calendarID)
    }

    /// A dot for each event in the order of their times; from the fourth on,
    /// the third is longer.
    private func dots(_ events: [Event]) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(events.prefix(3).enumerated()), id: \.offset) { index, event in
                Mark(event: event, width: index == 2 && events.count > 3 ? 11 : 5, height: 5)
            }
        }
    }
}

public struct WeekdayRow: View {
    public init() {}

    public var body: some View {
        var calendar = Calendar.current
        let _ = calendar.locale = EventText.locale
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                Text(verbatim: calendar.veryShortStandaloneWeekdaySymbols[(index + calendar.firstWeekday - 1) % 7])
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}
