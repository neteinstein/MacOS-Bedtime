# How it works

[← Back to the README](../README.md)

## Rules

A rule has the days it **starts** on, a start time and an end time. When the end is at or before the start, the rule ends the next day: **Sun–Thu, 22:30 – 07:00** is on from Sunday 22:30 to Monday 07:00, and so on until Thursday night into Friday morning. Times are clock times where you are, so a rule at 22:30 stays at 22:30 across a daylight saving change; a start that falls in the hour the clocks skip moves to the first minute after it.

A rule with no days, or that ends when it starts, never comes on, and Settings says why. A rule can also be turned off without deleting it.

### When two rules are on at once

Rules are kept in the order of the Settings sidebar. When two are on at the same time, the one **higher up wins outright**: its settings are used and the other's are ignored until it ends. Drag rules to reorder them, or use **Move Up** and **Move Down** in a rule's right-click menu. The menu's **Next** list and each rule's **Now** line take this into account: a rule whose nights are always covered by a higher one says so.

## A night, from start to end

Wind-down checks the rules every five seconds, and as the Mac wakes, the displays change, or the clock or time zone does.

1. **Wind-down reminder,** if the rule has one, the set time before the start.
2. **The start.** The rule comes on: Wind-down quits the rule's apps, runs the shortcut that turns your Focus on, then the rule's own start shortcut and script, switches to Dark Mode and grayscale if the rule does, and the **bedtime reminder** shows if the rule has one.
3. **The fade in.** Over the rule's fade-in time, the volume goes down from where it was to nothing, then mutes, and the screen dims and warms to the rule's settings. With **At once**, they get there straight away.
4. **Sleep,** if the rule has it: a set time after the start, a one-minute countdown, then the displays turn off (`pmset displaysleepnow`) or the Mac goes to sleep (`pmset sleepnow`). **Not tonight** puts it off until the next night.
5. **The end.** The apps open again, in the background, if the rule says so; the shortcut that turns the Focus off runs, then the end shortcut and script; Dark Mode and grayscale go back.
6. **The fade back.** Over the rule's fade-back time, the screen and the volume come back. With **At once**, at the end time. Last of all, every output device gets back exactly the volume and mute it had before the rule.

Nothing changes before the start time: the fade in starts at the start, and the fade back at the end.

## Snooze, skip and pause

- **Snooze** (15, 30 or 60 minutes) pushes bedtime back. During the night, the rule goes off now (the sound and the screen come back, the apps reopen) and comes on again at the end of the snooze, fading in again. Before bedtime, it moves tonight's start; the reminders move with it and show again before the new time. Snoozing again adds to it.
- **Skip tonight** turns tonight's rule off until its end: the one on now, or the next one. Tomorrow night comes as usual.
- **Pause all rules** keeps every rule off until you resume.

**Undo** in the menu, **Resume**, or `winddown://resume` puts the rules back as set.

## You win

Wind-down stops fighting you when you take over:

- **Change the volume or unmute** while a rule is on, and Wind-down leaves the sound alone until the end of the night, and doesn't put the old volume back. The menu says "Sound: yours tonight".
- **Switch the appearance** while a rule has switched it to Dark, and Wind-down leaves it as you set it, morning included.
- **Grayscale** is switched once, at the start: if it goes off during the night, Wind-down doesn't turn it on again until the next night (or the next launch). If it was already on when the rule started, Wind-down leaves it on in the morning too.
- A **Focus** you turn off yourself stays off; the off shortcut still runs at the end, which does nothing if it's already off.

## What's put back, and when

What Wind-down changed is saved to `~/Library/Application Support/org.neteinstein.winddown/state.json` as it goes: the volume and mute each output device had before the rule, whether it switched to Dark Mode or turned grayscale on, which apps it quit, and which Focus shortcut turns the Focus off. So:

- **The Mac slept through the end** (lid closed at night, opened at 08:00): as it wakes, the night ends as it would have at 07:00: the sound back, apps reopened, Focus off.
- **Wind-down crashed or was restarted** during the night: the next launch carries on with the same night, without quitting apps or running the start shortcuts again, and still puts everything back in the morning.
- **Quit** in the menu ends the night there and then: the sound, the screen, the appearance and the apps go back as they were, and the Focus goes off. Open Wind-down again during the night and the rule comes on again.

The dimming and warmth are made by scaling each display's gamma table, which macOS puts back by itself whenever the app that set it quits, so a screen can never be left dark. Grayscale outlives the app, so Wind-down turns it off as it quits.

## The sound

Wind-down works on the output device in use (the speakers, headphones, AirPlay, Bluetooth). It remembers the volume and mute of each device it touches during the night, so headphones plugged in at midnight are muted too, and each device gets its own volume back in the morning. Devices with no volume control (some HDMI and digital outputs) are only muted; devices with neither control are left alone, and the log says so.

The volume comes down in a curve (it keeps the square of what's left), which sounds even to the ear rather than staying loud and dropping off at the end.

## The screen

Each display's own gamma table, as macOS and its colour profile set it, is read before Wind-down changes anything, then scaled: all three channels for dimming, and green a little and blue more for warmth, following the colour of a black body from 6500 K (no warmth) down to 2300 K (full). Dimming stops at 85%, so the screen never goes black.

This works on built-in and external displays alike, and needs no permission. It doesn't change the backlight, so it saves less battery than lowering the brightness would. Night Shift and True Tone keep working underneath it. Apps that also change gamma tables (f.lux, for example) and Wind-down would undo each other: use one or the other for warmth.

## Focus

macOS doesn't let apps turn a Focus on or off. Shortcuts can, so Wind-down runs two shortcuts you make once:

1. Open **Shortcuts** and make a shortcut, say **Sleep Focus On**, with one action: **Set Focus** › Sleep › **Turn On**.
2. Make another, **Sleep Focus Off**: **Set Focus** › Sleep › **Turn Off**.
3. In the rule, turn on **Turn a Focus on** and pick the two shortcuts.

Wind-down runs them with the `shortcuts` command (`shortcuts run "Sleep Focus On"`), as you.

## Links

| Link | Does |
|---|---|
| `winddown://snooze?minutes=30` | Snooze, 15 minutes when not given, up to 12 hours |
| `winddown://skip` | Skip tonight |
| `winddown://pause` | Pause all rules |
| `winddown://resume` | Undo a pause, a snooze or a skip |
| `winddown://settings` | Open Settings |

Links from when the app was called Bedtime (`bedtime://skip` and so on) still work.

## Known limits

- **Brightness:** Wind-down dims with the gamma table, not the backlight. The screen looks darker, but the backlight, and the battery it uses, stay the same.
- **DisplayLink and some docks** don't support gamma tables, so screens on them aren't dimmed or warmed.
- **Dark Mode on Auto:** when System Settings › Appearance is on Auto, Wind-down leaves the appearance to macOS, since switching it would turn Auto off.
- **Grayscale** uses a call macOS doesn't publish. If a macOS update takes it away, the option is greyed out.
- **Apps with unsaved work** may ask to save instead of quitting; Wind-down doesn't force them.
- **Sleep** only happens while Wind-down is running and the Mac is awake, of course: it's a countdown on the screen.
