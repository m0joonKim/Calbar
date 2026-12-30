import AppKit
import CalendarKit

/// The menu bar item: the date alone on a free day, or cut out of a solid
/// shape on a day with events. A template, so macOS colors it.
@MainActor
enum MenuBarImage {
    static func draw(_ format: MenuBarFormat, date: Date, isFilled: Bool) -> NSImage {
        let image = switch format.style {
        case .text: text(format.text(for: date), isFilled: isFilled)
        case .dayPage: page(Calendar.current.component(.day, from: date), isFilled: isFilled)
        case .icon: icon(isFilled: isFilled)
        }
        image.isTemplate = true
        image.accessibilityDescription = date.formatted(date: .complete, time: .omitted) + (isFilled ? ", has events" : "")
        return image
    }

    private static func text(_ string: String, isFilled: Bool) -> NSImage {
        let size = NSFont.menuBarFont(ofSize: 0).pointSize
        let text = NSAttributedString(string: string, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: isFilled ? .semibold : .medium), .foregroundColor: NSColor.black,
        ])
        let bounds = text.size(), inset: CGFloat = isFilled ? 6 : 0
        return NSImage(size: NSSize(width: ceil(bounds.width) + inset * 2, height: 18), flipped: false) { rect in
            if isFilled {
                NSColor.black.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 4.5, yRadius: 4.5).fill()
            }
            cut(isFilled) { text.draw(at: NSPoint(x: inset, y: (rect.height - bounds.height) / 2)) }
            return true
        }
    }

    /// The day in a square, as Apple draws it: a number fitted into the
    /// calendar icon by hand looks cramped.
    private static func page(_ day: Int, isFilled: Bool) -> NSImage {
        let symbol = NSImage(systemSymbolName: "\(day).square" + (isFilled ? ".fill" : ""), accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 19, weight: .regular)) ?? NSImage()
        return NSImage(size: NSSize(width: ceil(symbol.size.width), height: 18), flipped: false) { rect in
            symbol.draw(in: NSRect(x: (rect.width - symbol.size.width) / 2, y: (rect.height - symbol.size.height) / 2,
                                   width: symbol.size.width, height: symbol.size.height))
            return true
        }
    }

    private static func icon(isFilled: Bool) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            calendar(NSRect(x: 1, y: 1, width: 16, height: 14), rings: [4, 13], isFilled: isFilled)
            cut(isFilled) { NSRect(x: isFilled ? 3 : 1, y: 10, width: isFilled ? 12 : 16, height: line).fill() }
            return true
        }
    }

    /// As thin and as square as the symbols of DisplayBar and Ultrabar. The
    /// edges are on whole points, to be sharp on any display.
    private static let line: CGFloat = 1

    private static func calendar(_ body: NSRect, rings: [CGFloat], isFilled: Bool) {
        let shape = NSBezierPath(roundedRect: body, xRadius: 2, yRadius: 2)
        if !isFilled {
            shape.append(NSBezierPath(roundedRect: body.insetBy(dx: line, dy: line), xRadius: 0.9, yRadius: 0.9))
            shape.windingRule = .evenOdd
        }
        NSColor.black.set()
        shape.fill()
        for x in rings { NSRect(x: x, y: body.maxY, width: line, height: 2).fill() }
    }

    /// Draws as usual, or as a hole in what's there.
    private static func cut(_ isHole: Bool, _ draw: () -> Void) {
        guard let context = NSGraphicsContext.current else { return }
        NSGraphicsContext.saveGraphicsState()
        if isHole {
            context.compositingOperation = .destinationOut
            context.cgContext.setBlendMode(.destinationOut)
            NSColor.black.set()
        }
        draw()
        NSGraphicsContext.restoreGraphicsState()
    }
}
