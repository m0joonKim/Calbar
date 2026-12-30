import CalendarKit
import CalendarUI
import SwiftUI

/// The panel that opens from the menu bar.
struct PanelView: View {
    @Environment(CalendarStore.self) private var store
    /// Whether the contents have settled in after the panel opened.
    @State private var isShown = false

    var body: some View {
        PanelContents()
            // Revealed from the top down, as in Ultrabar.
            .mask(alignment: .top) {
                Rectangle().scaleEffect(x: 1, y: isShown ? 1 : 0, anchor: .top)
            }
            .opacity(isShown ? 1 : 0.4)
            .background(PanelWindowEvents(
                onShow: {
                    guard !isShown else { return }
                    store.reload()
                    store.setFollowsClock(true)
                    withAnimation(.smooth(duration: 0.4)) { isShown = true }
                },
                onHide: {
                    isShown = false
                    store.setFollowsClock(false)
                    store.showToday()
                }
            ))
    }
}

struct PanelContents: View {
    @Environment(CalendarStore.self) private var store
    /// The day under the pointer, whose events take the agenda's place.
    @State var hovered: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NextEventHeader()
            if store.hasAccess {
                MonthSection(hovered: $hovered)
                EventList(hovered: hovered)
            } else {
                AccessRow()
            }
            Divider()
            PanelFooter()
        }
        .padding(14)
        .frame(width: 320)
    }
}

/// What's next, and how soon.
private struct NextEventHeader: View {
    @Environment(CalendarStore.self) private var store

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar")
                .font(.system(size: 22))
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title).font(.headline).lineLimit(1)
                Text(verbatim: detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Button("Open") { CalendarApp.open() }.help("Open Calendar")
        }
    }

    private var title: String {
        guard let next = store.next else { return EventText.day(store.now) }
        return EventText.title(next)
    }

    private var detail: String {
        guard store.hasAccess else { return "Calendar" }
        guard let next = store.next else { return "Nothing coming up" }
        if next.start <= store.now { return "Now · until \(EventText.time(next.end))" }
        let left = "in \(Countdown.text(from: store.now, to: next.start, calendar: store.calendar))"
        let time = EventText.time(next.start)
        if store.calendar.isDate(next.start, inSameDayAs: store.now) { return "\(time) · \(left)" }
        let tomorrow = store.calendar.date(byAdding: .day, value: 1, to: store.now) ?? store.now
        let day = store.calendar.isDate(next.start, inSameDayAs: tomorrow) ? "Tomorrow" : EventText.day(next.start)
        return "\(day) \(time) · \(left)"
    }
}

private struct AccessRow: View {
    @Environment(CalendarStore.self) private var store

    var body: some View {
        HStack {
            Text("CalBar needs full access to your calendars.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("Allow…") { store.requestAccess() }
        }
    }
}

private struct MonthSection: View {
    @Environment(CalendarStore.self) private var store
    @Binding var hovered: Date?

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                monthMenu.font(.system(size: 13, weight: .semibold))
                HStack(spacing: 0) {
                    yearMenu.font(.system(size: 13, weight: .semibold)).padding(.leading, 5)
                    Spacer()
                    Button("Today") { store.showToday() }
                        .disabled(store.isShowingToday)
                        .padding(.trailing, 8)
                }
            }
            .buttonStyle(.plain)
            .frame(height: 28)
            // The list of years hangs over the days.
            .zIndex(1)
            WeekdayRow().frame(height: 20)
            MonthPages(hovered: $hovered)
            .overlay {
                // While choosing, a click beside the list only closes it.
                if store.isChoosingYear {
                    Color.clear.contentShape(Rectangle()).onTapGesture { store.isChoosingYear = false }
                }
            }
        }
        .padding(6)
        .background(ScrollReader { offset in
            // The list of years scrolls by itself.
            guard !store.isChoosingYear else { return }
            store.turnMonth(by: offset)
        })
        .onChange(of: store.month) { hovered = nil }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Next Month") { store.moveMonth(by: 1) }
        .accessibilityAction(named: "Previous Month") { store.moveMonth(by: -1) }
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private var monthMenu: some View {
        let shown = store.calendar.component(.month, from: store.month)
        return PlainMenu(title: EventText.month(shown), help: "Choose Month") {
            ForEach(1...12, id: \.self) { month in
                Toggle(EventText.month(month), isOn: Binding(get: { month == shown }, set: { _ in store.showMonth(month) }))
            }
        }
    }

    private var yearMenu: some View {
        Button { store.isChoosingYear.toggle() } label: {
            Text(verbatim: String(store.calendar.component(.year, from: store.month)))
        }
        .buttonStyle(.plain)
        .modifier(TitleHighlight(isOn: store.isChoosingYear))
        .help("Choose Year")
        .overlay(alignment: .topLeading) {
            if store.isChoosingYear { YearList().offset(y: 24) }
        }
    }
}

