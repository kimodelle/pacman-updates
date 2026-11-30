/*
    SPDX-FileCopyrightText: 2026 kimodelle
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

KCM.SimpleKCM {
    id: page

    property alias cfg_pollInterval: pollInterval.value
    property alias cfg_aurPackages: aurPackagesField.text
    property alias cfg_useSystemTray: useSystemTray.checked
    property alias cfg_embeddedInstall: embeddedInstall.checked
    property int cfg_notifySnoozeMinutes: 0
    property int cfg_notifySnoozeSince: 0

    // Hardwired: no text may come closer than this to the right edge of the
    // page, whatever size the settings window has. Kirigami.FormLayout stretches
    // a Layout.fillWidth row to the page edge and ignores Layout margins, so the
    // width of every text row is capped instead. The paragraphs keep a wider
    // gutter on top of that, since they are the longest runs of text.
    readonly property int edgeMargin: 20
    readonly property int paragraphGutter: Math.max(edgeMargin, Kirigami.Units.gridUnit * 3)

    // Minutes per entry, in the order of the combo box; -1 = indefinitely.
    readonly property var snoozeDurations: [0, 60, 120, 360, 720, 1440, -1]

    // Ticks so the status text and the selection follow an expiring mute, even
    // while the page stays open.
    property int nowTick: 0

    readonly property int snoozeIndex: {
        page.nowTick;
        const minutes = page.cfg_notifySnoozeMinutes;
        if (minutes === 0) {
            return 0;
        }
        if (minutes === -1) {
            return page.snoozeDurations.length - 1;
        }
        if (Date.now() / 1000 >= page.cfg_notifySnoozeSince + minutes * 60) {
            return 0;
        }
        const index = page.snoozeDurations.indexOf(minutes);
        return index > 0 ? index : 0;
    }

    readonly property string snoozeStatus: {
        page.nowTick;
        const index = page.snoozeIndex;
        if (index === 0) {
            return i18n("Notifications are on: they are sent when the number of pending updates changes.");
        }
        if (index === page.snoozeDurations.length - 1) {
            return i18n("Notifications are off until you turn them back on.");
        }
        const end = new Date((page.cfg_notifySnoozeSince + page.snoozeDurations[index] * 60) * 1000);
        return i18n("Notifications are off until %1.",
                    end.toLocaleTimeString(Qt.locale(), Locale.ShortFormat));
    }

    function applySnooze(index) {
        const minutes = page.snoozeDurations[index];
        // Set the moment first: the mute only counts from then on, and this way
        // the duration never briefly refers to the old one.
        page.cfg_notifySnoozeSince = minutes === 0 ? 0 : Math.floor(Date.now() / 1000);
        page.cfg_notifySnoozeMinutes = minutes;
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: page.nowTick++
    }

    Kirigami.FormLayout {
        width: parent.width

        PlasmaComponents3.SpinBox {
            id: pollInterval
            objectName: "pollIntervalSpinBox"
            Kirigami.FormData.label: i18n("Check for updates every:")
            from: 1
            to: 120
            editable: true
            textFromValue: function (value) {
                return i18np("%1 minute", "%1 minutes", value);
            }
            valueFromText: function (text) {
                return parseInt(text) || 1;
            }
        }

        PlasmaComponents3.TextField {
            id: aurPackagesField
            objectName: "aurPackagesField"
            Kirigami.FormData.label: i18n("AUR packages to watch:")
            // Same modest fixed width as the combo boxes, capped so the text
            // inside keeps the page's 20 px edge margin in a narrow window.
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            Layout.maximumWidth: page.width - x - page.edgeMargin
            placeholderText: i18n("brave-bin")
        }

        PlasmaComponents3.Label {
            id: aurHelp
            Layout.fillWidth: true
            Layout.maximumWidth: page.width - x - page.paragraphGutter
            text: i18n("Space-separated package names. A full check asks the AUR for their current versions; an installed one with a newer version is listed with an AUR tag. Nothing is added to pacman.conf and no helper is installed. Names that are not installed are ignored; leave the list empty to watch only the packages of Brave from the AUR.\nThose are watched as well without being listed here: the update check reads the package list of Brave from the AUR (~/.config/brave-aur-installer/packages.json) without starting it, and the updates window offers a button that opens it for them.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        // A fixed, modest width keeps the box away from the edge at any window
        // size without capping it against x (which makes its own layout loop).
        PlasmaComponents3.ComboBox {
            id: notifySnooze
            objectName: "notifySnoozeComboBox"
            Kirigami.FormData.label: i18n("Notifications:")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            model: [
                i18n("On"),
                i18n("Off for 1 hour"),
                i18n("Off for 2 hours"),
                i18n("Off for 6 hours"),
                i18n("Off for 12 hours"),
                i18n("Off for 24 hours"),
                i18n("Off indefinitely")
            ]
            currentIndex: page.snoozeIndex
            onActivated: page.applySnooze(index)
        }

        PlasmaComponents3.Label {
            id: notifyStatus
            Layout.fillWidth: true
            Layout.maximumWidth: page.width - x - page.paragraphGutter
            text: page.snoozeStatus
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        PlasmaComponents3.CheckBox {
            id: useSystemTray
            Kirigami.FormData.label: i18n("Placement:")
            Layout.fillWidth: true
            // Without this the layout keeps the label's natural width, which
            // pushes the text past the margin in a narrow window.
            Layout.minimumWidth: 0
            // The form is inset from the page by the same margin, so the cap has
            // to account for both sides to leave 20 px of text-free space.
            Layout.maximumWidth: page.width - x - page.edgeMargin
            text: i18n("Use the notification area instead of the panel")
            // The stock box does not wrap its label, so a narrow window would
            // run the text into the edge; this one wraps instead.
            contentItem: PlasmaComponents3.Label {
                text: useSystemTray.text
                wrapMode: Text.WordWrap
                leftPadding: useSystemTray.indicator.width + useSystemTray.spacing
            }
        }

        PlasmaComponents3.Label {
            id: trayHelp
            Layout.fillWidth: true
            Layout.maximumWidth: page.width - x - page.paragraphGutter
            text: i18n("The panel icon is hidden and the widget lives in the system tray: under the tray arrow while the system is up to date, and visible in the tray while updates are waiting.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        PlasmaComponents3.CheckBox {
            id: embeddedInstall
            Kirigami.FormData.label: i18n("Installing:")
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: page.width - x - page.edgeMargin
            text: i18n("Run the upgrade inside the updates window")
            contentItem: PlasmaComponents3.Label {
                text: embeddedInstall.text
                wrapMode: Text.WordWrap
                leftPadding: embeddedInstall.indicator.width + embeddedInstall.spacing
            }
        }

        PlasmaComponents3.Label {
            id: installHelp
            Layout.fillWidth: true
            Layout.maximumWidth: page.width - x - page.paragraphGutter
            text: i18n("Off: \"Install updates\" opens your terminal and runs sudo pacman -Syu there. The password is asked in that terminal and pacman can ask its own questions (proceed, replace a package, choose a provider).\nOn: pacman runs in the updates window and its output appears in a box there. The password is asked by the desktop's authentication dialog. Without a terminal pacman cannot ask anything, so its questions are answered with their defaults.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }
    }
}
