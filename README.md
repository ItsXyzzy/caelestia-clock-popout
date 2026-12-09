# Caelestia Clock Popout

A calendar, timer, stopwatch, Pomodoro and world clock popout for the bar clock in the [Caelestia](https://github.com/caelestia-dots/shell) shell, built in Material 3 Expressive. While a timer runs, the bar clock itself turns into the countdown.

## What's in it

**Calendar**
- Only the weeks the month actually touches, starting on your locale's first day
- Today marked with a slowly turning shape, and a hover blob that glides between days
- Scroll or use the arrows to change month, and click the title to jump back to today
- **Public holidays** for your country, worked out from your system timezone, marked with a dot
- **Countdowns:** click any day to name it. A "Coming up" list shows days left and how far along you are since adding it
- Tap the Week chip in the header to swap it for your next countdown

**Timer**
- Presets, plus scroll on the dial: the left side changes minutes, the right side changes seconds
- A wavy ring that drains, a face that changes shape with the state, and rolling digits
- A notification and a sound when it's done. It survives shell restarts

**Focus (Pomodoro)**
- Focus, short break and long break, with a long break every 4 rounds. Scroll the chips to set the lengths
- Breaks switch to your tertiary colour, so you can tell the phase at a glance
- Optional auto-start for the next phase, plus skip and stop
- Turns on Do Not Disturb during focus and off for breaks (optional). It only undoes DND it turned on, and backs off if you turn it off yourself
- A stats page: day streak, today, best streak, totals, and your last seven days as a chart
- A short line of encouragement for each phase (shuffled, so they don't repeat soon), and a proper congratulations when you finish a full cycle. They're in `services/ChronoLines.js` if you want to write your own

**World clocks**
- A daylight ribbon across the top: one day from midnight to midnight, shading through night, dawn, day and dusk, with you and each city sitting at their current local hour
- A card per city with its local time, how far ahead or behind it is (and whether it's already tomorrow there), and its real next sunrise or sunset
- The badge changes with the sun: a sun by day, a dome on the horizon at dawn and dusk, a moon at night. Hover it to remove the city
- Search every timezone on your system by city, country code or zone. Up to 5 cities
- Works offline: zones and coordinates come from your system's tzdata, offsets from `date` (so daylight saving is always right), and sunrise/sunset from the standard solar formula

**Stopwatch**
- Centiseconds and laps, with the fastest and slowest lap highlighted

**On the bar**
- While a timer or focus session runs, the clock becomes a pill that drains from the top with the time left in it. The real time sits in a cutout at the bottom
- Grey when paused, red when finished. Pomodoro rounds show as a small stack of segments
- The stopwatch shows there too, in your secondary colour: the fill ticks up a notch every second and pours back down with a bounce each minute, and laps make it flash
- Middle-click the clock to pause or resume whatever's running, or to dismiss a finished timer

## Screenshots

![The clock popout on the desktop](screenshots/calendar.png)

<table>
  <tr>
    <td align="center"><img src="screenshots/timer-running.png" width="280" alt="Timer running"></td>
    <td align="center"><img src="screenshots/focus-running.png" width="280" alt="Focus session running"></td>
    <td align="center"><img src="screenshots/bar-finished.png" width="58" alt="Bar clock when a timer finishes"></td>
  </tr>
  <tr>
    <td align="center"><sub>Timer running. The bar clock drains with it</sub></td>
    <td align="center"><sub>Focus session, with rounds on the bar</sub></td>
    <td align="center"><sub>Finished</sub></td>
  </tr>
</table>

<table>
  <tr>
    <td align="center"><img src="screenshots/countdown.png" width="300" alt="Adding a countdown"></td>
    <td align="center"><img src="screenshots/focus.png" width="300" alt="Focus setup"></td>
  </tr>
  <tr>
    <td align="center"><sub>Click a day to start a countdown</sub></td>
    <td align="center"><sub>Pomodoro lengths and auto-start</sub></td>
  </tr>
</table>

<details>
<summary>More: timer and stopwatch on the full desktop</summary>

![Timer](screenshots/timer.png)
![Stopwatch](screenshots/stopwatch.png)

</details>

## Install

```bash
git clone https://github.com/ItsXyzzy/caelestia-clock-popout.git
cd caelestia-clock-popout
./install.sh
```

It shows the country it detected for public holidays and lets you keep automatic detection, pick a two-letter code, or turn holidays off. To skip the question:

```bash
./install.sh --country IE      # or GB, US, DE...
./install.sh --country none    # no holidays
./install.sh --refresh-days 7  # refetch cached holidays weekly (default 30)
./install.sh --mute            # no finish sound, notifications only
```

Run it again any time to change it. Then restart the shell and hover the clock. Don't use sudo. It installs into `~/.config/quickshell/caelestia`, copying the system config there first if you don't have one, so package updates won't undo it.

## Shortcuts

Global shortcuts you can bind in your Hyprland config. The `clock…` ones open the popout at the bar clock on that page; it stays open until you press Escape, click outside, or press the same shortcut again.

Caelestia's Hyprland config is Lua, so add these to `~/.config/caelestia/hypr-user.lua` (it survives updates):

```lua
hl.bind("CTRL + SUPER + C", hl.dsp.global("caelestia:clockCalendar"))
hl.bind("CTRL + SUPER + T", hl.dsp.global("caelestia:clockTimer"))
hl.bind("CTRL + SUPER + F", hl.dsp.global("caelestia:clockFocus"))      -- Timer tab on Focus
hl.bind("CTRL + SUPER + S", hl.dsp.global("caelestia:clockStopwatch"))
hl.bind("CTRL + SUPER + W", hl.dsp.global("caelestia:clockWorld"))
hl.bind("CTRL + SUPER + P", hl.dsp.global("caelestia:focusToggle"))     -- start focus, or pause/resume it
hl.bind("CTRL + SUPER + SHIFT + P", hl.dsp.global("caelestia:clockPause")) -- pause/resume whatever's running
```

On an older hyprlang (`.conf`) setup it's `bind = CTRL SUPER, C, global, caelestia:clockCalendar` and so on.

These keys are free in a stock Caelestia setup; pick others if you like.

## Uninstall

```bash
./uninstall.sh
```

Your timers, countdowns, focus stats and holiday cache stay in `~/.local/state/caelestia` (`chrono.json`, `countdowns.json`, `focus-stats.json`, `holidays.json`, `world-clocks.json`). Delete them if you want a clean slate.

## Good to know

- It replaces the stock `Clock.qml` and patches a few lines into `Bar.qml`, `Content.qml`, `Wrapper.qml`, `ContentWindow.qml` and `Interactions.qml` (the last two let shortcuts open the popout and keep it open). The originals are saved with a `.clock-bak` suffix. The uninstaller reverses the patches, so changes other mods made to those files are kept.
- The `Wrapper.qml` patch lets the popout take keyboard focus while you name a countdown, the same way the Wi-Fi password field does. Keep the mouse over the popout while you type, because moving off it closes the popout.
- Holidays come from [Nager.Date](https://date.nager.at) (free, no key). Only nationwide holidays are shown. Last year, this year and next year are cached and fetched again every 30 days (change it with `--refresh-days`). Other years you scroll to are fetched when you view them but not saved.
- If a timer ends while the shell is off or the laptop is asleep, the notification comes when it's back.
- Only tested on CachyOS with Hyprland.

## Manual install

1. Copy `qml/modules/bar/popouts/clock/` to `~/.config/quickshell/caelestia/modules/bar/popouts/`.
2. Copy the three files in `qml/services/` to `~/.config/quickshell/caelestia/services/`.
3. Copy `qml/modules/bar/components/Clock.qml` over the stock one.
4. Apply the patches from inside `~/.config/quickshell/caelestia`: `patch -p1 < /path/to/patches/Bar.qml.patch`, and the same for `Content.qml.patch`, `Wrapper.qml.patch`, `ContentWindow.qml.patch` and `Interactions.qml.patch`. They're small, so you can also make the changes by hand.

## Credits

Notification icons are from Google's [Material Symbols](https://github.com/google/material-design-icons) (Apache-2.0). They're installed to `~/.local/share/icons/hicolor` so Caelestia can tint them with your scheme.

## License

GPL-3.0
