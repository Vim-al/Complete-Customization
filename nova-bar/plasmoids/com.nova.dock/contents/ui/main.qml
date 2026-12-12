/*
    Nova Dock — a magnifying, previewing, buttery-smooth task manager.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: dock

    // ------------------------------------------------------------------ geometry
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int edge: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.TopEdge: return Qt.TopEdge;
        case PlasmaCore.Types.LeftEdge: return Qt.LeftEdge;
        case PlasmaCore.Types.RightEdge: return Qt.RightEdge;
        default: return Qt.BottomEdge;
        }
    }
    readonly property real thickness: Math.max(16, vertical ? width : height)
    readonly property real naturalSlot: Math.round(thickness * 0.98)
    // Sum of every delegate's (animated) slot share and divider gap; kept independent of the
    // actual slot size so the panel layout can squeeze us without a binding loop.
    property real appearSum: 0
    property real dividerSum: 0
    readonly property real naturalLength: appearSum * naturalSlot + dividerSum + islandPad * 2
    readonly property real slot: {
        const avail = (vertical ? height : width) - dividerSum - islandPad * 2;
        const need = appearSum * naturalSlot;
        if (need <= 0 || avail >= need - 0.5) {
            return naturalSlot;
        }
        return Math.max(thickness * 0.45, naturalSlot * avail / need);
    }
    readonly property real baseIcon: Math.round(Math.min(thickness * Plasmoid.configuration.iconScale / 100, slot * 0.8))
    // Visible room beyond the applet inside the panel background, toward the screen centre
    // ("before") and toward the screen edge ("after"). Measured at runtime.
    property real bandBefore: 0
    property real bandAfter: 0
    readonly property real islandInset: 2
    readonly property real dot: Math.max(3, Math.round(thickness / 15))
    // Distance from the applet's screen-side border to the indicator's outer edge (may be negative = in the band).
    readonly property real indicatorOffset: islandInset + 2 - bandAfter
    readonly property real edgeMargin: indicatorOffset + dot + 2
    readonly property real liftMax: Math.max(1, Math.round(thickness / 24))
    readonly property real maxOutward: thickness - edgeMargin + bandBefore - 1
    readonly property real zoomMax: Math.max(1, Math.min(1 + Plasmoid.configuration.magnification / 100,
                                                         (maxOutward - liftMax) / baseIcon))
    readonly property real renderSize: Math.ceil(baseIcon * zoomMax)
    readonly property real zoomSpread: 2.4
    readonly property real zoomStiffness: 15
    readonly property real dividerGap: Math.round(thickness * 0.34)
    readonly property real islandPad: Math.round(thickness * 0.1)
    // Island extents beyond the applet on each side of the thickness axis.
    readonly property real islandBefore: Math.max(0, bandBefore - islandInset)
    readonly property real islandAfter: Math.max(0, bandAfter - islandInset)

    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color textColor: Kirigami.Theme.textColor
    readonly property color attentionColor: "#ff9f43"

    // ------------------------------------------------------------------ state
    property bool populated: false
    property bool menuOpen: false
    property Item dragTask: null
    readonly property bool reordering: dragTask !== null
    property bool dragOutside: false
    property real dragPos: 0
    property Item hoveredTask: null
    property int dividerIndex: -1
    property int mprisRevision: 0
    property var jumpLists: ({})
    property var liveTasks: []

    readonly property bool zoomEnabled: Plasmoid.configuration.magnification > 0 && !reordering && !menuOpen
    // Pointer position along the dock axis, in list content coordinates (NaN when outside).
    readonly property real pointer: {
        let p = NaN;
        if (dropArea.containsDrag) {
            p = vertical ? dropArea.drag.y : dropArea.drag.x;
        } else if (hover.hovered) {
            p = vertical ? hover.point.position.y : hover.point.position.x;
        }
        if (isNaN(p)) {
            return NaN;
        }
        return vertical ? p - list.y + list.contentY : p - list.x + list.contentX;
    }

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property real minimumLength: Math.min(naturalLength, appearSum * thickness * 0.45 + dividerSum + islandPad * 2)
    readonly property real emptyLength: Plasmoid.containment?.corona?.editMode ? Kirigami.Units.gridUnit * 2 : 1
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical
    Layout.preferredWidth: vertical ? -1 : (tasksModel.count > 0 ? naturalLength : emptyLength)
    Layout.minimumWidth: vertical ? -1 : (tasksModel.count > 0 ? minimumLength : emptyLength)
    Layout.maximumWidth: vertical ? -1 : Layout.preferredWidth
    Layout.preferredHeight: vertical ? (tasksModel.count > 0 ? naturalLength : emptyLength) : -1
    Layout.minimumHeight: vertical ? (tasksModel.count > 0 ? minimumLength : emptyLength) : -1
    Layout.maximumHeight: vertical ? Layout.preferredHeight : -1

    Plasmoid.status: tasksModel.anyTaskDemandsAttention ? PlasmaCore.Types.NeedsAttentionStatus
                                                        : PlasmaCore.Types.PassiveStatus

    toolTipMainText: ""
    toolTipSubText: ""

    onWidthChanged: bandsTimer.restart()
    onHeightChanged: bandsTimer.restart()

    // ------------------------------------------------------------------ models
    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    TaskManager.ActivityInfo {
        id: activityInfo
    }

    TaskManager.TasksModel {
        id: tasksModel

        virtualDesktop: virtualDesktopInfo.currentDesktop
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity
        filterByVirtualDesktop: Plasmoid.configuration.showOnlyCurrentDesktop
        filterByScreen: Plasmoid.configuration.showOnlyCurrentScreen
        filterByActivity: Plasmoid.configuration.showOnlyCurrentActivity
        hideActivatedLaunchers: true
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: true
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        groupingWindowTasksThreshold: -1

        onLauncherListChanged: {
            if (JSON.stringify(Plasmoid.configuration.launchers) !== JSON.stringify(launcherList)) {
                Plasmoid.configuration.launchers = launcherList;
            }
        }
        onCountChanged: dock.scheduleRefresh()
        onRowsInserted: dock.scheduleRefresh()
        onRowsRemoved: dock.scheduleRefresh()
        onRowsMoved: dock.scheduleRefresh()
        onModelReset: dock.scheduleRefresh()
        onDataChanged: dock.scheduleRefresh()

        Component.onCompleted: {
            launcherList = Plasmoid.configuration.launchers;
            list.model = tasksModel;
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged() {
            if (JSON.stringify(Plasmoid.configuration.launchers) !== JSON.stringify(tasksModel.launcherList)) {
                tasksModel.launcherList = Plasmoid.configuration.launchers;
            }
        }
    }

    Mpris.Mpris2Model {
        id: mpris
        onRowsInserted: dock.mprisRevision++
        onRowsRemoved: dock.mprisRevision++
        onDataChanged: dock.mprisRevision++
    }

    DBus.DBusServiceWatcher {
        id: windowViewWatcher
        busType: DBus.BusType.Session
        watchedService: "org.kde.KWin.Effect.WindowView1"
    }
    readonly property bool windowViewAvailable: windowViewWatcher.registered

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (source.indexOf(" list ") !== -1) {
                try {
                    const parsed = JSON.parse(data["stdout"]);
                    const merged = Object.assign({}, dock.jumpLists, parsed);
                    dock.jumpLists = merged;
                } catch (e) {
                    // ignore malformed output
                }
            }
            disconnectSource(source);
        }
    }

    // ------------------------------------------------------------------ helpers
    readonly property string helperPath: {
        const u = String(Qt.resolvedUrl("../code/jumplist.py"));
        return u.startsWith("file://") ? decodeURIComponent(u.substring(7)) : u;
    }

    function shellQuote(s: string): string {
        return "'" + String(s).replace(/'/g, "'\\''") + "'";
    }

    function modelIndexOf(task: Item): var {
        return tasksModel.makeModelIndex(task.index);
    }

    function scheduleRefresh(): void {
        refreshTimer.restart();
    }

    Timer {
        id: refreshTimer
        interval: 30
        onTriggered: {
            dock.recomputeDivider();
            dock.fetchJumpLists();
        }
    }

    Timer {
        id: bandsTimer
        interval: 250
        onTriggered: dock.updateBands()
    }

    Timer {
        interval: 900
        running: true
        onTriggered: {
            dock.populated = true;
            dock.updateBands();
        }
    }

    function updateBands(): void {
        const c = Plasmoid.containmentItem;
        if (!c) {
            return;
        }
        const p = dock.mapToItem(c, 0, 0);
        const top = p.y;
        const bottom = c.height - (p.y + dock.height);
        const left = p.x;
        const right = c.width - (p.x + dock.width);
        let before = 0;
        let after = 0;
        switch (edge) {
        case Qt.BottomEdge: before = top; after = bottom; break;
        case Qt.TopEdge: before = bottom; after = top; break;
        case Qt.LeftEdge: before = right; after = left; break;
        case Qt.RightEdge: before = left; after = right; break;
        }
        const cap = thickness * 0.3;
        bandBefore = Math.max(0, Math.min(before, cap));
        bandAfter = Math.max(0, Math.min(after, cap));
    }

    function recomputeDivider(): void {
        if (!Plasmoid.configuration.showDivider) {
            dividerIndex = -1;
            return;
        }
        let result = -1;
        for (let i = 0; i < tasksModel.count; ++i) {
            const idx = tasksModel.makeModelIndex(i);
            const pinned = tasksModel.data(idx, TaskManager.AbstractTasksModel.IsLauncher)
                || tasksModel.data(idx, TaskManager.AbstractTasksModel.HasLauncher);
            if (!pinned) {
                result = i > 0 ? i : -1;
                break;
            }
        }
        dividerIndex = result;
    }

    function fetchJumpLists(): void {
        const wanted = [];
        for (let i = 0; i < tasksModel.count; ++i) {
            const url = String(tasksModel.data(tasksModel.makeModelIndex(i), TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon) ?? "");
            if (url !== "" && !(url in jumpLists) && wanted.indexOf(url) === -1) {
                wanted.push(url);
            }
        }
        if (wanted.length === 0) {
            return;
        }
        const placeholder = Object.assign({}, jumpLists);
        wanted.forEach(u => placeholder[u] = []);
        jumpLists = placeholder;
        executable.connectSource("python3 " + shellQuote(helperPath) + " list " + wanted.map(shellQuote).join(" "));
    }

    function runJumpAction(url: string, actionId: string): void {
        executable.connectSource("python3 " + shellQuote(helperPath) + " run " + shellQuote(url) + " " + shellQuote(actionId) + " # " + Date.now());
    }

    function playerFor(launcherUrl: var, pid: int): var {
        mprisRevision; // dependency
        return mpris.playerForLauncherUrl(launcherUrl, pid);
    }

    function registerTask(t: Item): void {
        liveTasks.push(t);
        updateSums();
    }

    function updateSums(): void {
        let a = 0;
        let d = 0;
        for (const t of liveTasks) {
            a += t.appear;
            d += t.divider;
        }
        appearSum = a;
        dividerSum = d;
    }

    function unregisterTask(t: Item): void {
        const i = liveTasks.indexOf(t);
        if (i !== -1) {
            liveTasks.splice(i, 1);
        }
        if (hoveredTask === t) {
            hoveredTask = null;
        }
        if (preview.task === t) {
            preview.task = null;
        }
        if (dragTask === t) {
            dragTask = null;
        }
        updateSums();
    }

    // Find another delegate representing the same app — used to make launcher→startup→window
    // swaps seamless instead of popping one icon out and another in.
    function twinOf(t: Item): Item {
        if (!t.appKey) {
            return null;
        }
        for (const other of liveTasks) {
            if (other !== t && other.appKey === t.appKey) {
                return other;
            }
        }
        return null;
    }

    function highlightWindows(winIds: var, on: bool): void {
        if (!Plasmoid.configuration.highlightWindows) {
            return;
        }
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin.HighlightWindow",
            path: "/org/kde/KWin/HighlightWindow",
            iface: "org.kde.KWin.HighlightWindow",
            member: "highlightWindows",
            arguments: [on ? winIds.map(w => String(w)) : []],
            signature: "(as)"
        });
    }

    function activateWindowView(winIds: var): void {
        if (!windowViewWatcher.registered) {
            return;
        }
        highlightWindows([], false);
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin.Effect.WindowView1",
            path: "/org/kde/KWin/Effect/WindowView1",
            iface: "org.kde.KWin.Effect.WindowView1",
            member: "activate",
            arguments: [winIds.map(w => String(w))],
            signature: "(as)"
        });
    }

    function childIndices(task: Item): var {
        const out = [];
        const n = tasksModel.rowCount(modelIndexOf(task));
        for (let i = 0; i < n; ++i) {
            out.push(tasksModel.makeModelIndex(task.index, i));
        }
        return out;
    }

    function cycleGroup(task: Item, step: int): void {
        const kids = childIndices(task);
        if (kids.length === 0) {
            tasksModel.requestActivate(modelIndexOf(task));
            return;
        }
        let active = -1;
        let best = 0;
        let bestTime = -1;
        for (let i = 0; i < kids.length; ++i) {
            if (tasksModel.data(kids[i], TaskManager.AbstractTasksModel.IsActive)) {
                active = i;
            }
            const t = tasksModel.data(kids[i], TaskManager.AbstractTasksModel.LastActivated);
            const tv = t && t.getTime ? t.getTime() : 0;
            if (tv > bestTime) {
                bestTime = tv;
                best = i;
            }
        }
        const target = active >= 0 ? (active + step + kids.length) % kids.length : best;
        tasksModel.requestActivate(kids[target]);
    }

    function activateTask(task: Item, modifiers: int): void {
        if (!task || task.removing) {
            return;
        }
        const idx = modelIndexOf(task);
        task.hideImmediately();
        if (task.isLauncher) {
            if (Plasmoid.configuration.bounceOnLaunch) {
                task.kick();
            }
            tasksModel.requestActivate(idx);
            return;
        }
        if (modifiers & Qt.ShiftModifier) {
            newInstance(task);
            return;
        }
        if (task.isStartup) {
            return;
        }
        if (task.isGroup) {
            if ((modifiers & Qt.ControlModifier) && windowViewWatcher.registered) {
                activateWindowView(task.winIds);
            } else {
                cycleGroup(task, 1);
            }
            return;
        }
        if (task.isActive && !task.isMinimized) {
            tasksModel.requestToggleMinimized(idx);
        } else {
            tasksModel.requestActivate(idx);
        }
    }

    function newInstance(task: Item): void {
        if (Plasmoid.configuration.bounceOnLaunch) {
            task.kick();
        }
        tasksModel.requestNewInstance(modelIndexOf(task));
    }

    function middleClick(task: Item): void {
        switch (Plasmoid.configuration.middleClickAction) {
        case 1:
            if (!task.isLauncher) {
                tasksModel.requestClose(modelIndexOf(task));
            }
            break;
        case 2:
            if (!task.isLauncher) {
                tasksModel.requestToggleMinimized(modelIndexOf(task));
            }
            break;
        default:
            newInstance(task);
        }
    }

    function taskAt(pos: real): Item {
        for (const t of liveTasks) {
            if (t.removing) {
                continue;
            }
            const start = vertical ? t.y : t.x;
            const len = vertical ? t.height : t.width;
            if (pos >= start && pos < start + len) {
                return t;
            }
        }
        return null;
    }

    // Index whose *final* slot contains pos — ignores in-flight move animations so reordering
    // never ping-pongs while neighbours are still sliding.
    function logicalIndexAt(pos: real): int {
        let start = 0;
        const n = list.count;
        for (let i = 0; i < n; ++i) {
            const it = list.itemAtIndex(i);
            if (!it) {
                continue;
            }
            const len = vertical ? it.height : it.width;
            if (pos < start + len) {
                return i;
            }
            start += len;
        }
        return n - 1;
    }

    function contentPos(p: point): real {
        return vertical ? p.y - list.y + list.contentY : p.x - list.x + list.contentX;
    }

    function togglePinned(task: Item): void {
        const url = task.launcherUrl;
        if (!url) {
            return;
        }
        if (task.pinned) {
            tasksModel.requestRemoveLauncher(url);
        } else {
            tasksModel.requestAddLauncher(url);
        }
    }

    function showContextMenu(task: Item): void {
        if (!task || task.removing) {
            return;
        }
        task.hideImmediately();
        if (contextMenuComponent.status !== Component.Ready) {
            console.warn("Nova Dock: context menu failed to load:", contextMenuComponent.errorString());
            return;
        }
        const menu = contextMenuComponent.createObject(dock, {
            dock: dock,
            task: task,
            modelIndex: modelIndexOf(task),
            tasksModel: tasksModel,
            virtualDesktopInfo: virtualDesktopInfo
        });
        if (menu) {
            menu.show();
        }
    }

    // Meta+1..9 — called by plasmashell for applets providing org.kde.plasma.multitasking.
    function activateTaskAtIndex(index: var): void {
        if (typeof index !== "number") {
            return;
        }
        const t = list.itemAtIndex(index);
        if (t) {
            activateTask(t, 0);
        }
    }

    readonly property Component contextMenuComponent: Qt.createComponent("ContextMenu.qml")

    // ------------------------------------------------------------------ preview (tooltip content)
    Preview {
        id: preview
        dock: dock
        tasksModel: tasksModel
        visible: false
    }

    // ------------------------------------------------------------------ visuals
    Rectangle {
        id: island
        visible: Plasmoid.configuration.showBackground && tasksModel.count > 0
        readonly property real crossLen: dock.thickness + dock.islandBefore + dock.islandAfter
        readonly property real crossPos: {
            switch (dock.edge) {
            case Qt.TopEdge: return -dock.islandAfter;
            case Qt.LeftEdge: return -dock.islandAfter;
            case Qt.RightEdge: return -dock.islandBefore;
            default: return -dock.islandBefore;
            }
        }
        x: dock.vertical ? crossPos : list.x - dock.islandPad
        y: dock.vertical ? list.y - dock.islandPad : crossPos
        width: dock.vertical ? crossLen : list.width + dock.islandPad * 2
        height: dock.vertical ? list.height + dock.islandPad * 2 : crossLen
        radius: Math.round(Math.min(width, height) * 0.26)
        color: Qt.alpha(dock.textColor, hover.hovered ? 0.075 : 0.05)
        border.width: 1
        border.color: Qt.alpha(dock.textColor, hover.hovered ? 0.13 : 0.08)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
        Behavior on border.color { ColorAnimation { duration: Kirigami.Units.longDuration } }

        // Soft light that follows the pointer across the glass.
        Item {
            anchors.fill: parent
            clip: true
            visible: Plasmoid.configuration.showSpotlight
            opacity: hover.hovered && !dock.reordering ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

            GE.RadialGradient {
                width: dock.slot * 3.2
                height: width
                x: (dock.vertical ? (island.width - width) / 2 : (hover.point.position.x - island.x) - width / 2)
                y: (dock.vertical ? (hover.point.position.y - island.y) - height / 2 : (island.height - height) / 2 + island.height * 0.35)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha(dock.accent, 0.22) }
                    GradientStop { position: 0.35; color: Qt.alpha(dock.accent, 0.08) }
                    GradientStop { position: 0.5; color: "transparent" }
                }
            }
        }
    }

    ListView {
        id: list
        anchors.centerIn: parent
        width: dock.vertical ? dock.width : contentWidth
        height: dock.vertical ? contentHeight : dock.height
        orientation: dock.vertical ? ListView.Vertical : ListView.Horizontal
        interactive: false
        spacing: 0
        cacheBuffer: 100000
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: false

        delegate: Task {
            dock: dock
            tasksModel: tasksModel
            preview: preview
        }

        move: Transition {
            NumberAnimation { properties: "x,y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }
        moveDisplaced: Transition {
            NumberAnimation { properties: "x,y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }
    }

    // ------------------------------------------------------------------ input
    HoverHandler {
        id: hover
    }

    WheelHandler {
        property real accumulated: 0
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            accumulated += (event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x);
            const steps = Math.trunc(accumulated / 120);
            if (steps === 0) {
                return;
            }
            accumulated -= steps * 120;
            const t = dock.taskAt(dock.contentPos(Qt.point(event.x, event.y)));
            if (!t || t.isLauncher || t.isStartup) {
                return;
            }
            if (t.isGroup) {
                dock.cycleGroup(t, steps > 0 ? -1 : 1);
            } else if (steps > 0) {
                tasksModel.requestActivate(dock.modelIndexOf(t));
            } else if (!t.isMinimized) {
                tasksModel.requestToggleMinimized(dock.modelIndexOf(t));
            }
        }
    }

    DragHandler {
        id: reorder
        target: null
        acceptedButtons: Qt.LeftButton
        xAxis.enabled: !dock.vertical
        yAxis.enabled: dock.vertical
        cursorShape: active ? Qt.ClosedHandCursor : undefined

        onActiveChanged: {
            if (active) {
                const t = dock.taskAt(dock.contentPos(centroid.pressPosition));
                if (t && !t.removing) {
                    t.hideImmediately();
                    dock.dragPos = dock.contentPos(centroid.position);
                    dock.dragTask = t;
                }
            } else if (dock.dragTask) {
                const t = dock.dragTask;
                if (dock.dragOutside && t.isLauncher) {
                    tasksModel.requestRemoveLauncher(t.launcherUrl);
                }
                dock.dragTask = null;
                dock.dragOutside = false;
                tasksModel.syncLaunchers();
            }
        }
        onCentroidChanged: {
            if (!active || !dock.dragTask) {
                return;
            }
            const p = centroid.position;
            const outward = dock.edge === Qt.BottomEdge ? -p.y
                          : dock.edge === Qt.TopEdge ? p.y - dock.height
                          : dock.edge === Qt.LeftEdge ? p.x - dock.width
                          : -p.x;
            dock.dragOutside = outward > dock.thickness * 0.6;
            dock.dragPos = dock.contentPos(p);
            const target = dock.logicalIndexAt(dock.dragPos);
            const from = dock.dragTask.index;
            if (target >= 0 && from >= 0 && target !== from) {
                tasksModel.move(from, target);
            }
        }
    }

    DropArea {
        id: dropArea
        anchors.fill: parent
        property Item hoverTarget: null

        onEntered: drag => {
            drag.accept(Qt.CopyAction);
        }
        onPositionChanged: drag => {
            const t = dock.taskAt(dock.contentPos(Qt.point(drag.x, drag.y)));
            if (t !== hoverTarget) {
                hoverTarget = t;
                dropActivateTimer.restart();
            }
        }
        onExited: {
            hoverTarget = null;
            dropActivateTimer.stop();
        }
        onDropped: drop => {
            dropActivateTimer.stop();
            const urls = drop.urls ?? [];
            const target = hoverTarget;
            hoverTarget = null;
            if (urls.length === 0) {
                return;
            }
            const apps = urls.filter(u => String(u).endsWith(".desktop") || String(u).startsWith("applications:"));
            if (apps.length === urls.length) {
                apps.forEach(u => tasksModel.requestAddLauncher(u));
                tasksModel.syncLaunchers();
                drop.accept(Qt.CopyAction);
                return;
            }
            if (target && !target.removing) {
                tasksModel.requestOpenUrls(dock.modelIndexOf(target), urls);
                target.kick();
                drop.accept(Qt.CopyAction);
            }
        }

        Timer {
            id: dropActivateTimer
            interval: 650
            onTriggered: {
                const t = dropArea.hoverTarget;
                if (t && !t.isLauncher && !t.isStartup && !t.removing) {
                    if (t.isGroup) {
                        dock.cycleGroup(t, 0);
                    } else {
                        tasksModel.requestActivate(dock.modelIndexOf(t));
                    }
                }
            }
        }
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        width: Kirigami.Units.iconSizes.small
        height: width
        visible: tasksModel.count === 0 && (Plasmoid.containment?.corona?.editMode ?? false)
        source: "preferences-system-windows"
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Show All Windows")
            icon.name: "window"
            visible: windowViewWatcher.registered
            onTriggered: DBus.SessionBus.asyncCall({
                service: "org.kde.kglobalaccel",
                path: "/component/kwin",
                iface: "org.kde.kglobalaccel.Component",
                member: "invokeShortcut",
                arguments: ["ExposeAll"],
                signature: "(s)"
            })
        }
    ]
}
