import QtQuick
import QtQuick.Window as Quick
import org.kde.kirigami as Kirigami
import org.kde.kwin
import "../../code/i18n.mjs" as I18n

// Small buttons next to minimize / maximize / close of the active window, one for each other
// screen, to send it there. KWin scripts cannot add buttons to the window decoration, so this is a tiny
// window kept over the title bar. Windows that draw their own title bar do not get it.
Item {
    id: root

    property var isOn
    property var isNeeded
    property var targets
    property var entries: []
    property string shown: ""
    property var target: null
    property bool wanted: false
    signal pressed(var client, var screen)

    function update() {
        const active = Workspace.activeWindow;
        // a click on the button itself must not lose the window it belongs to
        if (active && active.normalWindow)
            target = active;
        else if (active && active.desktopWindow)
            target = null;

        const c = target;
        const bar = c ? c.clientGeometry.y - c.frameGeometry.y : 0;
        if (!wanted || !c || c.deleted || c.minimized || c.fullScreen || c.move || c.resize || !c.moveableAcrossScreens || bar < 16 || !isNeeded(c)) {
            button.visible = false;
            return;
        }
        const size = Math.round(Math.min(bar - 4, 28));
        const list = targets(c);
        const key = list.map((e) => e.screen.name + e.icon).join();
        if (key !== shown) {
            shown = key;
            entries = list;
        }
        button.width = size * list.length;
        button.height = size;
        button.x = Math.round(c.frameGeometry.x + c.frameGeometry.width - bar * 3.4 - button.width);
        button.y = Math.round(c.frameGeometry.y + (bar - size) / 2);
        button.visible = true;
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.wanted = root.isOn()
    }

    Timer {
        interval: 200
        running: root.wanted || button.visible
        repeat: true
        onTriggered: root.update()
    }

    Quick.Window {
        id: button

        // without this a window declared inside an item with no window of its own never shows
        transientParent: null

        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.BypassWindowManagerHint
        color: "transparent"
        title: I18n.tr("Send to another screen", "Manda su un altro schermo")

        Row {
            Repeater {
                model: root.entries

                Rectangle {
                    required property var modelData

                    width: button.height
                    height: button.height
                    radius: width / 2
                    color: area.containsMouse ? Kirigami.Theme.highlightColor : "transparent"

                    Kirigami.Icon {
                        anchors.fill: parent
                        anchors.margins: 3
                        source: parent.modelData.icon
                    }

                    MouseArea {
                        id: area

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.pressed(root.target, parent.modelData.screen)
                    }
                }
            }
        }
    }
}
