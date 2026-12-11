// Material OS desktop layout — the Pixel desktop (like Googlebook):
//   top:     [ time · date ] ……………………………………… [ tray ⌄ 🔔 ][ Wi-Fi · sound · battery ]  ← Quick Settings
//   bottom:  a small floating dock in the middle:  ( Start )( pinned + running apps )
// The bars are see-through over the wallpaper and turn solid when a window is maximized.
// Runs once, on a user's first login. /usr/share/material-os/shell/pixel-desktop.js does the same for
// accounts that already exist (it keeps their pinned apps).

var top = new Panel;
top.location = "top";
top.height = 32;
top.floating = false;
top.hiding = "none";
top.addWidget("org.materialos.statusclock");
top.addWidget("org.kde.plasma.panelspacer");

// The tray keeps app icons (chat apps etc.) and the notification bell; the status icons it would show twice
// (they're already in the Quick Settings chip) go to its overflow.
var tray = top.addWidget("org.kde.plasma.systemtray");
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

var cc = top.addWidget("org.materialos.controlcentre");
cc.currentConfigGroup = ["General"];
cc.writeConfig("layout", "statusbar");

var dock = new Panel;
dock.location = "bottom";
dock.height = 52;
dock.floating = true;
dock.hiding = "windowsgobelow";               // a maximized window slides in behind the dock
dock.opacity = "opaque";                      // always the dark pill, never see-through
dock.lengthMode = "fit";                                  // only as wide as its buttons, in the middle
// the spacers stay (Settings reads from them where Start sits) but take no room while the dock fits its apps
function tinySpacer(panel) {
    var sp = panel.addWidget("org.kde.plasma.panelspacer");
    sp.currentConfigGroup = ["General"];
    sp.writeConfig("expanding", false);
    sp.writeConfig("length", 1);
}
tinySpacer(dock);
dock.addWidget("org.materialos.launcher");                // the Start button, in the middle with the apps
var tasks = dock.addWidget("org.materialos.taskbar");     // apps on Material circles
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:firefox-esr.desktop",
    "applications:material-files.desktop",
    "applications:org.materialos.terminal.desktop",
    "applications:material-settings.desktop"
]);
tinySpacer(dock);

// wallpaper on every desktop of this activity
var desktopsArray = desktopsForActivity(currentActivity());
for (var j = 0; j < desktopsArray.length; j++) {
    var d = desktopsArray[j];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/MaterialDunes/");
}
