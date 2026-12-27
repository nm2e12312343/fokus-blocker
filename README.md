# Fokus

A small macOS menu bar app that blocks everything except the apps you study or work with. Start a timer, and browsers, mail and games stay out of reach until the session is over.

<p>
  <img src="docs/setup.png" width="320" alt="Fokus window with three modes, a start button and the list of allowed apps">
  <img src="docs/running.png" width="320" alt="Running session with a ring showing the remaining time">
  <img src="docs/statistics.png" width="320" alt="Statistics with active focus time, finished rounds, attempts to leave and a bar chart for the last seven days">
</p>

## What it does

- **Allow list instead of block list.** Only the apps you pick stay usable. By default these are Claude, Finder, Preview, ChatGPT and Perplexity, as far as they are installed.
- **Three modes.** Pomodoro with 25/5 or 50/10 minutes, repeating until you stop, or a nonstop block of up to 12 hours that ends by itself. Type how long, or type the time it should end.
- **Nothing gets lost.** Blocked apps are hidden, never quit. Documents, tabs and music stay as they are.
- **Hard to end on impulse.** You have to hold a button for 5, 15, 30 or 60 seconds.
- **Simple statistics.** Active focus time, finished rounds, and how often you tried to open a blocked app.
- **Survives a force quit.** Fokus reopens and continues the same session.
- **No permissions, no account, no network access, no dependencies.**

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
- The list and the settings are locked while a session is running.
- Pomodoro time pauses while the Mac sleeps. A nonstop block keeps its end time.
- After a restart, a saved session continues when Fokus opens. Turn on "Open at login" to make that automatic.

## Statistics

- **Focus time** counts focus phases while the Mac is awake. Breaks do not count.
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
| `Sources/Blocker` | Hides apps, covers the ones that cannot be hidden |
| `Sources/Fokus` | Menu bar app |
| `Sources/DummyApp`, `Sources/BlockTest` | Test of the block with a harmless app |

Debug builds only ever block the dummy app.

## License

[MIT](LICENSE)
