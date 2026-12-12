/*
    Nova Pulse — dashboard popup.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.plasma5support as P5Support
import org.kde.ksysguard.sensors as Sensors
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: dash

    required property Item pulse
    readonly property bool live: pulse.expanded
    readonly property int interval: pulse.interval

    Layout.minimumWidth: Kirigami.Units.gridUnit * 30
    Layout.preferredWidth: Kirigami.Units.gridUnit * 30
    Layout.minimumHeight: Math.min(content.implicitHeight + Kirigami.Units.largeSpacing * 2, Kirigami.Units.gridUnit * 44)
    Layout.preferredHeight: Layout.minimumHeight
    collapseMarginsHint: true

    // ---------------------------------------------------------------- sensors (only while open)
    function sid(id: string): string {
        return live ? id : "";
    }
    Sensors.Sensor { id: hostname; sensorId: "os/system/hostname" }
    Sensors.Sensor { id: prettyName; sensorId: "os/system/prettyName" }
    Sensors.Sensor { id: kernel; sensorId: "os/kernel/prettyName" }
    Sensors.Sensor { id: logo; sensorId: "os/system/logo" }
    Sensors.Sensor { id: uptime; sensorId: dash.sid("os/system/uptime"); updateRateLimit: 30000 }
    Sensors.Sensor { id: freq; sensorId: dash.sid("cpu/all/averageFrequency"); updateRateLimit: dash.interval }
    Sensors.Sensor { id: coreCount; sensorId: "cpu/all/coreCount" }
    Sensors.Sensor { id: swapUsed; sensorId: dash.sid("memory/swap/used"); updateRateLimit: dash.interval }
    Sensors.Sensor { id: swapTotal; sensorId: "memory/swap/total" }
    Sensors.Sensor { id: cacheMem; sensorId: dash.sid("memory/physical/cache"); updateRateLimit: dash.interval }
    Sensors.Sensor { id: diskPct; sensorId: dash.sid("disk/all/usedPercent"); updateRateLimit: 5000 }
    Sensors.Sensor { id: diskUsed; sensorId: dash.sid("disk/all/used"); updateRateLimit: 5000 }
    Sensors.Sensor { id: diskTotal; sensorId: "disk/all/total" }
    Sensors.Sensor { id: diskRead; sensorId: dash.sid("disk/all/read"); updateRateLimit: dash.interval }
    Sensors.Sensor { id: diskWrite; sensorId: dash.sid("disk/all/write"); updateRateLimit: dash.interval }
    Sensors.Sensor { id: totalDown; sensorId: dash.sid("network/all/totalDownload"); updateRateLimit: 5000 }
    Sensors.Sensor { id: totalUp; sensorId: dash.sid("network/all/totalUpload"); updateRateLimit: 5000 }
    Sensors.Sensor { id: batPct; sensorId: dash.batteryId !== "" ? "power/" + dash.batteryId + "/chargePercentage" : "" }
    Sensors.Sensor { id: batRate; sensorId: dash.batteryId !== "" && dash.live ? "power/" + dash.batteryId + "/chargeRate" : ""; updateRateLimit: 5000 }
    Sensors.Sensor { id: batHealth; sensorId: dash.batteryId !== "" ? "power/" + dash.batteryId + "/health" : "" }

    P5Support.DataSource {
        id: power
        engine: "powermanagement"
        connectedSources: ["Battery0", "AC Adapter"]
    }
    readonly property string batteryState: power.data["Battery0"]?.["State"] ?? ""
    readonly property bool acPlugged: power.data["AC Adapter"]?.["Plugged in"] ?? false

    // Discover hardware sensors (temps, fans, battery) once from ksystemstats.
    property var tempIds: []
    property var fanIds: []
    property string batteryId: ""
    Component.onCompleted: {
        DBus.SessionBus.asyncCall({
            service: "org.kde.ksystemstats1",
            path: "/org/kde/ksystemstats1",
            iface: "org.kde.ksystemstats1",
            member: "allSensors",
            arguments: [],
            signature: "()"
        }, reply => {
            const ids = Object.keys(reply.value ?? {});
            const temps = [];
            const seen = {};
            for (const id of ids.sort()) {
                const m = id.match(/^lmsensors\/([^/]+)\/temp\d+$/);
                if (m && !seen[m[1]] && !/coretemp|k10temp|zenpower/.test(m[1])) {
                    seen[m[1]] = true;
                    temps.push(id);
                }
            }
            dash.tempIds = temps;
            dash.fanIds = ids.filter(id => /^lmsensors\/[^/]+\/fan\d+$/.test(id)).sort();
            const bat = ids.map(id => id.match(/^power\/([^/]+)\/chargePercentage$/)).find(m => m);
            dash.batteryId = bat ? bat[1] : "";
        }, () => {});
    }

    function friendlyDevice(id: string): string {
        const dev = id.split("/")[1] ?? id;
        if (/nvme/.test(dev)) return i18n("SSD");
        if (/acpitz/.test(dev)) return i18n("Board");
        if (/mt79|iwlwifi|ath|rtw|wifi|phy/.test(dev)) return i18n("Wi-Fi");
        if (/r8169|eth|igb|e1000/.test(dev)) return i18n("Ethernet");
        if (/amdgpu|nouveau|radeon/.test(dev)) return i18n("GPU");
        if (/BAT/.test(dev)) return i18n("Battery");
        if (/pch/.test(dev)) return i18n("Chipset");
        return dev.split("-")[0];
    }

    // ---------------------------------------------------------------- layout
    PC3.ScrollView {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        contentWidth: availableWidth
        PC3.ScrollBar.horizontal.policy: PC3.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            width: parent.width
            spacing: Kirigami.Units.largeSpacing

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.large
                    Layout.preferredHeight: Kirigami.Units.iconSizes.large
                    source: logo.value || "computer"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PC3.Label {
                        Layout.fillWidth: true
                        text: hostname.value || i18n("This computer")
                        font.pixelSize: Kirigami.Units.gridUnit * 1.1
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        text: [prettyName.value, kernel.value].filter(s => !!s).join(" · ")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        elide: Text.ElideRight
                    }
                }
                Rectangle {
                    visible: (uptime.value ?? 0) > 0
                    Layout.preferredHeight: upLabel.implicitHeight + Kirigami.Units.smallSpacing * 2
                    Layout.preferredWidth: upLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.4)
                    PC3.Label {
                        id: upLabel
                        anchors.centerIn: parent
                        text: i18n("Up %1", dash.pulse.fmtDuration(uptime.value ?? 0))
                        font: Kirigami.Theme.smallFont
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.largeSpacing
                uniformCellWidths: true

                // CPU
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    title: i18n("Processor")
                    iconName: "cpu"
                    accent: dash.pulse.cpuColor
                    valueText: Math.round(dash.pulse.cpu) + "%"
                    Spark {
                        Layout.fillWidth: true
                        value: dash.pulse.cpu
                        color: dash.pulse.cpuColor
                        interval: dash.interval
                    }
                    // per-core bars
                    Row {
                        id: cores
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 1.2
                        readonly property int n: Math.max(1, coreCount.value ?? 1)
                        spacing: 2
                        Repeater {
                            model: dash.live ? cores.n : 0
                            Item {
                                id: core
                                required property int index
                                width: (cores.width - (cores.n - 1) * cores.spacing) / cores.n
                                height: cores.height
                                Sensors.Sensor {
                                    id: coreSensor
                                    sensorId: "cpu/cpu" + core.index + "/usage"
                                    updateRateLimit: dash.interval
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 2
                                    color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
                                }
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    radius: 2
                                    height: Math.max(2, parent.height * Math.min(1, (coreSensor.value ?? 0) / 100))
                                    color: Qt.alpha(dash.pulse.cpuColor, 0.45 + 0.55 * Math.min(1, (coreSensor.value ?? 0) / 100))
                                    Behavior on height { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PC3.Label {
                            text: (freq.value ?? 0) > 0 ? ((freq.value / 1000).toFixed(2) + " GHz") : ""
                            font: Kirigami.Theme.smallFont
                            opacity: 0.75
                        }
                        Item { Layout.fillWidth: true }
                        PC3.Label {
                            text: dash.pulse.temp > 0 ? Math.round(dash.pulse.temp) + " °C" : ""
                            color: dash.pulse.tempColor(dash.pulse.temp)
                            font: Kirigami.Theme.smallFont
                        }
                        PC3.Label {
                            text: i18np("%1 thread", "%1 threads", cores.n)
                            font: Kirigami.Theme.smallFont
                            opacity: 0.6
                        }
                    }
                }

                // Memory
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    title: i18n("Memory")
                    iconName: "memory"
                    accent: dash.pulse.ramColor
                    valueText: Math.round(dash.pulse.ram) + "%"
                    Spark {
                        Layout.fillWidth: true
                        value: dash.pulse.ram
                        color: dash.pulse.ramColor
                        interval: dash.interval
                    }
                    PC3.Label {
                        text: i18n("%1 of %2 in use", dash.pulse.fmtBytes(dash.pulse.memUsed), dash.pulse.fmtBytes(dash.pulse.memTotal))
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                    }
                    PC3.Label {
                        visible: (cacheMem.value ?? 0) > 0
                        text: i18n("%1 cached", dash.pulse.fmtBytes(cacheMem.value ?? 0))
                        font: Kirigami.Theme.smallFont
                        opacity: 0.55
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: (swapTotal.value ?? 0) > 0
                        PC3.Label {
                            text: i18n("Swap")
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                        }
                        Bar {
                            Layout.fillWidth: true
                            value: (swapUsed.value ?? 0) / Math.max(1, swapTotal.value ?? 1)
                            barColor: dash.pulse.ramColor
                        }
                        PC3.Label {
                            text: dash.pulse.fmtBytes(swapUsed.value ?? 0)
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                        }
                    }
                }

                // Network
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    title: i18n("Network")
                    iconName: "network-wired"
                    accent: dash.pulse.netColor
                    valueText: "↓ " + dash.pulse.shortRate(dash.pulse.down)
                    Spark {
                        Layout.fillWidth: true
                        value: dash.pulse.netLevel(dash.pulse.down)
                        value2: dash.pulse.netLevel(dash.pulse.up)
                        maximum: 1
                        color: dash.pulse.netColor
                        color2: dash.pulse.upColor
                        interval: dash.interval
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PC3.Label {
                            text: "↓ " + dash.pulse.fmtRate(dash.pulse.down)
                            color: dash.pulse.netColor
                            font: Kirigami.Theme.smallFont
                        }
                        Item { Layout.fillWidth: true }
                        PC3.Label {
                            text: "↑ " + dash.pulse.fmtRate(dash.pulse.up)
                            color: dash.pulse.upColor
                            font: Kirigami.Theme.smallFont
                        }
                    }
                    PC3.Label {
                        text: i18n("Since boot: ↓ %1  ↑ %2", dash.pulse.fmtBytes(totalDown.value ?? 0), dash.pulse.fmtBytes(totalUp.value ?? 0))
                        font: Kirigami.Theme.smallFont
                        opacity: 0.55
                    }
                }

                // Storage
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    title: i18n("Storage")
                    iconName: "drive-harddisk"
                    accent: "#60a5fa"
                    valueText: Math.round(diskPct.value ?? 0) + "%"
                    Bar {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        value: (diskPct.value ?? 0) / 100
                        barColor: "#60a5fa"
                    }
                    PC3.Label {
                        text: i18n("%1 used of %2", dash.pulse.fmtBytes(diskUsed.value ?? 0), dash.pulse.fmtBytes(diskTotal.value ?? 0))
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                    }
                    Spark {
                        Layout.fillWidth: true
                        implicitHeight: Kirigami.Units.gridUnit * 2
                        value: dash.pulse.netLevel(diskRead.value ?? 0)
                        value2: dash.pulse.netLevel(diskWrite.value ?? 0)
                        maximum: 1
                        color: "#60a5fa"
                        color2: "#f472b6"
                        interval: dash.interval
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PC3.Label {
                            text: i18n("Read %1", dash.pulse.fmtRate(diskRead.value ?? 0))
                            color: "#60a5fa"
                            font: Kirigami.Theme.smallFont
                        }
                        Item { Layout.fillWidth: true }
                        PC3.Label {
                            text: i18n("Write %1", dash.pulse.fmtRate(diskWrite.value ?? 0))
                            color: "#f472b6"
                            font: Kirigami.Theme.smallFont
                        }
                    }
                }

                // Thermals
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: dash.tempIds.length > 0 || dash.fanIds.length > 0 || dash.pulse.temp > 0
                    title: i18n("Thermals")
                    iconName: "temperature-normal"
                    accent: dash.pulse.tempColor(dash.pulse.temp)
                    valueText: dash.pulse.temp > 0 ? Math.round(dash.pulse.temp) + "°" : ""
                    Flow {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        Repeater {
                            model: dash.live ? dash.tempIds : []
                            Chiplet {
                                id: tChip
                                required property string modelData
                                Sensors.Sensor {
                                    id: tSensor
                                    sensorId: tChip.modelData
                                    updateRateLimit: 2000
                                }
                                label: dash.friendlyDevice(modelData)
                                valueText: (tSensor.value ?? 0) > 0 ? Math.round(tSensor.value) + "°" : "–"
                                tint: dash.pulse.tempColor(tSensor.value ?? 0)
                            }
                        }
                        Repeater {
                            model: dash.live ? dash.fanIds : []
                            Chiplet {
                                id: fChip
                                required property string modelData
                                required property int index
                                Sensors.Sensor {
                                    id: fSensor
                                    sensorId: fChip.modelData
                                    updateRateLimit: 2000
                                }
                                label: i18n("Fan %1", index + 1)
                                valueText: Math.round(fSensor.value ?? 0) + " rpm"
                                tint: "#94a3b8"
                            }
                        }
                    }
                }

                // Battery
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: dash.batteryId !== ""
                    title: i18n("Battery")
                    iconName: dash.acPlugged ? "battery-full-charging" : "battery-good"
                    accent: (batPct.value ?? 0) < 20 && !dash.acPlugged ? "#f87171" : "#34d399"
                    valueText: Math.round(batPct.value ?? 0) + "%"
                    Bar {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        value: (batPct.value ?? 0) / 100
                        barColor: (batPct.value ?? 0) < 20 && !dash.acPlugged ? "#f87171" : "#34d399"
                    }
                    PC3.Label {
                        text: {
                            const rate = Math.abs(batRate.value ?? 0);
                            const st = dash.batteryState;
                            const label = st === "Charging" ? i18n("Charging")
                                        : st === "Discharging" ? i18n("On battery")
                                        : st === "FullyCharged" ? i18n("Fully charged")
                                        : dash.acPlugged ? i18n("Plugged in") : i18n("On battery");
                            return rate > 0.05 ? label + " · " + rate.toFixed(1) + " W" : label;
                        }
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                    }
                    PC3.Label {
                        visible: (batHealth.value ?? 0) > 0
                        text: i18n("Health %1%", Math.round(batHealth.value ?? 0))
                        font: Kirigami.Theme.smallFont
                        opacity: 0.55
                    }
                }
            }

            TopProcesses {
                Layout.fillWidth: true
                live: dash.live
                pulse: dash.pulse
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                PC3.Button {
                    icon.name: "utilities-system-monitor"
                    text: i18n("Open System Monitor")
                    onClicked: {
                        dash.pulse.run("plasma-systemmonitor");
                        dash.pulse.expanded = false;
                    }
                }
            }
        }
    }
}
