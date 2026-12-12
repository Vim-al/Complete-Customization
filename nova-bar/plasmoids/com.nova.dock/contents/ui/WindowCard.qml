/*
    Nova Dock — a live window card inside the hover preview.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

Item {
    id: card

    property Item dock
    property var tasksModel
    property var modelIndex
    property var winId
    property string title
    property bool minimized
    property bool active
    property var geometry
    property var appIcon
    property bool live: true

    signal activated()

    readonly property real thumbW: Kirigami.Units.gridUnit * 12
    readonly property real thumbH: {
        const g = geometry;
        if (g && g.width > 0 && g.height > 0) {
            return Math.round(Math.max(thumbW * 0.42, Math.min(thumbW * 0.78, thumbW * g.height / g.width)));
        }
        return Math.round(thumbW * 9 / 16);
    }
    readonly property real pad: Kirigami.Units.smallSpacing
    readonly property bool hovered: hoverHandler.hovered
    readonly property real radius: Kirigami.Units.cornerRadius + 2

    implicitWidth: thumbW + pad * 2
    implicitHeight: pad + thumbH + Kirigami.Units.smallSpacing + titleRow.implicitHeight + pad

    Rectangle {
        anchors.fill: parent
        radius: card.radius + card.pad
        color: card.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.09)
             : card.active ? Qt.alpha(Kirigami.Theme.highlightColor, 0.10) : "transparent"
        border.width: 1
        border.color: card.hovered ? Qt.alpha(Kirigami.Theme.highlightColor, 0.75)
                    : card.active ? Qt.alpha(Kirigami.Theme.highlightColor, 0.35) : "transparent"
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    Item {
        id: thumbArea
        x: card.pad
        y: card.pad
        width: card.thumbW
        height: card.thumbH
        scale: card.hovered ? 1.0 : 0.985
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

        layer.enabled: true
        layer.effect: GE.OpacityMask {
            maskSource: Rectangle {
                width: thumbArea.width
                height: thumbArea.height
                radius: card.radius
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Kirigami.Theme.highlightColor, 0.16) }
                GradientStop { position: 1; color: Qt.alpha(Kirigami.Theme.textColor, 0.05) }
            }
        }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.huge
            height: width
            source: card.appIcon
            visible: !(thumb.item?.hasThumbnail ?? false)
            opacity: card.minimized ? 0.5 : 0.85
        }

        Loader {
            id: thumb
            anchors.fill: parent
            active: card.live && !card.minimized && !!card.winId
            asynchronous: true
            source: "PipeWireThumb.qml"
            opacity: (item?.hasThumbnail ?? false) ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
            onLoaded: item.winId = Qt.binding(() => card.winId)
        }

        Rectangle {
            visible: card.minimized
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Kirigami.Units.smallSpacing
            width: minLabel.implicitWidth + Kirigami.Units.largeSpacing
            height: minLabel.implicitHeight + Kirigami.Units.smallSpacing
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.85)
            PC3.Label {
                id: minLabel
                anchors.centerIn: parent
                text: i18n("Minimized")
                font: Kirigami.Theme.smallFont
                opacity: 0.8
            }
        }
    }

    // Close button
    Rectangle {
        id: closeButton
        readonly property real size: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
        width: size
        height: size
        radius: size / 2
        x: thumbArea.x + thumbArea.width - size - Kirigami.Units.smallSpacing
        y: thumbArea.y + Kirigami.Units.smallSpacing
        color: closeHover.hovered ? "#e5484d" : Qt.alpha(Kirigami.Theme.backgroundColor, 0.85)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
        opacity: card.hovered ? 1 : 0
        scale: card.hovered ? 1 : 0.6
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small - 2
            height: width
            source: "window-close-symbolic"
            color: closeHover.hovered ? "white" : Kirigami.Theme.textColor
            isMask: true
        }
        HoverHandler {
            id: closeHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: {
                card.dock.highlightWindows([], false);
                card.tasksModel.requestClose(card.modelIndex);
            }
        }
    }

    RowLayout {
        id: titleRow
        x: card.pad
        y: card.pad + card.thumbH + Kirigami.Units.smallSpacing
        width: card.thumbW
        spacing: Kirigami.Units.smallSpacing

        Rectangle {
            visible: card.active
            Layout.preferredWidth: Kirigami.Units.smallSpacing + 2
            Layout.preferredHeight: Layout.preferredWidth
            radius: width / 2
            color: Kirigami.Theme.highlightColor
        }
        PC3.Label {
            Layout.fillWidth: true
            text: card.title
            elide: Text.ElideRight
            maximumLineCount: 1
            font.weight: card.active ? Font.DemiBold : Font.Normal
        }
    }

    HoverHandler {
        id: hoverHandler
        onHoveredChanged: card.dock.highlightWindows(card.winId ? [card.winId] : [], hovered)
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
            if (closeButton.visible && closeButton.contains(closeButton.mapFromItem(card, point.position))) {
                return;
            }
            card.dock.highlightWindows([], false);
            card.tasksModel.requestActivate(card.modelIndex);
            card.activated();
        }
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: {
            card.dock.highlightWindows([], false);
            card.tasksModel.requestClose(card.modelIndex);
        }
    }
}
