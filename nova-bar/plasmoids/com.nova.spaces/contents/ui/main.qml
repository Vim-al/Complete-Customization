/*
    Nova Spaces — overview button + fluid virtual desktop indicator.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property var ids: vdi.desktopIds ?? []
    readonly property var names: vdi.desktopNames ?? []
    readonly property int count: ids.length
    readonly property int currentIndex: ids.indexOf(vdi.currentDesktop)
    property var occupancy: ({})

    TaskManager.VirtualDesktopInfo {
        id: vdi
    }
    TaskManager.ActivityInfo {
        id: activityInfo
    }

    // Unfiltered window list used to know which desktops have windows.
    TaskManager.TasksModel {
        id: allTasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByActivity: true
        activity: activityInfo.currentActivity
        onCountChanged: recountTimer.restart()
        onDataChanged: recountTimer.restart()
        onRowsInserted: recountTimer.restart()
        onRowsRemoved: recountTimer.restart()
    }
    Timer {
        id: recountTimer
        interval: 120
        onTriggered: root.recount()
    }
    Connections {
        target: vdi
        function onDesktopIdsChanged() { recountTimer.restart(); }
    }
    Component.onCompleted: recountTimer.start()

    function recount(): void {
        const occ = {};
        const atm = TaskManager.AbstractTasksModel;
        for (let i = 0; i < allTasks.count; ++i) {
            const idx = allTasks.makeModelIndex(i);
            if (!allTasks.data(idx, atm.IsWindow) || allTasks.data(idx, atm.SkipTaskbar)) {
                continue;
            }
            const desks = allTasks.data(idx, atm.IsOnAllVirtualDesktops) ? ids : (allTasks.data(idx, atm.VirtualDesktops) ?? []);
            for (const d of desks) {
                occ[d] = (occ[d] ?? 0) + 1;
            }
        }
        occupancy = occ;
    }

    function kwin(member: string, args: var, signature: string): void {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: member.indexOf("VirtualDesktopManager.") === 0 ? "/VirtualDesktopManager" : "/KWin",
            iface: member.indexOf("VirtualDesktopManager.") === 0 ? "org.kde.KWin.VirtualDesktopManager" : "org.kde.KWin",
            member: member.replace("VirtualDesktopManager.", ""),
            arguments: args,
            signature: signature
        });
    }
    function shortcut(name: string): void {
        DBus.SessionBus.asyncCall({
            service: "org.kde.kglobalaccel",
            path: "/component/kwin",
            iface: "org.kde.kglobalaccel.Component",
            member: "invokeShortcut",
            arguments: [name],
            signature: "(s)"
        });
    }
    function switchTo(index: int): void {
        if (index >= 0 && index < count && index !== currentIndex) {
            kwin("setCurrentDesktop", [new DBus.int32(index + 1)], "(i)");
        }
    }
    function step(delta: int): void {
        if (count < 2) {
            return;
        }
        let next = currentIndex + delta;
        if (Plasmoid.configuration.wrapAround) {
            next = (next + count) % count;
        }
        switchTo(Math.max(0, Math.min(count - 1, next)));
    }
    function addDesktop(): void {
        kwin("VirtualDesktopManager.createDesktop", [new DBus.uint32(count), ""], "(us)");
    }
    function removeLast(): void {
        if (count > 1) {
            kwin("VirtualDesktopManager.removeDesktop", [ids[count - 1]], "(s)");
        }
    }

    toolTipMainText: currentIndex >= 0 ? (names[currentIndex] || i18n("Desktop %1", currentIndex + 1)) : ""
    toolTipSubText: {
        const n = occupancy[vdi.currentDesktop] ?? 0;
        return i18np("%1 window", "%1 windows", n) + "\n" + i18n("Scroll to switch · Click ⊞ for Overview");
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Overview")
            icon.name: "view-grid"
            onTriggered: root.shortcut("Overview")
        },
        PlasmaCore.Action {
            text: i18n("Add Desktop")
            icon.name: "list-add"
            onTriggered: root.addDesktop()
        },
        PlasmaCore.Action {
            text: i18n("Remove Last Desktop")
            icon.name: "list-remove"
            enabled: root.count > 1
            onTriggered: root.removeLast()
        }
    ]

    preferredRepresentation: compactRepresentation
    activationTogglesExpanded: false

    compactRepresentation: Item {
        id: compact

        readonly property real thickness: root.vertical ? width : height
        readonly property real dot: Math.max(6, Math.round(thickness * 0.17))
        readonly property real pad: Math.round(thickness * 0.2)
        readonly property bool hovered: hover.hovered

        Layout.preferredWidth: root.vertical ? -1 : row.implicitWidth + pad * 2
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: root.vertical ? row.implicitHeight + pad * 2 : -1
        Layout.minimumHeight: Layout.preferredHeight
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical

        Chip {
            hovered: compact.hovered
        }

        Grid {
            id: row
            x: root.vertical ? (compact.width - width) / 2 : compact.pad
            y: root.vertical ? compact.pad : (compact.height - height) / 2
            flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
            rows: root.vertical ? -1 : 1
            columns: root.vertical ? 1 : -1
            spacing: Math.round(compact.thickness * 0.16)
            verticalItemAlignment: Grid.AlignVCenter
            horizontalItemAlignment: Grid.AlignHCenter

            // ------------------------------------------------ overview button
            Item {
                id: overview
                visible: Plasmoid.configuration.showOverviewButton
                width: Math.round(compact.thickness * 0.46)
                height: width
                readonly property bool hot: overviewHover.hovered
                readonly property real gap: hot ? width * 0.16 : width * 0.08
                readonly property real cell: (width - gap) / 2

                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: overview.cell
                        height: overview.cell
                        x: (index % 2) * (overview.cell + overview.gap)
                        y: Math.floor(index / 2) * (overview.cell + overview.gap)
                        radius: width * 0.3
                        color: overview.hot && index === 0 ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                        opacity: overview.hot ? 1 : 0.8
                        Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }
                        Behavior on y { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }
                        Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }
                        Behavior on height { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
                    }
                }
                HoverHandler {
                    id: overviewHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onTapped: (point, button) => root.shortcut(button === Qt.MiddleButton ? "Grid View" : "Overview")
                }
            }

            Rectangle {
                visible: overview.visible
                width: root.vertical ? compact.thickness * 0.4 : 1
                height: root.vertical ? 1 : compact.thickness * 0.4
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
            }

            // ------------------------------------------------ desktop dots
            Item {
                id: dots
                readonly property real gap: Math.round(compact.dot * 0.7)
                readonly property real activeLen: Math.round(compact.dot * 2.8)
                readonly property real hoverGrow: 1.25
                width: root.vertical ? compact.dot : dotsRow.width
                height: root.vertical ? dotsRow.height : compact.dot

                Grid {
                    id: dotsRow
                    flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
                    rows: root.vertical ? -1 : 1
                    columns: root.vertical ? 1 : -1
                    spacing: dots.gap

                    Repeater {
                        id: dotRepeater
                        model: root.count
                        Item {
                            id: dotItem
                            required property int index
                            readonly property string desktopId: root.ids[index] ?? ""
                            readonly property bool current: index === root.currentIndex
                            readonly property int windows: root.occupancy[desktopId] ?? 0
                            readonly property real len: current ? dots.activeLen : compact.dot
                            width: root.vertical ? compact.dot : len
                            height: root.vertical ? len : compact.dot
                            Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                            Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width * (dotHover.hovered && !dotItem.current ? dots.hoverGrow : 1)
                                height: parent.height * (dotHover.hovered && !dotItem.current ? dots.hoverGrow : 1)
                                radius: Math.min(width, height) / 2
                                color: dotItem.windows > 0 ? Qt.alpha(Kirigami.Theme.textColor, 0.6) : "transparent"
                                border.width: dotItem.windows > 0 ? 0 : Math.max(1, compact.dot / 6)
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.45)
                                Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                                Behavior on height { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                            }
                            HoverHandler {
                                id: dotHover
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                onTapped: root.switchTo(dotItem.index)
                            }
                        }
                    }
                }

                // The liquid accent pill that glides to the current desktop.
                Rectangle {
                    id: slider
                    readonly property Item target: dotRepeater.count > 0 && root.currentIndex >= 0 ? dotRepeater.itemAt(root.currentIndex) : null
                    visible: target !== null
                    property real pos: target ? (root.vertical ? target.y : target.x) : 0
                    property real len: target ? (root.vertical ? target.height : target.width) : 0
                    x: root.vertical ? 0 : pos
                    y: root.vertical ? pos : 0
                    width: root.vertical ? compact.dot : len
                    height: root.vertical ? len : compact.dot
                    radius: compact.dot / 2
                    color: Kirigami.Theme.highlightColor
                    Behavior on pos { SpringAnimation { spring: 4.5; damping: 0.32; epsilon: 0.2 } }
                    Behavior on len { SpringAnimation { spring: 4.5; damping: 0.4; epsilon: 0.2 } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 6
                        height: parent.height + 6
                        radius: height / 2
                        color: "transparent"
                        border.width: 3
                        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.25)
                    }
                }
            }

            // ------------------------------------------------ add desktop (on hover)
            Item {
                id: addButton
                readonly property real full: Math.round(compact.thickness * 0.38)
                width: root.vertical ? full : (compact.hovered ? full : 0)
                height: root.vertical ? (compact.hovered ? full : 0) : full
                clip: true
                opacity: compact.hovered ? 1 : 0
                Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }

                Rectangle {
                    width: addButton.full
                    height: addButton.full
                    radius: width / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, addHover.hovered ? 0.18 : 0.08)
                    Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: Math.max(1.5, parent.width * 0.1); radius: height / 2; color: Kirigami.Theme.textColor }
                    Rectangle { anchors.centerIn: parent; height: parent.width * 0.5; width: Math.max(1.5, parent.width * 0.1); radius: width / 2; color: Kirigami.Theme.textColor }
                    HoverHandler {
                        id: addHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root.addDesktop()
                    }
                }
            }
        }

        HoverHandler {
            id: hover
        }
        WheelHandler {
            property real acc: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                acc += event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                const steps = Math.trunc(acc / 120);
                if (steps !== 0) {
                    acc -= steps * 120;
                    root.step(steps > 0 ? -1 : 1);
                }
            }
        }
    }

    fullRepresentation: Item {}
}
