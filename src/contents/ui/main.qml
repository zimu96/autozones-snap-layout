import QtQuick
import QtCore
import Qt.labs.folderlistmodel
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kwin
import "../code/core.mjs" as Core
import "../code/utils.mjs" as Utils
import "../code/i18n.mjs" as I18n
import "components" as Components

Item {
    id: root

    property var config: new Object()
    property bool moving: false
    property bool moved: false
    property bool resizing: false
    property var clientArea: new Object()
    property var cachedClientArea: new Object()
    property var displaySize: new Object()
    property int currentLayout: 0
    property var screenLayouts: new Object()
    property int highlightedZone: -1
    property var activeScreen: null
    property bool showZoneOverlay: config.zoneOverlayShowWhen == 0

    function refreshClientArea() {
        activeScreen = Workspace.activeScreen;
        clientArea = Workspace.clientArea(KWin.FullScreenArea, activeScreen, Workspace.currentDesktop);
        displaySize = Workspace.virtualScreenSize;
        currentLayout = getCurrentLayout();
    }

    function matchZone(client) {
        refreshClientArea();
        client.zone = -1;
        // get all zones in the current layout
        const zones = config.layouts[currentLayout].zones;
        // loop through zones and compare with the geometries of the client
        for (let i = 0; i < zones.length; i++) {
            const zone = zones[i];
            const zonePadding = config.layouts[currentLayout].padding || 0;
            const zoneX = ((zone.x / 100) * (clientArea.width - zonePadding)) + zonePadding;
            const zoneY = ((zone.y / 100) * (clientArea.height - zonePadding)) + zonePadding;
            const zoneWidth = ((zone.width / 100) * (clientArea.width - zonePadding)) - zonePadding;
            const zoneHeight = ((zone.height / 100) * (clientArea.height - zonePadding)) - zonePadding;
            if (client.frameGeometry.x == zoneX && client.frameGeometry.y == zoneY && client.frameGeometry.width == zoneWidth && client.frameGeometry.height == zoneHeight) {
                // zone found, set it and exit the loop
                client.zone = i;
                client.layout = currentLayout;
                break;
            }
        }
    }

    function getWindowsInZone(zone, layout) {
        const windows = [];
        for (let i = 0; i < Workspace.stackingOrder.length; i++) {
            const client = Workspace.stackingOrder[i];
            if (client.zone === zone && client.layout === layout && client.desktop === Workspace.currentDesktop && client.activity === Workspace.currentActivity && client.screen === Workspace.activeWindow.screen && checkFilter(client))
                windows.push(client);

        }
        return windows;
    }

    function switchWindowInZone(zone, layout, reverse) {
        const clientsInZone = getWindowsInZone(zone, layout);
        if (reverse)
            clientsInZone.reverse();

        // cycle through clients in zone
        if (clientsInZone.length > 0) {
            const index = clientsInZone.indexOf(Workspace.activeWindow);
            if (index === -1)
                Workspace.activeWindow = clientsInZone[0];
            else
                Workspace.activeWindow = clientsInZone[(index + 1) % clientsInZone.length];
        }
    }

    function restoreWindowGeometry(client) {
        if (!checkFilter(client))
            return;

        if (config.rememberWindowGeometries && client.zone != -1 && client.oldGeometry) {
            Utils.log("Restoring geometry for client " + client.resourceClass.toString());
            client.frameGeometry = client.oldGeometry;
        }
    }

    function moveClientToZone(client, zone) {
        if (!checkFilter(client))
            return ;

        Utils.log("Moving client " + client.resourceClass.toString() + " to zone " + zone);
        refreshClientArea();
        saveClientProperties(client, zone);
        // move client to zone
        if (zone != -1) {
            const currentZones = repeaterLayout.itemAt(currentLayout);
            const zoneItem = currentZones.repeater.itemAt(zone);
            const itemGlobal = zoneItem.mapToGlobal(Qt.point(0, 0));
            const newGeometry = Qt.rect(Math.round(itemGlobal.x), Math.round(itemGlobal.y), Math.round(zoneItem.width), Math.round(zoneItem.height));
            Utils.log("Moving client " + client.resourceClass.toString() + " to zone " + zone + " with geometry " + JSON.stringify(newGeometry));
            client.setMaximize(false, false);
            client.frameGeometry = newGeometry;
        }
    }

    function saveClientProperties(client, zone) {
        Utils.log("Saving geometry for client " + client.resourceClass.toString());
        // save current geometry
        if (config.rememberWindowGeometries) {
            const geometry = {
                "x": client.frameGeometry.x,
                "y": client.frameGeometry.y,
                "width": client.frameGeometry.width,
                "height": client.frameGeometry.height
            };
            if (zone != -1) {
                if (client.zone == -1)
                    client.oldGeometry = geometry;

            }
        }
        // save zone
        client.centered = false;
        client.kept = false;
        client.zone = zone;
        client.layout = currentLayout;
        client.desktop = Workspace.currentDesktop;
        client.activity = Workspace.currentActivity;
    }

    function moveClientToClosestZone(client) {
        if (!checkFilter(client))
            return null;

        Utils.log("Moving client " + client.resourceClass.toString() + " to closest zone");
        refreshClientArea();
        const centerPointOfClient = {
            "x": client.frameGeometry.x + (client.frameGeometry.width / 2),
            "y": client.frameGeometry.y + (client.frameGeometry.height / 2)
        };
        const zones = config.layouts[currentLayout].zones;
        let closestZone = null;
        let closestDistance = Infinity;
        for (let i = 0; i < zones.length; i++) {
            const zone = zones[i];
            const zoneCenter = {
                "x": (zone.x + zone.width / 2) / 100 * clientArea.width + clientArea.x,
                "y": (zone.y + zone.height / 2) / 100 * clientArea.height + clientArea.y
            };
            const distance = Math.sqrt(Math.pow(centerPointOfClient.x - zoneCenter.x, 2) + Math.pow(centerPointOfClient.y - zoneCenter.y, 2));
            if (distance < closestDistance) {
                closestZone = i;
                closestDistance = distance;
            }
        }
        if (client.zone !== closestZone || client.layout !== currentLayout)
            moveClientToZone(client, closestZone);

        return closestZone;
    }

    function findClientSpecularZone(client, isVerticalAxis = false) {
        if (!checkFilter(client))
            return null;

        refreshClientArea();
        const centerPointOfClient = {
            "x": client.frameGeometry.x + (client.frameGeometry.width / 2),
            "y": client.frameGeometry.y + (client.frameGeometry.height / 2)
        };
        const zones = config.layouts[currentLayout].zones;
        let currentZoneIndex = null;
        let closestDistance = Infinity;
        for (let i = 0; i < zones.length; i++) {
            const zone = zones[i];
            let zoneCenter = {
                "x": (zone.x + zone.width / 2) / 100 * clientArea.width + clientArea.x,
                "y": (zone.y + zone.height / 2) / 100 * clientArea.height + clientArea.y
            };
            const distance = Math.sqrt(Math.pow(centerPointOfClient.x - zoneCenter.x, 2) + Math.pow(centerPointOfClient.y - zoneCenter.y, 2));
            if (distance < closestDistance) {
                currentZoneIndex = i;
                closestDistance = distance;
            }
        }
        if (currentZoneIndex === null)
            return null;

        const currentZone = zones[currentZoneIndex];
        const currentZoneCenter = {
            "x": currentZone.x + currentZone.width / 2,
            "y": currentZone.y + currentZone.height / 2
        };
        let specularZoneIndex = null;
        let minDistance = Infinity;
        for (let i = 0; i < zones.length; i++) {
            if (i === currentZoneIndex)
                continue;

            const zone = zones[i];
            const zoneCenter = {
                "x": zone.x + zone.width / 2,
                "y": zone.y + zone.height / 2
            };
            let isSpecular = false;
            if (isVerticalAxis)
                isSpecular = Math.abs(zoneCenter.x - currentZoneCenter.x) < 5 && Math.abs((zoneCenter.y - 50) - (50 - currentZoneCenter.y)) < 5;
            else
                isSpecular = Math.abs(zoneCenter.y - currentZoneCenter.y) < 5 && Math.abs((zoneCenter.x - 50) - (50 - currentZoneCenter.x)) < 5;
            if (isSpecular) {
                const specularPoint = {
                    "x": !isVerticalAxis ? (100 - currentZoneCenter.x) : currentZoneCenter.x,
                    "y": isVerticalAxis ? (100 - currentZoneCenter.y) : currentZoneCenter.y
                };
                const distance = Math.sqrt(Math.pow(zoneCenter.x - specularPoint.x, 2) + Math.pow(zoneCenter.y - specularPoint.y, 2));
                if (distance < minDistance) {
                    specularZoneIndex = i;
                    minDistance = distance;
                }
            }
        }
        return specularZoneIndex !== null ? specularZoneIndex : currentZoneIndex;
    }

    function moveAllClientsToClosestZone() {
        Utils.log("Moving all clients to closest zone");
        let count = 0;
        for (let i = 0; i < Workspace.stackingOrder.length; i++) {
            const client = Workspace.stackingOrder[i];
            if (client.move)
                continue;

            moveClientToClosestZone(client) && count++;
        }
        Utils.log("Moved " + count + " clients to closest zone");
        return count;
    }

    function moveClientToNeighbour(client, direction) {
        if (!checkFilter(client))
            return null;

        Utils.log("Moving client " + client.resourceClass.toString() + " to neighbour " + direction);
        refreshClientArea();
        const zones = config.layouts[currentLayout].zones;
        if (client.zone === -1 || client.layout !== currentLayout) {
            moveClientToClosestZone(client);
            return client.zone;
        }
        const currentZone = zones[client.zone];
        let targetZoneIndex = -1;
        let minDistance = Infinity;
        for (let i = 0; i < zones.length; i++) {
            if (i === client.zone)
                continue;

            const zone = zones[i];
            let isNeighbour = false;
            let distance = Infinity;
            switch (direction) {
            case "left":
                if (zone.x + zone.width <= currentZone.x && zone.y < currentZone.y + currentZone.height && zone.y + zone.height > currentZone.y) {
                    isNeighbour = true;
                    distance = currentZone.x - (zone.x + zone.width);
                }
                break;
            case "right":
                if (zone.x >= currentZone.x + currentZone.width && zone.y < currentZone.y + currentZone.height && zone.y + zone.height > currentZone.y) {
                    isNeighbour = true;
                    distance = zone.x - (currentZone.x + currentZone.width);
                }
                break;
            case "up":
                if (zone.y + zone.height <= currentZone.y && zone.x < currentZone.x + currentZone.width && zone.x + zone.width > currentZone.x) {
                    isNeighbour = true;
                    distance = currentZone.y - (zone.y + zone.height);
                }
                break;
            case "down":
                if (zone.y >= currentZone.y + currentZone.height && zone.x < currentZone.x + currentZone.width && zone.x + zone.width > currentZone.x) {
                    isNeighbour = true;
                    distance = zone.y - (currentZone.y + currentZone.height);
                }
                break;
            }
            if (isNeighbour && distance < minDistance) {
                minDistance = distance;
                targetZoneIndex = i;
            }
        }
        if (targetZoneIndex !== -1) {
            moveClientToZone(client, targetZoneIndex);
        } else if (!config.trackLayoutPerScreen) {
            const toScreenMap = {
                "left": "slotWindowToPrevScreen",
                "right": "slotWindowToNextScreen",
                "up": "slotWindowToAboveScreen",
                "down": "slotWindowToBelowScreen"
            };
            if (Workspace[toScreenMap[direction]]) {
                const isVerticalAxis = direction === "up" || direction === "down";
                const specularZone = findClientSpecularZone(client, isVerticalAxis);
                Workspace[toScreenMap[direction]]();
                moveClientToZone(client, specularZone);
            }
        }
        return targetZoneIndex;
    }

    function getLayoutKey() {
        const parts = [];
        if (config.trackLayoutPerScreen)
            parts.push(Workspace.activeScreen.name);

        if (config.trackLayoutPerDesktop)
            parts.push(Workspace.currentDesktop.id);

        return parts.join(':');
    }

    function getCurrentLayout() {
        if (config.trackLayoutPerScreen || config.trackLayoutPerDesktop) {
            const key = getLayoutKey();
            if (!screenLayouts[key])
                screenLayouts[key] = 0;

            return screenLayouts[key];
        }
        return currentLayout;
    }

    function setCurrentLayout(layout) {
        if (config.trackLayoutPerScreen || config.trackLayoutPerDesktop)
            screenLayouts[getLayoutKey()] = layout;

        currentLayout = layout;
    }

    function osdLayoutName() {
        const name = config.layouts[currentLayout].name;
        const parts = [];
        if (config.trackLayoutPerScreen)
            parts.push(Workspace.activeScreen.name);

        if (config.trackLayoutPerDesktop)
            parts.push(Workspace.currentDesktop.name);

        if (parts.length > 0)
            return `${name} (${parts.join(' / ')})`;

        return name;
    }

    function checkFilter(client) {
        // filter out abnormal windows like docks, panels, etc...
        if (!client)
            return false;

        if (!client.normalWindow)
            return false;

        if (client.popupWindow)
            return false;

        if (client.skipTaskbar)
            return false;

        // KWin's own windows, with no program behind them: the arrow buttons and the move
        // notice must not count as windows to arrange
        if (!String(client.resourceClass) && client.pid <= 0)
            return false;

        // read filter from config and check if the client's resource class matches the filter
        const filter = config.filterList.split(/\r?\n/);
        if (config.filterList.length > 0) {
            if (config.filterMode == 0)
                return filter.includes(client.resourceClass.toString());

            if (config.filterMode == 1)
                return !filter.includes(client.resourceClass.toString());

        }
        return true;
    }

    // ---- Posizionamento automatico delle finestre nuove ----

    function screenUnderCursor() {
        const p = Workspace.cursorPos;
        for (let i = 0; i < Workspace.screens.length; i++) {
            const g = Workspace.screens[i].geometry;
            if (p.x >= g.x && p.x < g.x + g.width && p.y >= g.y && p.y < g.y + g.height)
                return Workspace.screens[i];
        }
        return Workspace.activeScreen;
    }

    // ---- optional: a program opens on the screen it was started from ----
    // Plasma starts every program as a systemd unit, and the unit file is written at that
    // very moment. Its time, matched with where the mouse was then, gives the screen of the
    // icon that was clicked, wherever the mouse has gone while the program was loading.

    property var cursorTrail: []
    property var launches: ({})

    function trackCursor() {
        const name = screenUnderCursor().name;
        const last = cursorTrail[cursorTrail.length - 1];
        if (last && last.screen === name)
            return;

        cursorTrail.push({"time": Date.now(), "screen": name});
        if (cursorTrail.length > 200)
            cursorTrail.shift();

    }

    function screenAt(time) {
        for (let i = cursorTrail.length - 1; i >= 0; i--) {
            if (cursorTrail[i].time <= time)
                return cursorTrail[i].screen;

        }
        return "";
    }

    // "app-org.kde.dolphin@1a2b.service", "app-name-1234.scope" -> the program's id
    function launchedId(unit) {
        const name = unit.replace(/\\x([0-9a-f]{2})/gi, (m, code) => String.fromCharCode(parseInt(code, 16)));
        return name.replace(/\.(service|scope)$/, "").replace(/^app-(flatpak-)?/, "").replace(/^dbus-:[0-9.]+-/, "").replace(/(@[^@]*|-[0-9]+)$/, "").toLowerCase();
    }

    // remembered here: the file is gone as soon as a second copy of a program hands over to
    // the one already running
    function readLaunches() {
        const now = Date.now();
        for (let i = 0; i < launchedUnits.count; i++) {
            const unit = launchedUnits.get(i, "fileName");
            const time = launchedUnits.get(i, "fileModified").getTime();
            if (now - time < 60000 && !(launches[unit] && launches[unit].time === time))
                launches[unit] = {"time": time, "id": launchedId(unit), "used": 0};

        }
        Object.keys(launches).forEach((unit) => {
            if (now - launches[unit].time >= 60000)
                delete launches[unit];

        });
    }

    // the start of the program this window belongs to, or null
    function launchOf(client) {
        readLaunches();
        const now = Date.now();
        const ids = [String(client.desktopFileName), String(client.resourceClass), String(client.resourceName)].map((n) => n.toLowerCase()).filter((n) => n);
        // one start serves the windows that open while the program loads (splash screen, then
        // the real window), not the ones opened later by hand
        const open = Object.keys(launches).filter((u) => !launches[u].used || now - launches[u].used < 3000 || now - launches[u].time < 20000).map((u) => Object.assign({"unit": u}, launches[u])).sort((a, b) => b.time - a.time);
        const same = open.find((l) => ids.some((n) => n === l.id || l.id.endsWith("." + n) || n.endsWith("." + l.id)));
        // the names do not always match: then only a start of a moment ago counts
        const found = same || open.find((l) => l.unit.startsWith("app-") && now - l.time < 15000);
        if (found && !launches[found.unit].used)
            launches[found.unit].used = now;

        return found || null;
    }

    function chooseLaunchScreen(client) {
        if (!screenOption("openOnLaunchScreen") || !checkFilter(client) || client.transient || client.dialog || client.modal || !client.moveableAcrossScreens)
            return;

        const launch = launchOf(client);
        const name = launch ? screenAt(launch.time) : "";
        console.info("AutoZones Snap Layout: finestra " + client.resourceClass + ", avvio " + (launch ? launch.unit : "non trovato") + ", schermo di avvio " + (name || "sconosciuto") + ", mouse ora su " + screenUnderCursor().name);
        if (name) {
            // some programs put themselves back where they were last time, just after opening
            client.holdScreen = name;
            client.holdUntil = Date.now() + 3000;
            client.launchScreen = name;
            goToLaunchScreen(client);
        }
    }

    function goToLaunchScreen(client) {
        const screen = Workspace.screens.find((s) => s.name === client.launchScreen);
        if (screen && client.output.name !== screen.name)
            Workspace.sendClientToScreen(client, screen);

        return screen || null;
    }

    function keepOnLaunchScreen(client) {
        if (!client.holdScreen || Date.now() > client.holdUntil || client.move || client.output.name === client.holdScreen)
            return;

        client.launchScreen = client.holdScreen;
        if (!pendingWindows.includes(client))
            pendingWindows.push(client);

        autoPlaceTimer.restart();
    }

    FolderListModel {
        id: launchedUnits

        folder: StandardPaths.writableLocation(StandardPaths.RuntimeLocation) + "/systemd/transient"
        nameFilters: ["app-*", "dbus-*"]
        showDirs: false
        onCountChanged: readLaunches()
    }

    function layoutForScreen(screen) {
        let index = currentLayout;
        if (config.trackLayoutPerScreen || config.trackLayoutPerDesktop) {
            const parts = [];
            if (config.trackLayoutPerScreen)
                parts.push(screen.name);

            if (config.trackLayoutPerDesktop)
                parts.push(Workspace.currentDesktop.id);

            index = screenLayouts[parts.join(':')] || 0;
        }
        return index < config.layouts.length ? index : 0;
    }

    function zoneGeometry(screen, layoutIndex, zoneIndex) {
        const area = Workspace.clientArea(KWin.MaximizeArea, screen, Workspace.currentDesktop);
        const layout = config.layouts[layoutIndex];
        const zone = layout.zones[zoneIndex];
        const padding = layout.padding || 0;
        return Qt.rect(Math.round(area.x + (zone.x / 100) * (area.width - padding) + padding), Math.round(area.y + (zone.y / 100) * (area.height - padding) + padding), Math.round((zone.width / 100) * (area.width - padding) - padding), Math.round((zone.height / 100) * (area.height - padding) - padding));
    }

    function canAutoPlace(client) {
        return checkFilter(client) && !client.transient && !client.dialog && !client.modal && client.moveable && client.resizeable;
    }

    function isOnCurrentDesktop(client) {
        if (client.onAllDesktops)
            return true;

        return client.desktops.some((d) => d.id === Workspace.currentDesktop.id);
    }

    // visible windows on a screen, most recently used first
    function visibleWindows(screen, except) {
        const windows = [];
        for (let i = Workspace.stackingOrder.length - 1; i >= 0; i--) {
            const c = Workspace.stackingOrder[i];
            if (c === except || !checkFilter(c) || c.minimized || c.transient || c.dialog)
                continue;

            if (c.output.name === screen.name && isOnCurrentDesktop(c))
                windows.push(c);

        }
        return windows;
    }

    function occupiedZone(client, screen, layoutIndex) {
        // maximized windows and the ones the script left floating in the middle take no zone
        if (isMaximized(client, screen) || client.centered)
            return -1;

        const zones = config.layouts[layoutIndex].zones;
        const g = client.frameGeometry;
        const common = (z) => Math.max(0, Math.min(g.x + g.width, z.x + z.width) - Math.max(g.x, z.x)) * Math.max(0, Math.min(g.y + g.height, z.y + z.height) - Math.max(g.y, z.y));
        // a window put in a zone keeps it while it still covers it, even if the program
        // refuses to be as small as the zone
        if (client.zone >= 0 && client.zone < zones.length && client.layout === layoutIndex) {
            if (client.kept)
                return client.zone;

            const z = zoneGeometry(screen, layoutIndex, client.zone);
            if (Date.now() - client.placedAt < 1000 || common(z) >= 0.6 * z.width * z.height)
                return client.zone;

        }
        // placed by hand: the zone it matches best, if it matches at least by half
        let best = -1;
        let bestScore = 0.5;
        for (let i = 0; i < zones.length; i++) {
            const z = zoneGeometry(screen, layoutIndex, i);
            const area = common(z);
            const score = area / (g.width * g.height + z.width * z.height - area);
            if (score >= bestScore) {
                best = i;
                bestScore = score;
            }
        }
        return best;
    }

    function placeInZone(client, screen, layoutIndex, zoneIndex) {
        if (config.rememberWindowGeometries && !(client.zone >= 0))
            client.oldGeometry = Qt.rect(client.frameGeometry.x, client.frameGeometry.y, client.frameGeometry.width, client.frameGeometry.height);

        if (isMaximized(client, client.output))
            client.wasMaximized = true;

        client.scriptResized = Date.now();
        client.setMaximize(false, false);
        setGeometry(client, zoneGeometry(screen, layoutIndex, zoneIndex));
        client.centered = false;
        client.kept = false;
        client.zone = zoneIndex;
        client.placedAt = Date.now();
        client.layout = layoutIndex;
        client.desktop = Workspace.currentDesktop;
        client.activity = Workspace.currentActivity;
    }

    function isMaximized(client, screen) {
        const area = Workspace.clientArea(KWin.MaximizeArea, screen, Workspace.currentDesktop);
        return client.frameGeometry.width >= area.width - 2 && client.frameGeometry.height >= area.height - 2;
    }

    // screen space between the panels, hidden auto-hide panels included
    function usableArea(screen) {
        const g = screen.geometry;
        let left = g.x, top = g.y, right = g.x + g.width, bottom = g.y + g.height;
        Workspace.stackingOrder.forEach((w) => {
            if (!w.dock || w.output.name !== screen.name)
                return;

            const p = w.frameGeometry;
            if (p.width >= p.height) {
                if (p.y + p.height / 2 < g.y + g.height / 2)
                    top = Math.max(top, p.y + p.height);
                else
                    bottom = Math.min(bottom, p.y);
            } else if (p.x + p.width / 2 < g.x + g.width / 2) {
                left = Math.max(left, p.x + p.width);
            } else {
                right = Math.min(right, p.x);
            }
        });
        return Qt.rect(left, top, right - left, bottom - top);
    }

    // floating, in the middle of the screen
    function centerOnScreen(client, screen) {
        // read every time, so a choice made in the settings applies at once
        const [mode, percentWidth, percentHeight] = centreSize();
        const area = usableArea(screen);
        client.scriptResized = Date.now();
        let width = Math.min(client.frameGeometry.width, area.width);
        let height = Math.min(client.frameGeometry.height, area.height);
        if (client.resizeable && !client.transient && !client.dialog) {
            if (mode === 1) {
                width = area.width * percentWidth / 100;
                height = area.height * percentHeight / 100;
            } else if (mode === 2) {
                // central column: empty borders left and right, the whole height (as when snapping)
                const full = Workspace.clientArea(KWin.MaximizeArea, screen, Workspace.currentDesktop);
                client.setMaximize(false, false);
                client.zone = -1;
                client.centered = true;
                setGeometry(client, Qt.rect(Math.round(full.x + full.width / 4), Math.round(full.y), Math.round(full.width / 2), Math.round(full.height)));
                return;
            } else if (isMaximized(client, screen)) {
                width = area.width * 0.6;
                height = area.height * 0.85;
            }
        }
        client.setMaximize(false, false);
        client.zone = -1;
        client.centered = true;
        setGeometry(client, Qt.rect(Math.round(area.x + (area.width - width) / 2), Math.round(area.y + (area.height - height) / 2), Math.round(width), Math.round(height)));
    }

    // the size of the active window becomes the size used for centred windows
    function saveCenterSize(client) {
        if (!client || !client.normalWindow || !client.resizeable)
            return;

        const area = usableArea(client.output);
        const width = Math.max(20, Math.min(100, Math.round(client.frameGeometry.width / area.width * 100)));
        const height = Math.max(20, Math.min(100, Math.round(client.frameGeometry.height / area.height * 100)));
        store.centre = [1, width, height].join();
        store.centreBase = settingsCentre();
        store.sync();
        centerOnScreen(client, client.output);
        Utils.osd(I18n.tr("Centred size saved: ", "Centro salvato: ") + `${width}% x ${height}%`);
    }

    // dropped by hand outside any zone. 0: leave it. Otherwise, with other windows on the screen
    // it follows the layout; alone, it is centred (1: only if it sticks out of the screen or
    // was maximized, 2: always)
    function dropOutOfPlace(client, screen) {
        const mode = Number(KWin.readConfig("dropMode", 1));
        if (mode === 0 || client.fullScreen || isMaximized(client, screen))
            return;

        // the whole height down to the screen edge: a full height window covers the hidden panel
        const area = Workspace.clientArea(KWin.MaximizeArea, screen, Workspace.currentDesktop);
        const g = client.frameGeometry;
        const outside = g.x < area.x - 10 || g.y < area.y - 10 || g.x + g.width > area.x + area.width + 10 || g.y + g.height > area.y + area.height + 10;
        if (mode === 1) {
            // moved just a little, probably by mistake: back where it was
            const before = client.before;
            if (before && !client.startMaximized && before.screen === screen.name && client.dragged < Number(KWin.readConfig("dropNudge", 150))) {
                putBack(client, before);
                return;
            }
            // moved on purpose and still on the screen: free movement
            if (!outside && !client.startMaximized)
                return;

        }
        const layoutIndex = layoutForScreen(screen);
        const others = visibleWindows(screen, client).filter((c) => canAutoPlace(c) && !c.fullScreen);
        if (others.length > 0 && snapEnabled(layoutIndex)) {
            arrangeDropped(client, others, screen, layoutIndex);
            return;
        }
        if (!canCenter(client))
            return;

        if (mode === 2 || outside || client.startMaximized)
            centerOnScreen(client, screen);

    }

    function putBack(client, before) {
        client.zone = before.zone;
        client.layout = before.layout;
        client.centered = before.centered;
        client.kept = before.kept;
        setGeometry(client, before.geometry);
    }

    // a program that is still opening or leaving maximized can override the size: check it again
    function setGeometry(client, rect) {
        client.scriptResized = Date.now();
        client.frameGeometry = rect;
        client.target = rect;
        client.tries = 0;
        if (!pendingSizes.includes(client))
            pendingSizes.push(client);

        sizeTimer.restart();
    }

    property var pendingSizes: []

    Timer {
        id: sizeTimer

        interval: 300
        onTriggered: {
            const windows = pendingSizes;
            pendingSizes = [];
            windows.forEach((client) => {
                try {
                    const t = client.target;
                    if (!t || client.move || client.resize || client.minimized || client.fullScreen)
                        return;

                    const g = client.frameGeometry;
                    if (Math.abs(g.x - t.x) < 3 && Math.abs(g.y - t.y) < 3 && Math.abs(g.width - t.width) < 3 && Math.abs(g.height - t.height) < 3)
                        return;

                    client.scriptResized = Date.now();
                    client.frameGeometry = t;
                    client.tries += 1;
                    if (client.tries < 3) {
                        pendingSizes.push(client);
                        sizeTimer.restart();
                    }
                } catch (error) {
                    console.error("AutoZones Snap Layout: size check failed:", error);
                }
            });
        }
    }

    // the dropped window takes the free zone closest to where it was left, the others fill the rest
    function arrangeDropped(client, others, screen, layoutIndex) {
        const taken = others.map((c) => occupiedZone(c, screen, layoutIndex));
        const free = freeZones(layoutIndex, taken);
        if (free.length === 0) {
            if (canCenter(client))
                centerOnScreen(client, screen);

            return;
        }
        const g = client.frameGeometry;
        const distance = (i) => {
            const z = zoneGeometry(screen, layoutIndex, i);
            return Math.hypot(z.x + z.width / 2 - g.x - g.width / 2, z.y + z.height / 2 - g.y - g.height / 2);
        };
        const own = free.reduce((best, i) => distance(i) < distance(best) ? i : best);
        makeRoom(others, taken, screen, layoutIndex, own);
        placeInZone(client, screen, layoutIndex, own);
        const rest = free.filter((i) => i !== own);
        others.forEach((c, i) => {
            if (taken[i] < 0 && rest.length > 0)
                placeInZone(c, screen, layoutIndex, rest.shift());

        });
    }

    // a window was dragged by hand: rearrange the screen it was dropped on
    function afterDrop(client, zoneIndex, fromName) {
        // closed right after being dropped
        if (!client || !client.output)
            return;

        const screen = client.output;
        if (fromName !== screen.name)
            Workspace.screens.forEach((s) => {
                if (s.name === fromName)
                    scheduleRelayout(s);

            });

        if (zoneIndex >= 0) {
            client.placedAt = Date.now();
            const layoutIndex = client.layout;
            if (!snapEnabled(layoutIndex))
                return;

            const others = visibleWindows(screen, client).filter((c) => canAutoPlace(c) && !c.fullScreen);
            const taken = others.map((c) => {
                const z = occupiedZone(c, screen, layoutIndex);
                return z === zoneIndex ? -1 : z;
            });
            const free = freeZones(layoutIndex, taken.concat([zoneIndex]));
            others.forEach((c, i) => {
                if (taken[i] < 0 && free.length > 0)
                    placeInZone(c, screen, layoutIndex, free.shift());

            });
            makeRoom(others, taken, screen, layoutIndex, zoneIndex);
        } else if (fromName !== screen.name) {
            autoPlace(client, screen);
        } else {
            dropOutOfPlace(client, screen);
        }
    }

    // same job as the "Center New Windows" script: any normal, movable window can be centred
    function canCenter(client) {
        if (!config.centerNewWindows || !client || !client.normalWindow || !client.moveable || client.fullScreen)
            return false;

        const excluded = ["krunner", "org.kde.yakuake", "org.kde.plasmashell"].concat(config.centerExcludedApps.toLowerCase().split(/\r?\n/));
        return !excluded.includes(client.resourceClass.toString().toLowerCase());
    }

    // read from disk, so that "Apply" in the settings counts without reloading the script
    function autoSnapOn() {
        kwinrc.sync();
        return String(kwinrc.value("autoSnapAllNew", "false")) === "true";
    }

    function snapEnabled(layoutIndex) {
        // automatic snap: global setting and the per layout switch (layout editor)
        return autoSnapOn() && config.layouts[layoutIndex].autoSnap !== false;
    }

    // zones from left to right, then top to bottom, without the ones already used
    function freeZones(layoutIndex, taken) {
        const zones = config.layouts[layoutIndex].zones;
        return zones.map((z, i) => i).filter((i) => !taken.includes(i)).sort((a, b) => (zones[a].x - zones[b].x) || (zones[a].y - zones[b].y));
    }

    // optional: the layout follows the number of windows, choosing among the user's own ones
    // Read from the file: "Apply" in the settings saves it without telling the running script,
    // so KWin.readConfig would keep answering with the value from before
    function autoSwitchEnabled() {
        kwinrc.sync();
        return String(kwinrc.value("autoSwitchLayout", "false")) === "true";
    }

    // switched off: back to the layout that was chosen by hand, unless it has been changed since
    function restoreChosenLayout(screen) {
        const key = layoutKey(screen);
        const saved = beforeSwitch[key];
        if (saved && layoutForScreen(screen) === saved.to)
            setLayoutFor(screen, saved.from);

        delete beforeSwitch[key];
    }

    property var beforeSwitch: ({})

    Settings {
        id: kwinrc

        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/kwinrc"
        category: "Script-autozones"
    }

    function layoutKey(screen) {
        const parts = [];
        if (config.trackLayoutPerScreen)
            parts.push(screen.name);

        if (config.trackLayoutPerDesktop)
            parts.push(Workspace.currentDesktop.id);

        return parts.join(':');
    }

    // used for the automatic switch: what the editor says, otherwise only the regular ones
    // (columns, rows or equal tiles)
    function canSwitchTo(layout) {
        if (layout.autoSwitch !== undefined)
            return layout.autoSwitch;

        const zones = layout.zones;
        return zones.every((z) => z.y === 0 && z.height === 100) || zones.every((z) => z.x === 0 && z.width === 100) || zones.every((z) => z.width === zones[0].width && z.height === zones[0].height);
    }

    function layoutForCount(current, count) {
        const usable = config.layouts.map((l, i) => i).filter((i) => canSwitchTo(config.layouts[i]) && snapEnabled(i));
        const sizes = usable.map((i) => config.layouts[i].zones.length);
        // more windows than the biggest layout: the biggest one, the others stay in the middle
        const wanted = Math.min(count, Math.max(0, ...sizes));
        const found = usable.filter((i) => config.layouts[i].zones.length === wanted);
        if (wanted < 2 || found.length === 0)
            return current;

        return found.includes(current) ? current : found[0];
    }

    function setLayoutFor(screen, index) {
        if (config.trackLayoutPerScreen || config.trackLayoutPerDesktop) {
            screenLayouts[layoutKey(screen)] = index;
            if (config.trackLayoutPerScreen && screen.name !== Workspace.activeScreen.name)
                return;

        }
        currentLayout = index;
        highlightedZone = -1;
    }

    // switch layout for this number of windows and put them all in it, keeping their order.
    // Returns false when the layout stays the same.
    function switchLayoutFor(screen, windows, newcomer) {
        if (!autoSwitchEnabled()) {
            restoreChosenLayout(screen);
            return false;
        }

        const current = layoutForScreen(screen);
        const count = windows.length + (newcomer ? 1 : 0);
        const next = layoutForCount(current, count);
        if (next === current || !snapEnabled(current))
            return false;

        const key = layoutKey(screen);
        beforeSwitch[key] = {"from": beforeSwitch[key] ? beforeSwitch[key].from : current, "to": next};
        setLayoutFor(screen, next);
        const ordered = windows.slice().sort((a, b) => (a.frameGeometry.x - b.frameGeometry.x) || (a.frameGeometry.y - b.frameGeometry.y));
        if (newcomer)
            ordered.push(newcomer);

        const zones = freeZones(next, []);
        ordered.forEach((c, i) => {
            if (i < zones.length)
                placeInZone(c, screen, next, zones[i]);
            else if (canCenter(c))
                centerOnScreen(c, screen);
        });
        return true;
    }

    // options for two or more screens, read from the file for the same reason as above
    function screenOption(name) {
        kwinrc.sync();
        return Workspace.screens.length > 1 && String(kwinrc.value(name, "false")) === "true";
    }

    // can one more window be arranged on this screen (or would it be centred on top)?
    function hasRoom(screen, client) {
        const others = visibleWindows(screen, client).filter((c) => canAutoPlace(c));
        if (others.some((c) => c.fullScreen))
            return false;

        if (others.length === 0)
            return true;

        let layoutIndex = layoutForScreen(screen);
        if (!snapEnabled(layoutIndex))
            return false;

        if (autoSwitchEnabled()) {
            const next = layoutForCount(layoutIndex, others.length + 1);
            if (next !== layoutIndex && config.layouts[next].zones.length > others.length)
                return true;

        }
        const zones = config.layouts[layoutIndex].zones.length;
        const taken = others.map((c) => occupiedZone(c, screen, layoutIndex));
        // nothing arranged yet: only the number of windows counts
        if (taken.every((z) => z < 0))
            return others.length < zones;

        return freeZones(layoutIndex, taken).length > 0;
    }

    // the other screens, nearest first, each with where it is from this one (as arranged in the
    // system settings)
    function otherScreens(screen) {
        const from = screen.geometry;
        const list = Workspace.screens.filter((s) => s.name !== screen.name).map((other) => {
            const to = other.geometry;
            const x = (to.x + to.width / 2) - (from.x + from.width / 2);
            const y = (to.y + to.height / 2) - (from.y + from.height / 2);
            const side = Math.abs(x) >= Math.abs(y) ? (x < 0 ? "left" : "right") : (y < 0 ? "up" : "down");
            return {"screen": other, "side": side, "distance": Math.hypot(x, y)};
        }).sort((a, b) => a.distance - b.distance);
        // a second screen on the same side gets a double arrow and is called "the far one"
        const seen = {};
        list.forEach((entry) => {
            const far = seen[entry.side] === true;
            seen[entry.side] = true;
            entry.icon = {"left": ["go-previous", "go-first"], "right": ["go-next", "go-last"], "up": ["go-up", "go-top"], "down": ["go-down", "go-bottom"]}[entry.side][far ? 1 : 0];
            const where = {"left": I18n.tr("on the left", "di sinistra"), "right": I18n.tr("on the right", "di destra"), "up": I18n.tr("above", "in alto"), "down": I18n.tr("below", "in basso")}[entry.side];
            entry.where = far ? where + I18n.tr(" (far one)", " (quello lontano)") : where;
        });
        return list;
    }

    // optional: the screen is full, so which other screens could take this new window
    function screensWithRoom(client, screen) {
        if (!screenOption("moveToOtherScreen") || !canAutoPlace(client) || !snapEnabled(layoutForScreen(screen)) || hasRoom(screen, client))
            return [];

        return otherScreens(screen).filter((entry) => hasRoom(entry.screen, client));
    }

    // more windows on this screen than its layout can hold (with the automatic switch on, than
    // the biggest layout it can switch to): only then the title bar button shows up
    function overflows(client) {
        const screen = client.output;
        const windows = visibleWindows(screen, null).filter((c) => canAutoPlace(c) && !c.fullScreen);
        let capacity = config.layouts[layoutForScreen(screen)].zones.length;
        if (autoSwitchEnabled())
            capacity = Math.max(capacity, config.layouts[layoutForCount(layoutForScreen(screen), windows.length)].zones.length);

        return windows.length > capacity;
    }

    // title bar buttons and the notice: same as dragging the window to that screen
    function sendToScreen(client, screen) {
        if (!client || !screen)
            return;

        const from = client.output;
        // chosen by the user: no longer held on the screen it was started from
        client.holdScreen = "";
        client.launchScreen = "";
        // forget the place it had here, or the size check would pull it back
        client.target = null;
        pendingSizes = pendingSizes.filter((c) => c !== client);
        Workspace.sendClientToScreen(client, screen);
        client.zone = -1;
        pendingDrops.push({"client": client, "zone": -1, "from": from.name, "to": screen.name, "tries": 0});
        dropTimer.restart();
    }

    // a window has just been opened
    // a window counted in a zone but spreading over the one about to be used is put back in its own
    function makeRoom(windows, taken, screen, layoutIndex, zoneIndex) {
        const z = zoneGeometry(screen, layoutIndex, zoneIndex);
        windows.forEach((c, i) => {
            if (taken[i] < 0 || taken[i] === zoneIndex || !canAutoPlace(c) || c.fullScreen)
                return;

            const g = c.frameGeometry;
            const over = Math.max(0, Math.min(g.x + g.width, z.x + z.width) - Math.max(g.x, z.x)) * Math.max(0, Math.min(g.y + g.height, z.y + z.height) - Math.max(g.y, z.y));
            if (over > 0.1 * z.width * z.height)
                placeInZone(c, screen, layoutIndex, taken[i]);

        });
    }

    function autoPlace(client, onScreen) {
        if (!client || client.fullScreen)
            return;

        const screen = onScreen || goToLaunchScreen(client) || screenUnderCursor();
        // only for windows just opened or reopened, never for one moved by hand. It opens here
        // and a notice says where it is about to go
        if ((!onScreen || client.restored) && screensWithRoom(client, screen).length > 0)
            moveNotice.offer(client, screen);

        if (!autoSwitchEnabled())
            restoreChosenLayout(screen);

        if (canAutoPlace(client)) {
            const open = visibleWindows(screen, client).filter((c) => canAutoPlace(c) && !c.fullScreen);
            if (open.length > 0 && switchLayoutFor(screen, open, client))
                return;

        }
        const layoutIndex = layoutForScreen(screen);
        const snap = snapEnabled(layoutIndex) && canAutoPlace(client);
        // reopened from minimized while it was maximized: it stays maximized
        if (onScreen && client.restored && isMaximized(client, screen))
            return;

        const others = visibleWindows(screen, client);
        // alone on the screen (or no snap): centre it, but keep it maximized if it opens maximized
        if (!snap || others.length === 0) {
            if (canCenter(client) && !isMaximized(client, screen))
                centerOnScreen(client, screen);

            return;
        }
        if (others.some((c) => c.fullScreen)) {
            if (canCenter(client))
                centerOnScreen(client, screen);

            return;
        }
        const taken = others.map((c) => occupiedZone(c, screen, layoutIndex));
        const free = freeZones(layoutIndex, taken);
        // nothing arranged yet: the window already in use takes the first zone
        if (taken.every((z) => z < 0) && config.layouts[layoutIndex].zones.length > 1 && canAutoPlace(others[0]))
            placeInZone(others[0], screen, layoutIndex, free.shift());

        const own = occupiedZone(client, screen, layoutIndex);
        if (free.length > 0) {
            const zone = free.includes(own) ? own : free[0];
            makeRoom(others, taken, screen, layoutIndex, zone);
            placeInZone(client, screen, layoutIndex, zone);
        } else if (canCenter(client)) {
            centerOnScreen(client, screen);
        }
    }

    // a window was closed, minimized or restored from maximized: rearrange what is left
    function relayout(screen) {
        const windows = visibleWindows(screen, null);
        if (windows.length === 0 || windows.some((c) => c.fullScreen))
            return;

        // maximized windows stay as the user left them
        const free_ = windows.filter((c) => !isMaximized(c, screen) && !c.move && !c.resize);
        const layoutIndex = layoutForScreen(screen);
        const movable = free_.filter((c) => canAutoPlace(c));
        if (free_.length === 1) {
            if (free_[0].wasMaximized && String(KWin.readConfig("restoreMaximized", true)) === "true") {
                free_[0].scriptResized = Date.now();
                free_[0].zone = -1;
                free_[0].setMaximize(true, true);
                return;
            }
            if (canCenter(free_[0]))
                centerOnScreen(free_[0], screen);

            return;
        }
        if (movable.length > 1 && switchLayoutFor(screen, movable, null))
            return;

        if (!snapEnabled(layoutIndex) || movable.length < 2)
            return;

        const taken = movable.map((c) => occupiedZone(c, screen, layoutIndex));
        const zonesLeft = freeZones(layoutIndex, taken);
        movable.forEach((c, i) => {
            if (taken[i] < 0 && zonesLeft.length > 0)
                placeInZone(c, screen, layoutIndex, zonesLeft.shift());

        });
    }

    function scheduleRelayout(screen) {
        if (!screen || pendingScreens.includes(screen.name))
            return;

        pendingScreens.push(screen.name);
        relayoutTimer.restart();
    }

    // undo the fading done while a window is moved
    function restoreOpacity() {
        for (let i = 0; i < Workspace.stackingOrder.length; i++) {
            const window = Workspace.stackingOrder[i];
            if (window.previousOpacity > 0) {
                window.opacity = window.previousOpacity;
                window.previousOpacity = 0;
            }
        }
    }

    // KWin keeps calling the handlers of a script that has been switched off: they would fade
    // the windows and then fail before making them solid again. Disconnect all of them.
    property var links: []

    function link(signal, handler) {
        signal.connect(handler);
        links.push([signal, handler]);
    }

    Component.onDestruction: {
        links.forEach(([signal, handler]) => {
            try {
                signal.disconnect(handler);
            } catch (error) {
                // the window is already gone
            }
        });
        console.info("AutoZones Snap Layout: spento, staccati " + links.length + " collegamenti");
        restoreOpacity();
    }

    function connectSignals(client) {
        function onInteractiveMoveResizeStarted() {
            client.holdScreen = "";
            client.startScreen = client.output.name;
            client.startMaximized = isMaximized(client, client.output);
            client.startCursor = Qt.point(Workspace.cursorPos.x, Workspace.cursorPos.y);
            const g = client.frameGeometry;
            client.before = {"geometry": Qt.rect(g.x, g.y, g.width, g.height), "screen": client.output.name, "zone": client.zone, "layout": client.layout, "centered": client.centered, "kept": client.kept};
            client.target = null;
            Utils.log("Interactive move/resize started for client " + client.resourceClass.toString());
            if (client.resizeable && checkFilter(client)) {
                if (client.move && checkFilter(client)) {
                    cachedClientArea = clientArea;
                    if (config.fadeWindowsWhileMoving) {
                        for (let i = 0; i < Workspace.stackingOrder.length; i++) {
                            const client = Workspace.stackingOrder[i];
                            if (client.move || !client.normalWindow)
                                continue;

                            // never save an already faded value: the window would stay transparent
                            if (!(client.previousOpacity > 0))
                                client.previousOpacity = client.opacity;

                            client.opacity = 0.5;
                        }
                    }
                    if (config.rememberWindowGeometries && client.zone != -1) {
                        if (client.oldGeometry) {
                            const geometry = client.oldGeometry;
                            const zone = config.layouts[client.layout].zones[client.zone];
                            const zoneCenterX = (zone.x + zone.width / 2) / 100 * cachedClientArea.width + cachedClientArea.x;
                            const zoneX = ((zone.x / 100) * cachedClientArea.width + cachedClientArea.x);
                            const newGeometry = Qt.rect(Math.round(Workspace.cursorPos.x - geometry.width / 2), Math.round(client.frameGeometry.y), Math.round(geometry.width), Math.round(geometry.height));
                            client.frameGeometry = newGeometry;
                        }
                    }
                    moving = true;
                    moved = false;
                    resizing = false;
                    Utils.log("Move start " + client.resourceClass.toString());
                    mainDialog.show();
                }
                if (client.resize) {
                    moving = false;
                    moved = false;
                    resizing = true;
                }
            }
        }

        function onInteractiveMoveResizeStepped() {
            if (client.resizeable) {
                if (moving && checkFilter(client))
                    moved = true;

            }
        }

        function onInteractiveMoveResizeFinished() {
            Utils.log("Interactive move/resize finished for client " + client.resourceClass.toString());
            restoreOpacity();
            if (moving) {
                if (moved && canAutoPlace(client)) {
                    client.dragged = Math.hypot(Workspace.cursorPos.x - client.startCursor.x, Workspace.cursorPos.y - client.startCursor.y);
                    pendingDrops.push({
                        "client": client,
                        "zone": mainDialog.visible ? highlightedZone : -1,
                        "from": client.startScreen
                    });
                    dropTimer.restart();
                }
                if (moved)
                    client.wasMaximized = false;

                Utils.log("Move end " + client.resourceClass.toString());
                if (moved) {
                    if (mainDialog.visible)
                        moveClientToZone(client, highlightedZone);
                    else
                        saveClientProperties(client, -1);
                }
                mainDialog.hide();
            } else if (resizing) {
                client.wasMaximized = false;
                matchZone(client);
                Utils.log("Resizing end: Matched client " + client.resourceClass.toString() + " to layout.zone " + client.layout + " " + client.zone);
                saveClientProperties(client, client.zone);
            }
            moving = false;
            moved = false;
            resizing = false;
        }

        // hide the dialog and keep the zone when a window goes full screen
        function onFullScreenChanged() {
            Utils.log("Client fullscreen: " + client.resourceClass.toString() + " (fullscreen " + client.fullScreen + ")");
            if (client.fullScreen == true) {
                Utils.log("onFullscreenChanged: Client zone: " + client.zone + " layout: " + client.layout);
                if (client.zone != -1 && client.layout != -1) {
                    //check if fullscreen is enabled for layout or for zone
                    const layout = config.layouts[client.layout];
                    const zone = layout && layout.zones[client.zone];
                    // never snapped, or the layout has changed since
                    if (!zone)
                        return;

                    Utils.log("Layout.fullscreen: " + layout.fullscreen + " Zone.fullscreen: " + zone.fullscreen);
                    if (layout.fullscreen == true || zone.fullscreen == true) {
                        const currentZones = repeaterLayout.itemAt(client.layout);
                        const zoneItem = currentZones.repeater.itemAt(client.zone);
                        const itemGlobal = zoneItem.mapToGlobal(Qt.point(0, 0));
                        const newGeometry = Qt.rect(Math.round(itemGlobal.x), Math.round(itemGlobal.y), Math.round(zoneItem.width), Math.round(zoneItem.height));
                        Utils.log("Fullscreen client " + client.resourceClass.toString() + " to zone " + client.zone + " with geometry " + JSON.stringify(newGeometry));
                        client.setMaximize(false, false);
                        client.frameGeometry = newGeometry;
                    }
                }
            }
            mainDialog.hide();
        }

        if (!checkFilter(client))
            return ;

        Utils.log("Connecting signals for client " + client.resourceClass.toString());
        link(client.interactiveMoveResizeStarted, onInteractiveMoveResizeStarted);
        link(client.interactiveMoveResizeStepped, onInteractiveMoveResizeStepped);
        link(client.interactiveMoveResizeFinished, onInteractiveMoveResizeFinished);
        link(client.fullScreenChanged, onFullScreenChanged);
        link(client.outputChanged, () => keepOnLaunchScreen(client));
        link(client.minimizedChanged, () => {
            if (!client.normalWindow)
                return;

            if (!client.minimized && String(KWin.readConfig("arrangeOnRestore", true)) === "true") {
                client.restored = true;
                pendingWindows.push(client);
                autoPlaceTimer.restart();
            } else {
                scheduleRelayout(client.output);
            }
        });
        link(client.maximizedChanged, () => {
            if (!client.normalWindow)
                return;

            if (isMaximized(client, client.output)) {
                client.wasMaximized = true;
            } else if (!(Date.now() - client.scriptResized < 1500)) {
                // made smaller by the user: forget it was maximized
                client.wasMaximized = false;
                if (!client.move)
                    scheduleRelayout(client.output);

            }
        });
    }

    property var pendingDrops: []

    Timer {
        id: dropTimer

        interval: 250
        onTriggered: {
            const drops = pendingDrops;
            pendingDrops = [];
            drops.forEach((drop) => {
                try {
                    // sent with a button: a program can take a while to get to the other screen,
                    // and until then it still counts as being on the old one
                    if (drop.to && drop.client && drop.client.output && drop.client.output.name !== drop.to && drop.tries < 12) {
                        drop.tries++;
                        pendingDrops.push(drop);
                        dropTimer.restart();
                        return;
                    }
                    afterDrop(drop.client, drop.zone, drop.from);
                } catch (error) {
                    console.error("AutoZones Snap Layout: drop failed:", error);
                }
            });
        }
    }

    property var pendingScreens: []

    Timer {
        id: relayoutTimer

        interval: 250
        onTriggered: {
            const names = pendingScreens;
            pendingScreens = [];
            Workspace.screens.forEach((screen) => {
                if (!names.includes(screen.name))
                    return;

                try {
                    relayout(screen);
                } catch (error) {
                    console.error("AutoZones Snap Layout: relayout failed:", error);
                }
            });
        }
    }

    property var pendingWindows: []

    Timer {
        id: autoPlaceTimer

        interval: 200
        onTriggered: {
            const windows = pendingWindows;
            pendingWindows = [];
            windows.forEach((client) => {
                try {
                    // a restored window stays on its own screen, a new one goes where the mouse is
                    const onScreen = client.restored ? client.output : null;
                    if (!client.minimized)
                        autoPlace(client, onScreen);

                    // from now on it goes wherever the user puts it
                    client.launchScreen = "";
                    client.restored = false;

                } catch (error) {
                    console.error("AutoZones Snap Layout: placement failed:", error);
                }
            });
        }
    }

    Components.Store {
        id: store
    }

    function settingsLayouts() {
        return String(KWin.readConfig("layoutsJson", ""));
    }

    // the two example layouts the settings window writes back on its own are not a choice
    function isExample(text) {
        try {
            return JSON.parse(text).map((l) => l.name).join() === "Priority Grid,Quadrant Grid";
        } catch (error) {
            return false;
        }
    }

    // layouts saved in the visual editor win until the text in the settings is changed
    function loadSettings() {
        Core.loadConfig();
        const text = settingsLayouts();
        if (store.layouts !== "" && (text === "" || text === store.layoutsBase || isExample(text)))
            config = Object.assign({}, config, {"layouts": JSON.parse(store.layouts)});

    }

    function saveLayouts(json) {
        store.layouts = json;
        store.layoutsBase = settingsLayouts();
        store.sync();
        loadSettings();
    }

    function settingsCentre() {
        return [KWin.readConfig("centerSizeMode", 1), KWin.readConfig("centerWidth", 59), KWin.readConfig("centerHeight", 89)].join();
    }

    // mode, width %, height %
    function centreSize() {
        const saved = store.centre !== "" && store.centreBase === settingsCentre();
        return (saved ? store.centre : settingsCentre()).split(",").map(Number);
    }

    Component.onCompleted: {
        Utils.log("Loading script (" + Qt.resolvedUrl("./main.qml") + ")");
        Core.init(KWin, Workspace);
        Core.registerQMLComponent("root", root);
        loadSettings();
        refreshClientArea();
        trackCursor();
        link(Workspace.cursorPosChanged, trackCursor);
        // match all clients to zones and connect signals
        for (let i = 0; i < Workspace.stackingOrder.length; i++) {
            matchZone(Workspace.stackingOrder[i]);
            connectSignals(Workspace.stackingOrder[i]);
        }
        console.info("AutoZones Snap Layout: 1.3.0 caricata");
        Utils.log("Everything loaded successfully");
    }

    Components.ScreenButton {
        // two separate options: always there, or only when the screen has no more room
        isOn: () => screenOption("screenButton") || screenOption("screenButtonAlways")
        isNeeded: (client) => screenOption("screenButtonAlways") || overflows(client)
        targets: (client) => otherScreens(client.output)
        onPressed: (client, screen) => sendToScreen(client, screen)
    }

    Components.MoveNotice {
        id: moveNotice

        targets: (client, screen) => screensWithRoom(client, screen)
        onChosen: (client, screen) => sendToScreen(client, screen)
    }

    PlasmaCore.Dialog {
        id: mainDialog

        function show() {
            mainDialog.visible = true;
            mainDialog.setWidth(Workspace.virtualScreenSize.width);
            mainDialog.setHeight(Workspace.virtualScreenSize.height);
            refreshClientArea();
        }

        function hide() {
            mainDialog.visible = false;
            zoneSelector.expanded = false;
            zoneSelector.near = false;
            highlightedZone = -1;
            showZoneOverlay = config.zoneOverlayShowWhen == 0;
        }

        title: "AutoZones Overlay"
        location: PlasmaCore.Types.Desktop
        type: PlasmaCore.Dialog.OnScreenDisplay
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.Popup
        hideOnWindowDeactivate: true
        visible: false
        outputOnly: true
        opacity: 1
        width: displaySize.width
        height: displaySize.height

        Item {
            id: mainItem

            property alias repeaterLayout: repeaterLayout

            width: mainDialog.width
            height: mainDialog.height

            // main polling timer
            Timer {
                id: timer

                triggeredOnStart: true
                interval: config.pollingRate
                running: mainDialog.visible
                repeat: true
                onTriggered: {
                    refreshClientArea();
                    let hoveringZone = -1;
                    // zone overlay
                    const currentZones = repeaterLayout.itemAt(currentLayout);
                    if (config.enableZoneOverlay && showZoneOverlay && !zoneSelector.expanded)
                        currentZones.repeater.model.forEach((zone, zoneIndex) => {
                        if (Utils.isHovering(currentZones.repeater.itemAt(zoneIndex).children[config.zoneOverlayHighlightTarget]))
                            hoveringZone = zoneIndex;

                    });

                    // zone selector
                    if (config.enableZoneSelector) {
                        if (!zoneSelector.animating && zoneSelector.expanded) {
                            zoneSelector.repeater.model.forEach((layout, layoutIndex) => {
                                const layoutItem = zoneSelector.repeater.itemAt(layoutIndex);
                                layout.zones.forEach((zone, zoneIndex) => {
                                    const zoneItem = layoutItem.children[zoneIndex];
                                    if (Utils.isHovering(zoneItem)) {
                                        hoveringZone = zoneIndex;
                                        setCurrentLayout(layoutIndex);
                                    }
                                });
                            });
                        }
                        // set zoneSelector expansion state
                        zoneSelector.expanded = Utils.isHovering(zoneSelector) && (Workspace.cursorPos.y - clientArea.y) >= 0;
                        // set zoneSelector near state
                        const triggerDistance = config.zoneSelectorTriggerDistance * 50 + 25;
                        zoneSelector.near = (Workspace.cursorPos.y - clientArea.y) < zoneSelector.y + zoneSelector.height + triggerDistance;
                    }
                    // edge snapping
                    if (config.enableEdgeSnapping) {
                        const triggerDistance = (config.edgeSnappingTriggerDistance + 1) * 10;
                        if (Workspace.cursorPos.x <= clientArea.x + triggerDistance || Workspace.cursorPos.x >= clientArea.x + clientArea.width - triggerDistance || Workspace.cursorPos.y <= clientArea.y + triggerDistance || Workspace.cursorPos.y >= clientArea.y + clientArea.height - triggerDistance) {
                            const padding = config.layouts[currentLayout].padding || 0;
                            const halfPadding = padding / 2;
                            currentZones.repeater.model.forEach((zone, zoneIndex) => {
                                const zoneItem = currentZones.repeater.itemAt(zoneIndex);
                                const itemGlobal = zoneItem.mapToGlobal(Qt.point(0, 0));
                                let zoneGeometry = {
                                    "x": itemGlobal.x - padding / 2,
                                    "y": itemGlobal.y - padding / 2,
                                    "width": zoneItem.width + padding,
                                    "height": zoneItem.height + padding
                                };
                                //adjust most left edge
                                if (zoneGeometry.x <= halfPadding) {
                                    zoneGeometry.x = 0;
                                    zoneGeometry.width += padding;
                                }
                                //adjust most top edge
                                if (zoneGeometry.y <= halfPadding) {
                                    zoneGeometry.y = 0;
                                    zoneGeometry.height += padding;
                                }
                                //adjust most right edge
                                if (zoneGeometry.x + zoneGeometry.width >= clientArea.width - halfPadding)
                                    zoneGeometry.width += halfPadding;

                                //adjust most bottom edge
                                if (zoneGeometry.y + zoneGeometry.height >= clientArea.height - halfPadding)
                                    zoneGeometry.height += halfPadding;

                                // check if cursor is inside the zone geometry
                                if (Utils.isPointInside(Workspace.cursorPos.x, Workspace.cursorPos.y, zoneGeometry))
                                    hoveringZone = zoneIndex;

                            });
                        }
                    }
                    // if hovering zone changed from the last frame
                    if (hoveringZone != highlightedZone) {
                        Utils.log("Highlighting zone " + hoveringZone + " in layout " + currentLayout);
                        highlightedZone = hoveringZone;
                    }
                }
            }

            Item {
                x: clientArea.x || 0
                y: clientArea.y || 0
                width: clientArea.width || 0
                height: clientArea.height || 0
                clip: true

                Components.Debug {
                    info: ({
                        "activeWindow": {
                            "caption": Workspace.activeWindow && Workspace.activeWindow.caption,
                            "resourceClass": Workspace.activeWindow && Workspace.activeWindow.resourceClass && Workspace.activeWindow.resourceClass.toString(),
                            "frameGeometry": {
                                "x": Workspace.activeWindow && Workspace.activeWindow.frameGeometry && Workspace.activeWindow.frameGeometry.x,
                                "y": Workspace.activeWindow && Workspace.activeWindow.frameGeometry && Workspace.activeWindow.frameGeometry.y,
                                "width": Workspace.activeWindow && Workspace.activeWindow.frameGeometry && Workspace.activeWindow.frameGeometry.width,
                                "height": Workspace.activeWindow && Workspace.activeWindow.frameGeometry && Workspace.activeWindow.frameGeometry.height
                            },
                            "zone": Workspace.activeWindow && Workspace.activeWindow.zone
                        },
                        "highlightedZone": highlightedZone,
                        "moving": moving,
                        "resizing": resizing,
                        "oldGeometry": Workspace.activeWindow && Workspace.activeWindow.oldGeometry,
                        "activeScreen": activeScreen && activeScreen.name,
                        "currentLayout": currentLayout,
                        "screenLayouts": screenLayouts
                    })
                    config: root.config
                }

                Repeater {
                    id: repeaterLayout

                    model: config.layouts

                    Components.Zones {
                        id: zones

                        config: root.config
                        currentLayout: root.currentLayout
                        highlightedZone: root.highlightedZone
                        layoutIndex: index
                        visible: index == root.currentLayout
                    }

                }

                Components.Selector {
                    id: zoneSelector

                    config: root.config
                    currentLayout: root.currentLayout
                    highlightedZone: root.highlightedZone
                }

            }

        }

    }

    PlasmaCore.Dialog {
        id: editorDialog

        function show() {
            // below the top panel, otherwise the bottom of the editor ends off the screen
            const screen = Workspace.clientArea(KWin.MaximizeArea, screenUnderCursor(), Workspace.currentDesktop);
            editorDialog.setX(screen.x);
            editorDialog.setY(screen.y);
            editorDialog.setWidth(screen.width);
            editorDialog.setHeight(screen.height);
            layoutEditor.ratio = screen.width / screen.height;
            editorDialog.visible = true;
            editorDialog.requestActivate();
            layoutEditor.open(config.layouts);
        }

        function hide() {
            editorDialog.visible = false;
        }

        title: "AutoZones Layout Editor"
        location: PlasmaCore.Types.Desktop
        type: PlasmaCore.Dialog.OnScreenDisplay
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.FramelessWindowHint
        hideOnWindowDeactivate: false
        visible: false
        outputOnly: false
        width: displaySize.width
        height: displaySize.height

        Item {
            width: editorDialog.width
            height: editorDialog.height

            Components.LayoutEditor {
                id: layoutEditor

                anchors.fill: parent
                onSave: (json) => {
                    saveLayouts(json);
                    currentLayout = Math.min(currentLayout, config.layouts.length - 1);
                    highlightedZone = -1;
                    Utils.osd(I18n.tr("Layouts saved", "Layout salvati"));
                }
                onCancel: editorDialog.hide()
            }
        }
    }

    Components.StickyWindows {
        // they keep their zone even if the new size no longer covers it
        onResizedTogether: (windows) => windows.forEach((w) => {
            if (w.zone >= 0)
                w.kept = true;

        })
    }

    Components.Shortcuts {
        onSaveCenterSize: {
            saveCenterSize(Workspace.activeWindow);
        }
        onToggleLayoutEditor: {
            editorDialog.show();
        }
        onCycleLayouts: {
            setCurrentLayout((currentLayout + 1) % config.layouts.length);
            highlightedZone = -1;
            Utils.osd(osdLayoutName());
        }
        onCycleLayoutsReversed: {
            setCurrentLayout((currentLayout - 1 + config.layouts.length) % config.layouts.length);
            highlightedZone = -1;
            Utils.osd(osdLayoutName());
        }
        onMoveActiveWindowToNextZone: {
            const client = Workspace.activeWindow;
            if (client.zone == -1)
                moveClientToClosestZone(client);

            const zonesLength = config.layouts[currentLayout].zones.length;
            moveClientToZone(client, (client.zone + 1) % zonesLength);
        }
        onMoveActiveWindowToPreviousZone: {
            const client = Workspace.activeWindow;
            if (client.zone == -1)
                moveClientToClosestZone(client);

            const zonesLength = config.layouts[currentLayout].zones.length;
            moveClientToZone(client, (client.zone - 1 + zonesLength) % zonesLength);
        }
        onToggleZoneOverlay: {
            if (!config.enableZoneOverlay)
                Utils.osd(I18n.tr("Zone overlay is disabled", "I riquadri delle zone sono disattivati"));
            else if (moving)
                showZoneOverlay = !showZoneOverlay;
            else
                Utils.osd(I18n.tr("The overlay can only be shown while moving a window", "Le zone si possono mostrare solo mentre sposti una finestra"));
        }
        onSwitchToNextWindowInCurrentZone: {
            switchWindowInZone(Workspace.activeWindow.zone, Workspace.activeWindow.layout);
        }
        onSwitchToPreviousWindowInCurrentZone: {
            switchWindowInZone(Workspace.activeWindow.zone, Workspace.activeWindow.layout, true);
        }
        onMoveActiveWindowToZone: {
            moveClientToZone(Workspace.activeWindow, zone);
        }
        onActivateLayout: {
            if (layout <= config.layouts.length - 1) {
                setCurrentLayout(layout);
                highlightedZone = -1;
                Utils.osd(osdLayoutName());
            } else {
                Utils.osd(`Layout ${layout + 1} ` + I18n.tr("does not exist", "non esiste"));
            }
        }
        onMoveActiveWindowUp: {
            moveClientToNeighbour(Workspace.activeWindow, "up");
        }
        onMoveActiveWindowDown: {
            moveClientToNeighbour(Workspace.activeWindow, "down");
        }
        onMoveActiveWindowLeft: {
            moveClientToNeighbour(Workspace.activeWindow, "left");
        }
        onMoveActiveWindowRight: {
            moveClientToNeighbour(Workspace.activeWindow, "right");
        }
        onSnapActiveWindow: {
            moveClientToClosestZone(Workspace.activeWindow);
        }
        onSnapAllWindows: {
            moveAllClientsToClosestZone();
        }
        onRestoreActiveWindow: {
            restoreWindowGeometry(Workspace.activeWindow);
        }
    }

    DBusCall {
        id: dbusCall

        function exec(service, path, method, arguments = []) {
            this.service = service;
            this.path = path;
            this.method = method;
            this.arguments = arguments;
            this.call();
        }

        Component.onCompleted: {
            Core.registerQMLComponent("dbusCall", dbusCall);
        }
    }

    // workspace connection
    Connections {
        function onCurrentDesktopChanged() {
            if (config.trackLayoutPerDesktop)
                currentLayout = getCurrentLayout();

        }

        function onWindowRemoved(client) {
            // closed while being dragged: its move never finishes
            if (client.move)
                restoreOpacity();

            if (client.normalWindow && !client.transient)
                scheduleRelayout(client.output);

        }

        function onWindowAdded(client) {
            connectSignals(client);
            chooseLaunchScreen(client);
            // check if client is in a zone application list
            const appZone = config.layouts[currentLayout].zones.findIndex((zone) => zone.applications && zone.applications.includes(client.resourceClass.toString()));
            if (appZone >= 0) {
                moveClientToZone(client, appZone);
                return;
            }
            // place the new window in a free zone, after its first geometry is settled
            if (client.launchScreen || (autoSnapOn() && canAutoPlace(client)) || canCenter(client)) {
                pendingWindows.push(client);
                autoPlaceTimer.restart();
                return;
            }

            // check if new window spawns in a zone
            if (client.zone == undefined || client.zone == -1)
                matchZone(client);

        }

        target: Workspace
    }

    Connections {
        //! still not working, hopefully it will at some point 😐
        function onConfigChanged() {
            loadSettings();
        }

        target: Options
    }

}
