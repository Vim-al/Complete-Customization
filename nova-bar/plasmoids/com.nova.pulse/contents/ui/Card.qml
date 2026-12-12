import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

Rectangle {
    id: card

    property string title
    property string iconName
    property string valueText
    property color accent: Kirigami.Theme.highlightColor
    default property alias content: body.data

    implicitHeight: column.implicitHeight + Kirigami.Units.largeSpacing * 2
    radius: Kirigami.Units.cornerRadius * 3
    color: Qt.alpha(Kirigami.Theme.textColor, hover.hovered ? 0.07 : 0.045)
    border.width: 1
    border.color: hover.hovered ? Qt.alpha(card.accent, 0.5) : Qt.alpha(Kirigami.Theme.textColor, 0.08)
    Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.longDuration } }

    // soft accent glow in the corner
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(card.accent, 0.10) }
            GradientStop { position: 0.6; color: "transparent" }
        }
    }

    HoverHandler {
        id: hover
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium + 6
                Layout.preferredHeight: Layout.preferredWidth
                radius: width / 2
                color: Qt.alpha(card.accent, 0.18)
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: card.iconName
                }
            }
            PC3.Label {
                Layout.fillWidth: true
                text: card.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            PC3.Label {
                text: card.valueText
                visible: text !== ""
                color: card.accent
                font.pixelSize: Kirigami.Units.gridUnit * 1.05
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
        }
        ColumnLayout {
            id: body
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
