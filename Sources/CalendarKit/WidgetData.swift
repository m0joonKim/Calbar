import Foundation

/// What the app leaves for its widgets in its own settings, which their
/// sandbox lets them read. They then need no calendar permission themselves.
public struct WidgetData: Codable, Equatable, Sendable {
    public static let appID = "io.github.calbar.CalBar"
    private static let key = "widgetData"

    public var events: [Event]
    public var hasAccess: Bool

    public init(events: [Event], hasAccess: Bool) {
        self.events = events; self.hasAccess = hasAccess
    }

    /// Returns whether it differs from what was there.
    public func save(to defaults: UserDefaults = .standard) -> Bool {
        if Self.load(from: defaults) == self { return false }
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
        return true
    }

    public static func load(from defaults: UserDefaults? = UserDefaults(suiteName: appID)) -> WidgetData? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetData.self, from: $0) }
    }

    /// A link to a day, for the app to open.
    public static func url(for day: Date) -> URL {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
        return URL(string: String(format: "calbar:%04d-%02d-%02d", parts.year!, parts.month!, parts.day!))!
    }

    public static func day(_ url: URL) -> Date? {
        guard url.scheme == "calbar" else { return nil }
        let parts = url.absoluteString.dropFirst("calbar:".count).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
