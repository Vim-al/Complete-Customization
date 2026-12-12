/*
    Nova Dock — hover preview (tooltip main item), shared by all task delegates.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQml.Models
import Qt5Compat.GraphicalEffects as GE
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

Item {
    id: preview

    required property Item dock
    required property var tasksModel
    property Item toolTip // injected by PlasmaCore.ToolTipArea
    property Item task: null

    readonly property bool hasTask: task !== null
    readonly property bool isGroup: task?.isGroup ?? false
    readonly property bool isLauncher: task?.isLauncher ?? false
    readonly property bool isStartup: task?.isStartup ?? false
    readonly property int windowCount: task?.windowCount ?? 0
    readonly property int taskRow: task?.index ?? -1
    readonly property var rootIndex: taskRow >= 0 ? tasksModel.makeModelIndex(taskRow) : undefined
    readonly property bool shown: Window.window?.visible ?? false
    readonly property var player: !isLauncher && task?.launcherUrl ? dock.playerFor(task.launcherUrl, task.pid) : null
    readonly property bool hasMedia: !!player && (player.track ?? "") !== ""
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property real maxContentWidth: (Screen.width || 1920) - Kirigami.Units.gridUnit * 4

    onShownChanged: if (!shown) dock.highlightWindows([], false)

    implicitWidth: Math.max(layout.implicitWidth, Kirigami.Units.gridUnit * 9) + Kirigami.Units.smallSpacing * 2
    implicitHeight: layout.implicitHeight + Kirigami.Units.smallSpacing * 2

    function close(): void {
        toolTip?.hideImmediately();
    }

    ColumnLayout {
        id: layout
        x: Kirigami.Units.smallSpacing
        y: Kirigami.Units.smallSpacing
        width: preview.width - Kirigami.Units.smallSpacing * 2
        spacing: Kirigami.Units.smallSpacing * 2

        // ---------------------------------------------------------------- header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 2

            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                source: preview.task?.cachedIcon ?? ""
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PC3.Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                    text: preview.task?.appName ?? ""
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PC3.Label {
                    Layout.fillWidth: true
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    elide: Text.ElideRight
                    text: {
                        if (preview.isStartup) {
                            return i18n("Starting…");
                        }
                        if (preview.isLauncher) {
                            const g = preview.task?.genericName ?? "";
                            return g !== "" ? g : i18n("Not running");
                        }
                        if (preview.windowCount > 1) {
                            return i18np("%1 window", "%1 windows", preview.windowCount);
                        }
                        return preview.task?.pinned ? i18n("Pinned · Running") : i18n("Running");
                    }
                }
            }
            Rectangle {
                visible: preview.windowCount > 1
                Layout.preferredHeight: countLabel.implicitHeight + 4
                Layout.preferredWidth: Math.max(height, countLabel.implicitWidth + Kirigami.Units.smallSpacing * 2)
                radius: height / 2
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.5)
                PC3.Label {
                    id: countLabel
                    anchors.centerIn: parent
                    text: preview.windowCount
                    font: Kirigami.Theme.smallFont
                }
            }
        }

        // ---------------------------------------------------------------- live window cards
        Flickable {
            id: cards
            visible: preview.windowCount > 0
            Layout.preferredWidth: Math.min(cardsRow.implicitWidth, preview.maxContentWidth)
            Layout.preferredHeight: cardsRow.implicitHeight
            contentWidth: cardsRow.implicitWidth
            contentHeight: cardsRow.implicitHeight
            clip: contentWidth > width
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: cardsRow
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: preview.isGroup ? groupModel : null
                }

                WindowCard {
                    visible: !preview.isGroup && preview.windowCount > 0
                    dock: preview.dock
                    tasksModel: preview.tasksModel
                    live: preview.shown && visible
                    modelIndex: preview.rootIndex
                    winId: (preview.task?.winIds ?? [])[0]
                    title: preview.task?.title ?? ""
                    minimized: preview.task?.isMinimized ?? false
                    active: preview.task?.isActive ?? false
                    geometry: preview.task?.geometry
                    appIcon: preview.task?.cachedIcon ?? ""
                    onActivated: preview.close()
                }
            }

            WheelHandler {
                enabled: cards.interactive
                onWheel: event => {
                    const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                    cards.contentX = Math.max(0, Math.min(cards.contentWidth - cards.width, cards.contentX - delta));
                }
            }
        }

        DelegateModel {
            id: groupModel
            model: preview.isGroup ? preview.tasksModel : null
            rootIndex: preview.rootIndex
            delegate: WindowCard {
                required property var model
                required property int index
                dock: preview.dock
                tasksModel: preview.tasksModel
                live: preview.shown
                modelIndex: preview.tasksModel.makeModelIndex(preview.taskRow, index)
                winId: (model.WinIdList ?? [])[0]
                title: model.display ?? ""
                minimized: model.IsMinimized === true
                active: model.IsActive === true
                geometry: model.Geometry
                appIcon: model.decoration
                onActivated: preview.close()
            }
        }

        // ---------------------------------------------------------------- media controls
        Rectangle {
            visible: preview.hasMedia
            Layout.fillWidth: true
            Layout.preferredHeight: mediaRow.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Kirigami.Units.cornerRadius + 4
            color: Qt.alpha(Kirigami.Theme.textColor, 0.06)

            RowLayout {
                id: mediaRow
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing * 2

                Item {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.large
                    Layout.preferredHeight: Kirigami.Units.iconSizes.large
                    Image {
                        id: art
                        anchors.fill: parent
                        source: preview.player?.artUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: width * 2
                        sourceSize.height: height * 2
                        visible: false
                    }
                    GE.OpacityMask {
                        anchors.fill: parent
                        source: art
                        visible: art.status === Image.Ready
                        maskSource: Rectangle {
                            width: art.width
                            height: art.height
                            radius: Kirigami.Units.cornerRadius + 2
                        }
                    }
                    Kirigami.Icon {
                        anchors.fill: parent
                        visible: art.status !== Image.Ready
                        source: "media-album-cover"
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PC3.Label {
                        Layout.fillWidth: true
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 14
                        text: preview.player?.track ?? ""
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 14
                        text: preview.player?.artist ?? ""
                        visible: text !== ""
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        elide: Text.ElideRight
                    }
                }
                PC3.ToolButton {
                    icon.name: "media-skip-backward"
                    enabled: preview.player?.canGoPrevious ?? false
                    onClicked: preview.player.Previous()
                }
                PC3.ToolButton {
                    icon.name: preview.playing ? "media-playback-pause" : "media-playback-start"
                    enabled: preview.player?.canControl ?? false
                    onClicked: preview.player.PlayPause()
                }
                PC3.ToolButton {
                    icon.name: "media-skip-forward"
                    enabled: preview.player?.canGoNext ?? false
                    onClicked: preview.player.Next()
                }
            }
        }

        // ---------------------------------------------------------------- hints
        PC3.Label {
            visible: preview.isLauncher
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            text: i18n("Click to open · Right-click for more")
            font: Kirigami.Theme.smallFont
            opacity: 0.55
        }
    }
}
