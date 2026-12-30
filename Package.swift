// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CalBar",
    platforms: [.macOS(.v14)],
    targets: [
        // Events, the month's marks and the menu bar's text. No UI.
        .target(name: "CalendarKit"),
        // The calendar's drawing, for the panel and the widgets.
        .target(name: "CalendarUI", dependencies: ["CalendarKit"]),
        // The menu bar app.
        .executableTarget(name: "CalBar", dependencies: ["CalendarKit", "CalendarUI"]),
        // The widgets, which show what the app last saved for them.
        .executableTarget(
            name: "CalBarWidget", dependencies: ["CalendarKit", "CalendarUI"],
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            // An extension starts in the system's code, not in its own `main`.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]
        ),
        .testTarget(name: "CalendarKitTests", dependencies: ["CalendarKit"]),
    ],
    swiftLanguageModes: [.v5]
)
