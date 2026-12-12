import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_showOverviewButton: showOverviewButton.checked
    property alias cfg_wrapAround: wrapAround.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showOverviewButton; Kirigami.FormData.label: i18n("Show:"); text: i18n("Overview button") }
        QQC2.CheckBox { id: wrapAround; Kirigami.FormData.label: i18n("Scrolling:"); text: i18n("Wrap around from last to first desktop") }
    }
}
