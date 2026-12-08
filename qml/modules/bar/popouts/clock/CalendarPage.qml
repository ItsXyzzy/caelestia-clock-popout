pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

ColumnLayout {
    id: root

    // cellSize is the row height. Columns stretch to fill the card, so the grid
    // uses the popout's width without getting any taller.
    required property real cellSize
    readonly property real gap: 2
    readonly property real cellWidth: Math.floor((card.width - card.pad * 2 - gap * 6) / 7)
    readonly property real stepX: cellWidth + gap
    readonly property real stepY: cellSize + gap

    property date shown: {
        const now = new Date();
        return new Date(now.getFullYear(), now.getMonth(), 1);
    }
    readonly property int month: shown.getMonth()
    readonly property int year: shown.getFullYear()

    // Re-evaluates every second but only changes at midnight, so the grid doesn't redraw.
    readonly property string todayKey: Time.format("yyyy-MM-dd")
    readonly property bool onCurrentMonth: todayKey.startsWith(Qt.formatDate(shown, "yyyy-MM"))

    readonly property int firstDay: Qt.locale().firstDayOfWeek
    readonly property int offset: (new Date(year, month, 1).getDay() - firstDay + 7) % 7
    // Only as many weeks as the month touches, so no spare row of next month.
    readonly property int rows: Math.ceil((offset + new Date(year, month + 1, 0).getDate()) / 7)
    readonly property list<date> days: {
        const out = [];
        for (let i = 0; i < 42; i++)
            out.push(new Date(year, month, 1 - root.offset + i));
        return out;
    }

    property real slide

    // Grid index of today, or -1 when it isn't on screen.
    readonly property int todayIndex: {
        for (let i = 0; i < rows * 7; i++)
            if (Qt.formatDate(days[i], "yyyy-MM-dd") === todayKey)
                return i;
        return -1;
    }
    // Grid index of the day under the pointer, or -1.
    property int hovered: -1

    function isoWeek(d: date): int {
        const t = new Date(d.getFullYear(), d.getMonth(), d.getDate());
        t.setDate(t.getDate() + 3 - (t.getDay() + 6) % 7);
        const jan4 = new Date(t.getFullYear(), 0, 4);
        return 1 + Math.round(((t - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }

    function go(delta: int): void {
        shown = new Date(year, month + delta, 1);
        slideIn.from = Tokens.padding.extraLarge * 1.5 * Math.sign(delta);
        slideIn.restart();
    }

    function goToday(): void {
        const now = new Date();
        const delta = (now.getFullYear() - year) * 12 + now.getMonth() - month;
        if (delta !== 0)
            go(delta);
    }

    spacing: Tokens.spacing.small

    ParallelAnimation {
        id: slideIn

        property alias from: slideAnim.from

        Anim {
            id: slideAnim

            target: root
            property: "slide"
            to: 0
            type: Anim.DefaultSpatial
        }
        Anim {
            target: grid
            property: "opacity"
            from: 0
            to: 1
            type: Anim.DefaultEffects
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spacing.extraSmall

        IconButton {
            isRound: true
            icon: "chevron_left"
            type: IconButton.Text
            font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
            padding: Tokens.padding.small
            onClicked: root.go(-1)
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: title.implicitHeight + Tokens.padding.extraSmall * 2

            StateLayer {
                color: Colours.palette.m3primary
                radius: pressed ? Tokens.rounding.small : height / 2
                disabled: root.onCurrentMonth
                onClicked: root.goToday()

                Behavior on radius {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            StyledText {
                id: title

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.slide * 0.5
                animate: true
                text: `${Qt.locale().standaloneMonthName(root.month)} ${root.year}`
                color: Colours.palette.m3primary
                font: Tokens.font.title.builders.small.capitalisation(Font.Capitalize).weight(Font.DemiBold).build()
            }
        }

        // Back-to-today button that only takes up room when you've wandered off.
        Item {
            Layout.fillHeight: true
            implicitWidth: root.onCurrentMonth ? 0 : todayButton.implicitWidth
            clip: implicitWidth < todayButton.implicitWidth

            Behavior on implicitWidth {
                Anim {
                    type: Anim.FastSpatial
                }
            }

            IconButton {
                id: todayButton

                anchors.verticalCenter: parent.verticalCenter
                isRound: true
                icon: "today"
                type: IconButton.Tonal
                font: Tokens.font.icon.small
                padding: Tokens.padding.small
                scale: root.onCurrentMonth ? 0.4 : 1
                opacity: root.onCurrentMonth ? 0 : 1
                onClicked: root.goToday()

                Behavior on scale {
                    Anim {
                        type: Anim.FastSpatial
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.FastEffects
                    }
                }
            }
        }

        IconButton {
            isRound: true
            icon: "chevron_right"
            type: IconButton.Text
            font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
            padding: Tokens.padding.small
            onClicked: root.go(1)
        }
    }

    StyledRect {
        id: card

        readonly property real pad: Tokens.padding.small

        Layout.fillWidth: true
        implicitHeight: body.implicitHeight + pad * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainer

        Column {
            id: body

            anchors.centerIn: parent
            spacing: root.gap

            Row {
                spacing: root.gap

                Repeater {
                    model: 7

                    StyledText {
                        required property int index
                        readonly property int day: (root.firstDay + index) % 7

                        width: root.cellWidth
                        height: root.cellSize * 0.7
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: Qt.locale().dayName(day, Locale.NarrowFormat)
                        color: day === 0 || day === 6 ? Colours.palette.m3tertiary : Colours.palette.m3onSurface
                        font: Tokens.font.body.builders.small.weight(Font.Bold).build()
                    }
                }
            }

            Item {
                id: grid

                implicitWidth: root.stepX * 7 - root.gap
                implicitHeight: root.stepY * root.rows - root.gap

                // One hover blob that glides between days instead of each cell flashing.
                StyledRect {
                    id: hoverBlob

                    readonly property int target: Math.max(0, root.hovered)

                    x: root.stepX * (target % 7) + root.slide
                    y: root.stepY * Math.floor(target / 7)
                    width: root.cellWidth
                    height: root.cellSize
                    radius: Tokens.rounding.full
                    color: Colours.palette.m3secondaryContainer
                    opacity: root.hovered >= 0 ? 1 : 0
                    scale: root.hovered >= 0 ? 1 : 0.5

                    Behavior on x {
                        enabled: hoverBlob.opacity > 0

                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on y {
                        enabled: hoverBlob.opacity > 0

                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on opacity {
                        Anim {
                            type: Anim.FastEffects
                        }
                    }

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }
                }

                // One today marker for the whole grid rather than a hidden shape in every
                // cell. It follows its row's slide so it stays under the number.
                // The rotation goes on a plain wrapper Item, cached as a texture, rather
                // than on the MaterialShape itself. Spinning the shape directly made the
                // GUI thread rebuild it every frame and halved the frame rate.
                Item {
                    id: todayShape

                    readonly property int index: Math.max(0, root.todayIndex)
                    readonly property int row: Math.floor(index / 7)

                    x: root.stepX * (index % 7) + (root.cellWidth - root.cellSize) / 2 + root.slide * (1 + row * 0.18)
                    y: root.stepY * row
                    width: root.cellSize
                    height: root.cellSize
                    scale: root.todayIndex >= 0 ? 1 : 0
                    visible: scale > 0
                    layer.enabled: true
                    layer.smooth: true
                    layer.samples: 4

                    Behavior on scale {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 24000
                        loops: Animation.Infinite
                        running: todayShape.visible && root.visible
                    }

                    MaterialShape {
                        anchors.centerIn: parent
                        implicitSize: root.cellSize
                        shape: root.hovered === root.todayIndex ? MaterialShape.SoftBurst : MaterialShape.Sunny
                        color: Colours.palette.m3primary
                        animationEasing: Tokens.anim.expressiveFastSpatial
                        animationDuration: Tokens.anim.durations.expressiveFastSpatial
                    }
                }

                Column {
                    spacing: root.gap

                    Repeater {
                        model: root.rows

                        Row {
                            id: week

                            required property int index

                            spacing: root.gap
                            // Lower rows travel a little further, so a month change fans in.
                            transform: Translate {
                                x: root.slide * (1 + week.index * 0.18)
                            }

                            Repeater {
                                model: 7

                                Item {
                                    id: cell

                                    required property int index
                                    readonly property int gridIndex: week.index * 7 + index
                                    readonly property date day: root.days[gridIndex]
                                    readonly property bool inMonth: day.getMonth() === root.month
                                    readonly property bool today: Qt.formatDate(day, "yyyy-MM-dd") === root.todayKey
                                    readonly property bool weekend: day.getDay() === 0 || day.getDay() === 6

                                    width: root.cellWidth
                                    height: root.cellSize

                                    HoverHandler {
                                        onHoveredChanged: {
                                            if (hovered)
                                                root.hovered = cell.gridIndex;
                                            else if (root.hovered === cell.gridIndex)
                                                root.hovered = -1;
                                        }
                                    }

                                    StyledText {
                                        anchors.centerIn: parent
                                        text: cell.day.getDate()
                                        color: cell.today ? Colours.palette.m3onPrimary : root.hovered === cell.gridIndex ? Colours.palette.m3onSecondaryContainer : cell.weekend ? Colours.palette.m3tertiary : Colours.palette.m3onSurfaceVariant
                                        opacity: cell.inMonth || cell.today ? 1 : 0.38
                                        font: cell.today ? Tokens.font.body.builders.medium.weight(Font.Bold).build() : Tokens.font.body.medium
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        // Touchpads send lots of small deltas, so wait for a full notch's worth.
        property real acc
        onWheel: event => {
            acc += event.angleDelta.y;
            if (Math.abs(acc) >= 120) {
                root.go(acc > 0 ? -1 : 1);
                acc = 0;
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.goToday()
    }
}
