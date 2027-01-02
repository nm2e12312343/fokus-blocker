# Fokus

A small macOS menu bar app that blocks everything except the apps you study or work with. Start a timer, and browsers, mail and games stay out of reach until the session is over.

<p>
  <img src="docs/setup.png" width="270" alt="Fokus window with three modes, a large 50:00, and round buttons for apps and start">
  <img src="docs/running.png" width="270" alt="Running session with the remaining time, a bar that empties, and buttons to end, restart, take the last break again or pause">
  <img src="docs/apps.png" width="270" alt="List of allowed apps with Claude, Finder, Preview, ChatGPT and Anki">
</p>

## What it does

- **Allow list instead of block list.** Only the apps you pick stay usable. By default these are Claude, Finder, Preview, ChatGPT and Anki, as far as they are installed.
- **Three modes.** Pomodoro with 25/5 or 50/10 minutes, repeating until you stop, or a nonstop block of up to 12 hours that ends by itself. Type how long, or type the time it should end.
- **Time left at a glance.** In the menu bar and as a bar that empties.
- **Breaks are real breaks.** Everything is open until the next round. You can turn that off in the settings.
- **Pause when something comes up.** The time stops and everything is open. After 5 minutes the session continues by itself.
- **Start over when you drifted off.** One click gives the current round or break its full length again. Worked through a break? Take it again with the cup button.
- **A nudge when nothing happens.** After 5 minutes without keyboard or mouse input, a red border pulses around all screens until you are back. You can change the time, limit it to one screen, or turn it off.
- **Nothing gets lost.** Blocked apps are hidden, never quit. Documents, tabs and music stay as they are.
- **Hard to end on impulse.** You have to hold a button for 5, 15, 30 or 60 seconds.
- **Simple statistics.** Active focus time, finished rounds, and how often you tried to open a blocked app.
- **Survives a force quit.** Fokus reopens and continues the same session.
- **No permissions, no account, no network access, no dependencies.**

<img src="docs/reminder.png" width="830" alt="Red glowing border around the whole screen during a focus session">

## Install

You need macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`).

```bash
./build.sh
```

This builds the app, signs it locally and puts it into `~/Applications`. Open it from Spotlight with "Fokus". There is no ready-made download, because the app is not notarized by Apple.

So far it has only been tested on macOS 27 with Apple silicon.

## Good to know

- Open PDFs in Preview, not in the browser.
- To keep a single website available, install it as an app (Safari: File > Add to Dock) and add that app to the list. The browser itself stays blocked.
- The list and the settings are locked while a session is running. The grid button opens the allowed apps.
- Pomodoro time pauses while the Mac sleeps. A nonstop block keeps its end time, except that a pause moves it back.
- After a restart, a saved session continues when Fokus opens. Turn on "Open Fokus at login" to make that automatic.

## Statistics

<img src="docs/statistics.png" width="270" alt="Statistics with active focus time, a bar chart for the last seven days, finished rounds and attempts to leave">

- **Focus time** counts focus phases while the Mac is awake. Breaks and pauses do not count. Restarting a round keeps the time you already focused, but only a round that runs to the end counts as finished.
- **Active** is the part of it with keyboard or mouse input within the last 5 minutes. It shows presence, not the quality of your work.
- **Attempts to leave** count each switch to a blocked app during focus, at most one every 3 seconds.

Everything stays on your Mac in the app's own settings. Only daily totals and the names of blocked apps are stored.

## Limits

Fokus helps against habit, not against determination. It does not stop:

- browsers built into allowed apps, for example in Claude
- windows of menu bar apps without a Dock icon
- anyone who removes the app or its helper process on purpose

## Development

```bash
./test.sh
```

| Folder | Content |
|---|---|
| `Sources/FocusCore` | Timer and allow list, no UI |
| `Sources/Blocker` | Hides apps, covers the ones that cannot be hidden, draws the red border |
| `Sources/Fokus` | Menu bar app |
| `Sources/DummyApp`, `Sources/BlockTest` | Test of the block with a harmless app |

Debug builds only ever block the dummy app. The app icon and the pictures above are drawn by the app itself, with `Fokus --icon <folder>` and `Fokus --render <folder>`.

## License

[MIT](LICENSE)
