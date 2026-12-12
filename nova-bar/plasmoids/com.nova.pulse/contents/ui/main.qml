/*
    Nova Pulse — live system vitals.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.ksysguard.sensors as Sensors
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int interval: Plasmoid.configuration.updateInterval

    readonly property color cpuColor: "#38bdf8"
    readonly property color ramColor: "#a78bfa"
    readonly property color gpuColor: "#f472b6"
    readonly property color netColor: "#34d399"
    readonly property color upColor: "#fbbf24"
    function tempColor(t: real): color {
        if (t < 60) {
            return "#34d399";
        }
        if (t < 75) {
            return "#fbbf24";
        }
        if (t < 88) {
            return "#fb923c";
        }
        return "#f87171";
    }

    readonly property real cpu: cpuSensor.value ?? 0
    readonly property real ram: ramSensor.value ?? 0
    readonly property real gpu: gpuSensor.value ?? 0
    readonly property real temp: tempSensor.value ?? 0
    readonly property real down: downSensor.value ?? 0
    readonly property real up: upSensor.value ?? 0
    readonly property real memUsed: memUsedSensor.value ?? 0
    readonly property real memTotal: memTotalSensor.value ?? 0

    Sensors.Sensor { id: cpuSensor; sensorId: "cpu/all/usage"; updateRateLimit: root.interval }
    Sensors.Sensor { id: ramSensor; sensorId: "memory/physical/usedPercent"; updateRateLimit: root.interval }
    Sensors.Sensor { id: memUsedSensor; sensorId: "memory/physical/used"; updateRateLimit: root.interval }
    Sensors.Sensor { id: memTotalSensor; sensorId: "memory/physical/total" }
    Sensors.Sensor { id: tempSensor; sensorId: Plasmoid.configuration.showTemp || root.expanded ? "cpu/all/maximumTemperature" : ""; updateRateLimit: root.interval }
    Sensors.Sensor { id: downSensor; sensorId: "network/all/download"; updateRateLimit: root.interval }
    Sensors.Sensor { id: upSensor; sensorId: "network/all/upload"; updateRateLimit: root.interval }
    Sensors.Sensor { id: gpuSensor; sensorId: Plasmoid.configuration.showGpu ? "gpu/all/usage" : ""; updateRateLimit: root.interval }

    // ---------------------------------------------------------------- formatting
    function fmtBytes(b: real): string {
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let i = 0;
        let v = Math.max(0, b);
        while (v >= 1024 && i < units.length - 1) {
            v /= 1024;
            ++i;
        }
        return (v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)) + " " + units[i];
    }
    function fmtRate(b: real): string {
        return fmtBytes(b) + "/s";
    }
    function shortRate(b: real): string {
        const units = ["K", "M", "G"];
        let i = 0;
        let v = Math.max(0, b) / 1024;
        while (v >= 1000 && i < units.length - 1) {
            v /= 1024;
            ++i;
        }
        return (v >= 10 ? Math.round(v) : (v < 0.1 ? 0 : v.toFixed(1))) + units[i];
    }
    // Log-scaled 0..1 for network graphs so idle trickles and bursts are both visible.
    function netLevel(b: real): real {
        return Math.min(1, Math.log10(1 + Math.max(0, b) / 1024) / 5);
    }
    function fmtDuration(s: real): string {
        const d = Math.floor(s / 86400);
        const h = Math.floor((s % 86400) / 3600);
        const m = Math.floor((s % 3600) / 60);
        if (d > 0) {
            return i18n("%1d %2h", d, h);
        }
        if (h > 0) {
            return i18n("%1h %2m", h, m);
        }
        return i18n("%1m", m);
    }

    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: source => disconnectSource(source)
    }
    function run(cmd: string): void {
        runner.connectSource(cmd);
    }

    toolTipMainText: i18n("System")
    toolTipSubText: [
        i18n("CPU %1%", Math.round(cpu)) + (temp > 0 ? " · " + Math.round(temp) + "°C" : ""),
        i18n("Memory %1 of %2", fmtBytes(memUsed), fmtBytes(memTotal)),
        i18n("Network ↓ %1  ↑ %2", fmtRate(down), fmtRate(up)),
        i18n("Click for details · Middle-click opens System Monitor")
    ].join("\n")

    preferredRepresentation: compactRepresentation

    compactRepresentation: Item {
        id: compact

        readonly property real thickness: root.vertical ? width : height
        readonly property real pad: Math.round(thickness * 0.08)
        readonly property string lastCell: Plasmoid.configuration.showNet ? "net"
                                         : Plasmoid.configuration.showTemp ? "temp"
                                         : Plasmoid.configuration.showGpu ? "gpu"
                                         : Plasmoid.configuration.showRam ? "ram" : "cpu"

        Layout.preferredWidth: root.vertical ? -1 : cells.implicitWidth + pad * 2
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: root.vertical ? cells.implicitHeight + pad * 2 : -1
        Layout.minimumHeight: Layout.preferredHeight
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical

        Chip {
            hovered: hover.hovered
            active: root.expanded
        }

        Grid {
            id: cells
            x: root.vertical ? (compact.width - width) / 2 : compact.pad
            y: root.vertical ? compact.pad : (compact.height - height) / 2
            flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
            rows: root.vertical ? -1 : 1
            columns: root.vertical ? 1 : -1
            spacing: 0

            Cell {
                visible: Plasmoid.configuration.showCpu
                thickness: compact.thickness
                separator: compact.lastCell !== "cpu"
                label: i18nc("short for processor", "CPU")
                valueText: Math.round(root.cpu) + "%"
                value: root.cpu
                maximum: 100
                color: root.cpuColor
                interval: root.interval
            }
            Cell {
                visible: Plasmoid.configuration.showRam
                thickness: compact.thickness
                separator: compact.lastCell !== "ram"
                label: i18nc("short for memory", "RAM")
                valueText: Math.round(root.ram) + "%"
                value: root.ram
                maximum: 100
                color: root.ramColor
                interval: root.interval
            }
            Cell {
                visible: Plasmoid.configuration.showGpu
                thickness: compact.thickness
                separator: compact.lastCell !== "gpu"
                label: i18nc("short for graphics card", "GPU")
                valueText: Math.round(root.gpu) + "%"
                value: root.gpu
                maximum: 100
                color: root.gpuColor
                interval: root.interval
            }
            Cell {
                visible: Plasmoid.configuration.showTemp
                thickness: compact.thickness
                separator: compact.lastCell !== "temp"
                label: i18nc("short for temperature", "TEMP")
                valueText: root.temp > 0 ? Math.round(root.temp) + "°" : "–"
                value: root.temp
                maximum: 100
                color: root.tempColor(root.temp)
                interval: root.interval
            }
            Cell {
                visible: Plasmoid.configuration.showNet
                thickness: compact.thickness
                separator: compact.lastCell !== "net"
                wide: true
                label: "↑ " + root.shortRate(root.up)
                labelColor: root.upColor
                valueText: "↓ " + root.shortRate(root.down)
                value: root.netLevel(root.down)
                maximum: 1
                color: root.netColor
                interval: root.interval
            }
        }

        HoverHandler {
            id: hover
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: root.expanded = !root.expanded
        }
        TapHandler {
            acceptedButtons: Qt.MiddleButton
            onTapped: root.run("plasma-systemmonitor")
        }
    }

    fullRepresentation: Dashboard {
        pulse: root
    }
}
