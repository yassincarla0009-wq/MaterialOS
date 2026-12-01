// Material OS desktop layout: a floating Material You shelf at the bottom —
// [ launcher ]  ……  [ pinned + running apps ]  ……  [ tray ][ Control Centre pill ]
// plus the Material OS wallpaper. Runs once, on a user's first login.

var panel = new Panel;
panel.location = "bottom";
panel.height = 2 * Math.round(gridUnit * 3 / 2);    // ~56 px, even number like Plasma's own layout
panel.floating = true;
panel.hiding = "none";

panel.addWidget("org.materialos.launcher");
panel.addWidget("org.kde.plasma.panelspacer");

var tasks = panel.addWidget("org.materialos.taskbar");     // apps on Material circles
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:firefox-esr.desktop",
    "applications:material-files.desktop",
    "applications:org.materialos.terminal.desktop",
    "applications:material-settings.desktop"
]);

panel.addWidget("org.kde.plasma.panelspacer");

// The tray stays for app icons (chat apps etc.) and notifications; the status icons we already
// show in the Control Centre pill move into its overflow so they aren't shown twice.
var tray = panel.addWidget("org.kde.plasma.systemtray");
try {
    var trayContainment = desktopById(tray.readConfig("SystrayContainmentId"));
    if (trayContainment) {
        trayContainment.currentConfigGroup = ["General"];
        trayContainment.writeConfig("hiddenItems", [
            "org.kde.plasma.networkmanagement",
            "org.kde.plasma.volume",
            "org.kde.plasma.battery",
            "org.kde.plasma.bluetooth",
            "org.kde.plasma.brightness"
        ]);
    }
} catch (e) {
    print("Material OS layout: couldn't tidy the tray: " + e);
}

panel.addWidget("org.materialos.controlcentre");

// wallpaper on every desktop of this activity
var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    var d = desktopsArray[j];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/MaterialOS/");
}
