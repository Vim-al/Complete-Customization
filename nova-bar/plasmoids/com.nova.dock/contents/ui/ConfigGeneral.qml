import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_magnification: magnification.value
    property alias cfg_iconScale: iconScale.value
    property alias cfg_showPreviews: showPreviews.checked
    property alias cfg_highlightWindows: highlightWindows.checked
    property alias cfg_showBackground: showBackground.checked
    property alias cfg_showSpotlight: showSpotlight.checked
    property alias cfg_showDivider: showDivider.checked
    property alias cfg_showMediaBadge: showMediaBadge.checked
    property alias cfg_bounceOnLaunch: bounceOnLaunch.checked
    property alias cfg_middleClickAction: middleClick.currentIndex
    property alias cfg_showOnlyCurrentDesktop: onlyDesktop.checked
    property alias cfg_showOnlyCurrentActivity: onlyActivity.checked
    property alias cfg_showOnlyCurrentScreen: onlyScreen.checked

    Kirigami.FormLayout {
        RowLayout {
            Kirigami.FormData.label: i18n("Magnification:")
            QQC2.Slider {
                id: magnification
                from: 0
                to: 100
                stepSize: 5
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
            }
            QQC2.Label {
                text: magnification.value === 0 ? i18n("Off") : i18n("%1%", magnification.value)
            }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Icon size:")
            QQC2.Slider {
                id: iconScale
                from: 40
                to: 90
                stepSize: 2
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
            }
            QQC2.Label {
                text: i18n("%1% of panel", iconScale.value)
            }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: showPreviews
            Kirigami.FormData.label: i18n("Hover:")
            text: i18n("Show live window previews")
        }
        QQC2.CheckBox {
            id: highlightWindows
            text: i18n("Highlight window when hovering its preview")
        }
        QQC2.CheckBox {
            id: showSpotlight
            text: i18n("Spotlight that follows the pointer")
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: showBackground
            Kirigami.FormData.label: i18n("Look:")
            text: i18n("Glass island behind icons")
        }
        QQC2.CheckBox {
            id: showDivider
            text: i18n("Divider between pinned and other apps")
        }
        QQC2.CheckBox {
            id: showMediaBadge
            text: i18n("Equaliser badge on apps playing media")
        }
        QQC2.CheckBox {
            id: bounceOnLaunch
            text: i18n("Bounce icons when launching")
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.ComboBox {
            id: middleClick
            Kirigami.FormData.label: i18n("Middle-click:")
            model: [i18n("Open new window"), i18n("Close window"), i18n("Minimize/restore")]
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: onlyDesktop
            Kirigami.FormData.label: i18n("Show only tasks:")
            text: i18n("From current desktop")
        }
        QQC2.CheckBox {
            id: onlyActivity
            text: i18n("From current activity")
        }
        QQC2.CheckBox {
            id: onlyScreen
            text: i18n("From current screen")
        }
    }
}
