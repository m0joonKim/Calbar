import CalendarKit
import SwiftUI

@main
struct CalBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            PanelView().environment(appDelegate.store)
        } label: {
            let store = appDelegate.store
            Image(nsImage: MenuBarImage.draw(store.format, date: store.now, isFilled: store.isTodayFilled))
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView().environment(appDelegate.store).environment(appDelegate.shortcut)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = CalendarStore()
    let shortcut = PanelShortcut()

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if let path = PanelPicture.path {
            // With made-up events.
            store.keepsSamples = true
            store.format.order = [.weekday, .month, .day]
            store.format.forms = [.weekday: .init("EEE", "en"), .month: .init("MMM", "en"), .day: .init("d", "en")]
            store.loadSamples()
            Task { await PanelPicture.take(to: path) }
            return
        }
        if let path = ProcessInfo.processInfo.environment["CALBAR_SNAPSHOT"] {
            store.loadSamples()
            Task { await snapshot(to: path) }
            return
        }
        #endif
        store.start()
        shortcut.start()
    }

    /// A click on a widget: calbar:2026-12-30.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let day = urls.first.flatMap(WidgetData.day) else { return }
        CalendarApp.open(at: day)
    }

    #if DEBUG
    /// Draws the panel and settings with made-up events into PNGs and quits:
    ///
    ///     CALBAR_SNAPSHOT=/tmp/panel .build/debug/CalBar
    private func snapshot(to path: String) async {
        await draw(PanelContents().environment(store), to: path + ".png")
        let busy = store.grid.weeks.joined().max { $0.events.count < $1.events.count }?.date
        await draw(PanelContents(hovered: busy).environment(store), to: path + "-hover.png")
        for (month, year) in [(9, 2027), (5, 2026)] {
            store.showMonth(month, year: year)
            let shown = store.calendar.dateComponents([.year, .month], from: store.month)
            print("Month \(month) of \(year): \(shown.month == month && shown.year == year ? "shown" : "WRONG")")
            await draw(PanelContents().environment(store), to: path + "-\(month).png")
        }
        store.isChoosingYear = true
        await draw(PanelContents().environment(store), to: path + "-years.png")
        store.showToday()
        await draw(SettingsView().environment(store).environment(shortcut), to: path + "-settings.png")
        let missing = (1...31).filter { day in ["", ".fill"].contains { NSImage(systemSymbolName: "\(day).square\($0)", accessibilityDescription: nil) == nil } }
        print("Day symbols: \(missing.isEmpty ? "all there" : "MISSING \(missing)")")
        await drawTurn(to: path)
        // Beside DisplayBar's and Ultrabar's symbols, which these should match.
        await draw(HStack(spacing: 14) {
            Image(systemName: "display")
            Image(systemName: "headphones")
            ForEach([(MenuBarFormat.Style.icon, 0), (.dayPage, 1), (.dayPage, 22)], id: \.1) { style, back in
                ForEach([false, true], id: \.self) { isFilled in
                    var format = MenuBarFormat()
                    let _ = format.style = style
                    let day = Calendar.current.date(byAdding: .day, value: -back, to: .now)!
                    Image(nsImage: MenuBarImage.draw(format, date: day, isFilled: isFilled))
                }
            }
        }.font(.system(size: 14)).padding(14), to: path + "-icons.png")
        // The shortcut has to open and close the panel, wherever the item is.
        // A click elsewhere closes it too, so each press is judged by itself.
        for _ in 0..<6 {
            let wasOpen = PanelOpener.isOpen, place = PanelOpener.isItemOnScreen ? "on screen" : "off screen"
            PanelOpener.toggle()
            var waited = 0
            while PanelOpener.isOpen == wasOpen, waited < 1500 {
                try? await Task.sleep(for: .milliseconds(10))
                waited += 10
            }
            print("Item \(place), \(wasOpen ? "closing" : "opening"): \(PanelOpener.isOpen != wasOpen ? "after \(waited) ms" : "FAILED")")
            try? await Task.sleep(for: .milliseconds(500))
        }
        exit(0)
    }

    /// The panel as the month slides on, then after two quick turns back.
    private func drawTurn(to path: String) async {
        let view = NSHostingView(rootView: PanelContents().environment(store).background(Color(nsColor: .windowBackgroundColor)))
        // On a screen, behind everything: elsewhere animations don't run.
        let corner = NSScreen.main?.visibleFrame.origin ?? .zero
        let window = NSWindow(contentRect: NSRect(origin: corner, size: view.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        window.orderBack(nil)
        try? await Task.sleep(for: .seconds(1))
        func save(_ name: String) {
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path + "-turn-\(name).png"))
        }
        store.turnMonth(by: 1)
        try? await Task.sleep(for: .milliseconds(90))
        save("1")
        try? await Task.sleep(for: .milliseconds(700))
        save("2")
        store.turnMonth(by: -1)
        try? await Task.sleep(for: .milliseconds(60))
        store.turnMonth(by: -1)
        try? await Task.sleep(for: .milliseconds(60))
        save("3")
        try? await Task.sleep(for: .milliseconds(700))
        save("4")
        print("Slid through \(slidePositions.map { String(format: "%.2f", $0) }.joined(separator: " "))")
        print("Turned to \(store.month.formatted(.dateTime.year().month())), \(store.leaving.count) left over")
        window.close()
        store.showToday()
    }

    private func draw(_ content: some View, to path: String) async {
        let view = NSHostingView(rootView: content.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(origin: .init(x: -5000, y: -5000), size: view.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = view
        window.orderBack(nil)
        try? await Task.sleep(for: .seconds(1))
        if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
        window.close()
    }
    #endif
}
