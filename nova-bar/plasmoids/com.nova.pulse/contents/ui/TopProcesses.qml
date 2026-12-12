/*
    Nova Pulse — the processes using the most CPU right now.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.ksysguard.process as Process

Card {
    id: card

    property bool live: false
    property Item pulse
    property int rev: 0

    title: i18n("Top processes")
    iconName: "view-process-system"
    accent: "#f59e0b"

    Process.ProcessDataModel {
        id: procs
        enabled: card.live
        enabledAttributes: ["name", "usage", "memory"]
        flatList: true
    }

    KItemModels.KSortFilterProxyModel {
        id: sorted
        sourceModel: procs
        sortRoleName: "Value"
        sortColumn: 1
        sortOrder: Qt.DescendingOrder
    }

    Timer {
        interval: 1500
        repeat: true
        running: card.live
        triggeredOnStart: true
        onTriggered: {
            sorted.sort(1, Qt.DescendingOrder);
            card.rev++;
        }
    }

    RowLayout {
        Layout.fillWidth: true
        opacity: 0.55
        PC3.Label { Layout.fillWidth: true; text: i18n("Name"); font: Kirigami.Theme.smallFont }
        PC3.Label { Layout.preferredWidth: Kirigami.Units.gridUnit * 8.5; text: i18n("CPU"); font: Kirigami.Theme.smallFont }
        PC3.Label { Layout.preferredWidth: Kirigami.Units.gridUnit * 4.5; horizontalAlignment: Text.AlignRight; text: i18n("Memory"); font: Kirigami.Theme.smallFont }
    }

    Repeater {
        model: card.live ? Math.min(6, sorted.count) : 0
        delegate: RowLayout {
            id: row
            required property int index
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            readonly property string name: { card.rev; return String(sorted.data(sorted.index(index, 0), Qt.DisplayRole) ?? ""); }
            readonly property real cpu: { card.rev; return Number(sorted.data(sorted.index(index, 1), Process.ProcessDataModel.Value) ?? 0); }
            readonly property string cpuText: { card.rev; return String(sorted.data(sorted.index(index, 1), Process.ProcessDataModel.FormattedValue) ?? ""); }
            readonly property string memText: { card.rev; return String(sorted.data(sorted.index(index, 2), Process.ProcessDataModel.FormattedValue) ?? ""); }

            Rectangle {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small + 2
                Layout.preferredHeight: Layout.preferredWidth
                radius: width / 2
                color: Qt.hsla((row.name.charCodeAt(0) * 37 % 360) / 360, 0.55, 0.55, 0.35)
                PC3.Label {
                    anchors.centerIn: parent
                    text: row.name.charAt(0).toUpperCase()
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: Font.Bold
                }
            }
            PC3.Label {
                Layout.fillWidth: true
                text: row.name
                elide: Text.ElideRight
            }
            Bar {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                value: row.cpu / 100
                barColor: card.accent
            }
            PC3.Label {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 3.3
                horizontalAlignment: Text.AlignRight
                text: row.cpuText
                font.features: { "tnum": 1 }
            }
            PC3.Label {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4.5
                horizontalAlignment: Text.AlignRight
                text: row.memText
                opacity: 0.7
                font.features: { "tnum": 1 }
            }
        }
    }
}
