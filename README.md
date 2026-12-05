<div align="center">

<img src="docs/icon.png" width="128" height="128" alt="Wind-down app icon: a crescent moon and stars over a dark hill">

# Wind-down

**Your Mac, winding down with you.**

A small Mac menu bar app that quiets your Mac at night on a schedule you set: the sound mutes and comes back in the morning, the screen dims and warms, a Focus turns on, the apps that keep you up quit, and a gentle reminder says it's time. Rules for weeknights, weekends, or anything else, each with its own times and what it does.

[![Version 1.0.6](https://img.shields.io/badge/version-1.0.6-4F46E5)](Support/Info.plist)
[![Build](https://github.com/neteinstein/MacOS-Wind-down/actions/workflows/build.yml/badge.svg)](https://github.com/neteinstein/MacOS-Wind-down/actions/workflows/build.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111?logo=apple&logoColor=white)
[![Homebrew](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fraw.githubusercontent.com%2Fneteinstein%2Fhomebrew-tap%2Fmain%2FFormula%2Fwind-down.rb&search=version%20%22%28%5B%5E%22%5D%2B%29%22&replace=%241&label=homebrew&color=FBB040&logo=homebrew&logoColor=white)](https://github.com/neteinstein/homebrew-tap/blob/main/Formula/wind-down.rb)
[![DMG downloads](https://img.shields.io/github/downloads/neteinstein/MacOS-Wind-down/total?label=dmg%20downloads&logo=apple&logoColor=white&color=0EA5E9)](https://github.com/neteinstein/MacOS-Wind-down/releases)
[![License: Sustainable Use 1.0](https://img.shields.io/badge/license-Sustainable%20Use%201.0-8B5CF6)](LICENSE.md)
[![Donate](https://img.shields.io/badge/donate-%E2%99%A5-EC4899)](https://www.pedrovicente.pt/donate)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-night-dark.webp">
  <img src="docs/screenshots/menu-night-light.webp" width="560" alt="The Wind-down menu during the night: Wind down, winding down until 07:00, with what it does now: sound going down, screen dimmed, warmer colours, Focus on, Slack and Mail quit until the morning, displays off at 23:30; Snooze and Skip tonight; and the next nights">
</picture>

</div>

---

## How to install

You can download [Wind-down.dmg](https://github.com/neteinstein/MacOS-Wind-down/releases/latest/download/Wind-down.dmg) and follow [Install Wind-down](docs/download.md), a step-by-step guide.

With [Homebrew](https://brew.sh/) via Terminal:

```bash
brew install neteinstein/tap/wind-down

brew trust --formula neteinstein/tap/wind-down

brew services start neteinstein/tap/wind-down
```

The first command installs it.

The second command marks it as trusted, since recent Homebrew versions won't run formula code from a third-party tap (anything outside Homebrew's own) until the user running brew says they trust it.

The third command starts it now and at every login. It needs macOS 14 or later; more in [Install](#install).

## Why

"Just one more episode." "Just one more email." At 23:40 the Mac is as bright, loud and busy as it was at noon.

Wind-down makes the evening feel like evening. You say when your nights start and end, and what should happen: the Mac goes quiet, the screen gets darker and warmer, the chat apps close, and a card in the middle of the screen says it's time. In the morning, everything comes back as it was.

## A look around

### The menu

<table>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-evening-dark.webp">
  <img src="docs/screenshots/menu-evening-light.webp" alt="The menu in the evening: Bedtime in 1h 25m, Wind down tonight at 22:30, with Snooze and Skip tonight and the next nights">
</picture>
<b>Before bedtime.</b> How long until tonight's rule comes on, which one it is, and the next few nights. Snooze it, or skip tonight.
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-night-dark.webp">
  <img src="docs/screenshots/menu-night-light.webp" alt="The menu during the night: Wind down, winding down, with the sound, the screen, Focus and the apps it quit">
</picture>
<b>During the night.</b> What the rule does right now, line by line, and when it all comes back.
</td>
</tr>
</table>

### Reminders, and the sleep countdown

<table>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/reminder-dark.webp">
  <img src="docs/screenshots/reminder-light.webp" alt="The full-screen reminder: Time to wind down, Wind down starts at 22:30, with Skip tonight, Snooze 15 min and OK">
</picture>
<b>Time to wind down.</b> A while before bedtime, and at bedtime if you like: as a notification, or as a card over a blurred screen, harder to miss. Both have <b>Snooze</b> and <b>Skip tonight</b>.
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/sleep-dark.webp">
  <img src="docs/screenshots/sleep-light.webp" alt="The sleep countdown: The displays turn off in 0:42, Wind down is on, with Not tonight and Sleep now">
</picture>
<b>Lights out.</b> A while after bedtime the displays turn off, or the Mac goes to sleep, after a one-minute countdown you can put off with <b>Not tonight</b>.
</td>
</tr>
</table>

### In the menu bar

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-bar-dark.webp">
  <img src="docs/screenshots/menu-bar-light.webp" width="460" alt="The menu bar item: a moon with 1h 25m until bedtime, a filled moon and stars during the night, and a sleeping moon while paused">
</picture>

A moon, with the time left until bedtime once it's close (you choose how close, or turn it off). It fills with stars while a rule is on, and sleeps while every rule is paused.

### Settings

<table>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-general-dark.webp">
  <img src="docs/screenshots/settings-general-light.webp" alt="Settings, General: pause all rules, the countdown in the menu bar, open at login, permissions and winddown:// links">
</picture>
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-about-dark.webp">
  <img src="docs/screenshots/settings-about-light.webp" alt="Settings, About: version, update check, feedback and donations">
</picture>
</td>
</tr>
</table>

<details>
<summary><b>A whole rule</b></summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-rule-dark.webp">
  <img src="docs/screenshots/settings-rule-light.webp" width="640" alt="Settings, the Wind down rule: every day from 22:30 to 07:00, fading in over 30 minutes and back over 15, muting the sound, dimming the screen 45% and warming it, a Focus through two shortcuts, a reminder 15 minutes before shown full screen, quitting Slack and Mail and opening them again in the morning, and turning the displays off an hour after bedtime">
</picture>

</details>

<sub>Screenshots show sample rules.</sub>

## What it does

- **Rules, as many as you like:** each with a name, the days it starts on, and when it starts and ends ("Weeknights, Sun–Thu, 22:30 – 07:00", "Weekend, Fri–Sat, 23:45 – 09:30"). A rule that ends before it starts ends the next morning.
- **One rule at a time, in your order:** when two rules are on at once, the one higher in the Settings sidebar wins outright. Drag rules to reorder them.
- **Fades in and back, or switches at once:** each rule picks how long the sound and the screen take to reach its settings from the start time (at once, or over 5 minutes to an hour and a half), and how long they take to come back from the end time. Nothing changes before the times you set.
- **Mutes the sound,** bringing the volume down gently if it fades, and puts back exactly the volume you had when the rule ends. Plug in headphones at night and they're muted too.
- **Dims and warms the screen** on every display, external monitors included, from a touch darker to very dark, and from neutral to candle-warm (about 2300 K). **Preview** tries it for a few seconds from Settings.
- **Grayscale and Dark Mode,** if you like: a grey screen is a lot less tempting, and Dark Mode switches back to Light in the morning.
- **Turns a Focus on,** such as Sleep, and off again in the morning, through two shortcuts you make once in Shortcuts (macOS has no way for apps to set a Focus themselves).
- **Quits the apps that keep you up,** the way ⌘Q does, so they can still ask to save your work, and opens them again in the morning.
- **Reminds you:** a while before bedtime ("Time to wind down") and at bedtime, as a notification or a full-screen card, with **Snooze** and **Skip tonight**.
- **Puts the Mac to sleep,** or just the displays, a while after bedtime, after a one-minute countdown with **Not tonight**.
- **Runs your own shortcuts and scripts** at a rule's start and end, for everything else: the lights, the music, the thermostat.
- **Gives way to you:** snooze bedtime 15, 30 or 60 minutes, skip tonight, or pause every rule, from the menu, a reminder, or a link. Change the volume or the appearance yourself while a rule is on, and Wind-down leaves it alone until the morning.
- **Works with Shortcuts and scripts:** `winddown://snooze?minutes=30`, `winddown://skip`, `winddown://pause` and `winddown://resume` do the same from Shortcuts' Open URLs, a script (`open winddown://skip`) or any other app.
- **Never leaves the Mac stuck at night:** what it changed is saved as it goes, so a restart, a crash or a night the Mac slept through still ends with the volume, the appearance and the apps as they were. The dimming goes away by itself if Wind-down quits, and **Quit** in the menu puts everything back.

## Permissions, and what leaves your Mac

Wind-down has no server, no analytics and no crash reporting. Your rules stay on your Mac, in its preferences.

| What | Why | When |
|---|---|---|
| Nothing | Dimming, warmth, grayscale and the volume | Always: they need no permission. |
| **Notifications** | Reminders shown as notifications | macOS asks the first time a rule has them. |
| **Automation › System Events** | Switching Dark Mode on and off | macOS asks the first time a rule switches it. |
| Running the shortcuts you picked | Focus, and your start and end shortcuts | Through the `shortcuts` command, as you. |
| Running the scripts you wrote | Your start and end scripts | With zsh, as you, from your home folder. |
| One request for the newest version number | The update check | Once a day, and when you check in Settings › About. GitHub sees your IP address, nothing else. |

Grayscale uses a call macOS doesn't publish (the one behind Accessibility's colour filters). If a macOS update takes it away, the option is greyed out and the rest of Wind-down works as before.

## Install

With [Homebrew](https://brew.sh/):

```bash
brew install neteinstein/tap/wind-down
```

It needs macOS 14 or later and the Xcode command line tools: Homebrew builds the app on your Mac. No Terminal? [Download](#download) the app instead.

### Run it

Once:

```bash
open "$(brew --prefix)/opt/wind-down/Wind-down.app"
```

Or every time you log in:

```bash
brew services start wind-down
```

### Download

No Homebrew or Terminal needed: [Install Wind-down](docs/download.md) walks through downloading [Wind-down.dmg](https://github.com/neteinstein/MacOS-Wind-down/releases/latest/download/Wind-down.dmg), dragging it into Applications and allowing it the first time (it isn't signed by Apple). Send that page to anyone who isn't technical.

### Set it up

1. Click the moon in the menu bar, then the gear (**Settings**).
2. Wind-down starts with two rules, **Weeknights** (Sunday to Thursday, 22:30 – 07:00) and **Weekend** (Friday and Saturday, 23:30 – 09:00), that mute the sound, dim and warm the screen over half an hour, and remind you 15 minutes before. Change their times and what they do, turn them off, or add your own with **Add Rule**.
3. Optional: in **General**, turn on **Open Wind-down at login** (or use `brew services`).

That's it.

### Update

```bash
brew update && brew upgrade wind-down
```

Then restart it with `brew services restart wind-down`, or just open it again: the new version takes over from the old copy. Or let the app tell you: it checks for a new version once a day, and when there is one, a blue arrow appears in the menu. More in [Install and update](docs/install.md), including building from source.

### Coming from Bedtime

Wind-down was called Bedtime up to version 1.0.2. The first time Wind-down runs, it quits any Bedtime still running (which puts back what it changed) and takes over its rules and settings, so there's nothing to set up again. `bedtime://` links keep working.

- **Homebrew:** `brew update && brew upgrade` moves the `bedtime` formula to `wind-down`. If you started Bedtime with `brew services`, run `brew services start wind-down` once.
- **Downloaded:** drag the new Wind-down into Applications, then drag the old Bedtime to the Bin. If you had **Open Bedtime at login** on, turn on **Open Wind-down at login** in Settings › General.
- macOS asks again for the permissions Wind-down uses (notifications, and System Events for Dark Mode).

## Feedback and issues

Found a bug, or have an idea? [Open an issue](https://github.com/neteinstein/MacOS-Wind-down/issues). Settings › About › **Send feedback or report a bug** takes you there too.

To help track a problem down, click **Enable debug logs** next to it. A **Logs** pane appears in Settings and shows what Wind-down does as it happens: rules coming on and going off, the sound, apps quit and reopened, reminders. **Send feedback** then opens a new issue with the log's newest lines filled in, and copies the whole log to the clipboard. While logging is on, the log is also saved to `~/Library/Logs/Wind-down/debug.log`. **Turn off** in Logs stops logging and deletes it.

## Common issues

### Homebrew prints "Permission denied" about a lock file

```
Error: Permission denied @ rb_sysopen - /opt/homebrew/var/homebrew/locks/….download.lock
```

You'll see this while brew is "Downloading Homebrew API data" if Homebrew belongs to another account on your Mac, such as a separate admin account (`ls -ld /opt/homebrew` shows whose it is). Brew can't refresh that account's download cache from yours, so it skips the refresh and carries on. It's harmless: the command still does its work, and `brew services start` still ends with `Successfully started wind-down`.

Install and upgrade Wind-down from the account that owns Homebrew. Settings › About › **Update in Terminal…** does this for you: it runs the upgrade as that account, asking for its password, and restarts the app from yours. Run `brew services` from the account you log in to the desktop with, since the app has to run in your desktop session; from the admin account it fails with `Domain does not support specified action`.

### Update fails with "Cellar is not writable"

```
Error: /opt/homebrew/Cellar is not writable. You should change the
ownership and permissions of /opt/homebrew/Cellar back to your user account
```

Homebrew belongs to another account on your Mac, and only that account can upgrade it. Don't change the ownership as brew suggests: run `brew update && brew upgrade wind-down` from that account, or update from Settings › About › **Update in Terminal…**, which since 1.0.2 runs the upgrade as that account (enter its password when asked) and restarts Wind-down. Version 1.0.1 and earlier stop at this error: update those once from the admin account, by hand.

### The volume didn't come back in the morning

Did you change the volume yourself while the rule was on? Then Wind-down left the sound to you for the rest of the night, and doesn't put it back. The menu says so ("Sound: yours tonight"). Otherwise, turn on debug logs and [open an issue](https://github.com/neteinstein/MacOS-Wind-down/issues) with the log.

### Dark Mode doesn't switch

macOS asks once whether Wind-down may control **System Events**. If you clicked Don't Allow, allow it in System Settings › Privacy & Security › Automation › Wind-down. If your appearance is set to **Auto**, macOS already switches to Dark at night, and Wind-down leaves it to macOS rather than turn Auto off.

### The Focus doesn't turn on

Wind-down runs the shortcuts you picked. Open Shortcuts and run them yourself to check they work: each should have one **Set Focus** action (for example Sleep, Turn On). Renamed a shortcut? Pick it again in the rule.

### The app closes as soon as I open it

Only one copy runs at a time, so a second copy (from `brew services` and **Open at login** together, say) quits straight away and asks the running one to show its menu bar icon:

```bash
pgrep -lf WindDown
```

To see the app's lines in the system log, run this right after it closes:

```bash
log show --last 5m --predicate 'process == "WindDown"' --info
```

## Learn more

- [Install and update](docs/install.md): Homebrew in detail, opening at login, building from source, and a missing menu bar icon.
- [How it works](docs/how-it-works.md): rules and their order, fades, snooze and skip, what's put back and when, and known limits.
- [Development](docs/development.md): tests, how the code is laid out, screenshots and releases.

## License

Wind-down is source-available under the [Sustainable Use License 1.0](LICENSE.md) (SPDX `SUL-1.0`). You can use and change it for free, for personal use or at work, **including commercially** for your own business. You can share it, with or without your changes, as long as you do so for free and for noncommercial purposes. Selling it, building a product or service from it, or including it in one needs a separate licence from the author.

Copyright (c) 2026 Pedro Vicente (https://github.com/neteinstein)
