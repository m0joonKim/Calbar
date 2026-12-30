import AppKit
import CalendarKit
import SwiftUI

/// Tells when scrolling over the panel should turn the month.
struct ScrollReader: NSViewRepresentable {
    let onTurn: (Int) -> Void

    func makeNSView(context: Context) -> ReaderView { ReaderView() }
    func updateNSView(_ view: ReaderView, context: Context) { view.onTurn = onTurn }
    static func dismantleNSView(_ view: ReaderView, coordinator: ()) { view.stop() }

    final class ReaderView: NSView {
        var onTurn: (Int) -> Void = { _ in }
        private var scroll = MonthScroll()
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                if let self, event.window === self.window { self.read(event) }
                return event
            }
        }

        func stop() {
            monitor.map(NSEvent.removeMonitor)
            monitor = nil
        }

        private func read(_ event: NSEvent) {
            let phase: MonthScroll.Phase = if !event.momentumPhase.isEmpty { .momentum }
                else if event.phase.isEmpty { .wheel }
                else if event.phase.contains(.began) || event.phase.contains(.mayBegin) { .began }
                else if event.phase.contains(.ended) || event.phase.contains(.cancelled) { .ended }
                else { .moved }
            let turn = scroll.turn(x: event.scrollingDeltaX, y: event.scrollingDeltaY, phase: phase, time: event.timestamp)
            if turn != 0 { onTurn(turn) }
        }
    }
}
