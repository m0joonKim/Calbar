import AppKit
import Carbon
import Observation

/// A key with its modifiers, as Carbon numbers them.
struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32

    /// The keys pressed, if they can be a shortcut: with Command, Option or
    /// Control, or a function key alone.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags
        var modifiers = 0
        if flags.contains(.command) { modifiers |= cmdKey }
        if flags.contains(.option) { modifiers |= optionKey }
        if flags.contains(.control) { modifiers |= controlKey }
        let isFunctionKey = Self.functionKeys[Int(event.keyCode)] != nil
        guard modifiers != 0 || isFunctionKey else { return nil }
        if flags.contains(.shift) { modifiers |= shiftKey }
        keyCode = UInt32(event.keyCode)
        self.modifiers = UInt32(modifiers)
    }

    var name: String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        return symbols.filter { Int(modifiers) & $0.0 != 0 }.map(\.1).joined() + keyName
    }

    private static let functionKeys = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
        kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19",
    ]
    private static let otherKeys = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Home: "↖", kVK_End: "↘",
        kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
    ]

    /// The key's Latin letter, even while typing Korean.
    private var keyName: String {
        if let name = Self.functionKeys[Int(keyCode)] ?? Self.otherKeys[Int(keyCode)] { return name }
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes {
            UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                           UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, characters.count, &length, &characters)
        }
        return status == noErr && length > 0 ? String(utf16CodeUnits: characters, count: length).uppercased() : "?"
    }
}

/// The shortcut that opens the panel from any app. Carbon's hot keys need no
/// permission, unlike watching the keyboard.
@MainActor @Observable
final class PanelShortcut {
    private(set) var shortcut = UserDefaults.standard.data(forKey: PanelShortcut.key).flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
    private(set) var isRecording = false
    /// Whether macOS turned the shortcut down.
    private(set) var isTaken = false

    private static let key = "panelShortcut"
    @ObservationIgnored private var hotKey: EventHotKeyRef?
    @ObservationIgnored private var monitor: Any?

    func start() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { PanelOpener.toggle() }
            return noErr
        }, 1, &type, nil, nil)
        register()
    }

    /// Takes the next keys pressed as the shortcut; Escape keeps the old one.
    func record() {
        guard !isRecording else { return stopRecording() }
        unregister()
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == kVK_Escape {
                stopRecording()
            } else if let shortcut = Shortcut(event) {
                set(shortcut)
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        isRecording = false
        register()
    }

    func set(_ shortcut: Shortcut?) {
        self.shortcut = shortcut
        UserDefaults.standard.set(shortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
        if isRecording { stopRecording() } else { register() }
    }

    private func register() {
        unregister()
        guard let shortcut else { return isTaken = false }
        let id = EventHotKeyID(signature: 0x43_42_61_72, id: 1)
        isTaken = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &hotKey) != noErr
    }

    private func unregister() {
        hotKey.map { _ = UnregisterEventHotKey($0) }
        hotKey = nil
    }
}
