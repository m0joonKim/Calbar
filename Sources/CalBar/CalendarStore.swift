import AppKit
import CalendarKit
import EventKit
import Observation
import WidgetKit

struct MonthPage: Identifiable {
    let id: Int
    let grid: MonthGrid
}

/// The calendar's events and the time, for the panel and the menu bar.
@MainActor @Observable
final class CalendarStore {
    private(set) var now = Date()
    private(set) var hasAccess = EventSource.hasAccess
    private(set) var calendars: [EventSource.Source] = []
    /// The month in the panel, as any date in it.
    private(set) var month = Date()
    private(set) var grid: MonthGrid
    var isChoosingYear = false
    /// Where the month shown is in the strip of months turned through, and
    /// those still sliding out of sight.
    private(set) var page = 0
    private(set) var leaving: [MonthPage] = []
    @ObservationIgnored private var settling: Task<Void, Never>?
    static let turnDuration = 0.3
    /// What the longest month takes, for all: the panel keeps its size, and
    /// what's under the days its place, as the months go by.
    static let weeks = 6
    var isShowingToday: Bool { calendar.isDate(month, equalTo: now, toGranularity: .month) }
    /// From today through the next two weeks.
    private(set) var upcoming: [Event] = []
    private(set) var hiddenCalendars = Set(UserDefaults.standard.stringArray(forKey: CalendarStore.hiddenKey) ?? [])
    var format: MenuBarFormat { didSet { save() } }

    private static let hiddenKey = "hiddenCalendars", formatKey = "menuBarFormat"
    @ObservationIgnored private let source = EventSource()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var pendingReload: Task<Void, Never>?

    var calendar: Calendar { .current }

    init() {
        format = UserDefaults.standard.data(forKey: Self.formatKey)
            .flatMap { try? JSONDecoder().decode(MenuBarFormat.self, from: $0) } ?? MenuBarFormat()
        grid = MonthGrid(month: Date(), events: [], calendar: .current, minWeeks: Self.weeks)
    }

