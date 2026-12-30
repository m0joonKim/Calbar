import CoreGraphics
import EventKit

/// The Mac's calendars, through EventKit.
public final class EventSource: @unchecked Sendable {
    public struct Source: Identifiable, Hashable, Sendable {
        public let id, title, account: String
        public let color: RGB
    }

    public let store = EKEventStore()

    public init() {}

    public static var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    public static var canAsk: Bool { EKEventStore.authorizationStatus(for: .event) == .notDetermined }

    public func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }

    public func calendars() -> [Source] {
        store.calendars(for: .event)
            .map { Source(id: $0.calendarIdentifier, title: $0.title, account: $0.source?.title ?? "", color: Self.rgb($0.cgColor)) }
            .sorted { ($0.account, $0.title) < ($1.account, $1.title) }
    }

    public func events(in interval: DateInterval, hiding hidden: Set<String> = []) -> [Event] {
        let calendars = store.calendars(for: .event).filter { !hidden.contains($0.calendarIdentifier) }
        guard Self.hasAccess, !calendars.isEmpty else { return [] }
        let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: calendars)
        // A shared Google calendar can be there twice, under the account and
        // as a delegate's; its events have the same times and titles.
        var seen = Set<String>()
        return store.events(matching: predicate).compactMap { item in
            guard let start = item.startDate, let end = item.endDate, let calendar = item.calendar else { return nil }
            if item.status == .canceled { return nil }
            let title = item.title ?? ""
            guard seen.insert("\(calendar.title)|\(title)|\(start.timeIntervalSince1970)|\(end.timeIntervalSince1970)").inserted
            else { return nil }
            return Event(id: "\(item.calendarItemIdentifier)|\(start.timeIntervalSince1970)", title: title, start: start, end: end,
                         isAllDay: item.isAllDay, calendarID: calendar.calendarIdentifier, color: Self.rgb(calendar.cgColor),
                         isHoliday: Self.isHoliday(title: calendar.title, isEditable: calendar.allowsContentModifications))
        }
    }

    /// EventKit doesn't say which calendars are of holidays; go by the name.
    static func isHoliday(title: String, isEditable: Bool) -> Bool {
        !isEditable && ["휴일", "holiday", "祝日"].contains { title.localizedCaseInsensitiveContains($0) }
    }

    private static func rgb(_ color: CGColor?) -> RGB {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let parts = color?.converted(to: space, intent: .defaultIntent, options: nil)?.components, parts.count >= 3
        else { return RGB(0.56, 0.56, 0.58) }
        return RGB(parts[0], parts[1], parts[2])
    }
}
