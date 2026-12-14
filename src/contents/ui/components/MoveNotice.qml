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
        return I18n.tr("screen ", "monitor ") + entry.where;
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
        notice.y = Math.round(g.y + 48);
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

        Rectangle {
            id: box

            anchors.fill: parent
            implicitWidth: column.implicitWidth + 32
            implicitHeight: column.implicitHeight + 24
            radius: 10
            color: Kirigami.Theme.backgroundColor
            border.color: Kirigami.Theme.highlightColor
            border.width: 2

            HoverHandler {
                id: hover
            }

            Column {
                id: column

                anchors.centerIn: parent
                spacing: 10

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Kirigami.Icon {
                        width: 28
                        height: 28
                        source: root.entries.length > 0 ? root.entries[0].icon : ""
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Kirigami.Theme.textColor
                        font.pixelSize: 16
                        text: root.entries.length > 0 ? I18n.tr("Moving to the ", "Vado sul ") + root.label(root.entries[0]) + I18n.tr(" in ", " tra ") + Math.ceil(root.remaining / 1000) + " s" : ""
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Repeater {
                        model: root.entries

                        PlasmaComponents.Button {
                            required property var modelData
                            required property int index

                            icon.name: modelData.icon
                            // one other screen: just "go now"; several: one button each
                            text: root.entries.length === 1 ? I18n.tr("Go now", "Vai subito") : root.label(modelData)
                            onClicked: root.go(modelData.screen)
                        }
                    }

                    PlasmaComponents.Button {
                        icon.name: "dialog-cancel"
                        text: I18n.tr("Stay here", "Resta qui")
                        onClicked: root.stay()
                    }
                }
            }
        }
    }
}
