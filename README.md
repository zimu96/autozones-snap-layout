# AutoZones Snap Layout

A KWin script for KDE Plasma 6 (Wayland): draw your own zones, and let new windows arrange themselves in them.

![Visual layout editor](media/1-layout-editor.png)

## Screenshots

Pictures made from the plugin's own components, with example layouts and windows.

| Zone selector | Zone indicators |
|---|---|
| ![Zone selector](media/2-zone-selector.png) | ![Zone indicators](media/3-zone-overlay.png) |

![Automatic placement (illustration)](media/4-automatic-placement.png)

| General settings | Sticky windows settings |
|---|---|
| ![General settings](media/5-settings-general.png) | ![Sticky windows settings](media/6-settings-sticky-windows.png) |

Arrows on the title bar, here with two other screens:

![Arrows on the title bar](media/7-title-bar-arrows.png)

## Features

- **Zones and zone selector**: drag a window to the top of the screen, or over a zone indicator, to snap it.
- **Automatic placement**: a new window is centred when it is alone, and shares the screen following the selected layout when there are others. Closing or minimising a window rearranges the rest. Each monitor can use its own layout.
- **Automatic layout switch** (off by default): 2 windows use a layout with 2 zones, 3 windows one with 3 zones, and so on, choosing only among your own layouts. Which layouts take part is set in the editor.
- **Visual layout editor**: no JSON needed, draw the zones with the mouse. The text form is still there to share layouts.
- **Centred windows** with a configurable size.
- **Sticky resize**: windows that touch are resized together.
- What happens to a window dropped by hand outside the zones is configurable.

With two or more monitors (all off by default):

- **Open where it was started**: a program opens on the screen of the icon you clicked, even if you have already moved the mouse to another screen while it was loading. It works with programs started from Plasma (panel, launcher, desktop, KRunner), not from a terminal.
- **Move when full**: when a screen has no room for a new window, a notice on its title bar says where it is about to go, with a 5 second countdown. Go at once, pick another screen, or keep it where it is.
- **Arrows on the title bar**, one for each other screen: either only when this screen has no more room, or always. Windows that draw their own title bar do not get them (KDE's Meta+Shift+arrows works on those).

With automatic snapping turned on, a window that arrives on another screen takes its place in that screen's layout, and the window already there makes room for it. If that screen is full, or snapping is off, it is centred.

The interface is in English and switches to Italian on an Italian system (settings translations are in `po/it.po`).

## Install

Download `autozones-1.3.0.kwinscript` from the [latest release](https://github.com/zimu96/autozones-snap-layout/releases/latest), then:

```bash
kpackagetool6 --type=KWin/Script -i autozones-1.3.0.kwinscript
```

Enable **AutoZones Snap Layout** in *System Settings → Window Management → KWin Scripts*.

To update from an older version, run the same command with `-u` in place of `-i`, then log out and back in: KWin keeps the old code in memory until then.

Disable other tiling, snapping or centring scripts first, so they do not move the same windows.

## Layout editor

Open it from the settings page of the script, with the "Open the layout editor" link. That link needs a small desktop file, which a KWin script cannot install by itself. From a clone of this repository:

```bash
make editor-button
```

Without it, use the "AutoZones: Edit layouts (visual)" shortcut: it is Ctrl+Alt+L unless another script already took that key, and you can change it in *System Settings → Shortcuts*.

## Build

```bash
make build
```

## Credits and license

GPL-3.0, see [LICENSE.md](LICENSE.md).

This is a modified version (2026) of [KZones](https://github.com/gerritdevriese/kzones) by Gerrit Devriese, GPL-3.0.
The sticky resize feature is a port of *Sticky Window Snapping* by Toni Dietze, GPL-2.0-or-later, see [LICENSE-sticky-gpl-2.0.txt](LICENSE-sticky-gpl-2.0.txt).
The centring of new windows follows the behaviour of the *Center New Windows* script.

This project is independent and not endorsed by those authors.
