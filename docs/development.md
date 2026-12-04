# Development

[← Back to the README](../README.md)

```bash
swift test
```

The tests cover the rules: their nights across days and daylight saving changes, which rule wins when two are on, fading in and back, snooze, skip and pause, the reminders and the sleep countdown and when they're due, the colour maths for dimming and warmth, the volume curve and telling the user's own volume changes from Wind-down's, the saved state, the menu's text, `winddown://` links, and the update check. They run on Linux too. CI builds the app and runs the tests on macOS, and the tests on Linux, for every push.

To build and run the app, see [From source](install.md#from-source).

| Folder | What's in it |
|---|---|
| [`Sources/WindDownCore`](../Sources/WindDownCore) | Platform-independent rules: `Rule` (a rule and its settings), `Schedule` (its nights on the calendar), `Planner` (`Plan`: the rule on now, its phase and intensity, what the Mac should look and sound like, the next nights, and snooze, skip and pause as `Overrides`), `Events` (reminders and sleep, and when they're due), `ScreenMath` and `SoundMath` (gamma scaling for dim and warmth, the volume curve), `EngineState` (what Wind-down changed and has to put back), `Formatting`, `Links`, `UpdateCheck`, `SupportNudge` and `DebugLog` |
| [`Sources/WindDown`](../Sources/WindDown) | The macOS app: `WindDownController` (the engine: ticks, start and end of a night, effects, reminders), `SystemAudio` (Core Audio volume and mute), `ScreenTint` (gamma tables, grayscale), `System` (Dark Mode through System Events, shortcuts and scripts, quitting and reopening apps), `Notifier`, `Cards` (the full-screen reminder and sleep countdown), `MenuView`, `SettingsView` and `RuleEditor`, `UpdateChecker`, `AppLog`, and `Snapshots` (the demo and the README's screenshots) |
| [`Tests`](../Tests) | Unit tests for the core |
| [`scripts/build-app.sh`](../scripts/build-app.sh) | Builds and signs `Wind-down.app` |
| [`scripts/make-dmg.sh`](../scripts/make-dmg.sh) | Packs it into `Wind-down.dmg` |
| [`scripts/screenshots.sh`](../scripts/screenshots.sh) | Renders the README's screenshots |
| [`Support`](../Support) | `Info.plist`, the entitlements, and the icon (`AppIcon.svg` is the source of `AppIcon.icns` and `docs/icon.png`) |

## Screenshots

```bash
scripts/screenshots.sh
```

Renders `docs/screenshots/*.webp`: the menu during the night and before bedtime, the menu bar item, the reminder card, the sleep countdown and the Settings panes, in light and dark. The app draws them itself, with sample rules and a fixed clock in place of yours, changes nothing on the Mac, and runs next to a copy you already have open. It needs `cwebp` (`brew install webp`). Run it after changing how the menu, the cards or Settings look, and commit the new images. CI renders them too, for every push, as the **screenshots** artifact of the Build workflow.

## Releases

Every change that lands on `main` is a new version, and Homebrew users get it once the tap serves it. [AGENTS.md](../AGENTS.md) has the steps: the version bump, the README badge, and the PR on [neteinstein/homebrew-tap](https://github.com/neteinstein/homebrew-tap).