/// The days. Months slide by within them, and never show outside.
private struct MonthPages: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var hovered: Date?

    private static let row: CGFloat = 42
    private static let width: CGFloat = 280
    private static let height = row * CGFloat(CalendarStore.weeks)

    var body: some View {
        // Each month has its place in a long strip, and only the strip moves.
        ZStack(alignment: .top) {
            ForEach(store.leaving + [MonthPage(id: store.page, grid: store.grid)]) { page in
                days(page.grid)
                    .offset(y: CGFloat(page.id) * Self.height)
                    .transition(.identity)
            }
        }
        .allowsHitTesting(store.leaving.isEmpty)
        .animation(reduceMotion ? nil : .smooth(duration: CalendarStore.turnDuration)) {
            $0.modifier(Slide(page: Double(store.page), height: Self.height))
        }
        .frame(width: Self.width, height: Self.height, alignment: .top)
        .clipped()
        .contentShape(Rectangle())
        // Over the whole, so that only the pointer's own moves count, not
        // those of the days under it.
        .onContinuousHover { phase in
            guard case .active(let point) = phase, !store.isChoosingYear else {
                hovered = nil
                return
            }
            guard store.leaving.isEmpty else { return }
            let week = Int(point.y / Self.row), day = Int(point.x / (Self.width / 7))
            guard store.grid.weeks.indices.contains(week), (0..<7).contains(day) else { return }
            let date = store.grid.weeks[week][day].date
            if hovered != date { hovered = date }
        }
    }

    private func days(_ grid: MonthGrid) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(grid.weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in cell(day) }
                }
            }
        }
    }

    private func cell(_ day: MonthGrid.Day) -> some View {
        Button { CalendarApp.open(at: day.date) } label: {
            DayCell(day: day, isToday: store.calendar.isDate(day.date, inSameDayAs: store.now), height: Self.row)
                .background(Color.primary.opacity(hovered == day.date ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(EventText.day(day.date)), \(day.events.count) events")
    }
}

/// Brings one month of the strip into view.
private struct Slide: ViewModifier, Animatable {
    var page: Double
    let height: CGFloat

    nonisolated var animatableData: Double {
        get { page }
        set { page = newValue }
    }

    func body(content: Content) -> some View {
        #if DEBUG
        let _ = Self.seen.append(page)
        #endif
        content.offset(y: -page * height)
    }

    #if DEBUG
    static var seen: [Double] = []
    #endif
}

#if DEBUG
/// Where the strip has been, for the check that it slides.
@MainActor var slidePositions: [Double] { Slide.seen }
#endif

/// A menu that looks like its title alone, lit under the pointer.
private struct PlainMenu<Items: View>: View {
    let title: String
    let help: LocalizedStringKey
    @ViewBuilder let items: Items

    var body: some View {
        Menu { items } label: { Text(verbatim: title) }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .modifier(TitleHighlight())
            .help(help)
    }
}

private struct TitleHighlight: ViewModifier {
    var isOn = false
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .fixedSize()
            .padding(.horizontal, 3)
            .padding(.vertical, 2)
            .background(Color.primary.opacity(isHovered || isOn ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .onHover { isHovered = $0 }
    }
}

/// A century either way, opened at the year shown. A menu this long would
/// open at its oldest year instead.
private struct YearList: View {
    @Environment(CalendarStore.self) private var store

    var body: some View {
        let shown = store.calendar.component(.year, from: store.month)
        let current = store.calendar.component(.year, from: store.now)
        ScrollViewReader { list in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(min(shown, current) - 100...max(shown, current) + 100, id: \.self) { year in
                        YearRow(year: year, isShown: year == shown, isCurrent: year == current) {
                            store.showMonth(year: year)
                            store.isChoosingYear = false
                        }
                    }
                }
                .padding(4)
            }
            .scrollIndicators(.never)
            .onAppear { list.scrollTo(shown, anchor: .center) }
        }
        .frame(width: 76, height: 9 * YearRow.height)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(0.18)) }
        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
    }
}

