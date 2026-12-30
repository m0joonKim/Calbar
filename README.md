<p align="center"><img src="docs/app-icon.png" width="128" alt=""></p>

# CalBar

Your calendar in the Mac menu bar: the month at a glance, what's next, and
widgets. It reads the events in the Mac's own Calendar and never changes them.

[README in Korean](README.ko.md)

<p align="center"><img src="docs/menubar.png" width="360" alt="The CalBar panel"></p>

## Features

- **Menu bar**: the date, with the month, day and weekday each in Korean,
  English or Japanese and in any order, or just an icon. It's filled on days with
  events, with the date cut out of it.
- **What's next**: the next event, and the days, hours and minutes left until it.
- **Month**: a line for each all-day event and a dot for each one with a time, in
  its calendar's color. From four events on, the third dot is longer.
- **Moving around**: swipe up or down with two fingers, or turn the mouse wheel, to
  change the month. Click the year or the month to choose another.
- **Agenda**: today and the next three days. Point at a day to see its events
  instead, or click it to open it in Calendar.
- **Widgets**: small, medium and large.
- **Calendars**: choose which ones to show in Settings.
- **Shortcut**: set one in Settings to open the panel from the keyboard.

## Install

Requires macOS 14 Sonoma or later on Apple silicon.

You need the Command Line Tools (`xcode-select --install`) or Xcode, with
Swift 6 or later.

```sh
git clone https://github.com/m0joonKim/CalBar.git
cd CalBar
scripts/build-app.sh
rm -rf /Applications/CalBar.app   # an older copy, if any
mv dist/CalBar.app /Applications/
open /Applications/CalBar.app
```

Allow CalBar to read your calendars when asked. The first time you click a day, it
also asks to control Calendar, to open it at that day.

To leave the date to CalBar, hide it in the Mac's own clock, in System Settings.
macOS keeps the clock and Control Center at the far right, so CalBar can't sit
next to the time.

## How it works

Events come from EventKit, so every account in Calendar is there: iCloud, Google
and the rest. CalBar itself sends nothing over the network. It reads again when
the calendar or the day changes, and follows the clock only while the panel is
open.

The app is signed ad hoc and identified by its bundle identifier alone, so that
the calendar permission survives an update. Another app using the same identifier
would pass as CalBar.

## Made with Claude Code

CalBar was written with [Claude Code](https://claude.com/claude-code).

## License

[MIT](LICENSE)
