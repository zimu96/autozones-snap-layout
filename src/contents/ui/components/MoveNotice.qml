import QtQuick
import QtQuick.Window as Quick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.kwin
import "../../code/i18n.mjs" as I18n

// Shown over a window that does not fit on its screen: says where it is about to go, and lets
// the user go there at once, choose another screen, or keep it here.
Item {
    id: root

    property var targets
    property var client: null
    property var from: null
    property var entries: []
    property string shown: ""
    property int remaining: 0
    property int side: 26
    signal chosen(var client, var screen)

    function offer(newClient, screen) {
        client = newClient;
        from = screen;
        remaining = 5000;
        shown = "";
        refresh(0);
    }

    function stay() {
        client = null;
        notice.visible = false;
    }

    function go(screen) {
        const c = client;
        stay();
        chosen(c, screen);
    }

    function label(entry) {
        return I18n.tr("Screen ", "Monitor ") + entry.where;
    }

    function refresh(elapsed) {
        const c = client;
        // closed, hidden or taken in hand by the user: nothing to offer any more
        if (!c || c.deleted || c.minimized || c.fullScreen || c.move || c.resize || c.output.name !== from.name) {
            stay();
            return;
        }
        // empty when a place has freed up here, or the other screens have filled up
        const list = targets(c, from);
        if (list.length === 0) {
            stay();
            return;
        }
        const key = list.map((e) => e.screen.name + e.icon).join();
        if (key !== shown) {
            shown = key;
            entries = list;
        }
        // the countdown waits while the pointer is on the notice
        if (!hover.hovered)
            remaining -= elapsed;

        if (remaining <= 0) {
            go(list[0].screen);
            return;
        }
        const g = c.frameGeometry;
        notice.x = Math.round(g.x + (g.width - notice.width) / 2);
        // on the title bar, as tall as it; windows that draw their own get it just inside the top
        const bar = c.clientGeometry.y - g.y;
        side = bar >= 16 ? Math.min(bar - 4, 26) : 26;
        notice.y = Math.round(bar >= 16 ? g.y + (bar - notice.height) / 2 : g.y + 4);
        notice.visible = true;
    }

    Timer {
        interval: 250
        running: root.client !== null
        repeat: true
        onTriggered: root.refresh(interval)
    }

    Quick.Window {
        id: notice

        transientParent: null
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.BypassWindowManagerHint
        color: "transparent"
        width: box.implicitWidth
        height: box.implicitHeight
        title: "AutoZones move notice"

        // one line: where and when, an arrow for each screen, stay here
        Rectangle {
            id: box

            anchors.fill: parent
            implicitWidth: line.implicitWidth + 16
            implicitHeight: root.side + 2
            radius: height / 2
            color: Kirigami.Theme.backgroundColor
            border.color: Kirigami.Theme.highlightColor
            border.width: 1

            HoverHandler {
                id: hover
            }

            Row {
                id: line

                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 12
                    rightPadding: 4
                    text: root.entries.length > 0 ? I18n.tr("To the screen ", "Vado sul monitor ") + root.entries[0].where + I18n.tr(" in ", " tra ") + Math.ceil(root.remaining / 1000) + " s" : ""
                }

                Repeater {
                    model: root.entries

                    PlasmaComponents.ToolButton {
                        required property var modelData

                        implicitWidth: root.side
                        implicitHeight: root.side
                        padding: 2
                        icon.name: modelData.icon
                        display: PlasmaComponents.AbstractButton.IconOnly
                        text: root.label(modelData)
                        onClicked: root.go(modelData.screen)
                    }
                }

                PlasmaComponents.ToolButton {
                    implicitWidth: root.side
                    implicitHeight: root.side
                    padding: 2
                    icon.name: "dialog-cancel"
                    display: PlasmaComponents.AbstractButton.IconOnly
                    text: I18n.tr("Stay here", "Resta qui")
                    onClicked: root.stay()
                }
            }
        }
    }
}
