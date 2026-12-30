import CalendarKit
import CalendarUI
import SwiftUI
import WidgetKit

@main
struct CalBarWidgets: WidgetBundle {
    var body: some Widget { CalendarWidget() }
}

struct CalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Calendar", provider: Provider()) { entry in
            CalendarWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color(nsColor: .windowBackgroundColor) }
        }
        .configurationDisplayName("Calendar")
        .description("What's next, the coming days, or the month.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let data: WidgetData
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, data: WidgetData(events: [], hasAccess: true))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, data: load()))
    }

    /// Changes as events end and days begin; the app asks for a new one when
    /// the calendar changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let data = load(), now = Date(), calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let days = (1...3).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let ends = data.events.filter { !$0.isBar }.map(\.end).filter { $0 > now && $0 < days[2] }
        let dates = [now] + Set(days + ends).sorted()
        completion(Timeline(entries: dates.map { Entry(date: $0, data: data) }, policy: .atEnd))
    }

    private func load() -> WidgetData { WidgetData.load() ?? WidgetData(events: [], hasAccess: false) }
}

struct CalendarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: Entry
    private var calendar: Calendar { .current }

    var body: some View {
        Group {
            if entry.data.hasAccess {
                switch family {
                case .systemSmall: small
                case .systemMedium: medium
                default: large
                }
            } else {
                Text("Open CalBar to show your events.").font(.callout).foregroundStyle(.secondary)
            }
        }
        .widgetURL(WidgetData.url(for: entry.date))
        .environment(\.hollowCalendars, renderingMode == .fullColor ? nil : hollow)
    }

    /// Every other calendar, but for the holidays, which are grey.
    private var hollow: Set<String> {
        let ids = Set(entry.data.events.filter { !$0.isHoliday }.map(\.calendarID)).sorted()
        return Set(ids.enumerated().filter { $0.offset % 2 == 1 }.map(\.element))
    }

    private var next: Event? {
        entry.data.events.filter { !$0.isBar && $0.end > entry.date }.min { ($0.start, $0.end) < ($1.start, $1.end) }
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: entry.date.formatted(.dateTime.weekday(.abbreviated).locale(EventText.locale)))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(verbatim: "\(calendar.component(.day, from: entry.date))").font(.system(size: 36, weight: .bold))
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            today
            Spacer(minLength: 4)
            if let next {
                HStack(spacing: 4) {
                    EventMark(next)
                    Text(verbatim: EventText.title(next)).font(.system(size: 13, weight: .bold)).lineLimit(1)
                }
                .padding(.leading, -3)
                Text(verbatim: when(next)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).padding(.leading, 15)
            } else {
                Text("Nothing coming up").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 14) {
            today.frame(maxHeight: .infinity, alignment: .top).frame(width: 60, alignment: .leading)
            VStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { offset in
                    agendaRow(offset, nameWidth: 46).frame(maxHeight: .infinity)
                }
            }
        }
    }

    private var large: some View {
        let grid = MonthGrid(month: entry.date, events: entry.data.events, calendar: calendar)
        return VStack(spacing: 0) {
            HStack {
                Text(verbatim: entry.date.formatted(.dateTime.month(.wide).locale(EventText.locale))).font(.system(size: 14, weight: .bold))
                Spacer()
                Text(verbatim: EventText.day(entry.date)).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .padding(.bottom, 4)
            WeekdayRow().frame(height: 16)
            ForEach(grid.weeks, id: \.first?.date) { week in
                HStack(spacing: 0) {
                    ForEach(week) { day in
                        Link(destination: WidgetData.url(for: day.date)) {
                            DayCell(day: day, isToday: calendar.isDate(day.date, inSameDayAs: entry.date), height: grid.weeks.count > 5 ? 34 : 39)
                        }
                    }
                }
            }
            Divider().padding(.vertical, 5)
            ForEach(0..<4, id: \.self) { agendaRow($0, nameWidth: 66).frame(maxHeight: .infinity) }
        }
    }

    /// A day's first event still to come, and how many more there are.
    private func agendaRow(_ offset: Int, nameWidth: CGFloat) -> some View {
        let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: entry.date)) ?? entry.date
        let events = entry.data.events.on(day, calendar: calendar).filter { $0.isBar || $0.end > entry.date }
        let first = events.first { !$0.isHoliday } ?? events.first
        return Link(destination: WidgetData.url(for: day)) {
            HStack(spacing: 6) {
                Text(verbatim: offset == 0 ? "Today" : day.formatted(.dateTime.weekday(.abbreviated).locale(EventText.locale)) + " \(calendar.component(.day, from: day))")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: nameWidth, alignment: .leading)
                if let first {
                    EventMark(first)
                    Text(verbatim: EventText.title(first)).lineLimit(1)
                    if events.count > 1 { Text(verbatim: "+\(events.count - 1)").foregroundStyle(.secondary) }
                    Spacer(minLength: 2)
                    Text(verbatim: first.isBar ? "all-day" : EventText.time(first.start)).monospacedDigit().foregroundStyle(.secondary)
                } else {
                    Text("No events").foregroundStyle(.secondary).padding(.leading, 20)
                    Spacer(minLength: 0)
                }
            }
            .font(.system(size: 12.5))
        }
    }

    private func when(_ event: Event) -> String {
        let time = EventText.time(event.start)
        return calendar.isDate(event.start, inSameDayAs: entry.date) ? "\(time) – \(EventText.time(event.end))" : "\(EventText.day(event.start)) · \(time)"
    }
}
