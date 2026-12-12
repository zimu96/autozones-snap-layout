import QtCore

// KWin 6 scripts can read their settings but cannot write them, so what is changed from
// inside the script is kept in its own file. The *Base value is what the settings said at
// that moment: as soon as the settings are changed again, they win.
Settings {
    location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/autozones.conf"
    category: "saved"

    property string layouts: ""
    property string layoutsBase: ""
    property string centre: ""
    property string centreBase: ""
}
