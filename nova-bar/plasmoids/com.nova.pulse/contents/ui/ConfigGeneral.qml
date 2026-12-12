import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showCpu: showCpu.checked
    property alias cfg_showRam: showRam.checked
    property alias cfg_showGpu: showGpu.checked
    property alias cfg_showTemp: showTemp.checked
    property alias cfg_showNet: showNet.checked
    property alias cfg_showSparklines: showSparklines.checked
    property alias cfg_updateInterval: updateInterval.value

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showCpu; Kirigami.FormData.label: i18n("Show in panel:"); text: i18n("CPU usage") }
        QQC2.CheckBox { id: showRam; text: i18n("Memory usage") }
        QQC2.CheckBox { id: showTemp; text: i18n("CPU temperature") }
        QQC2.CheckBox { id: showNet; text: i18n("Network speed") }
        QQC2.CheckBox {
            id: showGpu
            text: i18n("GPU usage")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.text: i18n("Polling a discrete GPU can keep it awake and cost battery life.")
        }
        Item { Kirigami.FormData.isSection: true }
        QQC2.CheckBox { id: showSparklines; Kirigami.FormData.label: i18n("Look:"); text: i18n("Live sparkline graphs") }
        QQC2.SpinBox {
            id: updateInterval
            Kirigami.FormData.label: i18n("Update every (ms):")
            from: 500
            to: 5000
            stepSize: 250
        }
    }
}
