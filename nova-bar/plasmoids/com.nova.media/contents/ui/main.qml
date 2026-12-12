/*
    Nova Media — now-playing pill.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var player: mpris.currentPlayer
    readonly property string track: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property string album: player?.album ?? ""
    readonly property string identity: player?.identity ?? ""
    readonly property string artUrl: player?.artUrl ?? ""
    readonly property int status: player?.playbackStatus ?? 0
    readonly property bool playing: status === Mpris.PlaybackStatus.Playing
    readonly property bool paused: status === Mpris.PlaybackStatus.Paused
    readonly property bool hasMedia: !!player && (track !== "" || playing || paused)
    readonly property bool canControl: player?.canControl ?? false
    readonly property real length: player?.length ?? 0
    readonly property real position: player?.position ?? 0
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0
    readonly property bool editMode: Plasmoid.containment?.corona?.editMode ?? false

    readonly property bool hasArt: artColors.ready
    readonly property color artColor: Plasmoid.configuration.useArtColors && hasArt ? artColors.accent : Kirigami.Theme.highlightColor

    function playPause(): void {
        if (!player) {
            return;
        }
        if (playing && player.canPause) {
            player.Pause();
        } else {
            player.Play();
        }
    }
    function formatTime(us: real): string {
        const total = Math.max(0, Math.floor(us / 1000000));
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        const s = String(total % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + s : m + ":" + s;
    }

    Mpris.Mpris2Model {
        id: mpris
    }

    // Album-art palette — makes the pill and popup take on the colours of what's playing.
    Kirigami.ImageColors {
        id: artColors
        readonly property bool ready: artImage.status === Image.Ready
        readonly property color accent: {
            const c = dominant;
            // Keep the tint readable on dark and light themes alike.
            return Qt.hsla(c.hslHue, Math.max(0.35, c.hslSaturation), Math.min(0.62, Math.max(0.45, c.hslLightness)), 1);
        }
        source: artImage
    }
    Image {
        id: artImage
        visible: false
        source: root.artUrl
        asynchronous: true
        sourceSize.width: 128
        sourceSize.height: 128
        onStatusChanged: if (status === Image.Ready) artColors.update()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.playing
        triggeredOnStart: true
        onTriggered: root.player?.updatePosition()
    }

    Plasmoid.status: hasMedia ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    Plasmoid.icon: playing ? "media-playback-playing" : "media-playback-paused"
    toolTipMainText: hasMedia ? track : i18n("Nothing playing")
    toolTipSubText: hasMedia ? [artist, identity].filter(s => s !== "").join(" · ") + "\n" + i18n("Middle-click to play/pause · Scroll for volume") : ""

    preferredRepresentation: compactRepresentation
    compactRepresentation: CompactMedia {
        media: root
    }
    fullRepresentation: FullMedia {
        media: root
        mpris: mpris
    }
}
