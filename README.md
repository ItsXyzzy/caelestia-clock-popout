# Caelestia Clock Popout

A popout for the bar clock in the [Caelestia](https://github.com/caelestia-dots/shell) shell, with a calendar, timer, stopwatch, Pomodoro and world clocks, built in Material 3 Expressive. While a timer runs, the bar clock turns into the countdown itself.

## What's in it

### Header

- The top of the popout shows today's date with its ordinal (11th, 22nd) and the time in big digits.
- Double-click the time to add seconds, and double-click again to hide them. It remembers your choice.
- The chip on the right shows the week number. If the header gets tight, it shortens from "Week 50" to "W50".
- Tap the chip to swap it for your next countdown. The name wraps onto two lines if it's long, with the days left in a badge beside it. Tap again to go back to the week.

### Calendar

- The grid only shows the weeks the month actually touches, and starts on your locale's first day of the week.
- Today has a slowly turning shape behind it, and a hover blob glides between days as you move the mouse.
- Scroll or use the arrows to change month. Click the month title to jump back to today.
- Public holidays for your country get a dot. The country is worked out from your system timezone.
- Click any day to start a countdown to it. The "Coming up" list underneath shows how many days are left and how far along you are since you added it.

### Timer

- Pick a preset, or scroll on the dial: the left side changes minutes and the right side changes seconds.
- The ring drains as time runs out, the face changes shape with the timer's state, and the digits roll.
- You get a notification and a sound when it's done, and it keeps going across shell restarts.

### Focus (Pomodoro)

- Focus, short break and long break, with a long break every 4 rounds. Scroll the chips to set the lengths.
- Breaks switch to your tertiary colour, so you can tell which phase you're in at a glance.
- The next phase can start automatically, and you can skip or stop at any point.
- It can turn on Do Not Disturb while you focus and turn it off for breaks. It only turns off DND it turned on itself, and if you switch DND off mid-phase it leaves it alone.
- The stats page opens from the chart button that slides out beside the Focus tab. It shows your day streak, today's sessions, your best streak, totals, and the last seven days as a chart.
- The speaker button next to it mutes the ding for Focus phases. You still get the notifications, and the plain timer keeps its sound (install with `--mute` to silence everything).
- Each phase comes with a short line of encouragement, shuffled so they don't repeat for a while, and finishing a full cycle gets a proper congratulations. The lines live in `services/ChronoLines.js` if you want to write your own.

### World clocks

- A daylight ribbon runs across the top. It covers one day from midnight to midnight, shading from night through dawn and day to dusk, and you and each city sit on it at your current local hour.
- Each city gets a card with its local time, how far ahead or behind you it is (including whether it's already tomorrow there), and its real next sunrise or sunset.
- The badge follows the sun: a sun by day, a dome on the horizon around dawn and dusk, and a moon at night. Hover the badge to remove the city.
- Search every timezone on your system by city, country code or zone name. You can add up to 5 cities.
- It all works offline. Zones and coordinates come from your system's tzdata, offsets from `date` (so daylight saving is always right), and sunrise and sunset from the standard solar formula.

### Stopwatch

- Centiseconds and laps, with your fastest and slowest laps highlighted.

### On the bar

- While a timer or focus session runs, the clock becomes a pill that drains from the top with the time left inside it. The real time sits in a cutout at the bottom.
- It turns grey when paused and red when finished. During Pomodoro, a small stack of segments shows your rounds.
- The stopwatch shows up there too, in your secondary colour. The fill ticks up a notch every second and pours back down with a bounce each minute, and it flashes when you take a lap.
- Middle-click the clock to pause or resume whatever's running, or to dismiss a finished timer.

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

The installer shows the country it detected for public holidays. You can keep automatic detection, type a two-letter country code, or turn holidays off. To skip the question, pass it as an option:

```bash
./install.sh --country IE      # or GB, US, DE...
./install.sh --country none    # no holidays
./install.sh --refresh-days 7  # refetch cached holidays weekly (default 30)
./install.sh --mute            # no finish sound, notifications only
```

You can run it again any time to change these. Afterwards, restart the shell and hover the clock.

Don't use sudo. The installer works on your user config in `~/.config/quickshell/caelestia`, and copies the system config there first if you don't have one yet, so package updates won't undo it.

## Shortcuts

The mod adds global shortcuts you can bind in Hyprland. The `clock…` ones open the popout at the bar clock on a given page, and it stays open until you press Escape, click outside, or press the same shortcut again.

Caelestia's Hyprland config is written in Lua. Add the binds to `~/.config/caelestia/hypr-user.lua`, which survives updates:

```lua
hl.bind("CTRL + SUPER + C", hl.dsp.global("caelestia:clockCalendar"))
hl.bind("CTRL + SUPER + T", hl.dsp.global("caelestia:clockTimer"))
hl.bind("CTRL + SUPER + F", hl.dsp.global("caelestia:clockFocus"))      -- Timer tab on Focus
hl.bind("CTRL + SUPER + S", hl.dsp.global("caelestia:clockStopwatch"))
hl.bind("CTRL + SUPER + W", hl.dsp.global("caelestia:clockWorld"))
hl.bind("CTRL + SUPER + P", hl.dsp.global("caelestia:focusToggle"))     -- start focus, or pause/resume it
hl.bind("CTRL + SUPER + SHIFT + P", hl.dsp.global("caelestia:clockPause")) -- pause/resume whatever's running
```

These keys are free in a stock Caelestia setup, but use whatever suits you. On an older hyprlang (`.conf`) setup, the same bind looks like `bind = CTRL SUPER, C, global, caelestia:clockCalendar`.

## Uninstall

```bash
./uninstall.sh
```

Uninstalling leaves your saved data in `~/.local/state/caelestia`: timers (`chrono.json`), countdowns (`countdowns.json`), focus stats (`focus-stats.json`), the holiday cache (`holidays.json`) and your world clocks (`world-clocks.json`). Delete those files too if you want a clean slate.

## Good to know

- The mod replaces the stock `Clock.qml` and patches a few lines into `Bar.qml`, `Content.qml`, `Wrapper.qml`, `ContentWindow.qml` and `Interactions.qml`. The last two are what let shortcuts open the popout and keep it open. Your originals are saved with a `.clock-bak` suffix, and the uninstaller reverses the patches rather than restoring the backups, so changes other mods made to those files survive.
- The `Wrapper.qml` patch lets the popout take keyboard focus while you name a countdown or search for a city, the same way the Wi-Fi password field does. Keep the mouse over the popout while you type, because moving off it closes the popout.
- Holidays come from [Nager.Date](https://date.nager.at), which is free and needs no key. Only nationwide holidays are shown. Last year, this year and next year are cached and fetched again every 30 days, which you can change with `--refresh-days`. Other years are fetched when you scroll to them but not saved.
- If a timer ends while the shell is off or the laptop is asleep, you get the notification once it's back.
- I've only tested it on CachyOS with Hyprland.

## Manual install

1. Copy `qml/modules/bar/popouts/clock/` to `~/.config/quickshell/caelestia/modules/bar/popouts/`.
2. Copy everything in `qml/services/` to `~/.config/quickshell/caelestia/services/`.
3. Copy `qml/modules/bar/components/Clock.qml` over the stock one.
4. Copy the icons in `assets/icons/` to `~/.local/share/icons/hicolor/scalable/apps/`.
5. From inside `~/.config/quickshell/caelestia`, apply each patch with `patch -p1 < /path/to/patches/Bar.qml.patch`, and do the same for `Content.qml.patch`, `Wrapper.qml.patch`, `ContentWindow.qml.patch` and `Interactions.qml.patch`. They're small enough to apply by hand if you'd rather.

## Credits

The notification icons are Google's [Material Symbols](https://github.com/google/material-design-icons), under Apache-2.0. The installer puts them in `~/.local/share/icons/hicolor` so Caelestia can tint them to match your scheme.

## License

GPL-3.0
