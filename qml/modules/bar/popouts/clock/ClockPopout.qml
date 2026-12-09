pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

Item {
    id: root

    // 0 calendar, 1 timer, 2 stopwatch. Opens on whatever is running.
    property int page: Chrono.timerActive || Chrono.timerFinished || Chrono.pomoActive ? 1 : Chrono.swRunning ? 2 : 0
    // Which way the last tab change went, so the indicator and pages move the right way.
    property int direction: 1
    // Read here because Tokens needs an Item (for its screen) and Translate isn't one.
    readonly property real slideDistance: Tokens.padding.extraLarge * 2

    // A fixed width keeps the layouts from fighting over it. The calendar cells are
    // sized to fit inside it, capped so they don't get silly on big fonts.
    readonly property real popoutWidth: 380
    // Calendar row height. The columns stretch to the popout's width on their own.
    readonly property real cellSize: Math.ceil(cellMetrics.height) + Tokens.padding.small * 2 + Tokens.padding.extraSmall
    readonly property list<var> tabs: [
        {
            icon: "calendar_month",
            label: Tr.tr("Calendar")
        },
        {
            icon: "hourglass_top",
            label: Tr.tr("Timer")
        },
        {
            icon: "timer",
            label: Tr.tr("Stopwatch")
        },
        {
            icon: "public",
            label: Tr.tr("World")
        }
    ]

    // The Focus stats page, opened from the Timer tab. It slides over the timer page.
    property bool statsOpen: false

    // Looping animations (today marker, timer face and wave) pause while the popout
    // opens and for a moment after every page switch, so the only thing animating
    // during a transition is the transition itself.
    property bool settled: false

    Timer {
        id: settleTimer

        running: true
        interval: 550
        onTriggered: root.settled = true
    }

    function unsettle(): void {
        settled = false;
        settleTimer.restart();
    }

    onPageChanged: {
        statsOpen = false;
        unsettle();
    }
    onStatsOpenChanged: unsettle()

    // Only the page you open on is built straight away. The others are built in the
    // background (a bit per frame) once the open animation has settled, so opening
    // pays for one page and switching later is still instant.
    property bool warm: false

    Timer {
        running: true
        interval: 400
        onTriggered: root.warm = true
    }

    function select(index: int): void {
        if (index === page)
            return;
        direction = index > page ? 1 : -1;
        page = index;
    }

    // Break the binding so switching tabs sticks while the popout is open.
    Component.onCompleted: page = page

    implicitWidth: popoutWidth
    implicitHeight: layout.implicitHeight

    TextMetrics {
        id: cellMetrics

        font: Tokens.font.body.builders.medium.weight(Font.Bold).build()
        text: "00"
    }

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.large

        // Header: a date badge that ticks round once a minute, like a second hand.
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.extraSmall
            Layout.rightMargin: Tokens.padding.small
            Layout.topMargin: Tokens.padding.extraSmall
            spacing: Tokens.spacing.medium

            Item {
                id: badge

                readonly property real size: dayNum.implicitHeight + Tokens.padding.large * 2
                property real spin

                // Spins in from 12 o'clock on open, then ticks once a second.
                Component.onCompleted: spin = Time.seconds * 6
                implicitWidth: size
                implicitHeight: size

                Connections {
                    // Keep counting up past 360 so the wrap from :59 to :00 doesn't spin backwards.
                    function onSecondsChanged(): void {
                        badge.spin += 6;
                    }

                    target: Time
                }

                // Spin a plain wrapper, not the shape, so the shape isn't rebuilt per frame.
                Item {
                    anchors.fill: parent
                    rotation: badge.spin
                    scale: badgeArea.pressed ? 0.9 : 1

                    Behavior on rotation {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    Behavior on scale {
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }

                    MaterialShape {
                        anchors.centerIn: parent
                        implicitSize: badge.size
                        shape: badgeArea.pressed ? MaterialShape.Sunny : badgeArea.containsMouse ? MaterialShape.SoftBurst : MaterialShape.Cookie12Sided
                        color: Colours.palette.m3primaryContainer
                        animationEasing: Tokens.anim.expressiveDefaultSpatial
                        animationDuration: Tokens.anim.durations.expressiveDefaultSpatial
                    }
                }

                Row {
                    anchors.centerIn: parent
                    // Optical centring: the suffix sits high, so nudge the pair left a touch.
                    anchors.horizontalCenterOffset: suffix.text ? -1 : 0

                    StyledText {
                        id: dayNum

                        animate: true
                        text: Time.format("d")
                        color: Colours.palette.m3onPrimaryContainer
                        font: Tokens.font.title.builders.large.weight(Font.Bold).build()
                    }

                    StyledText {
                        id: suffix

                        // 1st, 2nd, 3rd, 4th... 11th-13th are the exceptions. English only,
                        // other locales just show the number.
                        readonly property int day: Time.date.getDate()

                        anchors.top: dayNum.top
                        anchors.topMargin: Tokens.padding.extraSmall / 2
                        text: {
                            if (!Qt.locale().name.startsWith("en"))
                                return "";
                            if (day % 100 >= 11 && day % 100 <= 13)
                                return "th";
                            return ["th", "st", "nd", "rd"][day % 10] ?? "th";
                        }
                        color: Colours.palette.m3onPrimaryContainer
                        font: Tokens.font.label.builders.medium.weight(Font.Bold).build()
                    }
                }

                MouseArea {
                    id: badgeArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.select(0);
                        calendar.goToday();
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Row {
                    spacing: Tokens.spacing.extraSmall

                    Digits {
                        id: clockDigits

                        animate: true
                        text: Time.format(Units.twelveHourClock ? "h:mm" : "HH:mm")
                        font: Tokens.font.clock.size(30).weight(Font.DemiBold).build()
                        // Tertiary, like the bar clock it opens from.
                        colour: Colours.palette.m3tertiary
                    }

                    StyledText {
                        anchors.bottom: clockDigits.bottom
                        anchors.bottomMargin: Tokens.padding.extraSmall
                        visible: Units.twelveHourClock
                        text: Time.amPmStr.toLowerCase()
                        color: Qt.alpha(Colours.palette.m3tertiary, 0.7)
                        font: Tokens.font.label.large
                    }
                }

                StyledText {
                    text: Time.format("dddd")
                    color: Colours.palette.m3primary
                    font: Tokens.font.title.builders.medium.weight(Font.DemiBold).build()
                }

                StyledText {
                    text: Time.format("MMMM yyyy")
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.medium
                }
            }

            StyledRect {
                implicitWidth: weekLabel.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: weekLabel.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.full
                color: Colours.palette.m3tertiaryContainer

                StyledText {
                    id: weekLabel

                    anchors.centerIn: parent
                    text: Tr.tr("Week %1").arg(calendar.isoWeek(Time.date))
                    color: Colours.palette.m3onTertiaryContainer
                    font: Tokens.font.label.builders.large.weight(Font.Bold).build()
                }
            }
        }

        // Icon-only tabs; the picked one opens up to show its name. The indicator chases
        // the picked tab's final edges (not the animating ones), leading edge first.
        StyledRect {
            id: tabBar

            readonly property real pad: Tokens.padding.extraSmall
            readonly property real gap: Tokens.spacing.extraSmall

            function edge(trailing: bool): real {
                void tabRepeater.count;
                let x = pad;
                for (let i = 0; i < root.page; i++)
                    x += (tabRepeater.itemAt(i)?.compactWidth ?? 0) + gap;
                return trailing ? x + (tabRepeater.itemAt(root.page)?.expandedWidth ?? 0) : x;
            }

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: tabRow.implicitWidth + pad * 2
            implicitHeight: tabRow.implicitHeight + pad * 2
            radius: Tokens.rounding.full
            color: Colours.tPalette.m3surfaceContainerHigh

            StyledRect {
                id: indicator

                property real leadingEdge: tabBar.edge(false)
                property real trailingEdge: tabBar.edge(true)

                x: leadingEdge
                y: tabBar.pad
                width: trailingEdge - leadingEdge
                height: tabRow.height
                radius: Tokens.rounding.full
                color: Colours.palette.m3secondaryContainer

                Behavior on leadingEdge {
                    Anim {
                        type: root.direction > 0 ? Anim.DefaultSpatial : Anim.FastSpatial
                    }
                }

                Behavior on trailingEdge {
                    Anim {
                        type: root.direction > 0 ? Anim.FastSpatial : Anim.DefaultSpatial
                    }
                }
            }

            RowLayout {
                id: tabRow

                anchors.fill: parent
                anchors.margins: tabBar.pad
                spacing: tabBar.gap

                Repeater {
                    id: tabRepeater

                    model: root.tabs

                    Item {
                        id: tab

                        required property var modelData
                        required property int index
                        readonly property bool selected: root.page === index
                        // A dot on a tab you're not looking at when something is running in it.
                        readonly property bool busy: (index === 1 && (Chrono.timerRunning || Chrono.timerFinished || Chrono.pomoActive)) || (index === 2 && Chrono.swRunning)

                        readonly property real hPad: Tokens.padding.large
                        // Read here: Tokens needs an Item, and Translate isn't one.
                        readonly property real nudge: Tokens.padding.medium
                        readonly property real compactWidth: tabIcon.implicitWidth + hPad * 2
                        readonly property real expandedWidth: compactWidth + Tokens.spacing.small + labelMetrics.advanceWidth
                        // 0 icon only, 1 icon and name. Springy, so it can overshoot a touch.
                        property real reveal: selected ? 1 : 0

                        implicitWidth: compactWidth + (expandedWidth - compactWidth) * Math.max(0, reveal)
                        implicitHeight: tabIcon.implicitHeight + Tokens.padding.medium * 2
                        clip: true

                        Behavior on reveal {
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }

                        onSelectedChanged: {
                            if (selected)
                                iconPop.restart();
                        }

                        TextMetrics {
                            id: labelMetrics

                            font: label.font
                            text: tab.modelData.label
                        }

                        StateLayer {
                            radius: Tokens.rounding.full
                            color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                            onClicked: root.select(tab.index)
                        }

                        MaterialIcon {
                            id: tabIcon

                            x: tab.hPad
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.icon
                            fill: tab.selected ? 1 : 0
                            color: tab.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small

                            Behavior on fill {
                                Anim {
                                    type: Anim.DefaultEffects
                                }
                            }

                            Anim {
                                id: iconPop

                                target: tabIcon
                                property: "scale"
                                from: 0.6
                                to: 1
                                type: Anim.FastSpatial
                            }

                            StyledRect {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.rightMargin: -2
                                implicitWidth: 6
                                implicitHeight: 6
                                radius: Tokens.rounding.full
                                color: Chrono.timerFinished && tab.index === 1 ? Colours.palette.m3error : Colours.palette.m3primary
                                scale: tab.busy && !tab.selected ? 1 : 0
                                opacity: scale > 0 ? 1 : 0

                                Behavior on scale {
                                    Anim {
                                        type: Anim.FastSpatial
                                    }
                                }
                            }
                        }

                        StyledText {
                            id: label

                            x: tabIcon.x + tabIcon.implicitWidth + Tokens.spacing.small
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.label
                            color: Colours.palette.m3onSecondaryContainer
                            font: Tokens.font.label.builders.large.weight(Font.Bold).build()
                            opacity: Math.max(0, Math.min(1, tab.reveal * 1.5 - 0.5))
                            // Slides in from under the icon as the tab opens.
                            transform: Translate {
                                x: -tab.nudge * (1 - Math.max(0, Math.min(1, tab.reveal)))
                            }
                        }
                    }
                }
            }
        }

        // Pages slide in from the side of the tab you picked while the old one slides
        // out the other way. The popout wrapper already springs its height.
        Item {
            id: pages

            readonly property list<Item> items: [calendar, timer, stopwatch, world]

            Layout.fillWidth: true
            implicitHeight: root.statsOpen ? stats.implicitHeight : items[root.page].implicitHeight

            CalendarPage {
                id: calendar

                anchors.left: parent.left
                anchors.right: parent.right
                cellSize: root.cellSize
                settled: root.settled
                opacity: root.page === 0 ? 1 : 0
                visible: opacity > 0
                transform: PageSlide {
                    index: 0
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: timer

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.page === 1 || root.warm
                // Finish at once if you switch here before the background build is done.
                asynchronous: root.page !== 1
                opacity: root.page === 1 && !root.statsOpen ? 1 : 0
                visible: opacity > 0
                transform: [
                    PageSlide {
                        index: 1
                    },
                    // Steps aside to the left while the stats page is open.
                    Translate {
                        x: root.statsOpen ? -root.slideDistance : 0

                        Behavior on x {
                            Anim {
                                type: Anim.DefaultSpatial
                            }
                        }
                    }
                ]

                sourceComponent: TimerPage {
                    settled: root.settled
                    onStatsRequested: root.statsOpen = true
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: stats

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.statsOpen || root.warm
                asynchronous: !root.statsOpen
                opacity: root.statsOpen ? 1 : 0
                visible: opacity > 0
                transform: Translate {
                    x: root.statsOpen ? 0 : root.slideDistance

                    Behavior on x {
                        Anim {
                            type: Anim.DefaultSpatial
                        }
                    }
                }

                sourceComponent: StatsPage {
                    active: root.statsOpen
                    onBack: root.statsOpen = false
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: stopwatch

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.page === 2 || root.warm
                asynchronous: root.page !== 2
                opacity: root.page === 2 ? 1 : 0
                visible: opacity > 0
                transform: PageSlide {
                    index: 2
                }

                sourceComponent: StopwatchPage {}

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            Loader {
                id: world

                anchors.left: parent.left
                anchors.right: parent.right
                active: root.page === 3 || root.warm
                asynchronous: root.page !== 3
                opacity: root.page === 3 ? 1 : 0
                visible: opacity > 0
                transform: PageSlide {
                    index: 3
                }

                sourceComponent: WorldPage {}

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }
        }
    }

    component PageSlide: Translate {
        required property int index

        x: Math.sign(index - root.page) * root.slideDistance

        Behavior on x {
            Anim {
                type: Anim.DefaultSpatial
            }
        }
    }
}
