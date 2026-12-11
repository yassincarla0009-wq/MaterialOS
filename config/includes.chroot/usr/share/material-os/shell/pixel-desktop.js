// Puts the Material OS Pixel desktop in place for an account that already has a desktop (Plasma scripting,
// run by /usr/lib/material-os/material-shell). The same layout as the global theme's layout script:
//   top:     [ time · date ] ……… [ tray ⌄ 🔔 ][ Wi-Fi · sound · battery ]
//   bottom:  a small floating dock in the middle:  ( Start )( pinned + running apps )
// Keeps the pinned apps and the desktop's widgets. At login it leaves a desktop that already has it alone;
// material-shell run by hand puts "var force = true;" in front to build it again from scratch.
// The wallpaper changes to Dunes only if it is still the original Material OS one.
// Prints what it did: "already", or "done" (+ " wallpaper").

var already = false;
panels().forEach(function (p) {
    if (p.widgets("org.materialos.statusclock").length > 0) already = true;
});

if (already && !(typeof force !== "undefined" && force)) {
    print("already");
} else {
    // remember the pinned apps, then take away the old Material bars
    var launchers = null;
    panels().forEach(function (p) {
        var ours = false;
        p.widgets().forEach(function (w) {
            if (w.type === "org.materialos.taskbar") {
                ours = true;
                w.currentConfigGroup = ["General"];
                var l = w.readConfig("launchers");
                if (launchers === null && l && String(l) !== "") launchers = l;
            } else if (w.type === "org.materialos.controlcentre" || w.type === "org.materialos.launcher"
                       || w.type === "org.materialos.statusclock") {
                ours = true;
            }
        });
        if (ours) p.remove();
    });
    if (launchers === null) {
        launchers = [
            "applications:firefox-esr.desktop",
            "applications:material-files.desktop",
            "applications:org.materialos.terminal.desktop",
            "applications:material-settings.desktop"
        ];
    }

    var top = new Panel;
    top.location = "top";
    top.height = 32;
    top.floating = false;
    top.hiding = "none";
    top.addWidget("org.materialos.statusclock");
    top.addWidget("org.kde.plasma.panelspacer");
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
        print("couldn't tidy the tray: " + e);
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
    dock.lengthMode = "fit";
    // the spacers stay (Settings reads from them where Start sits) but take no room while the dock fits its apps
    function tinySpacer(panel) {
        var sp = panel.addWidget("org.kde.plasma.panelspacer");
        sp.currentConfigGroup = ["General"];
        sp.writeConfig("expanding", false);
        sp.writeConfig("length", 1);
    }
    tinySpacer(dock);
    dock.addWidget("org.materialos.launcher");
    var tasks = dock.addWidget("org.materialos.taskbar");
    tasks.currentConfigGroup = ["General"];
    tasks.writeConfig("launchers", launchers);
    tinySpacer(dock);

    var wall = "";
    desktops().forEach(function (d) {
        d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
        var img = String(d.readConfig("Image") || "");
        if (d.wallpaperPlugin === "org.kde.image" && (img === "" || /\/wallpapers\/MaterialOS\/?$/.test(img))) {
            d.writeConfig("Image", "file:///usr/share/wallpapers/MaterialDunes/");
            wall = " wallpaper";
        }
    });
    print("done" + wall);
}
