import QtQuick
import org.kde.quickcharts as Charts
import org.kde.kirigami as Kirigami

// Larger history chart used in the dashboard.
Charts.LineChart {
    id: chart

    property real value: 0
    property real value2: NaN
    property real maximum: 100
    property color color: Kirigami.Theme.highlightColor
    property color color2: Kirigami.Theme.textColor
    property int interval: 1000
    property int history: 60

    implicitHeight: Kirigami.Units.gridUnit * 3
    direction: Charts.XYChart.ZeroAtEnd
    interpolate: true
    lineWidth: 1.6
    fillOpacity: 0.25
    yRange.from: 0
    yRange.to: maximum
    yRange.automatic: false
    colorSource: Charts.ArraySource { array: isNaN(chart.value2) ? [chart.color] : [chart.color, chart.color2] }
    valueSources: isNaN(value2) ? [h1] : [h1, h2]

    Charts.HistoryProxySource {
        id: h1
        source: Charts.SingleValueSource { value: chart.value }
        maximumHistory: chart.history
        interval: chart.interval
        fillMode: Charts.HistoryProxySource.DoNotFill
    }
    Charts.HistoryProxySource {
        id: h2
        source: Charts.SingleValueSource { value: isNaN(chart.value2) ? 0 : chart.value2 }
        maximumHistory: chart.history
        interval: chart.interval
        fillMode: Charts.HistoryProxySource.DoNotFill
    }

    Rectangle {
        anchors.fill: parent
        z: -1
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, 0.03)
    }
}
