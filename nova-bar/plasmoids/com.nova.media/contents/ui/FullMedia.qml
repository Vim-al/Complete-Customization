/*
    Nova Media — popup player with blurred album-art backdrop.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects as GE
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    required property Item media
    required property var mpris

    readonly property var player: media.player
    readonly property real artBig: Kirigami.Units.gridUnit * 11

    Layout.minimumWidth: Kirigami.Units.gridUnit * 19
    Layout.preferredWidth: Kirigami.Units.gridUnit * 19
    Layout.minimumHeight: layout.implicitHeight + Kirigami.Units.largeSpacing * 4
    Layout.preferredHeight: Layout.minimumHeight
    collapseMarginsHint: true

    // ---------------------------------------------------------------- backdrop
    Item {
        id: backdrop
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        layer.enabled: true
        layer.effect: GE.OpacityMask {
            maskSource: Rectangle {
                width: backdrop.width
                height: backdrop.height
                radius: Kirigami.Units.cornerRadius * 3
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(full.media.artColor, 0.55) }
                GradientStop { position: 1; color: Qt.alpha(full.media.artColor, 0.08) }
            }
        }
        Image {
            id: bgArt
            anchors.fill: parent
            source: full.media.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 256
            sourceSize.height: 256
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: bgArt
            visible: bgArt.status === Image.Ready
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            saturation: 0.25
            brightness: Kirigami.Theme.textColor.hslLightness > 0.5 ? -0.35 : 0.3
            opacity: 0.6
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.15) }
                GradientStop { position: 1.0; color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.75) }
            }
        }
    }

    // ---------------------------------------------------------------- content
    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing * 2
        spacing: Kirigami.Units.largeSpacing

        // Player switcher
        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.smallSpacing
            visible: playerRepeater.count > 2
            Repeater {
                id: playerRepeater
                model: full.mpris
                delegate: Item {
                    id: playerDelegate
                    required property int index
                    required property string iconName
                    required property string identity
                    required property bool isMultiplexer
                    visible: !isMultiplexer
                    width: visible ? Kirigami.Units.iconSizes.medium : 0
                    height: Kirigami.Units.iconSizes.medium
                    RoundButton {
                        size: Kirigami.Units.iconSizes.medium
                        iconRatio: 0.6
                        iconName: playerDelegate.iconName
                        highlighted: full.mpris.currentIndex === playerDelegate.index
                        toolTip: playerDelegate.identity
                        onClicked: full.mpris.currentIndex = playerDelegate.index
                    }
                }
            }
        }

        // Big album art
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: full.artBig
            Layout.preferredHeight: full.artBig
            scale: full.media.playing ? 1 : 0.92
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.veryLongDuration; easing.type: Easing.OutBack } }

            GE.RectangularGlow {
                anchors.fill: parent
                glowRadius: Kirigami.Units.gridUnit
                spread: 0.1
                cornerRadius: Kirigami.Units.gridUnit
                color: Qt.alpha(full.media.playing ? full.media.artColor : "#000000", 0.45)
                Behavior on color { ColorAnimation { duration: Kirigami.Units.veryLongDuration } }
            }
            Image {
                id: bigArt
                anchors.fill: parent
                source: full.media.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: width * 2
                sourceSize.height: height * 2
                visible: false
            }
            GE.OpacityMask {
                anchors.fill: parent
                source: bigArt
                visible: bigArt.status === Image.Ready
                maskSource: Rectangle {
                    width: bigArt.width
                    height: bigArt.height
                    radius: Kirigami.Units.gridUnit * 0.8
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: bigArt.status !== Image.Ready
                radius: Kirigami.Units.gridUnit * 0.8
                gradient: Gradient {
                    GradientStop { position: 0; color: full.media.artColor }
                    GradientStop { position: 1; color: Qt.darker(full.media.artColor, 2.2) }
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: parent.width * 0.45
                    height: width
                    source: full.player?.iconName || "media-album-cover"
                }
            }
        }

        // Titles
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: full.media.track || i18n("Nothing playing")
                font.pixelSize: Kirigami.Units.gridUnit * 1.1
                font.weight: Font.Bold
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
            }
            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: [full.media.artist, full.media.album].filter(s => s !== "").join(" — ")
                visible: text !== ""
                opacity: 0.75
                elide: Text.ElideRight
            }
            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: full.media.identity
                font: Kirigami.Theme.smallFont
                opacity: 0.5
            }
        }

        // Seek bar
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            visible: full.media.length > 0
            PC3.Slider {
                id: seek
                Layout.fillWidth: true
                from: 0
                to: Math.max(1, full.media.length)
                enabled: full.player?.canSeek ?? false
                value: pressed ? value : full.media.position
                onMoved: full.player.position = value
            }
            RowLayout {
                Layout.fillWidth: true
                PC3.Label {
                    text: full.media.formatTime(seek.pressed ? seek.value : full.media.position)
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                }
                Item { Layout.fillWidth: true }
                PC3.Label {
                    text: "-" + full.media.formatTime(full.media.length - (seek.pressed ? seek.value : full.media.position))
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                }
            }
        }

        // Transport
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Kirigami.Units.largeSpacing

            RoundButton {
                size: Kirigami.Units.iconSizes.medium + 4
                iconName: "media-playlist-shuffle"
                enabled: (full.player?.canControl ?? false) && full.player.shuffle !== Mpris.ShuffleStatus.Unknown
                highlighted: full.player?.shuffle === Mpris.ShuffleStatus.On
                fill: full.media.artColor
                onClicked: full.player.shuffle = full.player.shuffle === Mpris.ShuffleStatus.On ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
            }
            RoundButton {
                size: Kirigami.Units.iconSizes.large
                iconName: "media-skip-backward"
                enabled: full.player?.canGoPrevious ?? false
                onClicked: full.player.Previous()
            }
            RoundButton {
                size: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
                iconName: full.media.playing ? "media-playback-pause" : "media-playback-start"
                highlighted: true
                fill: full.media.artColor
                enabled: full.media.canControl
                onClicked: full.media.playPause()
            }
            RoundButton {
                size: Kirigami.Units.iconSizes.large
                iconName: "media-skip-forward"
                enabled: full.player?.canGoNext ?? false
                onClicked: full.player.Next()
            }
            RoundButton {
                size: Kirigami.Units.iconSizes.medium + 4
                iconName: full.player?.loopStatus === Mpris.LoopStatus.Track ? "media-playlist-repeat-song" : "media-playlist-repeat"
                enabled: (full.player?.canControl ?? false) && full.player.loopStatus !== Mpris.LoopStatus.Unknown
                highlighted: !!full.player && full.player.loopStatus !== Mpris.LoopStatus.None && full.player.loopStatus !== Mpris.LoopStatus.Unknown
                fill: full.media.artColor
                onClicked: {
                    const s = full.player.loopStatus;
                    full.player.loopStatus = s === Mpris.LoopStatus.None ? Mpris.LoopStatus.Playlist
                                           : s === Mpris.LoopStatus.Playlist ? Mpris.LoopStatus.Track
                                           : Mpris.LoopStatus.None;
                }
            }
        }

        // Volume
        RowLayout {
            Layout.fillWidth: true
            visible: full.player?.canControl ?? false
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: "audio-volume-low"
                opacity: 0.7
            }
            PC3.Slider {
                id: volume
                Layout.fillWidth: true
                from: 0
                to: 1
                value: pressed ? value : (full.player?.volume ?? 0)
                onMoved: full.player.volume = value
            }
            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: "audio-volume-high"
                opacity: 0.7
            }
        }

        // Raise player
        PC3.Button {
            Layout.alignment: Qt.AlignHCenter
            visible: full.player?.canRaise ?? false
            flat: true
            icon.name: "go-up-symbolic"
            text: i18n("Open %1", full.media.identity)
            onClicked: {
                full.player.Raise();
                full.media.expanded = false;
            }
        }
    }
}
