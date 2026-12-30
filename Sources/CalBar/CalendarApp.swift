import AppKit

/// Opens the Mac's Calendar app.
enum CalendarApp {
    /// Opens it at a day. Only a script can ask for one, which macOS lets
    /// the user refuse; the app opens all the same.
    static func open(at date: Date? = nil) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, _ in
            guard let date else { return }
            let day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
            let script = Process()
            script.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            script.arguments = ["-e", """
            on run argv
                set theDay to current date
                set day of theDay to 1
                set year of theDay to (item 1 of argv) as integer
                set month of theDay to (item 2 of argv) as integer
                set day of theDay to (item 3 of argv) as integer
                tell application id "com.apple.iCal" to view calendar at theDay
            end run
            """, "\(day.year!)", "\(day.month!)", "\(day.day!)"]
            script.standardError = FileHandle.nullDevice
            script.standardOutput = FileHandle.nullDevice
            try? script.run()
        }
    }
}

enum SystemSettings {
    static func open(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:\(pane)") { NSWorkspace.shared.open(url) }
    }
}
