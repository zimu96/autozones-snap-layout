import QtQuick
import org.kde.kwin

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
        text: "AutoZones: Edit layouts (visual)"
        sequence: "Ctrl+Alt+L"
        onActivated: {
            toggleLayoutEditor();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Use active window size for centred windows"
        text: "AutoZones: Use active window size for centred windows"
        sequence: "Ctrl+Alt+S"
        onActivated: {
            saveCenterSize();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Cycle layouts"
        text: "AutoZones: Cycle layouts"
        sequence: "Ctrl+Alt+D"
        onActivated: {
            cycleLayouts();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Cycle layouts (reversed)"
        text: "AutoZones: Cycle layouts (reversed)"
        sequence: "Ctrl+Alt+Shift+D"
        onActivated: {
            cycleLayoutsReversed();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window to next zone"
        text: "AutoZones: Move active window to next zone"
        sequence: "Ctrl+Alt+Right"
        onActivated: {
            moveActiveWindowToNextZone();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window to previous zone"
        text: "AutoZones: Move active window to previous zone"
        sequence: "Ctrl+Alt+Left"
        onActivated: {
            moveActiveWindowToPreviousZone();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Toggle zone overlay"
        text: "AutoZones: Toggle zone overlay"
        sequence: "Ctrl+Alt+C"
        onActivated: {
            toggleZoneOverlay();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Switch to next window in current zone"
        text: "AutoZones: Switch to next window in current zone"
        sequence: "Ctrl+Alt+Up"
        onActivated: {
            switchToNextWindowInCurrentZone();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Switch to previous window in current zone"
        text: "AutoZones: Switch to previous window in current zone"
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
                text: "AutoZones: Move active window to zone " + modelData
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
                text: "AutoZones: Activate layout " + modelData
                sequence: "Meta+Num+" + modelData
                onActivated: {
                    activateLayout(modelData - 1);
                }
            }

        }

    }

    ShortcutHandler {
        name: "AutoZones: Move active window up"
        text: "AutoZones: Move active window up"
        sequence: "Meta+Up"
        onActivated: {
            moveActiveWindowUp();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window down"
        text: "AutoZones: Move active window down"
        sequence: "Meta+Down"
        onActivated: {
            moveActiveWindowDown();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window left"
        text: "AutoZones: Move active window left"
        sequence: "Meta+Left"
        onActivated: {
            moveActiveWindowLeft();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Move active window right"
        text: "AutoZones: Move active window right"
        sequence: "Meta+Right"
        onActivated: {
            moveActiveWindowRight();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Snap active window"
        text: "AutoZones: Snap active window"
        sequence: "Meta+Shift+Space"
        onActivated: {
            snapActiveWindow();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Snap all windows"
        text: "AutoZones: Snap all windows"
        sequence: "Meta+Space"
        onActivated: {
            snapAllWindows();
        }
    }

    ShortcutHandler {
        name: "AutoZones: Restore active window"
        text: "AutoZones: Restore active window"
        sequence: "Meta+Backspace"
        onActivated: {
            restoreActiveWindow();
        }
    }

}