    func start() {
        let center = NotificationCenter.default
        for name in [Notification.Name.EKEventStoreChanged, .NSCalendarDayChanged, .NSSystemTimeZoneDidChange, NSLocale.currentLocaleDidChangeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleReload() }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        }
        reload()
        if EventSource.canAsk { requestAccess() }
    }

    func requestAccess() {
        guard EventSource.canAsk else {
            SystemSettings.open("com.apple.preference.security?Privacy_Calendars")
            return
        }
        NSApp.activate()
        Task {
            _ = await source.requestAccess()
            reload()
        }
    }

    // MARK: Events

    /// Syncing sends many changes in a row; reads once they settle.
    private func scheduleReload() {
        pendingReload?.cancel()
        pendingReload = Task {
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled { reload() }
        }
    }

    func reload() {
        now = Date()
        #if DEBUG
        if keepsSamples { return loadSamples() }
        #endif
        hasAccess = EventSource.hasAccess
        calendars = hasAccess ? source.calendars() : []
        let today = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 15, to: today) ?? today
        upcoming = source.events(in: DateInterval(start: today, end: end), hiding: hiddenCalendars)
        reloadMonth()
        updateWidgets(from: today)
    }

    /// Saves this month and the next weeks for the widgets, if they changed.
    private func updateWidgets(from today: Date) {
        let month = MonthGrid.interval(month: today, calendar: calendar)
        let end = calendar.date(byAdding: .day, value: 45, to: today) ?? month.end
        let events = source.events(in: DateInterval(start: month.start, end: max(month.end, end)), hiding: hiddenCalendars)
        if WidgetData(events: events, hasAccess: hasAccess).save() { WidgetCenter.shared.reloadAllTimelines() }
    }

    private func reloadMonth() {
        let interval = MonthGrid.interval(month: month, calendar: calendar, minWeeks: Self.weeks)
        grid = MonthGrid(month: month, events: source.events(in: interval, hiding: hiddenCalendars), calendar: calendar, minWeeks: Self.weeks)
    }

    /// Goes to the month before or after, sliding from one to the other.
    func turnMonth(by offset: Int) {
        let left = MonthPage(id: page, grid: grid)
        moveMonth(by: offset)
        page += offset
        leaving = leaving.filter { $0.id != left.id && $0.id != page } + [left]
        settling?.cancel()
        settling = Task {
            try? await Task.sleep(for: .seconds(Self.turnDuration + 0.1))
            if !Task.isCancelled { leaving = [] }
        }
    }

    func moveMonth(by offset: Int) {
        guard let first = calendar.dateInterval(of: .month, for: month)?.start,
              let date = calendar.date(byAdding: .month, value: offset, to: first) else { return }
        month = date
        reloadMonth()
    }

    /// Goes to another month of the year shown, or the same one of another year.
    func showMonth(_ number: Int? = nil, year: Int? = nil) {
        var parts = calendar.dateComponents([.era, .year, .month], from: month)
        parts.month = number ?? parts.month
        parts.year = year ?? parts.year
        guard let date = calendar.date(from: parts) else { return }
        month = date
        reloadMonth()
    }

    func showToday() {
        isChoosingYear = false
        month = now
        reloadMonth()
    }

    func setShown(_ id: String, _ isShown: Bool) {
        if isShown { hiddenCalendars.remove(id) } else { hiddenCalendars.insert(id) }
        UserDefaults.standard.set(Array(hiddenCalendars), forKey: Self.hiddenKey)
        reload()
    }

    /// Today and the three days after.
    var agenda: [(date: Date, events: [Event])] {
        (0..<4).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now)) }
            .map { ($0, upcoming.on($0, calendar: calendar)) }
    }

    /// What's on now or comes next, of the events with a time.
    var next: Event? {
        upcoming.filter { !$0.isBar && $0.end > now }.min { ($0.start, $0.end) < ($1.start, $1.end) }
    }

    var isTodayFilled: Bool { format.isFilled(by: upcoming.on(now, calendar: calendar)) }

    // MARK: Time

    /// Follows the clock to the minute, only while the panel is open: closed,
    /// nothing shows the time, and a new day is announced by macOS.
    func setFollowsClock(_ isOn: Bool) {
        timer?.invalidate()
        timer = nil
        guard isOn, let next = calendar.nextDate(after: Date(), matching: DateComponents(second: 0), matchingPolicy: .nextTime) else { return }
        let timer = Timer(fire: next, interval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.now = Date() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(format), forKey: Self.formatKey)
    }

    #if DEBUG
    /// Whether to show the samples whenever the events would be read.
    @ObservationIgnored var keepsSamples = false

    /// Made-up events, for the snapshots.
    func loadSamples() {
        hasAccess = true
        let today = calendar.startOfDay(for: now)
        func event(_ day: Int, _ hour: Int?, _ title: String, _ color: RGB, days: Int = 1, holiday: Bool = false) -> Event {
            let start = calendar.date(byAdding: .day, value: day, to: today)!.addingTimeInterval(Double(hour ?? 0) * 3600)
            return Event(id: "\(day)\(title)", title: title, start: start, end: start.addingTimeInterval(hour == nil ? Double(days) * 86_400 - 1 : 3600),
                         isAllDay: hour == nil, color: color, isHoliday: holiday)
        }
        let shared = RGB(1, 0.71, 0.62), own = RGB(0.54, 0.72, 0.94), grey = RGB(0.6, 0.6, 0.62)
        let samples = [event(0, 12, "점심 샤브샤브", shared), event(0, 23, "저녁 약속", shared), event(1, nil, "섣달 그믐날", grey, holiday: true),
                       event(2, nil, "새해 첫날", grey, holiday: true), event(2, 13, "가족 점심", own), event(-8, 18, "초밥", shared),
                       event(-15, nil, "학회", own, days: 3), event(-14, 18, "학회 만찬", own), event(-11, nil, "부산 여행", shared, days: 3),
                       event(-19, 8, "세미나", own), event(-19, 10, "보고서 마감", own), event(-19, 19, "영화", shared),
                       event(-6, 9, "회의 1", own), event(-6, 10, "회의 2", own), event(-6, 11, "회의 3", own), event(-6, 19, "회식", shared)]
        upcoming = samples.filter { $0.end > today }
        grid = MonthGrid(month: month, events: samples, calendar: calendar, minWeeks: Self.weeks)
    }
    #endif
}
