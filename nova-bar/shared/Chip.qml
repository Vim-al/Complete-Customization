/*
    Nova — shared glass "island" used behind every Nova widget so they all line up with the dock.
    It extends into the panel's internal margins (measured at runtime).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

Rectangle {
    id: chip

    property Item host: parent
    property bool hovered: false
    property bool pressed: false
    property bool active: false
    property color tint: "transparent"
    property real tintStrength: 0

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property real inset: 2
    property real bandA: 0 // top / left
    property real bandB: 0 // bottom / right

    function measure(): void {
        const c = Plasmoid.containmentItem;
        if (!c || !host) {
            return;
        }
        const p = host.mapToItem(c, 0, 0);
        const cap = (vertical ? host.width : host.height) * 0.3;
        if (vertical) {
            bandA = Math.max(0, Math.min(p.x, cap));
            bandB = Math.max(0, Math.min(c.width - (p.x + host.width), cap));
        } else {
            bandA = Math.max(0, Math.min(p.y, cap));
            bandB = Math.max(0, Math.min(c.height - (p.y + host.height), cap));
        }
    }

    readonly property real extA: Math.max(0, bandA - inset)
    readonly property real extB: Math.max(0, bandB - inset)

    x: vertical ? -extA : 0
    y: vertical ? 0 : -extA
    width: vertical ? host.width + extA + extB : host.width
    height: vertical ? host.height : host.height + extA + extB
    radius: Math.round(Math.min(width, height) * 0.26)

    color: Qt.alpha(Kirigami.Theme.textColor, pressed ? 0.12 : (hovered || active ? 0.085 : 0.05))
    border.width: 1
    border.color: active ? Qt.alpha(Kirigami.Theme.highlightColor, 0.55)
                         : Qt.alpha(Kirigami.Theme.textColor, hovered ? 0.15 : 0.08)
    Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.longDuration } }

    // Optional colour wash (e.g. album art colour), fading from the leading edge.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        opacity: chip.tintStrength
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.veryLongDuration } }
        gradient: Gradient {
            orientation: chip.vertical ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(chip.tint, 0.55) }
            GradientStop { position: 1.0; color: Qt.alpha(chip.tint, 0.0) }
        }
    }

    Timer {
        id: measureTimer
        interval: 300
        onTriggered: chip.measure()
    }
    Component.onCompleted: measureTimer.start()
    Connections {
        target: chip.host
        function onWidthChanged() { measureTimer.restart(); }
        function onHeightChanged() { measureTimer.restart(); }
    }
}
