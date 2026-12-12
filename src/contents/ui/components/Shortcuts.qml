import QtQuick
import org.kde.kwin
import "../../code/i18n.mjs" as I18n

Item {
    signal toggleLayoutEditor()
    signal saveCenterSize()
    signal cycleLayouts()
    signal cycleLayoutsReversed()
    signal moveActiveWindowToNextZone()
    signal moveActiveWindowToPreviousZone()
    signal toggleZoneOverlay()
    signal switchToNextWindowInCurrentZone()
    signal switchToPreviousWindowInCurrentZone()
    signal moveActiveWindowToZone(int zone)
    signal activateLayout(int layout)
    signal moveActiveWindowUp()
    signal moveActiveWindowDown()
    signal moveActiveWindowLeft()
    signal moveActiveWindowRight()
    signal snapActiveWindow()
    signal snapAllWindows()
    signal restoreActiveWindow()

    ShortcutHandler {
        name: "AutoZones: Edit layouts (visual)"
        text: "AutoZones: " + I18n.tr("Edit layouts (visual)", "Modifica i layout (visuale)")
        sequence: "Ctrl+Alt+L"
        onActivated: {
            toggleLayoutEditor();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Use active window size for centred windows"
        text: "AutoZones: " + I18n.tr("Use active window size for centred windows", "Usa la grandezza della finestra attiva per quelle al centro")
        sequence: "Ctrl+Alt+S"
        onActivated: {
            saveCenterSize();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Cycle layouts"
        text: "AutoZones: " + I18n.tr("Cycle layouts", "Passa al layout successivo")
        sequence: "Ctrl+Alt+D"
        onActivated: {
            cycleLayouts();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Cycle layouts (reversed)"
        text: "AutoZones: " + I18n.tr("Cycle layouts (reversed)", "Passa al layout precedente")
        sequence: "Ctrl+Alt+Shift+D"
        onActivated: {
            cycleLayoutsReversed();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window to next zone"
        text: "AutoZones: " + I18n.tr("Move active window to next zone", "Sposta la finestra nella zona successiva")
        sequence: "Ctrl+Alt+Right"
        onActivated: {
            moveActiveWindowToNextZone();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window to previous zone"
        text: "AutoZones: " + I18n.tr("Move active window to previous zone", "Sposta la finestra nella zona precedente")
        sequence: "Ctrl+Alt+Left"
        onActivated: {
            moveActiveWindowToPreviousZone();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Toggle zone overlay"
        text: "AutoZones: " + I18n.tr("Toggle zone overlay", "Mostra o nascondi le zone")
        sequence: "Ctrl+Alt+C"
        onActivated: {
            toggleZoneOverlay();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Switch to next window in current zone"
        text: "AutoZones: " + I18n.tr("Switch to next window in current zone", "Finestra successiva nella zona")
        sequence: "Ctrl+Alt+Up"
        onActivated: {
            switchToNextWindowInCurrentZone();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Switch to previous window in current zone"
        text: "AutoZones: " + I18n.tr("Switch to previous window in current zone", "Finestra precedente nella zona")
        sequence: "Ctrl+Alt+Down"
        onActivated: {
            switchToPreviousWindowInCurrentZone();
        }
    }

    Repeater {
        model: [1, 2, 3, 4, 5, 6, 7, 8, 9]

        delegate: Item {
            ShortcutHandler {
                name: "AutoZones: Move active window to zone " + modelData
                text: "AutoZones: " + I18n.tr("Move active window to zone ", "Sposta la finestra nella zona ") + modelData
                sequence: "Ctrl+Alt+Num+" + modelData
                onActivated: {
                    moveActiveWindowToZone(modelData - 1);
                }
            }

        }

    }

    Repeater {
        model: [1, 2, 3, 4, 5, 6, 7, 8, 9]

        delegate: Item {
            ShortcutHandler {
                name: "AutoZones: Activate layout " + modelData
                text: "AutoZones: " + I18n.tr("Activate layout ", "Attiva il layout ") + modelData
                sequence: "Meta+Num+" + modelData
                onActivated: {
                    activateLayout(modelData - 1);
                }
            }

        }

    }

    ShortcutHandler {
        name: "AutoZones: Move active window up"
        text: "AutoZones: " + I18n.tr("Move active window up", "Sposta la finestra in alto")
        sequence: "Meta+Up"
        onActivated: {
            moveActiveWindowUp();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window down"
        text: "AutoZones: " + I18n.tr("Move active window down", "Sposta la finestra in basso")
        sequence: "Meta+Down"
        onActivated: {
            moveActiveWindowDown();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window left"
        text: "AutoZones: " + I18n.tr("Move active window left", "Sposta la finestra a sinistra")
        sequence: "Meta+Left"
        onActivated: {
            moveActiveWindowLeft();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window right"
        text: "AutoZones: " + I18n.tr("Move active window right", "Sposta la finestra a destra")
        sequence: "Meta+Right"
        onActivated: {
            moveActiveWindowRight();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Snap active window"
        text: "AutoZones: " + I18n.tr("Snap active window", "Aggancia la finestra attiva")
        sequence: "Meta+Shift+Space"
        onActivated: {
            snapActiveWindow();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Snap all windows"
        text: "AutoZones: " + I18n.tr("Snap all windows", "Aggancia tutte le finestre")
        sequence: "Meta+Space"
        onActivated: {
            snapAllWindows();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Restore active window"
        text: "AutoZones: " + I18n.tr("Restore active window", "Ripristina la finestra attiva")
        sequence: "Meta+Backspace"
        onActivated: {
            restoreActiveWindow();
        }
    }

}
