import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_timeFormat: timeFormat.currentIndex
    property alias cfg_showSeconds: showSeconds.checked
    property alias cfg_showDate: showDate.checked
    property alias cfg_showWeekNumbers: showWeekNumbers.checked
    property alias cfg_showProgress: showProgress.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: timeFormat
            Kirigami.FormData.label: i18n("Time format:")
            model: [i18n("Follow locale"), i18n("12-hour"), i18n("24-hour")]
        }
        QQC2.CheckBox {
            id: showSeconds
            Kirigami.FormData.label: i18n("Panel:")
            text: i18n("Show seconds")
        }
        QQC2.CheckBox {
            id: showDate
            text: i18n("Show date")
        }
        QQC2.CheckBox {
            id: showWeekNumbers
            Kirigami.FormData.label: i18n("Popup:")
            text: i18n("Show week numbers in calendar")
        }
        QQC2.CheckBox {
            id: showProgress
            text: i18n("Show day / week / month / year progress")
        }
    }
}
