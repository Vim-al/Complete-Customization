/*
    Nova — text whose characters roll vertically (odometer-style) whenever they change.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kirigami as Kirigami

Row {
    id: roller

    property string text
    property font font
    property color color: Kirigami.Theme.textColor
    property int duration: 460

    Repeater {
        model: roller.text.length
        delegate: Item {
            id: cell
            required property int index
            readonly property string ch: roller.text.charAt(index)
            property string shown: ch
            property string previous: ""
            property real t: 1

            width: current.implicitWidth
            height: current.implicitHeight
            clip: true
            Behavior on width { NumberAnimation { duration: roller.duration; easing.type: Easing.OutCubic } }

            onChChanged: {
                if (ch === shown) {
                    return;
                }
                previous = shown;
                shown = ch;
                anim.restart();
            }

            NumberAnimation {
                id: anim
                target: cell
                property: "t"
                from: 0
                to: 1
                duration: roller.duration
                easing.type: Easing.OutCubic
            }

            Text {
                id: old
                text: cell.previous
                font: roller.font
                color: roller.color
                renderType: Text.QtRendering
                y: -cell.t * cell.height * 0.85
                opacity: 1 - cell.t
                visible: cell.t < 1
            }
            Text {
                id: current
                text: cell.shown
                font: roller.font
                color: roller.color
                renderType: Text.QtRendering
                y: (1 - cell.t) * cell.height * 0.85
                opacity: cell.t
            }
        }
    }
}
