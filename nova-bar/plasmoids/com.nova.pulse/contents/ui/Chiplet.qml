import QtQuick
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

Rectangle {
    id: chiplet

    property string label
    property string valueText
    property color tint: Kirigami.Theme.highlightColor

    implicitWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 1.5
    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 2
    radius: height / 2
    color: Qt.alpha(tint, 0.14)
    border.width: 1
    border.color: Qt.alpha(tint, 0.35)
    Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Kirigami.Units.smallSpacing
        PC3.Label {
            text: chiplet.label
            font: Kirigami.Theme.smallFont
            opacity: 0.75
        }
        PC3.Label {
            text: chiplet.valueText
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
            color: chiplet.tint
        }
    }
}
