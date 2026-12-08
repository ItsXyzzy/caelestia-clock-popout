pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.I18n
import qs.utils

// Timer and stopwatch state for the clock popout. It lives here rather than in the
// popout so closing the popout doesn't stop anything. Both store wall-clock
// timestamps instead of counting ticks, so they survive shell restarts and don't drift.
Singleton {
    id: root

    // Timer
    property real timerDuration: 5 * 60 * 1000
    property real timerEnd: 0
    property real timerPausedLeft: 0
    property bool timerFinished: false

    readonly property bool timerRunning: timerEnd > 0
    readonly property bool timerPaused: !timerRunning && timerPausedLeft > 0
    readonly property bool timerActive: timerRunning || timerPaused
    readonly property real timerLeft: timerRunning ? Math.max(0, timerEnd - now) : timerPaused ? timerPausedLeft : timerDuration
    readonly property real timerProgress: timerActive && timerDuration > 0 ? 1 - timerLeft / timerDuration : 0

    // Stopwatch
    property real swStart: 0
    property real swAccum: 0
    property list<real> laps: []

    readonly property bool swRunning: swStart > 0
    readonly property bool swStarted: swRunning || swAccum > 0

    property real now: Date.now()

    function setTimerDuration(ms: real): void {
        if (timerActive)
            return;
        timerDuration = Math.max(1000, Math.min(ms, 100 * 3600 * 1000 - 1000));
        timerFinished = false;
        save();
    }

    function startTimer(): void {
        now = Date.now();
        timerEnd = now + (timerPaused ? timerPausedLeft : timerDuration);
        timerPausedLeft = 0;
        timerFinished = false;
        save();
    }

    function pauseTimer(): void {
        if (!timerRunning)
            return;
        timerPausedLeft = Math.max(1, timerEnd - Date.now());
        timerEnd = 0;
        save();
    }

    function resetTimer(): void {
        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = false;
        save();
    }

    function addTimerTime(ms: real): void {
        if (!timerActive) {
            setTimerDuration(timerDuration + ms);
            return;
        }
        if (timerRunning)
            timerEnd += ms;
        else
            timerPausedLeft += ms;
        timerDuration += ms;
        save();
    }

    function finishTimer(): void {
        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = true;
        save();

        Quickshell.execDetached(["notify-send", "-a", "caelestia-shell", "-u", "critical", "-i", "alarm-symbolic", Tr.tr("Time's up"), Tr.tr("Your %1 timer has finished").arg(root.formatShort(root.timerDuration))]);
        Quickshell.execDetached(["sh", "-c", "f=/usr/share/sounds/freedesktop/stereo/complete.oga; [ -f \"$f\" ] || exit 0; command -v pw-play >/dev/null && exec pw-play \"$f\"; command -v paplay >/dev/null && exec paplay \"$f\""]);
    }

    function swElapsed(): real {
        return swAccum + (swRunning ? Date.now() - swStart : 0);
    }

    function startStopwatch(): void {
        if (swRunning)
            return;
        swStart = Date.now();
        save();
    }

    function pauseStopwatch(): void {
        if (!swRunning)
            return;
        swAccum += Date.now() - swStart;
        swStart = 0;
        save();
    }

    function lap(): void {
        if (!swRunning)
            return;
        laps = [...laps, swElapsed()];
        save();
    }

    function resetStopwatch(): void {
        swStart = 0;
        swAccum = 0;
        laps = [];
        save();
    }

    // "5 min", "1 h 30 min", "45 s"
    function formatShort(ms: real): string {
        const total = Math.round(ms / 1000);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = total % 60;
        const parts = [];
        if (h > 0)
            parts.push(Tr.tr("%1 h").arg(h));
        if (m > 0)
            parts.push(Tr.tr("%1 min").arg(m));
        if (s > 0 && h === 0)
            parts.push(Tr.tr("%1 s").arg(s));
        return parts.join(" ") || Tr.tr("0 s");
    }

    // Counting down, so round up: a timer with 0.4s left still shows 00:01.
    function formatTimer(ms: real): string {
        const total = Math.ceil(ms / 1000);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = total % 60;
        const pad = n => n.toString().padStart(2, "0");
        return h > 0 ? `${h}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`;
    }

    function formatStopwatch(ms: real): string {
        const cs = Math.floor(ms / 10) % 100;
        const total = Math.floor(ms / 1000);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = total % 60;
        const pad = n => n.toString().padStart(2, "0");
        return h > 0 ? `${h}:${pad(m)}:${pad(s)}.${pad(cs)}` : `${pad(m)}:${pad(s)}.${pad(cs)}`;
    }

    function save(): void {
        saveTimer.restart();
    }

    Timer {
        running: root.timerRunning
        repeat: true
        interval: 200
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now();
            if (root.now >= root.timerEnd)
                root.finishTimer();
        }
    }

    Timer {
        id: saveTimer

        interval: 300
        onTriggered: storage.setText(JSON.stringify({
            timerDuration: root.timerDuration,
            timerEnd: root.timerEnd,
            timerPausedLeft: root.timerPausedLeft,
            swStart: root.swStart,
            swAccum: root.swAccum,
            laps: root.laps
        }))
    }

    FileView {
        id: storage

        printErrors: false
        path: `${Paths.state}/chrono.json`
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.timerDuration = d.timerDuration ?? root.timerDuration;
                root.timerEnd = d.timerEnd ?? 0;
                root.timerPausedLeft = d.timerPausedLeft ?? 0;
                root.swStart = d.swStart ?? 0;
                root.swAccum = d.swAccum ?? 0;
                root.laps = d.laps ?? [];
            } catch (e) {}
        }
    }
}
