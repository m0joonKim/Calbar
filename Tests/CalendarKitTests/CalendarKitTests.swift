import Foundation
import Testing
@testable import CalendarKit

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
    calendar.firstWeekday = 1
    return calendar
}()

private func date(_ month: Int, _ day: Int, _ hour: Int = 0, year: Int = 2026) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

private func allDay(_ title: String, _ from: Int, _ to: Int) -> Event {
    Event(id: title, title: title, start: date(12, from), end: date(12, to, 23).addingTimeInterval(3599), isAllDay: true)
}

private func timed(_ title: String, _ day: Int, _ hour: Int, hours: Double = 1) -> Event {
    Event(id: title, title: title, start: date(12, day, hour), end: date(12, day, hour).addingTimeInterval(hours * 3600))
}

private func day(_ number: Int, _ events: [Event]) -> MonthGrid.Day {
    MonthGrid(month: date(12, 15), events: events, calendar: calendar).weeks.joined().first { $0.date == date(12, number) }!
}

@Suite struct MonthGridTests {
    @Test func holdsWholeWeeks() {
        let december = MonthGrid(month: date(12, 30), events: [], calendar: calendar).weeks
        #expect(december.count == 5)
        #expect(december.first?.first?.date == date(11, 29))
        #expect(december.last?.last?.date == date(1, 2, year: 2027))
        #expect(MonthGrid(month: date(1, 1, year: 2027), events: [], calendar: calendar).weeks.count == 6)
        // February 2026 starts on a Sunday and has 28 days.
        #expect(MonthGrid(month: date(2, 10), events: [], calendar: calendar).weeks.count == 4)
        for month in 1...12 {
            #expect(MonthGrid(month: date(month, 10), events: [], calendar: calendar, minWeeks: 6).weeks.count == 6)
        }
    }

    @Test func startsOnTheChosenWeekday() {
        var monday = calendar
        monday.firstWeekday = 2
        #expect(MonthGrid(month: date(12, 1), events: [], calendar: monday).weeks[0][0].date == date(11, 30))
        #expect(MonthGrid(month: date(2, 1), events: [], calendar: monday).weeks[0][0].date == date(1, 26))
    }

    @Test func drawsOneLineAcrossDays() {
        let events = [allDay("trip", 15, 17)]
        #expect(day(14, events).bars.isEmpty)
        #expect(day(15, events).bars.map { [$0?.starts, $0?.ends] } == [[true, false]])
        #expect(day(16, events).bars.map { [$0?.starts, $0?.ends] } == [[false, false]])
        #expect(day(17, events).bars.map { [$0?.starts, $0?.ends] } == [[false, true]])
        #expect(day(18, events).bars.isEmpty)
    }

    @Test func linesKeepTheirPlace() {
        let events = [allDay("first", 14, 15), allDay("second", 15, 17)]
        #expect(day(15, events).bars.map { $0?.event.title } == ["first", "second"])
        #expect(day(16, events).bars.map { $0?.event.title } == [nil, "second"])
    }

    @Test func dotsGoInOrderOfTime() {
        let events = [timed("c", 9, 17), allDay("line", 9, 9), timed("a", 9, 8), timed("b", 9, 12)]
        #expect(day(9, events).timed.map(\.title) == ["a", "b", "c"])
        #expect(day(10, events).timed.isEmpty)
    }

    @Test func aLateEventStaysOnItsDay() {
        let late = timed("late", 9, 23, hours: 3)
        #expect(day(9, [late]).events == [late])
        #expect(day(10, [late]).events.isEmpty)
    }
}

@Suite struct MonthScrollTests {
    private func swipe(_ scroll: inout MonthScroll, x: Double = 0, y: Double, steps: Int = 10) -> [Int] {
        let moves = (0..<steps).map { step in
            scroll.turn(x: x / Double(steps), y: y / Double(steps), phase: step == 0 ? .began : .moved, time: 0)
        }
        let rest = [scroll.turn(x: 0, y: 0, phase: .ended, time: 0), scroll.turn(x: x, y: y, phase: .momentum, time: 0)]
        return (moves + rest).filter { $0 != 0 }
    }

