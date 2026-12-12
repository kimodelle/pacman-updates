/*
    SPDX-FileCopyrightText: 2026 kimodelle
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root

    // Both copies of the widget can be alive at once and each has its own
    // applet configuration, so the interval travels through the same shared
    // preference file as the placement; this copy's config is only the fallback
    // for a file that does not carry an interval yet. Every check downloads
    // fresh sync databases, hence the five-minute default.
    property int sharedPollIntervalMinutes: 0
    readonly property int pollIntervalMinutes: Math.max(1,
        root.sharedPollIntervalMinutes > 0
            ? root.sharedPollIntervalMinutes
            : Number(Plasmoid.configuration.pollInterval) || 5)
    readonly property int pollInterval: pollIntervalMinutes * 60 * 1000
    readonly property color alertColor: "#da4453"

    // pacman packages and AUR packages are kept apart: "Install updates" runs
    // pacman and cannot touch an AUR package, so the two-second refresh updates
    // only the pacman list, and the AUR entries change only when the AUR answers:
    // on the tick's follow-up query or in a full check.
    property var repoUpdates: []
    property var aurUpdates: []
    property var pendingUpdates: []
    // AUR lines of the full check in flight; the follow-up AUR query keeps its
    // own accumulator below, because the two requests can overlap.
    property var pendingAur: []
    readonly property var updates: root.repoUpdates.concat(root.aurUpdates)
    readonly property int repoCount: root.repoUpdates.length
    readonly property int aurCount: root.aurUpdates.length
    property bool checking: false
    property bool refreshing: false
    property bool checkLocalOnly: false
    property string activeCheckCommand: ""
    property bool sawEnd: false
    property bool checkFailed: false
    property string checkError: ""
    property string checkBuffer: ""
    property var lastChecked: null
    property string installMessage: ""
    property bool installing: false
    // In-window mode never asks, so it starts only after this warning.
    property bool confirmInstall: false
    property string installOutput: ""
    readonly property int installOutputLimit: 20000

    // The install mode travels through the shared preference file as well, so
    // the choice is not lost when the widget moves to the tray; -1 means the
    // file has no value yet and this copy's configuration is the fallback.
    property int sharedEmbeddedInstall: -1
    readonly property bool embeddedInstall: root.sharedEmbeddedInstall < 0
        ? Plasmoid.configuration.embeddedInstall
        : root.sharedEmbeddedInstall === 1

    // The notification mute is shared as well. It is stored as the chosen
    // duration plus the moment it was chosen, so the settings page can show the
    // choice again; -1 minutes means indefinitely, -2 that the shared file has
    // no value yet and the applet configuration is the fallback.
    property int sharedSnoozeMinutes: -2
    property int sharedSnoozeSince: 0
    readonly property int snoozeMinutes: root.sharedSnoozeMinutes >= -1
        ? root.sharedSnoozeMinutes
        : Number(Plasmoid.configuration.notifySnoozeMinutes) || 0
    readonly property int snoozeSince: root.sharedSnoozeMinutes >= -1
        ? root.sharedSnoozeSince
        : Number(Plasmoid.configuration.notifySnoozeSince) || 0

    // The AUR watch list is shared like the other choices. An empty list is a
    // deliberate "no AUR check", so whether the file carries the key is tracked
    // apart from the value: without it, this copy's configuration seeds it.
    property string sharedAurPackages: ""
    property bool sharedAurPackagesPresent: false
    readonly property string aurPackages: root.sharedAurPackagesPresent
        ? root.sharedAurPackages
        : String(Plasmoid.configuration.aurPackages || "")

    // The count the last notification was about, so polling the mirrors every
    // interval does not repeat the same notification.
    property int lastNotifiedCount: -1

    readonly property int updateCount: root.updates.length
    readonly property bool hasUpdates: root.updateCount > 0

    readonly property string binDir: {
        let path = String(Qt.resolvedUrl("../bin/"));
        if (path.indexOf("file://") === 0) {
            path = path.substring(7);
        }
        return decodeURIComponent(path);
    }
    // The watch list travels as one argument, so its spaces stay inside it.
    readonly property string aurArgument: " --aur " + root.shellQuote(root.aurPackages)
    readonly property string checkCommand: "bash " + root.shellQuote(root.binDir + "check-updates")
        + root.aurArgument
    readonly property string listCommand: root.checkCommand + " --local"
    readonly property string terminalInstallCommand: "bash " + root.shellQuote(root.binDir + "install-updates")
    readonly property string embeddedInstallCommand: "bash " + root.shellQuote(root.binDir + "upgrade-system")
    readonly property string notifyCommand: "bash " + root.shellQuote(root.binDir + "notify-updates")
    // The AUR entries are packages "Brave from the AUR" builds: the check reads
    // its list from ~/.config, and this helper opens its window from the updates
    // window when one of them has an update.
    readonly property string aurInstallerCommand: "bash " + root.shellQuote(root.binDir + "open-aur-installer")
    property bool aurInstallerAvailable: false

    // The AUR side has its own refresh while the window is open: one small web
    // request that also re-reads the list kept by "Brave from the AUR", so a
    // package installed (or just added) there is reflected in a couple of
    // seconds instead of waiting for the next full check.
    readonly property string aurRefreshCommand: root.checkCommand + " --aur-only"
    property bool aurRefreshing: false
    // The command actually connected, so a changed watch list cannot leave the
    // old source connected when this one ends.
    property string activeAurCommand: ""
    property bool sawAurEnd: false
    property string aurBuffer: ""
    // AUR lines of the in-flight --aur-only answer, apart from a full check's.
    property var pendingAurRefresh: []

    preferredRepresentation: compactRepresentation

    // The system tray runs its own copy of this applet and every copy has its
    // own configuration, so the placement and interval choices are shared
    // through contents/bin/tray-mode instead of Plasmoid.configuration alone.
    property bool trayOnly: false
    readonly property bool inSystemTray: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading)
    // The tray copy exists only to host the widget when the panel icon is
    // switched off, so exactly one of the two copies is on screen: the other
    // one stays hidden and must not hit the mirrors as well.
    readonly property bool hiddenCopy: root.inSystemTray !== root.trayOnly

    Plasmoid.status: root.hiddenCopy
        ? PlasmaCore.Types.HiddenStatus
        : PlasmaCore.Types.ActiveStatus

    toolTipMainText: i18n("Pacman Updates")
    toolTipSubText: {
        if (root.checking && root.lastChecked === null) {
            return i18n("Checking for updates…");
        }
        if (root.checkFailed) {
            return root.checkError !== "" ? root.checkError : i18n("Could not check for updates");
        }
        if (root.hasUpdates) {
            return i18np("%1 package update available", "%1 package updates available", root.updateCount);
        }
        return i18n("System is up to date");
    }

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function exitCodeOf(data) {
        if (!data) {
            return -1;
        }
        const raw = data["exit code"] !== undefined
            ? data["exit code"]
            : (data.exitCode !== undefined ? data.exitCode : data["exit-code"]);
        const code = Number(raw);
        return isNaN(code) ? -1 : code;
    }

    // A full check downloads fresh sync databases, far too much to repeat every
    // couple of seconds; localOnly queries the installed database instead, which
    // an upgrade has just written. That is what the open window uses.
    //
    // That quick query reads the system's own sync databases, which are older
    // than the scratch copy a full check synced, so a package a mirror published
    // since the last `pacman -Sy` is pending yet invisible to it. The packages
    // the last full check found travel along, or such an update would vanish
    // from the window right after it announced itself; check-updates keeps each
    // one listed only while it is still installed at the version it reported.
    function localCommand() {
        let command = root.listCommand;
        for (let i = 0; i < root.repoUpdates.length; ++i) {
            const pkg = root.repoUpdates[i];
            command += " --keep " + root.shellQuote(pkg.name + "\t" + pkg.oldVersion
                + "\t" + pkg.newVersion);
        }
        return command;
    }

    // --aur-only answers just the AUR question, which is what this repeats. The
    // quick refresh starts it once that one has finished, so the AUR answer is
    // the only thing that writes aurUpdates while the window is open.
    function refreshAur() {
        if (root.aurRefreshing || root.checking || root.installing || root.hiddenCopy) {
            return;
        }
        root.aurRefreshing = true;
        root.sawAurEnd = false;
        root.aurBuffer = "";
        root.pendingAurRefresh = [];
        aurTimeout.restart();
        root.activeAurCommand = root.aurRefreshCommand;
        aurSource.connectSource(root.activeAurCommand);
    }

    function consumeAurOutput(text) {
        root.aurBuffer += text;
        let newline = root.aurBuffer.indexOf("\n");
        while (newline >= 0) {
            const line = root.aurBuffer.substring(0, newline);
            root.aurBuffer = root.aurBuffer.substring(newline + 1);
            root.handleAurLine(line);
            newline = root.aurBuffer.indexOf("\n");
        }
    }

    // The record both AUR answers produce: the helper prints the same line for
    // a full check and for --aur-only.
    function aurRecord(parts) {
        return {
            name: parts[1],
            oldVersion: parts[2],
            newVersion: parts[3],
            source: "aur"
        };
    }

    // The only place aurUpdates is written. Both callers hand it an AUR answer:
    // the full check's own query, or the follow-up --aur-only. A local refresh
    // never gets here, so its END cannot change or empty the AUR lines.
    function applyAurAnswer(list) {
        root.aurUpdates = list;
    }

    function handleAurLine(line) {
        if (line.indexOf("##PUPD-") !== 0) {
            return;
        }
        const parts = line.split("\t");
        switch (parts[0]) {
        case "##PUPD-BEGIN":
            root.pendingAurRefresh = [];
            break;
        case "##PUPD-AUR":
            if (parts.length >= 4) {
                root.pendingAurRefresh.push(root.aurRecord(parts));
            }
            break;
        case "##PUPD-END":
            root.sawAurEnd = true;
            break;
        default:
            break;
        }
    }

    function finishAurRefresh() {
        root.consumeAurOutput("\n");
        aurSource.disconnectSource(root.activeAurCommand);
        aurTimeout.stop();
        root.aurRefreshing = false;
        // A helper that could not reach the AUR prints no END line, so a hiccup
        // leaves the list on screen alone instead of emptying it.
        if (root.sawAurEnd) {
            root.applyAurAnswer(root.pendingAurRefresh);
        }
        root.pendingAurRefresh = [];
        root.aurBuffer = "";
    }

    function checkForUpdates(localOnly) {
        // While pacman is running, a check would only fight it for the mirrors.
        if (root.checking || root.refreshing || root.hiddenCopy || root.installing) {
            return;
        }
        root.checkLocalOnly = localOnly === true;
        if (root.checkLocalOnly) {
            root.refreshing = true;
        } else {
            root.checking = true;
            checkTimeout.restart();
        }
        root.sawEnd = false;
        root.checkBuffer = "";
        root.pendingUpdates = [];
        root.activeCheckCommand = root.checkLocalOnly ? root.localCommand() : root.checkCommand;
        checkSource.connectSource(root.activeCheckCommand);
    }

    // The executable engine hands over stdout in chunks, so only complete
    // lines are parsed and the remainder waits for the next chunk.
    function consumeCheckOutput(text) {
        root.checkBuffer += text;
        let newline = root.checkBuffer.indexOf("\n");
        while (newline >= 0) {
            const line = root.checkBuffer.substring(0, newline);
            root.checkBuffer = root.checkBuffer.substring(newline + 1);
            root.handleCheckLine(line);
            newline = root.checkBuffer.indexOf("\n");
        }
    }

    function handleCheckLine(line) {
        if (line.indexOf("##PUPD-") !== 0) {
            return;
        }
        const parts = line.split("\t");
        switch (parts[0]) {
        case "##PUPD-BEGIN":
            root.pendingUpdates = [];
            root.pendingAur = [];
            break;
        case "##PUPD-PKG":
            if (parts.length >= 4) {
                root.pendingUpdates.push({
                    name: parts[1],
                    oldVersion: parts[2],
                    newVersion: parts[3],
                    source: "repo"
                });
            }
            break;
        case "##PUPD-AUR":
            if (parts.length >= 4) {
                root.pendingAur.push(root.aurRecord(parts));
            }
            break;
        case "##PUPD-ERR":
            // A quick refresh runs next to an upgrade that may hold the
            // database, so its complaints must not repaint the window.
            if (!root.checkLocalOnly) {
                root.checkFailed = true;
                root.checkError = parts.length >= 2 ? parts[1] : "";
            }
            break;
        case "##PUPD-END":
            root.sawEnd = true;
            root.repoUpdates = root.pendingUpdates;
            root.pendingUpdates = [];
            // A local refresh never answers the AUR side, so its END must not
            // touch the AUR lines: they stay until the AUR query that follows
            // this check replaces them with its own answer.
            if (!root.checkLocalOnly) {
                root.applyAurAnswer(root.pendingAur);
                root.lastChecked = new Date();
            }
            root.pendingAur = [];
            break;
        default:
            break;
        }
    }

    function finishCheck(data) {
        root.consumeCheckOutput("\n");
        checkSource.disconnectSource(root.activeCheckCommand);
        const localOnly = root.checkLocalOnly;
        if (localOnly) {
            root.refreshing = false;
        } else {
            checkTimeout.stop();
            root.checking = false;
        }
        // The quick refresh is the first half of the fast tick; the AUR is asked
        // right after it, so both lists follow the same two-second beat and the
        // AUR lines only change when the AUR has answered.
        if (localOnly) {
            root.refreshAur();
        }
        if (!root.sawEnd) {
            if (localOnly) {
                // A quick refresh has nothing useful to say (the database may be
                // held by the upgrade that is writing it); keep the list.
                root.pendingUpdates = [];
                return;
            }
            // The helper did not finish its protocol: report the failure
            // instead of leaving the previous list on screen as if it were new.
            const stderr = data && data["stderr"] !== undefined ? String(data["stderr"]).trim() : "";
            root.checkFailed = true;
            root.checkError = stderr !== ""
                ? stderr
                : i18n("Could not check for updates (exit code %1).", root.exitCodeOf(data));
            return;
        }
        if (localOnly) {
            return;
        }
        if (!root.checkFailed) {
            root.checkError = "";
        }
        // Notify when the number of pending updates changes; a poll that finds
        // the same packages again stays quiet.
        const count = root.updateCount;
        if (count !== root.lastNotifiedCount) {
            root.lastNotifiedCount = count;
            if (count > 0) {
                root.sendUpdateNotification();
            }
        }
    }

    // The mute is a duration plus the moment it was chosen; the slow tick lets
    // it lapse while the widget or its window stays open.
    property int muteTick: 0
    readonly property bool notificationsMuted: {
        root.muteTick;
        const minutes = root.snoozeMinutes;
        if (minutes === -1) {
            return true;
        }
        if (minutes <= 0) {
            return false;
        }
        return Date.now() / 1000 < root.snoozeSince + minutes * 60;
    }

    // Called from the pause button in the updates window; the configuration
    // change travels to the shared file through the Connections below.
    function pauseNotifications(minutes) {
        const since = minutes === 0 ? 0 : Math.floor(Date.now() / 1000);
        // The moment first: the duration must never be paired with the moment
        // of the previous choice, even for a single property change.
        Plasmoid.configuration.notifySnoozeSince = since;
        Plasmoid.configuration.notifySnoozeMinutes = minutes;
    }

    function sendUpdateNotification() {
        if (root.updateCount === 0 || root.notificationsMuted) {
            return;
        }
        const shown = root.updates.slice(0, 4).map(function (pkg) {
            return pkg.source === "aur" ? pkg.name + " (AUR)" : pkg.name;
        });
        const rest = root.updateCount - shown.length;
        const body = rest > 0
            ? i18n("%1 and %2 more", shown.join(", "), rest)
            : shown.join(", ");
        notifySource.connectSource(root.notifyCommand + " "
            + root.shellQuote(root.toolTipSubText) + " " + root.shellQuote(body));
    }

    function showWindow() {
        root.expanded = false;
        updateWindow.visible = true;
        updateWindow.requestActivate();
        // The AUR button is only offered while that app is installed, so ask
        // once per opening rather than at start-up.
        root.checkAurInstaller();
        const stale = root.lastChecked === null
            || (Date.now() - root.lastChecked.getTime()) > 60000;
        if (!root.checking && stale) {
            root.checkForUpdates();
        }
    }

    function checkAurInstaller() {
        installerProbe.connectSource(root.aurInstallerCommand + " --available");
    }

    function launchAurInstaller() {
        installerLauncher.connectSource(root.aurInstallerCommand);
    }

    function requestInstall() {
        // An AUR package is built, not installed from a repository, so it alone
        // does not make the pacman upgrade worth starting.
        if (root.repoCount === 0 || root.installing) {
            return;
        }
        if (root.embeddedInstall) {
            // --noconfirm means pacman answers its own questions with the
            // defaults; warn first and let the user start or use a terminal.
            root.confirmInstall = true;
            return;
        }
        root.startTerminalInstall();
    }

    function startEmbeddedInstall() {
        root.confirmInstall = false;
        root.installOutput = "";
        root.installMessage = i18n("Waiting for the administrator password…");
        root.installing = true;
        consoleSource.connectSource(root.embeddedInstallCommand);
    }

    function startTerminalInstall() {
        root.confirmInstall = false;
        root.installMessage = i18n("pacman is running in the terminal window…");
        installSource.connectSource(root.terminalInstallCommand);
    }

    // The engine hands over the upgrade output in chunks. A progress line
    // arrives as "text\r", so only the part after the last \r is new.
    function appendInstallOutput(text) {
        if (!text) {
            return;
        }
        const cleaned = String(text).split("\n").map(function (line) {
            const cr = line.lastIndexOf("\r");
            return cr >= 0 ? line.substring(cr + 1) : line;
        }).join("\n");
        let output = root.installOutput + cleaned;
        if (output.length > root.installOutputLimit) {
            output = output.substring(output.length - root.installOutputLimit);
        }
        root.installOutput = output;
        if (root.installing) {
            root.installMessage = i18n("Installing updates…");
        }
    }

    // pkexec reports 125 when it cannot run at all (missing polkit, no usable
    // agent), 126 when the authentication dialog was dismissed and 127 when
    // polkit refused. None of those leave anything for the user to do in this
    // window, so each one falls back to the terminal install with the reason.
    function finishEmbeddedInstall(code) {
        consoleSource.disconnectSource(root.embeddedInstallCommand);
        root.installing = false;
        switch (code) {
        case 0:
            // pacman installed the repository packages; an AUR package has to
            // be built by hand, so it stays listed until that build is done.
            root.installMessage = root.aurCount > 0
                ? i18n("System updates installed. AUR packages need to be built separately.")
                : i18n("All updates installed.");
            // The window must not keep listing packages that are installed now:
            // empty it and let the local query report whatever did not go in.
            root.repoUpdates = [];
            root.pendingUpdates = [];
            // Whatever a check said before the upgrade no longer applies.
            root.checkFailed = false;
            root.checkError = "";
            root.checkForUpdates(true);
            return;
        case 125:
            root.fallBackToTerminal(i18n("No graphical authentication available — opening a terminal instead."));
            return;
        case 126:
            root.fallBackToTerminal(i18n("Authentication cancelled — opening a terminal instead."));
            return;
        case 127:
            root.fallBackToTerminal(i18n("Authentication refused — opening a terminal instead."));
            return;
        default:
            root.installMessage = i18n("pacman exited with status %1.", code);
            return;
        }
    }

    function fallBackToTerminal(message) {
        root.installMessage = message;
        installSource.connectSource(root.terminalInstallCommand);
    }

    readonly property string prefCommand: "bash " + root.shellQuote(root.binDir + "tray-mode")

    function readSharedPrefs() {
        prefReader.connectSource(root.prefCommand + " read");
    }

    function applySharedPrefs(text) {
        let useSystemTray = false;
        let minutes = 0;
        let installMode = -1;
        let snoozeMinutes = -2;
        let snoozeSince = 0;
        let aurPackages = "";
        let aurPackagesPresent = false;
        String(text === undefined ? "" : text).split("\n").forEach(function (line) {
            if (line.indexOf("useSystemTray=") === 0) {
                useSystemTray = line.substring("useSystemTray=".length).trim() === "1";
            } else if (line.indexOf("pollInterval=") === 0) {
                const value = parseInt(line.substring("pollInterval=".length), 10);
                if (value > 0) {
                    minutes = value;
                }
            } else if (line.indexOf("embeddedInstall=") === 0) {
                installMode = line.substring("embeddedInstall=".length).trim() === "1" ? 1 : 0;
            } else if (line.indexOf("notifySnoozeMinutes=") === 0) {
                snoozeMinutes = parseInt(line.substring("notifySnoozeMinutes=".length), 10);
            } else if (line.indexOf("notifySnoozeSince=") === 0) {
                snoozeSince = parseInt(line.substring("notifySnoozeSince=".length), 10) || 0;
            } else if (line.indexOf("aurPackages=") === 0) {
                aurPackages = line.substring("aurPackages=".length);
                aurPackagesPresent = true;
            }
        });
        root.applyTrayMode(useSystemTray);
        root.applySharedInterval(minutes);
        root.applySharedInstallMode(installMode);
        root.applySharedSnooze(snoozeMinutes, snoozeSince);
        root.applySharedAurPackages(aurPackagesPresent, aurPackages);
    }

    function applyTrayMode(useSystemTray) {
        root.trayOnly = useSystemTray;
        // Keep the settings dialog truthful in whichever copy is being shown.
        if (Plasmoid.configuration.useSystemTray !== useSystemTray) {
            Plasmoid.configuration.useSystemTray = useSystemTray;
        }
    }

    function applySharedInterval(minutes) {
        if (minutes > 0) {
            root.sharedPollIntervalMinutes = minutes;
            // Keep whichever settings page is open showing the value in use.
            if (Plasmoid.configuration.pollInterval !== minutes) {
                Plasmoid.configuration.pollInterval = minutes;
            }
            return;
        }
        root.sharedPollIntervalMinutes = 0;
        // A preference file that predates the interval setting: let the panel
        // copy seed it once, so both copies agree from then on.
        if (!root.inSystemTray) {
            root.storePollInterval(Plasmoid.configuration.pollInterval);
        }
    }

    function applySharedInstallMode(mode) {
        if (mode < 0) {
            // A preference file that predates the install mode: let the panel
            // copy seed it once, so both copies agree from then on.
            if (!root.inSystemTray) {
                root.storeEmbeddedInstall(Plasmoid.configuration.embeddedInstall);
            }
            return;
        }
        root.sharedEmbeddedInstall = mode;
        // Keep whichever settings page is open showing the value in use.
        if (Plasmoid.configuration.embeddedInstall !== (mode === 1)) {
            Plasmoid.configuration.embeddedInstall = mode === 1;
        }
    }

    function storeEmbeddedInstall(enabled) {
        if (root.sharedEmbeddedInstall === (enabled ? 1 : 0)) {
            return;
        }
        root.sharedEmbeddedInstall = enabled ? 1 : 0;
        prefWriter.connectSource(root.prefCommand + " set-install " + (enabled ? "1" : "0"));
    }

    function applySharedSnooze(minutes, since) {
        if (minutes < -1) {
            // A preference file that predates notifications: seed it from this
            // copy's configuration once, like the other shared choices.
            if (!root.inSystemTray) {
                root.storeNotifySnooze(Number(Plasmoid.configuration.notifySnoozeMinutes) || 0,
                                       Number(Plasmoid.configuration.notifySnoozeSince) || 0);
            }
            return;
        }
        root.sharedSnoozeMinutes = minutes;
        root.sharedSnoozeSince = since;
        // Keep whichever settings page is open showing the value in use.
        if (Plasmoid.configuration.notifySnoozeMinutes !== minutes) {
            Plasmoid.configuration.notifySnoozeMinutes = minutes;
        }
        if (Plasmoid.configuration.notifySnoozeSince !== since) {
            Plasmoid.configuration.notifySnoozeSince = since;
        }
    }

    function storeNotifySnooze(minutes, since) {
        if (root.sharedSnoozeMinutes === minutes && root.sharedSnoozeSince === since) {
            return;
        }
        root.sharedSnoozeMinutes = minutes;
        root.sharedSnoozeSince = since;
        prefWriter.connectSource(root.prefCommand + " set-snooze " + minutes + " " + since);
    }

    function applySharedAurPackages(present, packages) {
        if (!present) {
            // A preference file written before the setting existed: let the
            // panel copy seed it once, so both copies agree from then on.
            if (!root.inSystemTray) {
                root.storeAurPackages(String(Plasmoid.configuration.aurPackages || ""));
            }
            return;
        }
        root.sharedAurPackagesPresent = true;
        root.sharedAurPackages = packages;
        // Keep whichever settings page is open showing the value in use.
        if (String(Plasmoid.configuration.aurPackages || "") !== packages) {
            Plasmoid.configuration.aurPackages = packages;
        }
    }

    function storeAurPackages(packages) {
        if (root.sharedAurPackagesPresent && root.sharedAurPackages === packages) {
            return;
        }
        root.sharedAurPackagesPresent = true;
        root.sharedAurPackages = packages;
        prefWriter.connectSource(root.prefCommand + " set-aur-packages " + root.shellQuote(packages));
    }

    function storeTrayMode(useSystemTray) {
        root.trayOnly = useSystemTray;
        prefWriter.connectSource(root.prefCommand + " set " + (useSystemTray ? "1" : "0"));
    }

    function storePollInterval(minutes) {
        const value = Math.max(1, Number(minutes) || 5);
        if (root.sharedPollIntervalMinutes === value) {
            return;
        }
        root.sharedPollIntervalMinutes = value;
        prefWriter.connectSource(root.prefCommand + " set-interval " + value);
    }

    // A panel gives the applet the size of its compact representation, so this
    // item has to advertise an explicit implicit size and layout hints.
    compactRepresentation: MouseArea {
        id: compactRep

        readonly property int iconSize: Kirigami.Units.iconSizes.smallMedium
        // Same gutter as the cpufreq widget: equal empty space on both sides
        // widens the panel item without scaling the icon.
        readonly property int panelSidePadding: 2

        implicitWidth: iconSize + panelSidePadding * 2
        implicitHeight: iconSize + Kirigami.Units.smallSpacing

        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        Layout.maximumHeight: implicitHeight

        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.showWindow()

        Kirigami.Icon {
            anchors.centerIn: parent
            implicitWidth: compactRep.iconSize
            implicitHeight: compactRep.iconSize
            source: "system-software-update-symbolic"
            // The symbolic icon takes the alert colour while updates wait, and
            // the normal theme colour otherwise.
            color: root.hasUpdates ? root.alertColor : Kirigami.Theme.textColor
        }
    }

    // Plasma only shows an applet in a panel when it also declares a full
    // representation, even though this widget opens its own window instead of
    // a popup.
    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 7

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: root.hasUpdates
                    ? i18np("%1 package update available", "%1 package updates available", root.updateCount)
                    : i18n("System is up to date")
                font.bold: true
                wrapMode: Text.WordWrap
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: root.checkFailed ? root.checkError : root.toolTipSubText
                color: root.checkFailed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                opacity: 0.7
                font: Kirigami.Theme.smallFont
                wrapMode: Text.WordWrap
            }

            Item {
                Layout.fillHeight: true
            }

            PlasmaComponents3.Button {
                Layout.fillWidth: true
                text: i18n("Show updates")
                onClicked: root.showWindow()
            }
        }
    }

    UpdateWindow {
        id: updateWindow
        updates: root.updates
        repoCount: root.repoCount
        aurCount: root.aurCount
        checking: root.checking
        checkFailed: root.checkFailed
        errorText: root.checkError
        lastChecked: root.lastChecked
        aurInstallerAvailable: root.aurInstallerAvailable
        statusMessage: root.installMessage
        installing: root.installing
        consoleText: root.installOutput
        confirmPending: root.confirmInstall
        notificationsMuted: root.notificationsMuted
        snoozeMinutes: root.snoozeMinutes
        onSnoozeRequested: function (minutes) {
            root.pauseNotifications(minutes);
        }
        onInstallRequested: root.requestInstall()
        onInstallConfirmed: root.startEmbeddedInstall()
        onInstallInTerminal: root.startTerminalInstall()
        onInstallCancelled: root.confirmInstall = false
        onAurInstallerRequested: root.launchAurInstaller()
        onVisibleChanged: {
            if (!visible) {
                root.confirmInstall = false;
            }
        }
    }

    Plasma5Support.DataSource {
        id: checkSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            const stdout = data && data["stdout"] !== undefined ? String(data["stdout"]) : "";
            root.consumeCheckOutput(stdout);
            // The engine reports the process result together with the output.
            if (data && data["exit code"] !== undefined) {
                root.finishCheck(data);
            }
        }
    }

    Plasma5Support.DataSource {
        id: installSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            installSource.disconnectSource(sourceName);
            if (root.exitCodeOf(data) !== 0) {
                root.installMessage = i18n("Could not open a terminal window.");
            }
        }
    }

    Plasma5Support.DataSource {
        id: consoleSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            root.appendInstallOutput(data && data["stdout"] !== undefined ? String(data["stdout"]) : "");
            root.appendInstallOutput(data && data["stderr"] !== undefined ? String(data["stderr"]) : "");
            // The engine reports the process result together with the output.
            if (data && data["exit code"] !== undefined) {
                root.finishEmbeddedInstall(root.exitCodeOf(data));
            }
        }
    }

    Plasma5Support.DataSource {
        id: notifySource
        engine: "executable"
        onNewData: (sourceName, data) => {
            notifySource.disconnectSource(sourceName);
        }
    }

    Plasma5Support.DataSource {
        id: prefReader
        engine: "executable"
        onNewData: (sourceName, data) => {
            prefReader.disconnectSource(sourceName);
            const out = data && data["stdout"] !== undefined ? String(data["stdout"]) : "";
            root.applySharedPrefs(out);
        }
    }

    Plasma5Support.DataSource {
        id: prefWriter
        engine: "executable"
        onNewData: (sourceName, data) => {
            prefWriter.disconnectSource(sourceName);
        }
    }

    Plasma5Support.DataSource {
        id: installerProbe
        engine: "executable"
        onNewData: (sourceName, data) => {
            installerProbe.disconnectSource(sourceName);
            root.aurInstallerAvailable = root.exitCodeOf(data) === 0;
        }
    }

    Plasma5Support.DataSource {
        id: aurSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            root.consumeAurOutput(data && data["stdout"] !== undefined ? String(data["stdout"]) : "");
            if (data && data["exit code"] !== undefined) {
                root.finishAurRefresh();
            }
        }
    }

    Plasma5Support.DataSource {
        id: installerLauncher
        engine: "executable"
        onNewData: (sourceName, data) => {
            installerLauncher.disconnectSource(sourceName);
            // The helper returns as soon as the window is started, so a zero
            // exit means it opened, not that anything was installed.
            root.installMessage = root.exitCodeOf(data) === 0
                ? i18n("Brave from the AUR is open: build the AUR updates there.")
                : i18n("Could not open Brave from the AUR.");
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onUseSystemTrayChanged() {
            root.storeTrayMode(Plasmoid.configuration.useSystemTray);
        }
        function onPollIntervalChanged() {
            root.storePollInterval(Plasmoid.configuration.pollInterval);
        }
        function onEmbeddedInstallChanged() {
            root.storeEmbeddedInstall(Plasmoid.configuration.embeddedInstall);
        }
        function onNotifySnoozeMinutesChanged() {
            root.storeNotifySnooze(Number(Plasmoid.configuration.notifySnoozeMinutes) || 0,
                                   Number(Plasmoid.configuration.notifySnoozeSince) || 0);
        }
        function onNotifySnoozeSinceChanged() {
            root.storeNotifySnooze(Number(Plasmoid.configuration.notifySnoozeMinutes) || 0,
                                   Number(Plasmoid.configuration.notifySnoozeSince) || 0);
        }
        function onAurPackagesChanged() {
            root.storeAurPackages(String(Plasmoid.configuration.aurPackages || ""));
        }
    }

    // The other copy of the widget owns the same preference, so re-read it to
    // follow a placement change without restarting plasmashell.
    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: root.readSharedPrefs()
    }

    // Started from onCompleted instead of Timer.triggeredOnStart: the first
    // check must not run while the objects below it are still being created.
    Component.onCompleted: {
        root.readSharedPrefs();
        root.checkForUpdates();
    }

    Timer {
        id: pollTimer
        interval: root.pollInterval
        running: true
        repeat: true
        onTriggered: root.checkForUpdates()
    }

    // While the window is open the list has to follow reality: an upgrade can
    // finish here or in a terminal, and a package can be installed elsewhere. The
    // local query costs one pacman run, not a mirror sync, and the AUR is asked
    // as soon as it finishes, because an AUR package is built and installed
    // outside pacman and "Brave from the AUR" re-reads its package list on every
    // run; both then show up here within a couple of seconds.
    Timer {
        interval: 2000
        repeat: true
        running: updateWindow.visible
        onTriggered: root.checkForUpdates(true)
    }

    // Keeps the pause state (and the window's pause button) honest while a mute
    // runs out; nothing else needs to happen on the tick.
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.muteTick++
    }

    // Switching placement brings a copy back on screen; do not make it wait a
    // whole interval before it has something to show.
    onTrayOnlyChanged: {
        if (!root.hiddenCopy) {
            root.checkForUpdates();
        }
    }

    // A refresh that never reports back would leave the fast poll switched off;
    // the next tick picks it up again once this clears the stuck request.
    Timer {
        id: aurTimeout
        interval: 30000
        repeat: false
        onTriggered: {
            if (!root.aurRefreshing) {
                return;
            }
            aurSource.disconnectSource(root.activeAurCommand);
            root.aurRefreshing = false;
            // A late completion must not apply a half-read answer over the list
            // that is on screen.
            root.sawAurEnd = false;
            root.pendingAurRefresh = [];
            root.aurBuffer = "";
        }
    }

    Timer {
        id: checkTimeout
        interval: 200000
        repeat: false
        onTriggered: {
            if (!root.checking) {
                return;
            }
            checkSource.disconnectSource(root.checkCommand);
            root.checking = false;
            root.checkFailed = true;
            root.checkError = i18n("Timed out while checking for updates.");
        }
    }
}
