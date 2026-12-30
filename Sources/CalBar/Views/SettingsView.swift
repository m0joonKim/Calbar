import CalendarKit
import CalendarUI
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Environment(CalendarStore.self) private var store
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        @Bindable var store = store
        Form {
            Section("Menu Bar") {
                Preview()
                StylePicker()
                if store.format.style == .text {
                    ForEach(store.format.order) { PartRow(part: $0) }
                }
                Toggle("Fill on holidays too", isOn: $store.format.fillsOnHolidays)
            }
            if !store.calendars.isEmpty {
                Section("Calendars") {
                    ForEach(store.calendars) { calendar in
                        Toggle(isOn: Binding(get: { !store.hiddenCalendars.contains(calendar.id) },
                                             set: { store.setShown(calendar.id, $0) })) {
                            HStack(spacing: 7) {
                                Circle().fill(Color(calendar.color)).frame(width: 9, height: 9)
                                Text(verbatim: calendar.title)
                                Text(verbatim: calendar.account).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            Section {
                ShortcutRow()
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { setOpensAtLogin($0) }))
                HStack {
                    Text("Hide the date in the Mac's own clock")
                    Spacer()
                    Button("Open…") { SystemSettings.open("com.apple.ControlCenter-Settings.extension") }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 600)
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        if isOn { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

/// Click it and press the keys.
private struct ShortcutRow: View {
    @Environment(PanelShortcut.self) private var panel

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Shortcut to open CalBar")
                if panel.isTaken { Text("Another app uses it. Try other keys.").font(.caption).foregroundStyle(.orange) }
            }
            Spacer()
            if panel.shortcut != nil, !panel.isRecording {
                Button { panel.set(nil) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain)
                    .help("Remove Shortcut")
                    .accessibilityLabel("Remove Shortcut")
            }
            Button { panel.record() } label: {
                Text(verbatim: panel.isRecording ? "Press keys…" : panel.shortcut?.name ?? "Record…").frame(minWidth: 70)
            }
        }
        .onDisappear { panel.stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in panel.stopRecording() }
    }
}

/// The menu bar item on a day with events and on a free one.
private struct Preview: View {
    @Environment(CalendarStore.self) private var store

    var body: some View {
        HStack {
            sample(true, "Day with events")
            sample(false, "Free day")
        }
        .padding(.vertical, 4)
    }

    private func sample(_ isFilled: Bool, _ caption: LocalizedStringKey) -> some View {
        VStack(spacing: 6) {
            Image(nsImage: MenuBarImage.draw(store.format, date: store.now, isFilled: isFilled)).frame(height: 20)
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct StylePicker: View {
    @Environment(CalendarStore.self) private var store

    var body: some View {
        HStack {
            button(.text, "Text") { Text(verbatim: "가").font(.system(size: 15, weight: .bold)) }
            button(.dayPage, "Day Page") {
                Text(verbatim: "\(store.calendar.component(.day, from: store.now))").font(.system(size: 14, weight: .bold))
            }
            button(.icon, "Icon") { Image(systemName: "calendar").font(.system(size: 16)) }
        }
        .padding(.vertical, 2)
    }

    private func button(_ style: MenuBarFormat.Style, _ name: LocalizedStringKey, @ViewBuilder glyph: () -> some View) -> some View {
        let isSelected = store.format.style == style
        return Button { withAnimation(.snappy) { store.format.style = style } } label: {
            VStack(spacing: 5) {
                glyph()
                    .foregroundStyle(isSelected ? .white : .primary)
                    .frame(width: 38, height: 38)
                    .background(isSelected ? Color.accentColor : Color.primary.opacity(0.1), in: Circle())
                Text(name).font(.caption).foregroundStyle(isSelected ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// One part of the date: its place, whether it shows, and how it's written.
private struct PartRow: View {
    @Environment(CalendarStore.self) private var store
    let part: MenuBarFormat.Part

    var body: some View {
        let isShown = !store.format.hidden.contains(part)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Text(name).fontWeight(.medium)
                Spacer()
                arrow("chevron.up", "Move Earlier", by: -1)
                arrow("chevron.down", "Move Later", by: 1)
                Toggle(name, isOn: Binding(get: { isShown }, set: { store.format.setShown(part, $0) }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .padding(.leading, 6)
            }
            HStack(spacing: 5) {
                ForEach(part.forms, id: \.self) { form in
                    let isSelected = store.format.form(of: part) == form
                    Button { store.format.forms[part] = form } label: {
                        Text(verbatim: form.string(from: store.now))
                            .font(.system(size: 12))
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(isSelected ? .white : .primary)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(isSelected ? Color.accentColor : Color.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .disabled(!isShown)
            .opacity(isShown ? 1 : 0.45)
        }
    }

    private var name: LocalizedStringKey {
        switch part {
        case .month: "Month"
        case .day: "Day"
        case .weekday: "Weekday"
        }
    }

    private func arrow(_ symbol: String, _ help: LocalizedStringKey, by offset: Int) -> some View {
        let index = (store.format.order.firstIndex(of: part) ?? 0) + offset
        return Button { withAnimation(.snappy) { store.format.move(part, by: offset) } } label: {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold)).frame(width: 24, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!store.format.order.indices.contains(index))
        .help(help)
        .accessibilityLabel(help)
    }
}
