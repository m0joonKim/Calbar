import CalendarKit
import Foundation

/// The app's own words are in English, so its dates are too.
public enum EventText {
    public static let locale = Locale(identifier: "en_US")

    public static func title(_ event: Event) -> String { event.title.isEmpty ? "Untitled" : event.title }
    public static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().locale(locale))
    }
    /// A month's name by its number, from 1.
    public static func month(_ number: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.standaloneMonthSymbols[number - 1]
    }
    public static func time(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}
