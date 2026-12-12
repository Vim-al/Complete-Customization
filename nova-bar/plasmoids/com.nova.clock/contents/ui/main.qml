/*
    Nova Clock — rolling digits in the panel, calendar + time progress in the popup.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property date now: timeSource.data["Local"]?.["DateTime"] ?? new Date()

    readonly property bool use24: {
        if (Plasmoid.configuration.timeFormat === 1) {
            return false;
        }
        if (Plasmoid.configuration.timeFormat === 2) {
            return true;
        }
        const fmt = Qt.locale().timeFormat(Locale.ShortFormat).replace(/'[^']*'/g, "");
        return !/[aA]/.test(fmt);
    }

    function timeText(d: date, seconds: bool): string {
        const h = d.getHours();
        const hh = use24 ? String(h).padStart(2, "0") : String(h % 12 || 12);
        const mm = String(d.getMinutes()).padStart(2, "0");
        return hh + ":" + mm + (seconds ? ":" + String(d.getSeconds()).padStart(2, "0") : "");
    }
    function ampmText(d: date): string {
        if (use24) {
            return "";
        }
        return (d.getHours() < 12 ? (Qt.locale().amText || "AM") : (Qt.locale().pmText || "PM")).toUpperCase();
    }
    function isoWeek(d: date): int {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const day = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - day);
        const yearStart = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
        return Math.ceil(((t - yearStart) / 86400000 + 1) / 7);
    }
    function dayOfYear(d: date): int {
        const start = new Date(d.getFullYear(), 0, 1);
        return Math.floor((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - start) / 86400000) + 1;
    }
    function daysInYear(d: date): int {
        const y = d.getFullYear();
        return (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0 ? 366 : 365;
    }

    P5Support.DataSource {
        id: timeSource
        engine: "time"
        connectedSources: ["Local"]
        interval: Plasmoid.configuration.showSeconds || root.expanded ? 1000 : 60000
        intervalAlignment: Plasmoid.configuration.showSeconds || root.expanded
                           ? P5Support.Types.NoAlignment : P5Support.Types.AlignToMinute
    }

    toolTipMainText: Qt.locale().toString(now, "dddd, d MMMM yyyy")
    toolTipSubText: i18n("Week %1 · Day %2 of %3", isoWeek(now), dayOfYear(now), daysInYear(now))

    preferredRepresentation: compactRepresentation

    compactRepresentation: Item {
        id: compact

        readonly property real thickness: root.vertical ? width : height
        readonly property real pad: Math.round(Kirigami.Units.largeSpacing * 1.1)

        Layout.preferredWidth: root.vertical ? -1 : column.implicitWidth + pad * 2
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: root.vertical ? column.implicitHeight + pad * 2 : -1
        Layout.minimumHeight: Layout.preferredHeight
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical

        Chip {
            hovered: mouse.containsMouse
            pressed: mouse.pressed
            active: root.expanded
        }

        Column {
            id: column
            anchors.centerIn: parent
            spacing: -Math.round(compact.thickness * 0.04)

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(compact.thickness * 0.06)

                Roller {
                    id: timeRoller
                    text: root.timeText(root.now, Plasmoid.configuration.showSeconds)
                    font.pixelSize: Math.round(compact.thickness * (Plasmoid.configuration.showDate ? 0.36 : 0.44))
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Text {
                    visible: text !== "" && !root.vertical
                    text: root.ampmText(root.now)
                    color: Kirigami.Theme.textColor
                    opacity: 0.7
                    font.pixelSize: Math.round(timeRoller.font.pixelSize * 0.58)
                    font.weight: Font.DemiBold
                    y: timeRoller.height - height - Math.round(timeRoller.height * 0.12)
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Plasmoid.configuration.showDate
                text: Qt.locale().toString(root.now, root.vertical ? "d MMM" : "ddd, d MMM")
                color: Kirigami.Theme.textColor
                opacity: 0.68
                font.pixelSize: Math.round(compact.thickness * 0.215)
                font.features: { "tnum": 1 }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Popup {
        clock: root
    }
}
