import Foundation

/// How the menu bar item shows the date.
public struct MenuBarFormat: Codable, Equatable, Sendable {
    public enum Style: String, Codable, CaseIterable, Sendable { case text, dayPage, icon }

    public enum Part: String, Codable, CaseIterable, Identifiable, Sendable {
        case month, day, weekday
        public var id: String { rawValue }

        /// The ways to write it, as a date pattern and its language.
        public var forms: [Form] {
            switch self {
            case .month: [Form("M월", "ko"), Form("M.", "en"), Form("M/", "en"), Form("MMM", "en"), Form("MMMM", "en"), Form("M月", "ja")]
            case .day: [Form("d일", "ko"), Form("d", "en"), Form("d日", "ja")]
            case .weekday: [Form("EEEEE", "ko"), Form("(EEEEE)", "ko"), Form("EEEE", "ko"), Form("EEE", "en"),
                            Form("EEEE", "en"), Form("EEEEE", "ja"), Form("(EEEEE)", "ja")]
            }
        }
    }

    public struct Form: Codable, Hashable, Sendable {
        public var pattern, language: String

        public init(_ pattern: String, _ language: String) {
            self.pattern = pattern; self.language = language
        }

        public func string(from date: Date, timeZone: TimeZone = .current) -> String {
            Self.formatter(pattern, language, timeZone).string(from: date)
        }

        /// Kept, as making one costs far more than using it.
        private static func formatter(_ pattern: String, _ language: String, _ timeZone: TimeZone) -> DateFormatter {
            let key = "\(language) \(timeZone.identifier) \(pattern)" as NSString
            if let formatter = formatters.object(forKey: key) { return formatter }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: language)
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = timeZone
            formatter.dateFormat = pattern
            formatters.setObject(formatter, forKey: key)
            return formatter
        }

        private nonisolated(unsafe) static let formatters = NSCache<NSString, DateFormatter>()
    }

    public var style: Style = .text
    public var order: [Part] = [.month, .day, .weekday]
    public var hidden: Set<Part> = []
    public var forms: [Part: Form] = [:]
    /// Whether a day with only holidays counts as having events.
    public var fillsOnHolidays = false

    public init() {}

    public func form(of part: Part) -> Form { forms[part] ?? part.forms[0] }

    /// Hides or shows a part; the last one shown stays.
    public mutating func setShown(_ part: Part, _ isShown: Bool) {
        if isShown { hidden.remove(part) } else if order.filter({ !hidden.contains($0) }) != [part] { hidden.insert(part) }
    }

    public mutating func move(_ part: Part, by offset: Int) {
        guard let from = order.firstIndex(of: part), order.indices.contains(from + offset) else { return }
        order.swapAt(from, from + offset)
    }

    /// The date in the chosen parts and order. A form ending in a dot or a
    /// slash joins the next part without a space, and drops it at the end.
    public func text(for date: Date, timeZone: TimeZone = .current) -> String {
        var text = ""
        for part in order where !hidden.contains(part) {
            if let last = text.last, last != ".", last != "/" { text += " " }
            text += form(of: part).string(from: date, timeZone: timeZone)
        }
        if let last = text.last, last == "." || last == "/" { text.removeLast() }
        return text
    }

    public func isFilled(by events: [Event]) -> Bool {
        events.contains { fillsOnHolidays || !$0.isHoliday }
    }
}
