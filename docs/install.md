# Install and update

[← Back to the README](../README.md)

You need **macOS 14 or later**. Homebrew and source builds also need **Xcode 15+** (the command line tools are enough); the download doesn't.

## Download

Every release has **Wind-down.dmg** attached, built for Apple silicon and Intel. [Install Wind-down](download.md) is the step-by-step guide for installing, allowing and updating it.

The disk image is ad-hoc signed, not signed by Apple, so macOS blocks it the first time until it's allowed with **Open Anyway** in System Settings › Privacy & Security, and again after each update. When a newer version is out, the menu shows a blue arrow, and Settings › About's **Download** opens the [latest disk image](https://github.com/neteinstein/MacOS-Wind-down/releases/latest/download/Wind-down.dmg).

## With Homebrew

```bash
brew install neteinstein/tap/wind-down
```

The formula lives in the [neteinstein/homebrew-tap](https://github.com/neteinstein/homebrew-tap) tap and builds the app from source on your Mac (that's why it needs the Xcode command line tools), so there's nothing to sign or notarize. `brew install --HEAD neteinstein/tap/wind-down` builds the latest `main` instead of the pinned version.

To run it once:

```bash
open "$(brew --prefix)/opt/wind-down/Wind-down.app"
```

- **Updating:** `brew update && brew upgrade wind-down`. Or, when the menu shows a blue arrow, Settings › About › **Update in Terminal…** runs these commands for you and restarts the app. `brew upgrade` doesn't restart a running Wind-down: `brew services restart wind-down` if you started it with `brew services`, otherwise open it again. The new version has the old copy quit and takes its place.
- **Open at login:** run `brew services start wind-down` and leave **Open Wind-down at login** in Settings off. Only one copy runs at a time, so a second login item would just start and quit. The service runs the app from Homebrew's `opt` path, so it keeps starting the newest version after upgrades.
- If Homebrew refuses to load the formula from an untrusted tap, run `brew trust --formula neteinstein/tap/wind-down` first.
- **Homebrew in a separate admin account:** install and upgrade from the admin account as usual, but run `brew services` from the account you log in to the desktop with. The admin account has no desktop session to start the app in, so there it fails with `Domain does not support specified action`. From your own account, brew may print `Error: Permission denied @ rb_sysopen - /opt/homebrew/var/homebrew/locks/….download.lock` while it downloads Homebrew API data: it can't refresh the admin account's download cache. That's harmless, and the command still runs. **Update in Terminal…** notices when Homebrew belongs to another account and runs the upgrade as that account with `su`, asking for its password, then restarts the app from yours.
- Upgrades are ad-hoc signed builds, so macOS may ask again for notifications and for System Events (Dark Mode) after one. Your rules are kept.

## From source

```bash
git clone https://github.com/neteinstein/MacOS-Wind-down
cd MacOS-Wind-down
scripts/build-app.sh
open build/Wind-down.app
```

To update later: quit the app, then `git pull && scripts/build-app.sh` and reopen it.

To try the app with sample rules, without it changing anything on your Mac (no volume, no screen, no apps, no reminders), start it with `WINDDOWN_DEMO=1`:

```bash
open -n --env WINDDOWN_DEMO=1 build/Wind-down.app
```

## First run

Wind-down starts with two rules, **Weeknights** and **Weekend**. Open **Settings…** from the moon in the menu bar:

1. **General:** pause every rule, the countdown to bedtime in the menu bar, open at login, and the permissions Wind-down may ask for.
2. **Rules** (one per rule in the sidebar): when it starts and ends and on which days, how it fades, and what it does: the sound, the screen, Focus, reminders, apps, sleep, and your own shortcuts and scripts. Drag rules in the sidebar to change which wins when two are on at once.
3. **About:** the version, updates, feedback and debug logs.

## No icon in the menu bar?

If the icon is hidden, in System Settings › Menu Bar or by ⌘-dragging it out of the menu bar, Wind-down keeps running its rules without it. Open the app again to bring the icon back. If it disappears again, turn Wind-down back on under **Allow in the Menu Bar** in System Settings › Menu Bar.
