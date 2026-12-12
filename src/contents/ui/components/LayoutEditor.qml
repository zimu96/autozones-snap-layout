import QtQuick
import org.kde.plasma.components as PlasmaComponents
import "../../code/i18n.mjs" as I18n

// Visual layout editor: zones are drawn as rectangles on a screen-shaped board.
// Coordinates are stored as percentages (0-100) of the screen, same as layoutsJson.
Rectangle {
    id: editor

    property var source: []
    property var layouts: []
    property int current: 0
    property int selected: -1
    property int step: 5
    property real ratio: 16 / 9
    property string errorText: ""

    signal save(string json)
    signal cancel()

    color: Qt.rgba(0, 0, 0, 0.75)
    focus: true

    Keys.onEscapePressed: cancel()
    Keys.onDeletePressed: deleteZone()

    function open(src) {
        layouts = JSON.parse(JSON.stringify(src));
        current = 0;
        selected = -1;
        errorText = "";
        forceActiveFocus();
    }

    function snap(v) {
        return Math.max(0, Math.min(100, Math.round(v / step) * step));
    }

    function copyLayouts() {
        return JSON.parse(JSON.stringify(layouts));
    }

    function zoneList() {
        return layouts.length > 0 ? layouts[current].zones : [];
    }

    function setName(name) {
        const l = copyLayouts();
        l[current].name = name;
        layouts = l;
    }

    function setAutoSnap(enabled) {
        const l = copyLayouts();
        l[current].autoSnap = enabled;
        layouts = l;
    }

    // same rule as the script, when the box was never touched
    function usedForSwitch(layout) {
        if (!layout)
            return false;
        if (layout.autoSwitch !== undefined)
            return layout.autoSwitch;
        const zones = layout.zones;
        return zones.every((z) => z.y === 0 && z.height === 100) || zones.every((z) => z.x === 0 && z.width === 100) || zones.every((z) => z.width === zones[0].width && z.height === zones[0].height);
    }

    function setAutoSwitch(enabled) {
        const l = copyLayouts();
        l[current].autoSwitch = enabled;
        layouts = l;
    }

    function updateZone(index, zone) {
        const l = copyLayouts();
        l[current].zones[index] = zone;
        layouts = l;
    }

    function addZone(zone) {
        const l = copyLayouts();
        l[current].zones.push(zone);
        layouts = l;
        selected = l[current].zones.length - 1;
    }

    function deleteZone() {
        if (selected < 0 || layouts.length === 0)
            return;
        const l = copyLayouts();
        l[current].zones.splice(selected, 1);
        layouts = l;
        selected = -1;
    }

    function addLayout() {
        const l = copyLayouts();
        l.push({
            "name": "Layout " + (l.length + 1),
            "padding": 0,
            "zones": [
                { "x": 0, "y": 0, "width": 50, "height": 100 },
                { "x": 50, "y": 0, "width": 50, "height": 100 }
            ]
        });
        layouts = l;
        current = l.length - 1;
        selected = -1;
    }

    function duplicateLayout() {
        const l = copyLayouts();
        const copy = JSON.parse(JSON.stringify(l[current]));
        copy.name += " (copia)";
        l.push(copy);
        layouts = l;
        current = l.length - 1;
        selected = -1;
    }

    function deleteLayout() {
        if (layouts.length <= 1) {
            errorText = I18n.tr("At least one layout is needed.", "Serve almeno un layout.");
            return;
        }
        const l = copyLayouts();
        l.splice(current, 1);
        layouts = l;
        current = Math.max(0, current - 1);
        selected = -1;
    }

    function switchLayout(delta) {
        if (layouts.length === 0)
            return;
        current = (current + delta + layouts.length) % layouts.length;
        selected = -1;
    }

    function validate() {
        for (let i = 0; i < layouts.length; i++) {
            if (!layouts[i].name || layouts[i].name.trim() === "")
                return I18n.tr("Layout ", "Il layout ") + (i + 1) + I18n.tr(" has no name.", " non ha un nome.");
            if (!layouts[i].zones || layouts[i].zones.length === 0)
                return I18n.tr("Layout \"", "Il layout \"") + layouts[i].name + I18n.tr("\" has no zones.", "\" non ha zone.");
        }
        return "";
    }

    function trySave() {
        const err = validate();
        if (err !== "") {
            errorText = err;
            return;
        }
        save(JSON.stringify(layouts));
        errorText = "Salvato.";
    }

    // all the layouts, as in the menu at the top of the screen: click one to change it
    Flow {
        id: strip

        readonly property int tileWidth: 150
        readonly property int tiles: editor.layouts.length + 1

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 20
        width: Math.min(tiles * (tileWidth + spacing), editor.width - 40)
        spacing: 12

        Repeater {
            model: editor.layouts

            delegate: Column {
                id: tile

                required property var modelData
                required property int index

                spacing: 4

                Rectangle {
                    width: strip.tileWidth
                    height: width / editor.ratio
                    radius: 8
                    color: Qt.rgba(0.18, 0.18, 0.18, 1)
                    border.width: tile.index === editor.current ? 3 : 1
                    border.color: tile.index === editor.current ? "#4ab0ff" : Qt.rgba(1, 1, 1, 0.35)

                    Item {
                        anchors.fill: parent
                        anchors.margins: 6

                        Repeater {
                            model: tile.modelData.zones

                            delegate: Rectangle {
                                required property var modelData

                                x: modelData.x / 100 * parent.width + 1
                                y: modelData.y / 100 * parent.height + 1
                                width: modelData.width / 100 * parent.width - 2
                                height: modelData.height / 100 * parent.height - 2
                                radius: 3
                                color: tile.index === editor.current ? Qt.rgba(0.3, 0.7, 1, 0.6) : Qt.rgba(1, 1, 1, 0.3)
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            editor.current = tile.index;
                            editor.selected = -1;
                            editor.forceActiveFocus();
                        }
                    }
                }

                Text {
                    width: strip.tileWidth
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    color: "white"
                    text: tile.modelData.name
                }
            }
        }

        Rectangle {
            width: strip.tileWidth
            height: width / editor.ratio
            radius: 8
            color: "transparent"
            border.color: "#4ab0ff"
            border.width: 2

            Text {
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                color: "white"
                font.pixelSize: 15
                text: I18n.tr("+\nAdd layout", "+\nAggiungi layout")
            }

            MouseArea {
                anchors.fill: parent
                onClicked: editor.addLayout()
            }
        }
    }

    // actions on the chosen layout
    Row {
        id: topBar

        anchors.top: strip.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 16
        spacing: 8

        PlasmaComponents.Label {
            anchors.verticalCenter: parent.verticalCenter
            color: "white"
            text: I18n.tr("Name:", "Nome:")
        }
        PlasmaComponents.TextField {
            width: 240
            text: editor.layouts.length > 0 ? editor.layouts[editor.current].name : ""
            onEditingFinished: editor.setName(text)
        }
        PlasmaComponents.Button {
            text: I18n.tr("Add zone", "Aggiungi zona")
            onClicked: editor.addZone({ "x": 25, "y": 25, "width": 50, "height": 50 })
        }
        PlasmaComponents.Button {
            text: I18n.tr("Duplicate layout", "Duplica layout")
            onClicked: editor.duplicateLayout()
        }
        PlasmaComponents.Button {
            text: I18n.tr("Delete layout", "Elimina layout")
            onClicked: editor.deleteLayout()
        }
        PlasmaComponents.Button {
            text: I18n.tr("Delete zone", "Elimina zona")
            enabled: editor.selected >= 0
            onClicked: editor.deleteZone()
        }
        PlasmaComponents.Button {
            text: I18n.tr("Copy text", "Copia testo")
            onClicked: {
                clip.text = JSON.stringify(editor.layouts, null, 2);
                clip.selectAll();
                clip.copy();
                editor.errorText = I18n.tr("Layout text copied to the clipboard.", "Testo dei layout copiato negli appunti.");
            }
        }
        PlasmaComponents.Button {
            text: I18n.tr("Save", "Salva")
            onClicked: editor.trySave()
        }
        PlasmaComponents.Button {
            text: I18n.tr("Close", "Chiudi")
            onClicked: editor.cancel()
        }
    }

    TextEdit {
        id: clip

        visible: false
    }

    PlasmaComponents.CheckBox {
        id: autoSnapBox

        anchors.top: topBar.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: -switchBox.width / 2 - 12
        anchors.topMargin: 8
        text: I18n.tr("Automatically snap new windows with this layout", "Snap automatico delle nuove finestre con questo layout")
        checked: editor.layouts.length > 0 && editor.layouts[editor.current].autoSnap !== false
        onClicked: editor.setAutoSnap(checked)
    }

    PlasmaComponents.CheckBox {
        id: switchBox

        anchors.verticalCenter: autoSnapBox.verticalCenter
        anchors.left: autoSnapBox.right
        anchors.leftMargin: 24
        text: I18n.tr("Use for automatic layout switching", "Usa per il cambio automatico di layout")
        checked: editor.layouts.length > 0 && editor.usedForSwitch(editor.layouts[editor.current])
        onClicked: editor.setAutoSwitch(checked)
    }

    // the screen-shaped board
    Rectangle {
        id: board

        readonly property real maxW: editor.width * 0.9
        readonly property real maxH: (editor.height - y - 90)

        width: Math.min(maxW, maxH * editor.ratio)
        height: width / editor.ratio
        x: (editor.width - width) / 2
        y: autoSnapBox.y + autoSnapBox.height + 16
        color: Qt.rgba(0.12, 0.12, 0.12, 1)
        border.color: Qt.rgba(1, 1, 1, 0.4)
        border.width: 2

        // grid lines every `step` percent
        Repeater {
            model: Math.floor(100 / editor.step) - 1
            Rectangle {
                required property int index
                x: 0
                width: board.width
                height: 1
                y: (index + 1) * editor.step / 100 * board.height
                color: Qt.rgba(1, 1, 1, 0.06)
            }
        }
        Repeater {
            model: Math.floor(100 / editor.step) - 1
            Rectangle {
                required property int index
                y: 0
                height: board.height
                width: 1
                x: (index + 1) * editor.step / 100 * board.width
                color: Qt.rgba(1, 1, 1, 0.06)
            }
        }

        // drag on empty board to create a zone
        MouseArea {
            id: createArea

            property point startPoint
            property bool creating: false
            property real curX: 0
            property real curY: 0

            anchors.fill: parent
            onPressed: (mouse) => {
                editor.selected = -1;
                editor.forceActiveFocus();
                startPoint = Qt.point(mouse.x, mouse.y);
                creating = true;
                curX = mouse.x;
                curY = mouse.y;
            }
            onPositionChanged: (mouse) => {
                if (creating) {
                    curX = mouse.x;
                    curY = mouse.y;
                }
            }
            onReleased: {
                if (!creating)
                    return;
                creating = false;
                const x0 = Math.min(startPoint.x, curX) / board.width * 100;
                const y0 = Math.min(startPoint.y, curY) / board.height * 100;
                const x1 = Math.max(startPoint.x, curX) / board.width * 100;
                const y1 = Math.max(startPoint.y, curY) / board.height * 100;
                const x = editor.snap(x0);
                const y = editor.snap(y0);
                const w = editor.snap(x1) - x;
                const h = editor.snap(y1) - y;
                if (w >= editor.step && h >= editor.step)
                    editor.addZone({ "x": x, "y": y, "width": w, "height": h });
            }
        }

        // preview while creating a zone
        Rectangle {
            visible: createArea.creating
            x: Math.min(createArea.startPoint.x, createArea.curX)
            y: Math.min(createArea.startPoint.y, createArea.curY)
            width: Math.abs(createArea.curX - createArea.startPoint.x)
            height: Math.abs(createArea.curY - createArea.startPoint.y)
            color: Qt.rgba(0.3, 0.7, 1, 0.3)
            border.color: "#4ab0ff"
            border.width: 2
        }

        // existing zones
        Repeater {
            model: editor.zoneList()

            delegate: Rectangle {
                id: zoneRect

                required property var modelData
                required property int index

                property real ox: 0
                property real oy: 0
                property real ow: 0
                property real oh: 0
                property point grabStart
                property bool moving: false
                property bool resizing: false

                x: (modelData.x + ox) / 100 * board.width
                y: (modelData.y + oy) / 100 * board.height
                width: (modelData.width + ow) / 100 * board.width
                height: (modelData.height + oh) / 100 * board.height

                color: index === editor.selected ? Qt.rgba(0.2, 0.6, 1, 0.55) : Qt.rgba(1, 1, 1, 0.22)
                border.color: index === editor.selected ? "#8fd0ff" : "white"
                border.width: 2

                Text {
                    anchors.centerIn: parent
                    text: (zoneRect.index + 1) + "  " + Math.round(zoneRect.modelData.width) + "×" + Math.round(zoneRect.modelData.height)
                    color: "white"
                    font.pixelSize: 14
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: (mouse) => {
                        editor.selected = zoneRect.index;
                        editor.forceActiveFocus();
                        zoneRect.grabStart = mapToItem(board, mouse.x, mouse.y);
                        zoneRect.moving = true;
                    }
                    onPositionChanged: (mouse) => {
                        if (!zoneRect.moving)
                            return;
                        const p = mapToItem(board, mouse.x, mouse.y);
                        zoneRect.ox = (p.x - zoneRect.grabStart.x) / board.width * 100;
                        zoneRect.oy = (p.y - zoneRect.grabStart.y) / board.height * 100;
                    }
                    onReleased: {
                        if (!zoneRect.moving)
                            return;
                        zoneRect.moving = false;
                        const z = zoneRect.modelData;
                        const w = z.width;
                        const h = z.height;
                        const nx = Math.max(0, Math.min(100 - w, editor.snap(z.x + zoneRect.ox)));
                        const ny = Math.max(0, Math.min(100 - h, editor.snap(z.y + zoneRect.oy)));
                        zoneRect.ox = 0;
                        zoneRect.oy = 0;
                        editor.updateZone(zoneRect.index, { "x": nx, "y": ny, "width": w, "height": h });
                    }
                }

                // bottom-right corner handle
                Rectangle {
                    width: 16
                    height: 16
                    x: parent.width - 16
                    y: parent.height - 16
                    color: "#8fd0ff"
                    border.color: "white"

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeFDiagCursor
                        property point grabStart
                        onPressed: (mouse) => {
                            editor.selected = zoneRect.index;
                            editor.forceActiveFocus();
                            grabStart = mapToItem(board, mouse.x, mouse.y);
                            zoneRect.resizing = true;
                        }
                        onPositionChanged: (mouse) => {
                            if (!zoneRect.resizing)
                                return;
                            const p = mapToItem(board, mouse.x, mouse.y);
                            zoneRect.ow = (p.x - grabStart.x) / board.width * 100;
                            zoneRect.oh = (p.y - grabStart.y) / board.height * 100;
                        }
                        onReleased: {
                            if (!zoneRect.resizing)
                                return;
                            zoneRect.resizing = false;
                            const z = zoneRect.modelData;
                            const w = Math.max(editor.step, Math.min(100 - z.x, editor.snap(z.width + zoneRect.ow)));
                            const h = Math.max(editor.step, Math.min(100 - z.y, editor.snap(z.height + zoneRect.oh)));
                            zoneRect.ow = 0;
                            zoneRect.oh = 0;
                            editor.updateZone(zoneRect.index, { "x": z.x, "y": z.y, "width": w, "height": h });
                        }
                    }
                }
            }
        }

    }

    // status and hints
    Column {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 20
        spacing: 6

        PlasmaComponents.Label {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#ff8080"
            text: editor.errorText
        }
        PlasmaComponents.Label {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "white"
            text: I18n.tr("Drag on the background to create a zone · drag a zone to move it · drag its corner to resize · Del deletes · Esc closes · grid ", "Trascina sullo sfondo per creare una zona · trascina una zona per spostarla · trascina l'angolo per ridimensionarla · Canc elimina · Esc chiude · griglia ") + editor.step + "%"
        }
    }
}
