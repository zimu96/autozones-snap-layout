/*
 Sticky Window Snapping, built into AutoZones Snap Layout.

 Copyright (C) 2024 Toni Dietze <sticky-window-snapping@derflupp.e4ward.com>
 Original KWin script "Sticky Window Snapping" 2.0.1, licensed under the GNU GPL
 version 2 or (at your option) any later version; see LICENSE-sticky-gpl-2.0.txt.
 Ported to a QML component of this GPL-3.0 script in 2026.
*/
import QtQuick
import org.kde.kwin

Item {
    id: sticky

    // windows whose size was changed together by one resize
    signal resizedTogether(var windows)

    property var opts: ({})
    property var snaps: []
    property var ignoreds: []
    property bool temporarilyOff: false
    property bool firstClientStepUserMovedResized: false
    property var resizedClientInfo: null

    function loadConfig() {
        opts.enabled = String(KWin.readConfig("stickyEnabled", true)) === "true";
        opts.ignoreMaximized = String(KWin.readConfig("stickyIgnoreMaximized", true)) === "true";
        opts.ignoreMinimized = String(KWin.readConfig("stickyIgnoreMinimized", false)) === "true";
        opts.ignoreShaded = String(KWin.readConfig("stickyIgnoreShaded", true)) === "true";
        opts.ignoreNoncurrentDesktops = String(KWin.readConfig("stickyIgnoreOtherDesktops", true)) === "true";
        opts.ignoreBorderOfClientArea = String(KWin.readConfig("stickyIgnoreScreenBorder", true)) === "true";
        opts.liveUpdate = String(KWin.readConfig("stickyLiveUpdate", true)) === "true";
        opts.shakeEnabled = String(KWin.readConfig("stickyShakeEnabled", true)) === "true";
        opts.opacityOfSnapped = 0.01 * Number(KWin.readConfig("stickyOpacitySnapped", 80));
        opts.opacityOfUnaffected = 0.01 * Number(KWin.readConfig("stickyOpacityOthers", 20));
        opts.shakeThreshold = Number(KWin.readConfig("stickyShakeThreshold", 200));
        opts.shakeTurns = Number(KWin.readConfig("stickyShakeTurns", 4));
        opts.threshold = Number(KWin.readConfig("stickyThreshold", 0));
        opts.offsetX = Number(KWin.readConfig("stickyOffsetX", 0));
        opts.offsetY = Number(KWin.readConfig("stickyOffsetY", 0));
    }

    function connectWindow(client) {
        if (!client || client.specialWindow)
            return;

        link(client.interactiveMoveResizeStarted, () => interactiveMoveResizeStarted(client));
        link(client.interactiveMoveResizeStepped, (rect) => interactiveMoveResizeStepped(client, rect));
        link(client.interactiveMoveResizeFinished, () => interactiveMoveResizeFinished(client));
    }

    function onCurrentDesktop(w) {
        return w.onAllDesktops || w.desktops.some((d) => d.id === Workspace.currentDesktop.id);
    }

    function interactiveMoveResizeStarted(client) {
        function addIgnored(client) {
            if (opts.opacityOfUnaffected === 1) return;
            var ignored = {
                client: client,
                opacity: 1,
                originalOpacity: client.opacity
            };
            if (!opts.liveUpdate) {
                ignored.opacity = opts.opacityOfUnaffected;
                client.opacity *= opts.opacityOfUnaffected;
            }
            ignoreds.push(ignored);
        }

        loadConfig();
        if (!opts.enabled || temporarilyOff || !client.resize) return;
        snaps.length = 0;
        ignoreds.length = 0;
        firstClientStepUserMovedResized = true;
        var g1 = client.frameGeometry;
        var l1 = g1.x;
        var r1 = g1.width + l1;
        var t1 = g1.y;
        var b1 = g1.height + t1;
        var l1IsSticky = true;
        var r1IsSticky = true;
        var t1IsSticky = true;
        var b1IsSticky = true;
        if (opts.ignoreBorderOfClientArea) {
            var clientArea = Workspace.clientArea(KWin.PlacementArea, client);
            l1IsSticky = Math.abs(clientArea.x                     - l1) > opts.threshold;
            r1IsSticky = Math.abs(clientArea.x + clientArea.width  - r1) > opts.threshold;
            t1IsSticky = Math.abs(clientArea.y                     - t1) > opts.threshold;
            b1IsSticky = Math.abs(clientArea.y + clientArea.height - b1) > opts.threshold;
        }
        resizedClientInfo = { lOrig : l1   , rOrig : r1   , tOrig : t1   , bOrig : b1
                            , lMoved: false, rMoved: false, tMoved: false, bMoved: false
                            , wShake: {count: 0, direction: 0, val: g1.width , turnVal: g1.width }
                            , hShake: {count: 0, direction: 0, val: g1.height, turnVal: g1.height} };
        var clients = Workspace.stackingOrder;
        for (var i = 0; i < clients.length; i++) {
            var c = clients[i];
            var g2 = c.frameGeometry;
            var l2 = g2.x;
            var r2 = g2.width + l2;
            var t2 = g2.y;
            var b2 = g2.height + t2;

            // filter invisible unaffected windows
            if (c == client) continue;  // eslint-disable-line eqeqeq
            if (c.specialWindow) continue;
            if (!String(c.resourceClass) && c.pid <= 0) continue;  // the plugin's own buttons
            if (opts.ignoreNoncurrentDesktops && !onCurrentDesktop(c)) continue;
            if (c.output !== client.output) continue;
            if (opts.ignoreMinimized && c.minimized) continue;
            if (c.activities.length !== 0 && c.activities.indexOf(Workspace.currentActivity) === -1) continue;

            // filter potentially visible unaffected windows
            if (  c.fullScreen
               || opts.ignoreShaded && c.shade
               || opts.ignoreMaximized && rectEquals(g2, Workspace.clientArea(KWin.MaximizeArea, c))
            ) {
                addIgnored(c);
                continue;
            }

            var lrDist = Math.abs(l1 - r2 - opts.offsetX);
            var llDist = Math.abs(l1 - l2                 );
            var rlDist = Math.abs(r1 - l2 + opts.offsetX);
            var rrDist = Math.abs(r1 - r2                 );
            var tbDist = Math.abs(t1 - b2 - opts.offsetY);
            var ttDist = Math.abs(t1 - t2                 );
            var btDist = Math.abs(b1 - t2 + opts.offsetY);
            var bbDist = Math.abs(b1 - b2                 );
            var snap = {
                lr:  l1IsSticky  &&  lrDist <= opts.threshold  &&  lrDist < llDist,
                ll:  l1IsSticky  &&  llDist <= opts.threshold  &&  llDist < lrDist,
                rl:  r1IsSticky  &&  rlDist <= opts.threshold  &&  rlDist < rrDist,
                rr:  r1IsSticky  &&  rrDist <= opts.threshold  &&  rrDist < rlDist,
                tb:  t1IsSticky  &&  tbDist <= opts.threshold  &&  tbDist < ttDist,
                tt:  t1IsSticky  &&  ttDist <= opts.threshold  &&  ttDist < tbDist,
                bt:  b1IsSticky  &&  btDist <= opts.threshold  &&  btDist < bbDist,
                bb:  b1IsSticky  &&  bbDist <= opts.threshold  &&  bbDist < btDist,
                client: c,
                minimizeWhenFinished: false,
                opacity: 1,
                originalOpacity: c.opacity,
                originalGeometry: rectCopy(g2),
                requestedGeometry: rectCopy(g2)
            };
            if (snap.lr || snap.ll || snap.rl || snap.rr || snap.tb || snap.tt || snap.bt || snap.bb) {
                if (!opts.liveUpdate) {
                    if (c.minimized) {
                        snap.minimizeWhenFinished = true;
                        c.minimized = false;
                    }
                    snap.opacity = opts.opacityOfSnapped;
                    c.opacity *= opts.opacityOfSnapped;
                }
                snaps.push(snap);
            } else {
                addIgnored(c);
            }
        }
    }

    function finish(client, abort) {
        temporarilyOff = false;
        if (resizedClientInfo === null) return;
        firstClientStepUserMovedResized = false;
        if (!abort && snaps.length > 0)
            resizedTogether([client].concat(snaps.map(function(s) { return s.client; })));
        for (var i = 0; i < snaps.length; ++i) {
            if (snaps[i].minimizeWhenFinished) {
                snaps[i].client.minimized = true;
            }
            if (snaps[i].opacity !== 1) {
                snaps[i].client.opacity = snaps[i].originalOpacity;
            }
            if (abort) {
                snaps[i].client.frameGeometry = snaps[i].originalGeometry;
            }
        }
        snaps.length = 0;
        for (i = 0; i < ignoreds.length; ++i) {
            if (ignoreds[i].opacity !== 1) {
                ignoreds[i].client.opacity = ignoreds[i].originalOpacity;
            }
        }
        ignoreds.length = 0;
        resizedClientInfo = null;
    }

    function updateShake(shake, val) {
        if (shake.turnVal < val) {
            if (shake.val < val)
                shake.val = val;
        } else if (shake.turnVal > val) {
            if (shake.val > val)
                shake.val = val;
        }
        var distance = shake.val - val;
        var direction = Math.sign(distance);
        if (direction !== shake.direction && Math.abs(distance) >= opts.shakeThreshold) {
            shake.turnVal = shake.val;
            shake.val = val;
            shake.count += 1;
            shake.direction = direction;
        }
        return opts.shakeEnabled && shake.count >= opts.shakeTurns;
    }

    function interactiveMoveResizeStepped(client, rect) {
        if (resizedClientInfo === null) return;
        if (!client.resize) return;

        if (  updateShake(resizedClientInfo.wShake, rect.width)
           || updateShake(resizedClientInfo.hShake, rect.height)) {
            finish(client, true);
            return;
        }

        if (opts.liveUpdate)
            clientResized(client, rect);

        firstClientStepUserMovedResized = false;
    }

    function interactiveMoveResizeFinished(client) {
        finish(client, false);
    }

    function clientResized(client, rect) {
        resizedClientInfo.lMoved = resizedClientInfo.lMoved || resizedClientInfo.lOrig !== rect.x;
        resizedClientInfo.rMoved = resizedClientInfo.rMoved || resizedClientInfo.rOrig !== rect.x + rect.width;
        resizedClientInfo.tMoved = resizedClientInfo.tMoved || resizedClientInfo.tOrig !== rect.y;
        resizedClientInfo.bMoved = resizedClientInfo.bMoved || resizedClientInfo.bOrig !== rect.y + rect.height;
        for (var i = 0; i < snaps.length; ++i) {
            var s = snaps[i];
            var og = s.originalGeometry;
            var g = rectCopy(og);
            if (resizedClientInfo.lMoved && s.lr) moveRto(g, rect.x               - opts.offsetX);
            if (resizedClientInfo.lMoved && s.ll) moveLto(g, rect.x                               );
            if (resizedClientInfo.rMoved && s.rl) moveLto(g, rect.x + rect.width  + opts.offsetX);
            if (resizedClientInfo.rMoved && s.rr) moveRto(g, rect.x + rect.width                  );
            if (resizedClientInfo.tMoved && s.tb) moveBto(g, rect.y               - opts.offsetY);
            if (resizedClientInfo.tMoved && s.tt) moveTto(g, rect.y                               );
            if (resizedClientInfo.bMoved && s.bt) moveTto(g, rect.y + rect.height + opts.offsetY);
            if (resizedClientInfo.bMoved && s.bb) moveBto(g, rect.y + rect.height                 );
            if (setGeometry(s, g, s.lr || s.rr, s.tb || s.bb)) {
                if (!s.minimizeWhenFinished && s.client.minimized) {
                    s.minimizeWhenFinished = true;
                    s.client.minimized = false;
                }
                if (s.opacity !== opts.opacityOfSnapped) {
                    s.opacity        = opts.opacityOfSnapped;
                    s.client.opacity = opts.opacityOfSnapped * s.originalOpacity;
                }
            } else if (firstClientStepUserMovedResized) {
                if (snaps[i].opacity !== opts.opacityOfUnaffected) {
                    snaps[i].opacity        = opts.opacityOfUnaffected;
                    snaps[i].client.opacity = opts.opacityOfUnaffected * snaps[i].originalOpacity;
                }
            }
        }
        if (firstClientStepUserMovedResized) {
            for (i = 0; i < ignoreds.length; ++i) {
                if (ignoreds[i].opacity !== opts.opacityOfUnaffected) {
                    ignoreds[i].opacity        = opts.opacityOfUnaffected;
                    ignoreds[i].client.opacity = opts.opacityOfUnaffected * ignoreds[i].originalOpacity;
                }
            }
        }
    }

    function moveLto(rect, x) {
        rect.width += rect.x - x;
        rect.x = x;
    }

    function moveRto(rect, x) {
        rect.width = x - rect.x;
    }

    function moveTto(rect, y) {
        rect.height += rect.y - y;
        rect.y = y;
    }

    function moveBto(rect, y) {
        rect.height = y - rect.y;
    }

    function rectCopy(rect) {
        return { x     : rect.x
               , y     : rect.y
               , width : rect.width
               , height: rect.height };
    }

    function rectEquals(a, b) {
        return a.x      === b.x
            && a.y      === b.y
            && a.width  === b.width
            && a.height === b.height;
    }

    /* Rename properties of QSize to `w` and `h`.
     *
     * The property names of QSize changed with KWin 5.22.
     */
    function sanitizeQSize(size) {
        if ("width" in size && "height" in size) {  // KWin ≥ 5.22
            return {w: size.width, h: size.height};
        } else if ("w" in size && "h" in size) {    // KWin < 5.22
            return size;
        } else {
            throw new Error("sanitizeQSize: Argument does not have the expected properties.");
        }
    }

    /* returns true if the client’s geometry is changed, otherwise returns false */
    function setGeometry(snap, geometry, pinRightInsteadLeft, pinBottomInsteadTop) {
        var client = snap.client;
        var oldGeometry = snap.originalGeometry;
        var minSize = {
            w: Math.max(sanitizeQSize(client.minSize).w, Math.min(50, oldGeometry.width)),
            h: Math.max(sanitizeQSize(client.minSize).h, Math.min(50, oldGeometry.height))
        };

        function applySizeConstraints() {
            var old = geometry.width;
            if (geometry.width  <        minSize.w) geometry.width  =        minSize.w;
            if (geometry.width  > client.maxSize.w) geometry.width  = client.maxSize.w;
            if (pinRightInsteadLeft) geometry.x = geometry.x + old - geometry.width;

            old = geometry.height;
            if (geometry.height <        minSize.h) geometry.height =        minSize.h;
            if (geometry.height > client.maxSize.h) geometry.height = client.maxSize.h;
            if (pinBottomInsteadTop) geometry.y = geometry.y + old - geometry.height;
        }

        applySizeConstraints();
        var ca = Workspace.clientArea(KWin.PlacementArea, client);
        // each updated border position is restricted to the client area except it already lies outside of it
        var left   = Math.min(ca.x, oldGeometry.x);
        var top    = Math.min(ca.y, oldGeometry.y);
        var right  = Math.max(ca.x + ca.width , oldGeometry.x + oldGeometry.width );
        var bottom = Math.max(ca.y + ca.height, oldGeometry.y + oldGeometry.height);
        if (geometry.x                   < left  ) { moveLto(geometry, left  ); pinRightInsteadLeft = false; }
        if (geometry.y                   < top   ) { moveTto(geometry, top   ); pinBottomInsteadTop = false; }
        if (geometry.x + geometry.width  > right ) { moveRto(geometry, right ); pinRightInsteadLeft = true;  }
        if (geometry.y + geometry.height > bottom) { moveBto(geometry, bottom); pinBottomInsteadTop = true;  }
        applySizeConstraints();

        if (rectEquals(snap.requestedGeometry, geometry)) {
            return false;
        } else {
            snap.requestedGeometry = geometry;
            client.frameGeometry = geometry;
            return true;
        }
    }

    // see main.qml: a switched off script must not stay connected to the windows
    property var links: []

    function link(signal, handler) {
        signal.connect(handler);
        links.push([signal, handler]);
    }

    Component.onDestruction: links.forEach(([signal, handler]) => {
        try {
            signal.disconnect(handler);
        } catch (error) {
            // the window is already gone
        }
    })

    Component.onCompleted: {
        loadConfig();
        Workspace.stackingOrder.forEach(connectWindow);
    }

    Connections {
        function onWindowAdded(client) {
            connectWindow(client);
        }

        function onWindowRemoved(client) {
            snaps = snaps.filter((s) => s.client !== client);
            ignoreds = ignoreds.filter((s) => s.client !== client);
        }

        target: Workspace
    }

    ShortcutHandler {
        name: "AutoZones: Sticky windows off for this resize"
        text: "AutoZones: Sticky windows off for this resize"
        onActivated: temporarilyOff = !temporarilyOff
    }
}