    @Test func eachSwipeTurnsOneMonth() {
        var scroll = MonthScroll()
        #expect(swipe(&scroll, y: -60) == [1])
        #expect(swipe(&scroll, y: -900) == [1])
        #expect(swipe(&scroll, y: 60) == [-1])
    }

    @Test func ignoresSmallAndSidewaysMoves() {
        var scroll = MonthScroll()
        #expect(swipe(&scroll, y: -20).isEmpty)
        #expect(swipe(&scroll, y: -20).isEmpty)
        #expect(swipe(&scroll, x: 200, y: -60).isEmpty)
    }

    @Test func aWheelTurnsOncePerNotch() {
        var scroll = MonthScroll()
        let turns = [0, 0.05, 0.1, 0.5].map { scroll.turn(x: 0, y: -1, phase: .wheel, time: $0) }
        #expect(turns == [1, 0, 0, 1])
    }
}

@Suite struct CountdownTests {
    @Test func countsDaysHoursAndMinutes() {
        let now = date(12, 30, 19).addingTimeInterval(20 * 60 + 45)
        func text(_ to: Date) -> String { Countdown.text(from: now, to: to, calendar: calendar) }
        #expect(text(date(1, 5, 11, year: 2027)) == "5d 15h 40m")
        #expect(text(date(12, 30, 20)) == "40m")
        #expect(text(date(12, 30, 21)) == "1h 40m")
        #expect(text(now.addingTimeInterval(86_400 - 45)) == "1d")
        #expect(text(now) == "0m")
    }
}

@Suite struct MenuBarFormatTests {
    let zone = calendar.timeZone
    let today = date(12, 30, 9)

    @Test func writesEachLanguageInAnyOrder() {
        var format = MenuBarFormat()
        #expect(format.text(for: today, timeZone: zone) == "12월 30일 수")
        format.forms = [.month: .init("M.", "en"), .day: .init("d", "en"), .weekday: .init("(EEEEE)", "ko")]
        #expect(format.text(for: today, timeZone: zone) == "12.30 (수)")
        format.forms = [.month: .init("MMM", "en"), .day: .init("d", "en"), .weekday: .init("EEE", "en")]
        format.order = [.weekday, .day, .month]
        #expect(format.text(for: today, timeZone: zone) == "Wed 30 Dec")
        format.forms = [.month: .init("M/", "en"), .day: .init("d", "en"), .weekday: .init("EEEEE", "ja")]
        #expect(format.text(for: today, timeZone: zone) == "水 30 12")
    }

    @Test func movesAndKeepsOnePart() {
        var format = MenuBarFormat()
        format.move(.weekday, by: -1)
        #expect(format.order == [.month, .weekday, .day])
        format.move(.month, by: -1)
        #expect(format.order == [.month, .weekday, .day])
        format.setShown(.month, false)
        format.setShown(.weekday, false)
        format.setShown(.day, false)
        #expect(format.text(for: today, timeZone: zone) == "30일")
    }

    @Test func everyFormWritesSomething() {
        for part in MenuBarFormat.Part.allCases {
            #expect(Set(part.forms.map { $0.string(from: today, timeZone: zone) }).count == part.forms.count)
        }
    }

    @Test func survivesSaving() throws {
        var format = MenuBarFormat()
        format.style = .dayPage
        format.forms[.day] = .init("d", "en")
        #expect(try JSONDecoder().decode(MenuBarFormat.self, from: JSONEncoder().encode(format)) == format)
    }

    @Test func holidaysAloneDontFill() {
        var format = MenuBarFormat()
        var holiday = allDay("holiday", 25, 25)
        holiday.isHoliday = true
        #expect(!format.isFilled(by: []))
        #expect(!format.isFilled(by: [holiday]))
        #expect(format.isFilled(by: [holiday, timed("cake", 25, 19)]))
        format.fillsOnHolidays = true
        #expect(format.isFilled(by: [holiday]))
    }

    @Test func knowsHolidayCalendars() {
        #expect(EventSource.isHoliday(title: "대한민국의 휴일", isEditable: false))
        #expect(EventSource.isHoliday(title: "US Holidays", isEditable: false))
        #expect(!EventSource.isHoliday(title: "Holiday plans", isEditable: true))
        #expect(!EventSource.isHoliday(title: "음력캘린더", isEditable: false))
    }
}
