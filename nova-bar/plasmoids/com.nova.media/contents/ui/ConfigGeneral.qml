import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_maxTextWidth: maxTextWidth.value
    property alias cfg_useArtColors: useArtColors.checked
    property alias cfg_hideWhenIdle: hideWhenIdle.checked

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: maxTextWidth
            Kirigami.FormData.label: i18n("Max title width (grid units):")
            from: 5
            to: 30
        }
        QQC2.CheckBox {
            id: useArtColors
            Kirigami.FormData.label: i18n("Look:")
            text: i18n("Tint with album-art colours")
        }
        QQC2.CheckBox {
            id: hideWhenIdle
            Kirigami.FormData.label: i18n("Behaviour:")
            text: i18n("Collapse when nothing is playing")
        }
    }
}
