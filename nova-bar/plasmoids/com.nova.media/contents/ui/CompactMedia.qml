/*
    Nova Media — the panel pill.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

Item {
    id: compact

    required property Item media

    readonly property real thickness: media.vertical ? width : height
    readonly property bool shown: media.hasMedia || media.editMode || !Plasmoid.configuration.hideWhenIdle
    readonly property real pad: Math.round(thickness * 0.14)
    readonly property real artSize: Math.round(thickness * 0.74)
    readonly property real maxText: Kirigami.Units.gridUnit * Plasmoid.configuration.maxTextWidth
    readonly property bool hovered: hover.hovered
    readonly property real fullLength: media.vertical ? thickness : pad + artSize + textBox.width + controls.width + pad * 2 + Kirigami.Units.smallSpacing * 2

    property real reveal: shown ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Kirigami.Units.veryLongDuration; easing.type: Easing.InOutCubic } }

    Layout.preferredWidth: media.vertical ? -1 : fullLength * reveal
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth
    Layout.preferredHeight: media.vertical ? (artSize + pad * 2) * reveal : -1
    Layout.minimumHeight: Layout.preferredHeight
    Layout.maximumHeight: Layout.preferredHeight
    Layout.fillHeight: !media.vertical
    Layout.fillWidth: media.vertical
    opacity: reveal
    visible: reveal > 0.001

    Chip {
        id: chip
        hovered: compact.hovered
        active: compact.media.expanded
        tint: compact.media.artColor
        tintStrength: compact.media.hasArt && Plasmoid.configuration.useArtColors ? (compact.hovered ? 0.75 : 0.55) : 0

        // Playback progress along the bottom edge of the pill.
        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: parent.radius * 0.6
            anchors.rightMargin: parent.radius * 0.6
            anchors.bottomMargin: 2
            height: 2
            visible: !compact.media.vertical && compact.media.length > 0
            Rectangle {
                anchors.fill: parent
                radius: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
            }
            Rectangle {
                height: parent.height
                radius: 1
                width: parent.width * compact.media.progress
                color: Qt.lighter(compact.media.artColor, 1.25)
                Behavior on width { NumberAnimation { duration: 950; easing.type: Easing.Linear } }
            }
        }
    }

    Row {
        id: row
        x: compact.media.vertical ? (compact.width - width) / 2 : compact.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: Kirigami.Units.smallSpacing

        // ---------------------------------------------------------------- album art
        Item {
            id: art
            width: compact.artSize
            height: compact.artSize
            anchors.verticalCenter: parent.verticalCenter

            Image {
                id: artImg
                anchors.fill: parent
                source: compact.media.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: width * 2
                sourceSize.height: height * 2
                visible: false
            }
            Rectangle {
                id: artMask
                anchors.fill: parent
                radius: Math.round(width * 0.24)
                visible: false
            }
            GE.OpacityMask {
                anchors.fill: parent
                source: artImg
                maskSource: artMask
                visible: artImg.status === Image.Ready
            }
            Rectangle {
                anchors.fill: parent
                radius: artMask.radius
                visible: artImg.status !== Image.Ready
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(compact.media.artColor, 0.85) }
                    GradientStop { position: 1; color: Qt.darker(compact.media.artColor, 1.6) }
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: parent.width * 0.6
                    height: width
                    source: compact.media.player?.iconName || "media-album-cover"
                }
            }

            // Live equaliser over the art while playing.
            Item {
                anchors.fill: parent
                opacity: compact.media.playing && !compact.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
                Rectangle {
                    anchors.fill: parent
                    radius: artMask.radius
                    gradient: Gradient {
                        GradientStop { position: 0.35; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.6) }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round(art.height * 0.14)
                    spacing: Math.max(1, Math.round(art.width * 0.06))
                    Repeater {
                        model: 4
                        Rectangle {
                            id: eqBar
                            required property int index
                            property real level: 0.4
                            width: Math.max(2, Math.round(art.width * 0.09))
                            height: Math.max(width, art.height * 0.42 * level)
                            y: art.height * 0.42 - height
                            radius: width / 2
                            color: "white"
                            SequentialAnimation on level {
                                running: compact.media.playing
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.2 + (eqBar.index % 2) * 0.15; duration: 240 + eqBar.index * 60; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0 - eqBar.index * 0.08; duration: 280 + (3 - eqBar.index) * 55; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------- title / artist
        Item {
            id: textBox
            visible: !compact.media.vertical
            width: visible ? Math.min(compact.maxText, Math.max(titleText.implicitWidth, artistText.implicitWidth)) : 0
            height: textCol.implicitHeight
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

            Column {
                id: textCol
                spacing: -1
                Marquee {
                    id: titleText
                    boxWidth: textBox.width
                    running: compact.hovered
                    text: compact.media.track || compact.media.identity || i18n("No media")
                    font.pixelSize: Math.round(compact.thickness * 0.265)
                    font.weight: Font.DemiBold
                }
                Marquee {
                    id: artistText
                    boxWidth: textBox.width
                    running: compact.hovered
                    visible: text !== ""
                    text: compact.media.artist || compact.media.album
                    font.pixelSize: Math.round(compact.thickness * 0.215)
                    opacity: 0.72
                }
            }
        }

        // ---------------------------------------------------------------- controls
        Row {
            id: controls
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
            readonly property real btn: Math.round(compact.thickness * 0.62)

            Item {
                width: compact.hovered && compact.media.canControl && !compact.media.vertical ? controls.btn : 0
                height: controls.btn
                clip: true
                Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                RoundButton {
                    size: controls.btn
                    iconName: "media-skip-backward"
                    enabled: compact.media.player?.canGoPrevious ?? false
                    onClicked: compact.media.player.Previous()
                }
            }
            RoundButton {
                visible: !compact.media.vertical
                size: controls.btn
                iconName: compact.media.playing ? "media-playback-pause" : "media-playback-start"
                enabled: compact.media.canControl
                onClicked: compact.media.playPause()
            }
            Item {
                width: compact.hovered && compact.media.canControl && !compact.media.vertical ? controls.btn : 0
                height: controls.btn
                clip: true
                Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                RoundButton {
                    size: controls.btn
                    iconName: "media-skip-forward"
                    enabled: compact.media.player?.canGoNext ?? false
                    onClicked: compact.media.player.Next()
                }
            }
        }
    }

    HoverHandler {
        id: hover
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: compact.media.expanded = !compact.media.expanded
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: compact.media.playPause()
    }
    WheelHandler {
        property real acc: 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (!compact.media.player) {
                return;
            }
            acc += event.angleDelta.y;
            const steps = Math.trunc(acc / 120);
            if (steps !== 0) {
                acc -= steps * 120;
                compact.media.player.changeVolume(steps * 0.05, true);
            }
        }
    }
}
