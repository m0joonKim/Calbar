import AppKit

/// Opens and closes the panel from the keyboard. SwiftUI has no way to, so
/// this clicks the menu bar item.
///
/// An app such as Hidden Bar can keep the item off the screen, and may bring
/// it in with the very same shortcut. A click on an item that's off the screen
/// can be lost, so the panel waits for it.
@MainActor
enum PanelOpener {
    private static var pending: Task<Void, Never>?

    static func toggle() {
        pending?.cancel()
        pending = Task { await isOpen ? close() : open() }
    }

    static var isOpen: Bool { panel?.isVisible == true }

    private static func open() async {
        let wasOnScreen = isItemOnScreen
        if wasOnScreen {
            // The same keys may have just put the item away: then they were
            // meant to close things, not to open the panel.
            await wait(upTo: 0.15) { !isItemOnScreen }
            guard isItemOnScreen else { return }
        } else {
            await wait(upTo: 0.6) { isItemOnScreen }
            // Until it stops moving, or the panel would open beside it.
            var last = item?.window?.frame
            await wait(upTo: 0.4) {
                defer { last = item?.window?.frame }
                return last == item?.window?.frame
            }
        }
        for _ in 0..<2 where !isOpen && !Task.isCancelled {
            item?.performClick(nil)
            await wait(upTo: 0.3) { isOpen }
        }
    }

    private static func close() async {
        item?.performClick(nil)
        await wait(upTo: 0.3) { !isOpen }
        if isOpen, !Task.isCancelled { panel?.close() }
    }

    private static func wait(upTo seconds: Double, for condition: () -> Bool) async {
        for _ in 0..<Int(seconds / 0.03) {
            try? await Task.sleep(for: .milliseconds(30))
            if Task.isCancelled || condition() { return }
        }
    }

    private static var panel: NSWindow? {
        NSApp.windows.first { NSStringFromClass(type(of: $0)).contains("MenuBarExtra") }
    }

    private static var item: NSStatusBarButton? {
        NSApp.windows.lazy.filter { NSStringFromClass(type(of: $0)).contains("StatusBarWindow") }
            .compactMap { $0.contentView.flatMap(button) }.first
    }

    private static func button(in view: NSView) -> NSStatusBarButton? {
        view as? NSStatusBarButton ?? view.subviews.lazy.compactMap(button).first
    }

    /// Whether the item is in a screen's menu bar, not pushed off its side.
    static var isItemOnScreen: Bool {
        guard let frame = item?.window?.frame else { return false }
        return NSScreen.screens.contains { $0.frame.minX <= frame.minX && frame.maxX <= $0.frame.maxX && abs($0.frame.maxY - frame.maxY) < 10 }
    }
}