private struct YearRow: View {
    static let height: CGFloat = 24
    let year: Int
    let isShown: Bool
    let isCurrent: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(verbatim: String(year))
                .font(.system(size: 13, weight: isShown || isCurrent ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(isShown ? Color.white : isCurrent ? Color.accentColor : Color.primary)
                .frame(maxWidth: .infinity)
                .frame(height: Self.height)
                .background(isShown ? Color.accentColor : Color.primary.opacity(isHovered ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}

/// Today and the next three days, or the day under the pointer. It keeps its
/// height between the two, so that the panel doesn't jump.
private struct EventList: View {
    @Environment(CalendarStore.self) private var store
    let hovered: Date?
    private static let row: CGFloat = 24, gap: CGFloat = 6, perDay = 3

    var body: some View {
        let agenda = store.agenda
        let rows = agenda.reduce(0) { $0 + max(1, min($1.events.count, Self.perDay)) }
        let height = max(CGFloat(rows) * Self.row + Self.gap * 3, Self.row * 7)
        Group {
            if let hovered {
                day(hovered, capacity: Int(height / Self.row) - 1)
            } else {
                VStack(spacing: Self.gap) {
                    ForEach(agenda, id: \.date) { item in
                        Button { CalendarApp.open(at: item.date) } label: { agendaRow(item.date, item.events) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height, alignment: .top)
    }

    private func agendaRow(_ date: Date, _ events: [Event]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Text(verbatim: name(date))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 66, height: Self.row, alignment: .leading)
            lines(events, capacity: Self.perDay)
        }
        .contentShape(Rectangle())
    }

    private func day(_ date: Date, capacity: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: EventText.day(date))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(height: Self.row)
            lines(store.grid.weeks.joined().first { $0.date == date }?.events ?? [], capacity: capacity)
        }
    }

    @ViewBuilder private func lines(_ events: [Event], capacity: Int) -> some View {
        let shown = events.count > capacity ? capacity - 1 : events.count
        VStack(alignment: .leading, spacing: 0) {
            if events.isEmpty {
                Text("No events").foregroundStyle(.secondary).padding(.leading, 21).frame(height: Self.row)
            }
            ForEach(events.prefix(shown)) { event in
                HStack(spacing: 7) {
                    EventMark(event)
                    Text(verbatim: EventText.title(event)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(verbatim: event.isBar ? "all-day" : EventText.time(event.start))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .frame(height: Self.row)
                .opacity(event.end <= store.now ? 0.6 : 1)
            }
            if shown < events.count {
                Text("\(events.count - shown) more").foregroundStyle(.secondary).padding(.leading, 21).frame(height: Self.row)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func name(_ date: Date) -> String {
        if store.calendar.isDate(date, inSameDayAs: store.now) { return "Today" }
        let tomorrow = store.calendar.date(byAdding: .day, value: 1, to: store.now) ?? store.now
        if store.calendar.isDate(date, inSameDayAs: tomorrow) { return "Tomorrow" }
        return date.formatted(.dateTime.weekday(.abbreviated).locale(EventText.locale)) + " \(store.calendar.component(.day, from: date))"
    }
}

private struct PanelFooter: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        HStack {
            Button("Settings…") {
                NSApp.activate()
                openSettings()
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .buttonStyle(.borderless)
    }
}
