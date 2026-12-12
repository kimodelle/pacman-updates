/*
    SPDX-FileCopyrightText: 2026 kimodelle
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A normal, resizable window opened from the panel icon. The package list is
// scrollable and shows a scrollbar only when it does not fit.
Window {
    id: win

    property var updates: []
    // Installed by pacman, so the upgrade button can install these.
    property int repoCount: 0
    // Watched AUR packages: shown, but built outside pacman.
    property int aurCount: 0
    // Whether the app that builds those AUR packages is installed here.
    property bool aurInstallerAvailable: false
    property bool checking: false
    property bool checkFailed: false
    property string errorText: ""
    property var lastChecked: null
    property string statusMessage: ""
    property bool installing: false
    property string consoleText: ""
    property bool confirmPending: false
    property bool notificationsMuted: false
    property int snoozeMinutes: 0

    signal installRequested()
    signal snoozeRequested(int minutes)
    signal installConfirmed()
    signal installInTerminal()
    signal installCancelled()
    signal aurInstallerRequested()

    title: i18n("Package Updates")
    color: Kirigami.Theme.backgroundColor
    width: 480
    height: 480
    minimumWidth: 320
    minimumHeight: 240

    readonly property int count: win.updates.length

    Rectangle {
        anchors.fill: parent
        color: Kirigami.Theme.backgroundColor
        z: -1
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: "system-software-update"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
            }

            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: win.count > 0
                        ? i18np("%1 update available", "%1 updates available", win.count)
                        : i18n("System is up to date")
                    font.bold: true
                    elide: Text.ElideRight
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: win.lastChecked
                        ? i18n("Last checked: %1", win.lastChecked.toLocaleTimeString(Qt.locale(), Locale.ShortFormat))
                        : i18n("Checking for updates…")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    elide: Text.ElideRight
                }
            }

            PlasmaComponents3.BusyIndicator {
                running: win.checking
                visible: running
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: Kirigami.Units.iconSizes.smallMedium
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Kirigami.Units.smallSpacing
            color: Kirigami.Theme.alternateBackgroundColor
            border.width: 1
            border.color: Kirigami.Theme.disabledTextColor
            clip: true

            PlasmaComponents3.ScrollView {
                anchors.fill: parent
                anchors.margins: 1

                ListView {
                    id: listView
                    model: win.updates
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: PlasmaComponents3.ItemDelegate {
                        width: listView.width

                        contentItem: RowLayout {
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                // The version columns stay on the right, so the
                                // AUR marker sits with the name it belongs to.
                                text: modelData.source === "aur"
                                    ? i18n("%1 (AUR)", modelData.name)
                                    : modelData.name
                                elide: Text.ElideMiddle
                            }

                            PlasmaComponents3.Label {
                                text: modelData.oldVersion
                                opacity: 0.6
                                font: Kirigami.Theme.smallFont
                            }

                            PlasmaComponents3.Label {
                                text: "→"
                                opacity: 0.6
                            }

                            PlasmaComponents3.Label {
                                text: modelData.newVersion
                                color: Kirigami.Theme.positiveTextColor
                                font: Kirigami.Theme.smallFont
                            }
                        }
                    }
                }
            }

            PlasmaComponents3.Label {
                anchors.centerIn: parent
                visible: win.count === 0 && !win.checking && !win.checkFailed
                text: i18n("No updates available")
                opacity: 0.7
            }
        }

        // The list can mix both: pacman's packages and watched AUR packages,
        // which the button below cannot upgrade. Those are built by "Brave from
        // the AUR", so a button opens that window when it is installed.
        ColumnLayout {
            Layout.fillWidth: true
            visible: win.aurCount > 0
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: i18n("AUR packages are built from source: \"Install updates\" upgrades only pacman's packages.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            // The button keeps the sentence above at full width, so a narrow
            // window wraps it in three lines instead of eight.
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Item { Layout.fillWidth: true }

                PlasmaComponents3.Button {
                    visible: win.aurInstallerAvailable
                    text: i18n("Update AUR packages")
                    icon.name: "system-software-install"
                    onClicked: win.aurInstallerRequested()

                    PlasmaComponents3.ToolTip {
                        text: i18n("Open Brave from the AUR, which builds and installs them")
                    }
                }
            }
        }

        // pacman's output for the in-window install mode: hidden until there is
        // something to show, and always scrolled to the newest line.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 8
            visible: win.consoleText !== ""
            radius: Kirigami.Units.smallSpacing
            color: Kirigami.Theme.alternateBackgroundColor
            border.width: 1
            border.color: Kirigami.Theme.disabledTextColor
            clip: true

            Flickable {
                id: consoleFlick
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: Math.max(width, consoleLog.implicitWidth)
                contentHeight: consoleLog.implicitHeight

                onContentHeightChanged: contentY = Math.max(0, contentHeight - height)

                TextEdit {
                    id: consoleLog
                    width: Math.max(consoleFlick.width, implicitWidth)
                    text: win.consoleText
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.NoWrap
                    readOnly: true
                    selectByMouse: true
                    font: Kirigami.Theme.fixedWidthFont
                    color: Kirigami.Theme.textColor
                }
            }
        }

        // The in-window run answers pacman's questions with the defaults, so it
        // starts only after this explicit warning.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: confirmLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
            visible: win.confirmPending
            radius: Kirigami.Units.smallSpacing
            color: Kirigami.Theme.alternateBackgroundColor
            border.width: 1
            border.color: Kirigami.Theme.neutralTextColor

            ColumnLayout {
                id: confirmLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: "dialog-warning"
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: Kirigami.Units.iconSizes.smallMedium
                        color: Kirigami.Theme.neutralTextColor
                    }

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: i18n("This upgrade runs without a terminal, so pacman cannot ask anything: questions about replacing packages, choosing providers or removing conflicting packages are answered with their defaults. If this upgrade needs one of those decisions, run it in a terminal instead.")
                        font: Kirigami.Theme.smallFont
                        wrapMode: Text.WordWrap
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Item { Layout.fillWidth: true }

                    PlasmaComponents3.Button {
                        text: i18n("Cancel")
                        onClicked: win.installCancelled()
                    }

                    PlasmaComponents3.Button {
                        text: i18n("Open in terminal")
                        icon.name: "utilities-terminal"
                        onClicked: win.installInTerminal()
                    }

                    PlasmaComponents3.Button {
                        text: i18n("Start upgrade")
                        icon.name: "system-software-update"
                        enabled: win.repoCount > 0
                        onClicked: win.installConfirmed()
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            // A layout skips a hidden item, so hiding this label when there is
            // no message pulled the buttons to the left edge. Empty text draws
            // nothing and still holds the free width, which keeps them right.
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: win.checkFailed ? win.errorText : win.statusMessage
                color: win.checkFailed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                opacity: win.checkFailed ? 1.0 : 0.7
                font: Kirigami.Theme.smallFont
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            PlasmaComponents3.Button {
                text: i18n("Install updates")
                icon.name: "system-software-update"
                enabled: win.repoCount > 0 && !win.installing && !win.confirmPending
                onClicked: win.installRequested()
            }

            PlasmaComponents3.ToolButton {
                id: pauseButton
                icon.name: win.notificationsMuted ? "notifications-disabled" : "notifications"
                text: i18n("Pause notifications")
                // Icon only: the footer already carries the install button, and
                // the tooltip says what this one does.
                display: PlasmaComponents3.AbstractButton.IconOnly
                onClicked: pauseMenu.open()

                PlasmaComponents3.ToolTip {
                    text: win.notificationsMuted
                        ? i18n("Notifications are paused — click to change")
                        : i18n("Pause notifications for a while")
                }

                PlasmaComponents3.Menu {
                    id: pauseMenu
                    // The button sits in the bottom row, so the menu opens up.
                    y: -height - Kirigami.Units.smallSpacing
                    x: parent.width - width

                    PlasmaComponents3.MenuItem {
                        text: i18n("On")
                        checkable: true
                        checked: win.snoozeMinutes === 0
                        onClicked: win.snoozeRequested(0)
                    }
                    PlasmaComponents3.MenuItem {
                        text: i18n("Off for 1 hour")
                        checkable: true
                        checked: win.snoozeMinutes === 60
                        onClicked: win.snoozeRequested(60)
                    }
                    PlasmaComponents3.MenuItem {
                        text: i18n("Off for 2 hours")
                        checkable: true
                        checked: win.snoozeMinutes === 120
                        onClicked: win.snoozeRequested(120)
                    }
                    PlasmaComponents3.MenuItem {
                        text: i18n("Off for 6 hours")
                        checkable: true
                        checked: win.snoozeMinutes === 360
                        onClicked: win.snoozeRequested(360)
                    }
                    PlasmaComponents3.MenuItem {
                        text: i18n("Off for 12 hours")
                        checkable: true
                        checked: win.snoozeMinutes === 720
                        onClicked: win.snoozeRequested(720)
                    }
                    PlasmaComponents3.MenuItem {
                        text: i18n("Off for 24 hours")
                        checkable: true
                        checked: win.snoozeMinutes === 1440
                        onClicked: win.snoozeRequested(1440)
                    }
                    PlasmaComponents3.MenuItem {
                        text: i18n("Off indefinitely")
                        checkable: true
                        checked: win.snoozeMinutes === -1
                        onClicked: win.snoozeRequested(-1)
                    }
                }
            }
        }
    }
}
