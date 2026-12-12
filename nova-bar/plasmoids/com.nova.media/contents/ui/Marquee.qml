import QtQuick
import org.kde.kirigami as Kirigami

// Single-line text that scrolls back and forth when it doesn't fit and `running` is true.
Item {
    id: marquee

    property alias text: label.text
    property alias font: label.font
    property alias color: label.color
    property real boxWidth: 0
    property bool running: false
    readonly property real overflow: Math.max(0, label.implicitWidth - boxWidth)

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    width: boxWidth

    Text {
        id: label
        color: Kirigami.Theme.textColor
        elide: marquee.running && marquee.overflow > 0 ? Text.ElideNone : Text.ElideRight
        width: marquee.running && marquee.overflow > 0 ? implicitWidth : marquee.boxWidth
        maximumLineCount: 1
    }

    SequentialAnimation {
        running: marquee.running && marquee.overflow > 0
        loops: Animation.Infinite
        onRunningChanged: if (!running) label.x = 0
        PauseAnimation { duration: 700 }
        NumberAnimation { target: label; property: "x"; to: -marquee.overflow; duration: Math.max(600, marquee.overflow * 28); easing.type: Easing.InOutSine }
        PauseAnimation { duration: 900 }
        NumberAnimation { target: label; property: "x"; to: 0; duration: Math.max(500, marquee.overflow * 14); easing.type: Easing.InOutSine }
    }
}
