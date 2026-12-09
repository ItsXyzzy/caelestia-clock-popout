pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.I18n
import qs.utils
import "ChronoLines.js" as Lines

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

    // Pomodoro. It drives the timer above, so the ring, the bar countdown and the
    // notifications all work unchanged; this only decides what comes next.
    property bool pomoActive: false
    property string pomoPhase: "focus" // focus, short or long
    property int pomoRound: 0 // focus sessions finished in this cycle
    property int pomoFocusMin: 25
    property int pomoShortMin: 5
    property int pomoLongMin: 15
    property int pomoRounds: 4
    property bool pomoAutoStart: true

    // The flavour line for the current phase (see ChronoLines.js).
    property string pomoLine: ""
    // One shuffled bag per kind, drawn from in order so lines don't repeat until
    // the whole list has been seen.
    property var lineBags: ({})

    // Finish sound. The installer's --mute turns it off.
    readonly property bool soundEnabled: true

    // First-run hints, hidden for good once you've used the thing they explain.
    property bool scrollHintSeen: false
    property bool dayHintSeen: false

    readonly property bool pomoBreak: pomoActive && pomoPhase !== "focus"
    readonly property bool pomoWaiting: pomoActive && !timerActive

    function pomoLength(phase: string): real {
        return (phase === "short" ? pomoShortMin : phase === "long" ? pomoLongMin : pomoFocusMin) * 60000;
    }

    function pomoLabel(phase: string): string {
        return phase === "short" ? Tr.tr("Short break") : phase === "long" ? Tr.tr("Long break") : Tr.tr("Focus");
    }

    function setPomoLength(phase: string, min: int): void {
        if (pomoActive)
            return;
        min = Math.max(1, Math.min(120, min));
        if (phase === "short")
            pomoShortMin = min;
        else if (phase === "long")
            pomoLongMin = min;
        else
            pomoFocusMin = min;
        save();
    }

    function nextLine(kind: string): string {
        const source = kind === "short" ? Lines.shortBreak : kind === "long" ? Lines.longBreak : kind === "cycle" ? Lines.cycleDone : Lines.focus;
        let bag = lineBags[kind];
        if (!bag || bag.length === 0) {
            bag = source.slice();
            for (let i = bag.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                [bag[i], bag[j]] = [bag[j], bag[i]];
            }
            // Don't start a fresh bag with the line that was just shown.
            if (bag.length > 1 && bag[bag.length - 1] === pomoLine)
                [bag[0], bag[bag.length - 1]] = [bag[bag.length - 1], bag[0]];
        }
        const line = bag.pop();
        const bags = Object.assign({}, lineBags);
        bags[kind] = bag;
        lineBags = bags;
        return line ?? "";
    }

    function markHint(which: string): void {
        if (which === "scroll" && !scrollHintSeen)
            scrollHintSeen = true;
        else if (which === "day" && !dayHintSeen)
            dayHintSeen = true;
        else
            return;
        save();
    }

    function startPomodoro(): void {
        pomoActive = true;
        pomoPhase = "focus";
        pomoRound = 0;
        pomoLine = nextLine("focus");
        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = false;
        timerDuration = pomoLength("focus");
        startTimer();
    }

    function stopPomodoro(): void {
        pomoActive = false;
        pomoPhase = "focus";
        pomoRound = 0;
        resetTimer();
    }

    // Moves to the next phase. Called when a phase runs out, or early by skip.
    function nextPomoPhase(announce: bool): void {
        const finished = pomoPhase;
        if (finished === "focus") {
            pomoRound += 1;
            pomoPhase = pomoRound >= pomoRounds ? "long" : "short";
        } else {
            if (finished === "long")
                pomoRound = 0;
            pomoPhase = "focus";
        }

        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = false;
        timerDuration = pomoLength(pomoPhase);

        // Finishing the last focus round of a cycle gets a congratulations instead.
        const kind = finished === "focus" && pomoPhase === "long" ? "cycle" : pomoPhase;
        pomoLine = nextLine(kind);

        if (announce) {
            const next = formatShort(timerDuration);
            const title = kind === "cycle" ? Tr.tr("Cycle complete · %1 break").arg(next) : kind === "focus" ? Tr.tr("Back to focus · %1").arg(next) : Tr.tr("Focus done · %1 break").arg(next);
            const icon = kind === "cycle" ? "caelestia-clock-cycle-symbolic" : kind === "focus" ? "caelestia-clock-focus-symbolic" : "caelestia-clock-break-symbolic";
            Quickshell.execDetached(["notify-send", "-a", "caelestia-shell", "-i", icon, title, pomoLine]);
            playSound();
        }

        if (pomoAutoStart)
            startTimer();
        else
            save();
    }

    function playSound(): void {
        if (!soundEnabled)
            return;
        Quickshell.execDetached(["sh", "-c", "f=/usr/share/sounds/freedesktop/stereo/complete.oga; [ -f \"$f\" ] || exit 0; command -v pw-play >/dev/null && exec pw-play \"$f\"; command -v paplay >/dev/null && exec paplay \"$f\""]);
    }

    function setTimerDuration(ms: real): void {
        if (timerActive || pomoActive)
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
        if (pomoActive) {
            nextPomoPhase(true);
            return;
        }

        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = true;
        save();

        Quickshell.execDetached(["notify-send", "-a", "caelestia-shell", "-u", "critical", "-i", "caelestia-clock-timer-symbolic", Tr.tr("Time's up"), Tr.tr("Your %1 timer has finished").arg(root.formatShort(root.timerDuration))]);
        playSound();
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
            laps: root.laps,
            pomoActive: root.pomoActive,
            pomoPhase: root.pomoPhase,
            pomoRound: root.pomoRound,
            pomoFocusMin: root.pomoFocusMin,
            pomoShortMin: root.pomoShortMin,
            pomoLongMin: root.pomoLongMin,
            pomoRounds: root.pomoRounds,
            pomoAutoStart: root.pomoAutoStart,
            pomoLine: root.pomoLine,
            scrollHintSeen: root.scrollHintSeen,
            dayHintSeen: root.dayHintSeen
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
                root.pomoActive = d.pomoActive ?? false;
                root.pomoPhase = d.pomoPhase ?? "focus";
                root.pomoRound = d.pomoRound ?? 0;
                root.pomoFocusMin = d.pomoFocusMin ?? 25;
                root.pomoShortMin = d.pomoShortMin ?? 5;
                root.pomoLongMin = d.pomoLongMin ?? 15;
                root.pomoRounds = d.pomoRounds ?? 4;
                root.pomoAutoStart = d.pomoAutoStart ?? true;
                root.pomoLine = d.pomoLine ?? "";
                root.scrollHintSeen = d.scrollHintSeen ?? false;
                root.dayHintSeen = d.dayHintSeen ?? false;
            } catch (e) {}
        }
    }
}
