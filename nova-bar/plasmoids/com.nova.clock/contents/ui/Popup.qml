/*
    Nova Clock — popup: greeting, big rolling time, time progress and calendar.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons

PlasmaExtras.Representation {
    id: popup

    required property Item clock
    readonly property date now: clock.now

    Layout.minimumWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.minimumHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
    Layout.preferredHeight: Layout.minimumHeight

    collapseMarginsHint: true

    KCoreAddons.KUser {
        id: user
    }

    readonly property string firstName: {
        const full = (user.fullName || "").trim();
        const name = full !== "" ? full.split(/\s+/)[0] : (user.loginName || "");
        return name.charAt(0).toUpperCase() + name.slice(1);
    }
    readonly property string greeting: {
        const h = now.getHours();
        if (h >= 5 && h < 12) {
            return i18n("Good morning");
        }
        if (h >= 12 && h < 17) {
            return i18n("Good afternoon");
        }
        if (h >= 17 && h < 22) {
            return i18n("Good evening");
        }
        return i18n("Good night");
    }

    function progress(kind: string): real {
        const d = now;
        const dayFrac = (d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds()) / 86400;
        switch (kind) {
        case "day":
            return dayFrac;
        case "week": {
            const first = Qt.locale().firstDayOfWeek % 7; // 0 = Sunday
            const offset = (d.getDay() - first + 7) % 7;
            return (offset + dayFrac) / 7;
        }
        case "month": {
            const days = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
            return (d.getDate() - 1 + dayFrac) / days;
        }
        default:
            return (clock.dayOfYear(d) - 1 + dayFrac) / clock.daysInYear(d);
        }
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        // ---------------------------------------------------------------- hero
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: hero.implicitHeight + Kirigami.Units.largeSpacing * 2
            radius: Kirigami.Units.cornerRadius * 3
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Kirigami.Theme.highlightColor, 0.28) }
                GradientStop { position: 1; color: Qt.alpha(Kirigami.Theme.highlightColor, 0.04) }
            }
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.3)

            ColumnLayout {
                id: hero
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                spacing: 0

                PC3.Label {
                    text: popup.firstName !== "" ? i18nc("greeting, name", "%1, %2", popup.greeting, popup.firstName) : popup.greeting
                    opacity: 0.8
                }
                Row {
                    spacing: Kirigami.Units.smallSpacing
                    Roller {
                        id: bigTime
                        text: popup.clock.timeText(popup.now, true)
                        font.pixelSize: Kirigami.Units.gridUnit * 2.6
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    Text {
                        visible: text !== ""
                        text: popup.clock.ampmText(popup.now)
                        color: Kirigami.Theme.textColor
                        opacity: 0.7
                        font.pixelSize: bigTime.font.pixelSize * 0.4
                        font.weight: Font.DemiBold
                        y: bigTime.height - height - bigTime.height * 0.14
                    }
                }
                PC3.Label {
                    text: Qt.locale().toString(popup.now, "dddd, d MMMM yyyy")
                    font.weight: Font.DemiBold
                }
                PC3.Label {
                    text: i18n("Week %1 · Day %2 of %3 · %4 days left this year",
                               popup.clock.isoWeek(popup.now), popup.clock.dayOfYear(popup.now),
                               popup.clock.daysInYear(popup.now),
                               popup.clock.daysInYear(popup.now) - popup.clock.dayOfYear(popup.now))
                    font: Kirigami.Theme.smallFont
                    opacity: 0.65
                }
            }
        }

        // ---------------------------------------------------------------- progress
        GridLayout {
            visible: Plasmoid.configuration.showProgress
            Layout.fillWidth: true
            columns: 3
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            Repeater {
                model: [
                    { kind: "day", label: i18n("Day"), color: "#3daee9" },
                    { kind: "week", label: i18n("Week"), color: "#a78bfa" },
                    { kind: "month", label: i18n("Month"), color: "#f472b6" },
                    { kind: "year", label: i18n("Year"), color: "#f59e0b" }
                ]
                delegate: ProgressRow {
                    required property var modelData
                    Layout.columnSpan: 3
                    Layout.fillWidth: true
                    label: modelData.label
                    barColor: modelData.color
                    value: popup.progress(modelData.kind)
                }
            }
        }

        // ---------------------------------------------------------------- calendar
        PlasmaCalendar.MonthView {
            id: calendar
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 17
            today: popup.now
            showWeekNumbers: Plasmoid.configuration.showWeekNumbers
            borderOpacity: 0.25
        }
    }

    Connections {
        target: popup.clock
        function onExpandedChanged() {
            if (popup.clock.expanded) {
                calendar.resetToToday();
            }
        }
    }
}
