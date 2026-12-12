/*
    Nova Dock — task delegate.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects as GE
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

PlasmaCore.ToolTipArea {
    id: task

    required property var model
    required property int index
    required property Item dock
    required property var tasksModel
    required property Item preview

    // ------------------------------------------------------------------ model mirrors
    readonly property bool isLauncher: model.IsLauncher === true
    readonly property bool isStartup: model.IsStartup === true
    readonly property bool isWindow: model.IsWindow === true
    readonly property bool isGroup: model.IsGroupParent === true
    readonly property bool isActive: model.IsActive === true
    readonly property bool isMinimized: model.IsMinimized === true
    readonly property bool attention: model.IsDemandingAttention === true
    readonly property bool pinned: isLauncher || model.HasLauncher === true
    readonly property int windowCount: isGroup ? (model.ChildCount ?? 0) : (isWindow ? 1 : 0)
    readonly property var winIds: model.WinIdList ?? []
    readonly property var launcherUrl: model.LauncherUrlWithoutIcon
    readonly property string appName: model.AppName || model.display || ""
    readonly property string genericName: model.GenericName ?? ""
    readonly property string title: model.display ?? ""
    readonly property int pid: model.AppPid ?? 0
    readonly property var geometry: model.Geometry
    readonly property bool canNewInstance: model.CanLaunchNewInstance === true

    // Cached so the delegate keeps its look while animating out after its row is gone.
    property var cachedIcon: null
    readonly property var liveIcon: model.decoration
    onLiveIconChanged: if (liveIcon) cachedIcon = liveIcon
    property string appKey: ""
    readonly property string liveKey: {
        const u = String(model.LauncherUrlWithoutIcon ?? "");
        return u !== "" ? u : String(model.AppId ?? "");
    }
    onLiveKeyChanged: if (liveKey !== "") appKey = liveKey

    readonly property var player: Plasmoid.configuration.showMediaBadge && !isLauncher && launcherUrl
                                  ? dock.playerFor(launcherUrl, pid) : null
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing

    // ------------------------------------------------------------------ geometry
    readonly property real slotLen: dock.slot
    property real appear: 1
    property real pop: 1
    property bool removing: false
    property real divider: (dock.dividerIndex === index && index > 0) ? dock.dividerGap : 0
    Behavior on divider { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
    onAppearChanged: dock.updateSums()
    onDividerChanged: dock.updateSums()

    width: dock.vertical ? dock.thickness : slotLen * appear + divider
    height: dock.vertical ? slotLen * appear + divider : dock.thickness

    readonly property real slotStart: (dock.vertical ? y : x) + divider
    readonly property real slotCenter: slotStart + slotLen * appear / 2

    // ------------------------------------------------------------------ magnification
    readonly property real targetZoom: {
        if (!dock.zoomEnabled || removing || appear < 0.98) {
            return 1;
        }
        const p = dock.pointer;
        if (isNaN(p)) {
            return 1;
        }
        const d = Math.abs(p - slotCenter) / slotLen;
        if (d >= dock.zoomSpread) {
            return 1;
        }
        return 1 + (dock.zoomMax - 1) * (0.5 + 0.5 * Math.cos(Math.PI * d / dock.zoomSpread));
    }
    property real zoom: 1

    // Frame-rate independent critically-damped follow: silky at 60/144/240 Hz alike.
    FrameAnimation {
        running: Math.abs(task.zoom - task.targetZoom) > 0.0005
        onTriggered: {
            const k = 1 - Math.exp(-Math.min(frameTime, 0.05) * task.dock.zoomStiffness);
            let z = task.zoom + (task.targetZoom - task.zoom) * k;
            if (Math.abs(z - task.targetZoom) <= 0.0005) {
                z = task.targetZoom;
            }
            task.zoom = z;
        }
    }

    property real press: tap.pressed ? 0.82 : 1
    Behavior on press { SpringAnimation { spring: 7; damping: 0.28; epsilon: 0.002 } }

    // ------------------------------------------------------------------ bounce
    property real bounce: 0
    readonly property real bounceHeight: Math.round(dock.thickness * 0.34)
    readonly property bool wantsLoopBounce: isStartup || (attention && !isActive)
    onWantsLoopBounceChanged: if (wantsLoopBounce) kickAnim.stop()

    function kick(): void {
        if (!loopAnim.running) {
            kickAnim.restart();
        }
    }

    SequentialAnimation {
        id: kickAnim
        NumberAnimation { target: task; property: "bounce"; to: task.bounceHeight; duration: 190; easing.type: Easing.OutQuad }
        NumberAnimation { target: task; property: "bounce"; to: 0; duration: 560; easing.type: Easing.OutBounce }
    }
    SequentialAnimation {
        id: loopAnim
        running: task.wantsLoopBounce
        loops: Animation.Infinite
        NumberAnimation { target: task; property: "bounce"; to: task.bounceHeight; duration: 230; easing.type: Easing.OutQuad }
        NumberAnimation { target: task; property: "bounce"; to: 0; duration: 600; easing.type: Easing.OutBounce }
        PauseAnimation { duration: task.attention ? 1500 : 60 }
        onRunningChanged: if (!running) settleAnim.restart()
    }
    NumberAnimation { id: settleAnim; target: task; property: "bounce"; to: 0; duration: 220; easing.type: Easing.OutCubic }

    readonly property real lift: dock.zoomMax > 1.001 ? dock.liftMax * (zoom - 1) / (dock.zoomMax - 1) : 0
    readonly property real iconExtent: dock.baseIcon * zoom * press * pop
    readonly property real outward: Math.max(0, Math.min(lift + bounce, dock.maxOutward - iconExtent))
    readonly property real dragShift: dock.dragTask === task ? dock.dragPos - slotCenter : 0
    readonly property bool dragged: dock.dragTask === task

    // ------------------------------------------------------------------ appear / disappear
    Component.onCompleted: {
        cachedIcon = liveIcon;
        appKey = liveKey;
        dock.registerTask(task);
        geomTimer.restart();
        const twin = dock.twinOf(task);
        if (twin) {
            if (twin.removing) {
                twin.finishRemoval();
            }
            return;
        }
        if (!dock.populated) {
            pop = 0;
            introAnim.start();
        } else {
            appear = 0;
            pop = 0;
            appearAnim.start();
        }
    }
    Component.onDestruction: dock.unregisterTask(task)

    SequentialAnimation {
        id: introAnim
        PauseAnimation { duration: 120 + task.index * 55 }
        NumberAnimation { target: task; property: "pop"; to: 1; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
    }
    ParallelAnimation {
        id: appearAnim
        NumberAnimation { target: task; property: "appear"; to: 1; duration: 360; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 90 }
            NumberAnimation { target: task; property: "pop"; to: 1; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
        }
    }
    ParallelAnimation {
        id: removeAnim
        NumberAnimation { target: task; property: "pop"; to: 0; duration: 230; easing.type: Easing.InBack }
        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: task; property: "appear"; to: 0; duration: 320; easing.type: Easing.InOutCubic }
        }
        onFinished: task.ListView.delayRemove = false
    }

    ListView.onRemove: {
        if (dock.twinOf(task) !== null) {
            return; // seamless launcher → window swap
        }
        removing = true;
        ListView.delayRemove = true;
        hideImmediately();
        removeAnim.start();
    }

    function finishRemoval(): void {
        removeAnim.stop();
        appear = 0;
        pop = 0;
        ListView.delayRemove = false;
    }

    // Minimize/restore animations target this delegate.
    Timer {
        id: geomTimer
        interval: 400
        onTriggered: {
            if (task.isWindow && !task.removing && task.index >= 0) {
                task.tasksModel.requestPublishDelegateGeometry(task.tasksModel.makeModelIndex(task.index), Qt.rect(0, 0, 0, 0), task);
            }
        }
    }
    onXChanged: geomTimer.restart()
    onYChanged: geomTimer.restart()
    onIsWindowChanged: geomTimer.restart()

    // ------------------------------------------------------------------ tooltip / preview
    location: Plasmoid.location
    mainItem: Plasmoid.configuration.showPreviews ? preview : null
    mainText: Plasmoid.configuration.showPreviews ? "" : appName
    subText: Plasmoid.configuration.showPreviews ? "" : (isLauncher ? i18n("Click to open") : (title !== appName ? title : ""))
    interactive: Plasmoid.configuration.showPreviews
    active: !dock.reordering && !dock.menuOpen && !removing

    onContainsMouseChanged: {
        if (containsMouse) {
            dock.hoveredTask = task;
            if (Plasmoid.configuration.showPreviews) {
                preview.task = task;
            }
        } else if (dock.hoveredTask === task) {
            dock.hoveredTask = null;
        }
    }

    // ------------------------------------------------------------------ input
    TapHandler {
        id: tap
        acceptedButtons: Qt.LeftButton
        onTapped: task.dock.activateTask(task, point.modifiers)
        onLongPressed: menuTimer.start()
    }
    Timer {
        id: menuTimer
        interval: 0
        onTriggered: task.dock.showContextMenu(task)
    }
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: task.dock.middleClick(task)
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        gesturePolicy: TapHandler.WithinBounds
        onPressedChanged: if (pressed) menuTimer.start()
    }

    // ------------------------------------------------------------------ visuals
    readonly property color glowColor: attention && !isActive ? dock.attentionColor
                                     : isActive ? dock.accent : dock.textColor
    readonly property real slotCross: dock.thickness

    // Light pool rising from the panel edge behind the icon.
    Item {
        id: glowClip
        readonly property real crossStart: (dock.edge === Qt.BottomEdge || dock.edge === Qt.RightEdge) ? -dock.islandBefore : -dock.islandAfter
        readonly property real crossLen: dock.thickness + dock.islandBefore + dock.islandAfter
        x: dock.vertical ? crossStart : task.divider + task.dragShift
        y: dock.vertical ? task.divider + task.dragShift : crossStart
        width: dock.vertical ? crossLen : task.slotLen * task.appear
        height: dock.vertical ? task.slotLen * task.appear : crossLen
        clip: true
        z: 1
        opacity: task.removing ? 0 : (task.isActive ? 1 : (task.attention ? 0.85 : (task.containsMouse ? 0.55 : 0)))
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

        GE.RadialGradient {
            readonly property real along: task.slotLen * 1.3
            readonly property real across: dock.thickness * 1.05
            width: dock.vertical ? across : along
            height: dock.vertical ? along : across
            x: dock.edge === Qt.LeftEdge ? -width / 2
             : dock.edge === Qt.RightEdge ? glowClip.width - width / 2
             : (glowClip.width - width) / 2
            y: dock.edge === Qt.TopEdge ? -height / 2
             : dock.edge === Qt.BottomEdge ? glowClip.height - height / 2
             : (glowClip.height - height) / 2
            horizontalRadius: width / 2
            verticalRadius: height / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(task.glowColor, task.isActive || task.attention ? 0.42 : 0.16) }
                GradientStop { position: 0.45; color: Qt.alpha(task.glowColor, task.isActive || task.attention ? 0.12 : 0.05) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // The icon: rendered once at max size and scaled down (crisp at every zoom level, no
    // per-frame SVG re-rasterisation).
    Item {
        id: iconBox
        z: 2
        width: dock.renderSize
        height: dock.renderSize
        readonly property real s: task.iconExtent / dock.renderSize
        x: {
            switch (dock.edge) {
            case Qt.LeftEdge: return dock.edgeMargin + task.outward;
            case Qt.RightEdge: return task.width - dock.edgeMargin - width - task.outward;
            default: return task.divider + (task.slotLen * task.appear - width) / 2 + task.dragShift;
            }
        }
        y: {
            switch (dock.edge) {
            case Qt.TopEdge: return dock.edgeMargin + task.outward;
            case Qt.BottomEdge: return task.height - dock.edgeMargin - height - task.outward;
            default: return task.divider + (task.slotLen * task.appear - height) / 2 + task.dragShift;
            }
        }
        transform: Scale {
            origin.x: dock.edge === Qt.LeftEdge ? 0 : (dock.edge === Qt.RightEdge ? iconBox.width : iconBox.width / 2)
            origin.y: dock.edge === Qt.TopEdge ? 0 : (dock.edge === Qt.BottomEdge ? iconBox.height : iconBox.height / 2)
            xScale: iconBox.s
            yScale: iconBox.s
        }
        opacity: task.dragged && dock.dragOutside && task.isLauncher ? 0.35
               : (task.isMinimized && !task.removing ? 0.62 : 1)
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }

        layer.enabled: true
        layer.smooth: true
        layer.mipmap: true

        Kirigami.Icon {
            id: icon
            anchors.fill: parent
            source: task.cachedIcon
            roundToIconSize: false
            animated: false
            smooth: true
        }

        // "Now playing" badge — a tiny live equaliser.
        Rectangle {
            id: mediaBadge
            readonly property real size: Math.round(iconBox.width * 0.44)
            width: size
            height: size
            radius: size / 2
            x: iconBox.width - size * 0.82
            y: dock.edge === Qt.TopEdge ? iconBox.height - size * 0.95 : -size * 0.12
            color: Qt.darker(dock.accent, 1.15)
            border.width: Math.max(1, Math.round(size / 14))
            border.color: Qt.alpha("#000000", 0.35)
            opacity: task.playing ? 1 : 0
            scale: task.playing ? 1 : 0.4
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }

            Row {
                anchors.centerIn: parent
                spacing: Math.max(1, Math.round(mediaBadge.size * 0.07))
                Repeater {
                    model: [0.62, 1.0, 0.78]
                    Rectangle {
                        id: bar
                        required property var modelData
                        required property int index
                        readonly property real maxH: mediaBadge.size * 0.5
                        property real level: modelData
                        width: Math.max(1.5, Math.round(mediaBadge.size * 0.12))
                        height: Math.max(width, maxH * level)
                        radius: width / 2
                        y: (parent?.height ?? 0) - height
                        color: "white"
                        SequentialAnimation on level {
                            running: task.playing
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.25 + 0.1 * bar.index; duration: 260 + bar.index * 70; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0 - 0.12 * bar.index; duration: 300 + bar.index * 50; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
        }

        // Unpin hint while dragging a launcher off the dock.
        Rectangle {
            readonly property real size: Math.round(iconBox.width * 0.42)
            width: size
            height: size
            radius: size / 2
            anchors.right: parent.right
            anchors.top: parent.top
            color: "#e5484d"
            visible: task.dragged && dock.dragOutside && task.isLauncher
            Rectangle {
                anchors.centerIn: parent
                width: parent.size * 0.55
                height: Math.max(2, Math.round(parent.size * 0.14))
                radius: height / 2
                color: "white"
            }
        }
    }

    // Running indicator: dots for each window (max 3) that stretch into a glowing pill when focused.
    Item {
        id: indicator
        z: 3
        readonly property int n: Math.min(3, task.windowCount)
        readonly property real dot: dock.dot
        readonly property real gap: Math.max(2, Math.round(dot * 0.75))
        readonly property real pill: Math.round(task.slotLen * 0.42)
        readonly property real segLen: task.isActive && n > 0 ? Math.max(dot, (pill - (n - 1) * gap) / n) : dot
        readonly property real rowLen: n > 0 ? n * segLen + (n - 1) * gap : dot
        readonly property color tint: task.attention && !task.isActive ? dock.attentionColor
                                    : task.isActive ? dock.accent
                                    : Qt.alpha(dock.textColor, task.isMinimized ? 0.4 : 0.72)

        width: dock.vertical ? dot : rowLen
        height: dock.vertical ? rowLen : dot
        x: {
            switch (dock.edge) {
            case Qt.LeftEdge: return dock.indicatorOffset;
            case Qt.RightEdge: return task.width - dock.indicatorOffset - width;
            default: return task.divider + (task.slotLen * task.appear - width) / 2 + task.dragShift;
            }
        }
        y: {
            switch (dock.edge) {
            case Qt.TopEdge: return dock.indicatorOffset;
            case Qt.BottomEdge: return task.height - dock.indicatorOffset - height;
            default: return task.divider + (task.slotLen * task.appear - height) / 2 + task.dragShift;
            }
        }
        property real pulse: 1
        opacity: (n > 0 && !task.removing ? 1 : 0) * pulse
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }

        GE.RectangularGlow {
            anchors.fill: parent
            glowRadius: indicator.dot * 1.6
            spread: 0.25
            cornerRadius: indicator.dot / 2 + glowRadius
            color: Qt.alpha(indicator.tint, 0.55)
            opacity: task.isActive || task.attention ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
        }

        Repeater {
            model: 3
            Rectangle {
                id: seg
                required property int index
                readonly property bool shown: index < indicator.n
                readonly property real offset: index * (indicator.segLen + indicator.gap)
                x: dock.vertical ? 0 : offset
                y: dock.vertical ? offset : 0
                width: dock.vertical ? indicator.dot : (shown ? indicator.segLen : 0)
                height: dock.vertical ? (shown ? indicator.segLen : 0) : indicator.dot
                radius: indicator.dot / 2
                color: indicator.tint
                opacity: shown ? 1 : 0
                Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 240 } }
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }

        SequentialAnimation on pulse {
            running: task.attention && !task.isActive
            loops: Animation.Infinite
            NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) indicator.pulse = 1
        }
    }

    // Divider between pinned apps and other running apps.
    Rectangle {
        visible: task.divider > 0.5
        opacity: Math.min(1, task.divider / dock.dividerGap)
        readonly property real len: dock.thickness * 0.46
        width: dock.vertical ? len : 1
        height: dock.vertical ? 1 : len
        x: dock.vertical ? (task.width - len) / 2 : task.divider / 2
        y: dock.vertical ? task.divider / 2 : (task.height - len) / 2
        color: Qt.alpha(dock.textColor, 0.22)
    }
}
