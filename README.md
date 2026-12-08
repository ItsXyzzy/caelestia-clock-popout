# Caelestia Clock Popout

A calendar, timer, stopwatch and Pomodoro popout for the bar clock in the [Caelestia](https://github.com/caelestia-dots/shell) shell, built in Material 3 Expressive. While a timer runs, the bar clock itself turns into the countdown.

## What's in it

**Calendar**
- Only the weeks the month actually touches, starting on your locale's first day
- Today marked with a slowly turning shape, and a hover blob that glides between days
- Scroll or use the arrows to change month, and click the title to jump back to today
- **Public holidays** for your country, worked out from your system timezone, marked with a dot
- **Countdowns:** click any day to name it. A "Coming up" list shows days left and how far along you are since adding it

**Timer**
- Presets, plus scroll on the dial: the left side changes minutes, the right side changes seconds
- A wavy ring that drains, a face that changes shape with the state, and rolling digits
- A notification and a sound when it's done. It survives shell restarts

**Focus (Pomodoro)**
- Focus, short break and long break, with a long break every 4 rounds. Scroll the chips to set the lengths
- Breaks switch to your tertiary colour, so you can tell the phase at a glance
- Optional auto-start for the next phase, plus skip and stop

**Stopwatch**
- Centiseconds and laps, with the fastest and slowest lap highlighted

**On the bar**
- While a timer or focus session runs, the clock becomes a pill that drains from the top with the time left in it. The real time sits in a cutout at the bottom
- Grey when paused, red when finished. Pomodoro rounds show as a small stack of segments

## Screenshots
![Timer running, with the bar clock counting down](screenshots/timer-running.png)
![Focus session running, rounds on the bar](screenshots/focus-running.png)
![Bar clock when a timer finishes](screenshots/bar-finished.png)
![Calendar with holidays and coming up](screenshots/calendar.png)
![Timer](screenshots/timer.png)
![Stopwatch](screenshots/stopwatch.png)
![Focus (Pomodoro) setup](screenshots/focus.png)
![Adding a countdown](screenshots/countdown.png)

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
```

Run it again any time to change it. Then restart the shell and hover the clock. Don't use sudo. It installs into `~/.config/quickshell/caelestia`, copying the system config there first if you don't have one, so package updates won't undo it.

## Uninstall

```bash
./uninstall.sh
```

Your timers, countdowns and holiday cache stay in `~/.local/state/caelestia` (`chrono.json`, `countdowns.json`, `holidays.json`). Delete them if you want a clean slate.

## Good to know

- It replaces the stock `Clock.qml` and patches three small lines into `Bar.qml`, `Content.qml` and `Wrapper.qml`. The originals are saved with a `.clock-bak` suffix. The uninstaller reverses the patches, so changes other mods made to those files are kept.
- The `Wrapper.qml` patch lets the popout take keyboard focus while you name a countdown, the same way the Wi-Fi password field does. Keep the mouse over the popout while you type, because moving off it closes the popout.
- Holidays come from [Nager.Date](https://date.nager.at) (free, no key). They're fetched once per year and cached. Only nationwide holidays are shown.
- If a timer ends while the shell is off or the laptop is asleep, the notification comes when it's back.
- Only tested on CachyOS with Hyprland.

## Manual install

1. Copy `qml/modules/bar/popouts/clock/` to `~/.config/quickshell/caelestia/modules/bar/popouts/`.
2. Copy the three files in `qml/services/` to `~/.config/quickshell/caelestia/services/`.
3. Copy `qml/modules/bar/components/Clock.qml` over the stock one.
4. Apply the patches from inside `~/.config/quickshell/caelestia`: `patch -p1 < /path/to/patches/Bar.qml.patch`, and the same for `Content.qml.patch` and `Wrapper.qml.patch`. Each one is a couple of lines, so you can also make the changes by hand.

## License

GPL-3.0
