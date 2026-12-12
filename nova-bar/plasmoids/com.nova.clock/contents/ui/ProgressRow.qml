import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

RowLayout {
    id: row

    property string label
    property real value: 0
    property color barColor: Kirigami.Theme.highlightColor

    spacing: Kirigami.Units.largeSpacing

    PC3.Label {
        text: row.label
        Layout.preferredWidth: Kirigami.Units.gridUnit * 3.5
        opacity: 0.8
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(Kirigami.Units.smallSpacing * 1.6)
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor, 0.1)

        Rectangle {
            height: parent.height
            radius: height / 2
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, row.value)))
            Behavior on width { NumberAnimation { duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutCubic } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(row.barColor, 0.55) }
                GradientStop { position: 1; color: row.barColor }
            }
        }
    }
    PC3.Label {
        text: Math.floor(row.value * 100) + "%"
        Layout.preferredWidth: Kirigami.Units.gridUnit * 2.2
        horizontalAlignment: Text.AlignRight
        font.features: { "tnum": 1 }
        opacity: 0.8
    }
}
