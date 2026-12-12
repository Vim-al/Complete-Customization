import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    id: bar

    property real value: 0 // 0..1
    property color barColor: Kirigami.Theme.highlightColor

    implicitHeight: Math.round(Kirigami.Units.smallSpacing * 1.5)
    radius: height / 2
    color: Qt.alpha(Kirigami.Theme.textColor, 0.1)

    Rectangle {
        height: parent.height
        radius: height / 2
        width: Math.max(height, parent.width * Math.max(0, Math.min(1, bar.value)))
        Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(bar.barColor, 0.6) }
            GradientStop { position: 1; color: bar.barColor }
        }
    }
}
