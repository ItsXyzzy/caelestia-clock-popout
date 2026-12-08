pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services

ColumnLayout {
    id: root

    readonly property bool idle: !Chrono.timerActive && !Chrono.timerFinished
    readonly property list<int> presets: [1, 5, 10, 25, 60]

    spacing: Tokens.spacing.large

    Item {
        id: dial

        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Tokens.padding.small
        implicitWidth: Math.round(root.width * 0.62)
        implicitHeight: implicitWidth

        // Wall clock sampled every frame while counting, so the ring drains smoothly
        // instead of stepping with the service's 200ms tick.
        property real frameNow: Date.now()
        // Briefly true after +1 min while running, so that jump still sweeps.
        property bool jumping

        FrameAnimation {
            running: Chrono.timerRunning && root.visible
            onTriggered: dial.frameNow = Date.now()
        }

        Connections {
            function onTimerEndChanged(): void {
                dial.frameNow = Date.now();
                if (Chrono.timerRunning) {
                    dial.jumping = true;
                    jumpReset.restart();
                }
            }

            target: Chrono
        }

        Timer {
            id: jumpReset

            interval: 400
            onTriggered: dial.jumping = false
        }

        // A breathing pulse while the timer is waiting to be dismissed.
        SequentialAnimation on scale {
            running: Chrono.timerFinished && root.visible
            loops: Animation.Infinite
            alwaysRunToEnd: true

            Anim {
                to: 1.05
                type: Anim.FastSpatial
            }
            Anim {
                to: 1
                type: Anim.SlowSpatial
            }
            PauseAnimation {
                duration: 500
            }
        }

        CircularProgress {
            id: ring

            anchors.fill: parent
            value: {
                if (Chrono.timerFinished)
                    return 1;
                if (Chrono.timerRunning)
                    return Math.max(0, Chrono.timerEnd - dial.frameNow) / Chrono.timerDuration;
                return Chrono.timerActive ? Chrono.timerLeft / Chrono.timerDuration : 1;
            }
            strokeWidth: Tokens.padding.small
            fgColour: Chrono.timerFinished ? Colours.palette.m3error : Chrono.timerPaused ? Colours.palette.m3outline : Colours.palette.m3primary
            bgColour: Chrono.timerFinished ? Colours.palette.m3errorContainer : Colours.palette.m3secondaryContainer
            wavy: Chrono.timerRunning
            wavePaused: !root.visible

            // Sweeps back round on reset and when time is added, instead of snapping.
            // Off while counting, or it restarts every frame and lags behind.
            Behavior on clampedVal {
                enabled: !Chrono.timerRunning || dial.jumping

                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        // The face changes shape with the state: calm circle when set, a slowly
        // turning cookie while counting, a burst when it's done.
        // Spun through a cached wrapper so the shape itself isn't rebuilt every frame.
        Item {
            id: faceSpin

            anchors.centerIn: parent
            width: face.implicitSize
            height: face.implicitSize
            layer.enabled: true
            layer.smooth: true
            layer.samples: 4

            RotationAnimator on rotation {
                from: 0
                to: 360
                duration: 40000
                loops: Animation.Infinite
                running: Chrono.timerRunning && root.visible
            }

            MaterialShape {
                id: face

                anchors.centerIn: parent
                implicitSize: (ring.arcRadius - ring.thickness) * 2 - Tokens.padding.medium
                shape: Chrono.timerFinished ? MaterialShape.SoftBurst : Chrono.timerRunning ? MaterialShape.Cookie9Sided : Chrono.timerPaused ? MaterialShape.Cookie4Sided : MaterialShape.Circle
                color: Chrono.timerFinished ? Colours.palette.m3errorContainer : Chrono.timerRunning ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh
                animationEasing: Tokens.anim.expressiveDefaultSpatial
                animationDuration: Tokens.anim.durations.expressiveDefaultSpatial

                Behavior on color {
                    CAnim {}
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 0

            Digits {
                Layout.alignment: Qt.AlignHCenter
                animate: true
                text: Chrono.formatTimer(Chrono.timerFinished ? 0 : Chrono.timerLeft)
                font: Tokens.font.clock.size(Chrono.timerLeft >= 3600000 ? 30 : 38).weight(Font.Bold).build()
                colour: Chrono.timerFinished ? Colours.palette.m3onErrorContainer : Chrono.timerRunning ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                animate: true
                text: {
                    if (Chrono.timerFinished)
                        return Tr.tr("Time's up");
                    if (Chrono.timerPaused)
                        return Tr.tr("Paused");
                    if (Chrono.timerRunning)
                        return Tr.tr("Ends at %1").arg(Qt.formatDateTime(new Date(Chrono.timerEnd), Units.twelveHourClock ? "h:mm A" : "HH:mm"));
                    return Tr.tr("Scroll to adjust");
                }
                color: Chrono.timerFinished ? Colours.palette.m3onErrorContainer : Chrono.timerRunning ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }
        }

        WheelHandler {
            enabled: root.idle
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

            property real acc

            onWheel: event => {
                acc += event.angleDelta.y;
                if (Math.abs(acc) >= 120) {
                    Chrono.addTimerTime(acc > 0 ? 60000 : -60000);
                    acc = 0;
                }
            }
        }
    }

    // Presets as a connected group: the picked one squares off and fills.
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Tokens.spacing.extraSmall
        opacity: root.idle ? 1 : 0.38
        enabled: root.idle

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Repeater {
            model: root.presets

            TextButton {
                required property int modelData
                readonly property bool picked: Chrono.timerDuration === modelData * 60000

                text: modelData >= 60 ? Tr.tr("%1h").arg(modelData / 60) : Tr.tr("%1m").arg(modelData)
                type: TextButton.Tonal
                internalChecked: picked
                isRound: true
                activeColour: Colours.palette.m3primary
                activeOnColour: Colours.palette.m3onPrimary
                font: picked ? Tokens.font.label.builders.large.weight(Font.Bold).build() : Tokens.font.label.large
                horizontalPadding: Tokens.padding.medium
                verticalPadding: Tokens.padding.small
                onClicked: Chrono.setTimerDuration(modelData * 60000)
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: Tokens.padding.small
        spacing: Tokens.spacing.medium

        IconButton {
            type: IconButton.Tonal
            isRound: true
            icon: root.idle ? "remove" : "restart_alt"
            label.animate: true
            disabled: root.idle && Chrono.timerDuration <= 60000
            onClicked: root.idle ? Chrono.addTimerTime(-60000) : Chrono.resetTimer()
        }

        PlayButton {
            running: Chrono.timerRunning
            icon: Chrono.timerRunning ? "pause" : Chrono.timerFinished ? "replay" : "play_arrow"
            onClicked: Chrono.timerRunning ? Chrono.pauseTimer() : Chrono.startTimer()
        }

        IconButton {
            type: IconButton.Tonal
            isRound: true
            icon: Chrono.timerActive ? "more_time" : "add"
            label.animate: true
            onClicked: Chrono.addTimerTime(60000)
        }
    }
}
