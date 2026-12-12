/*
    Nova Pulse — one metric in the panel: label, value and a live sparkline.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.quickcharts as Charts
import org.kde.kirigami as Kirigami

Item {
    id: cell

    property real thickness: 48
    property bool wide: false
    property string label
    property string valueText
    property real value: 0
    property real maximum: 100
    property color color: Kirigami.Theme.highlightColor
    property color labelColor: color
    property int interval: 1000
    property bool separator: true

    readonly property real padX: Math.round(thickness * 0.16)

    width: visible ? Math.max(Math.round(thickness * (wide ? 1.45 : 1.12)), column.implicitWidth + padX * 2) : 0
    height: thickness

    Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }

    Charts.LineChart {
        id: chart
        visible: Plasmoid.configuration.showSparklines
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        anchors.bottomMargin: Math.round(cell.thickness * 0.02)
        height: Math.round(cell.thickness * 0.55)
        direction: Charts.XYChart.ZeroAtEnd
        interpolate: true
        lineWidth: 1.4
        fillOpacity: 0.28
        opacity: 0.9
        yRange.from: 0
        yRange.to: cell.maximum
        yRange.automatic: false
        colorSource: Charts.SingleValueSource { value: cell.color }
        valueSources: Charts.HistoryProxySource {
            source: Charts.SingleValueSource { value: cell.value }
            maximumHistory: 26
            interval: cell.interval
            fillMode: Charts.HistoryProxySource.DoNotFill
        }
    }

    Column {
        id: column
        x: cell.padX
        y: Math.round(cell.thickness * 0.1)
        spacing: -Math.round(cell.thickness * 0.03)

        Text {
            text: cell.label
            color: cell.labelColor
            font.pixelSize: Math.round(cell.thickness * 0.18)
            font.weight: Font.Bold
            font.letterSpacing: 0.5
            font.features: { "tnum": 1 }
        }
        Text {
            text: cell.valueText
            color: Kirigami.Theme.textColor
            font.pixelSize: Math.round(cell.thickness * 0.27)
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
    }

    // hairline separator to the next cell
    Rectangle {
        visible: cell.separator
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: parent.height * 0.5
        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
    }
}
