import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: button

    property string iconName
    property real size: Kirigami.Units.iconSizes.medium
    property real iconRatio: 0.55
    property bool highlighted: false
    property color fill: Kirigami.Theme.highlightColor
    property color iconColor: highlighted ? "white" : Kirigami.Theme.textColor
    property alias hovered: mouse.containsMouse
    property string toolTip

    signal clicked()

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.35

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: button.highlighted ? button.fill
             : Qt.alpha(Kirigami.Theme.textColor, mouse.pressed ? 0.2 : (mouse.containsMouse ? 0.12 : 0))
        scale: mouse.pressed ? 0.88 : (mouse.containsMouse && button.highlighted ? 1.06 : 1)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        Behavior on scale { SpringAnimation { spring: 6; damping: 0.3; epsilon: 0.002 } }
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.round(button.size * button.iconRatio)
        height: width
        source: button.iconName
        color: button.iconColor
        isMask: true
        scale: mouse.pressed ? 0.88 : 1
        Behavior on scale { SpringAnimation { spring: 6; damping: 0.3; epsilon: 0.002 } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
