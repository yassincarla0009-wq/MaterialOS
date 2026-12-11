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
    // already the Pixel desktop: bring an older taskbar (updates 13-14: a dock only as wide as its apps)
    // to the full-width bar, with its spacers growing again so Start and the apps stay in the middle
    panels().forEach(function (p) {
        if (p.widgets("org.materialos.taskbar").length === 0) return;
        p.lengthMode = "fill";
        p.widgets("org.kde.plasma.panelspacer").forEach(function (w) {
            w.currentConfigGroup = ["General"];
            w.writeConfig("expanding", true);
            w.reloadConfig();
        });
    });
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
    dock.height = 56;
    dock.floating = false;                        // edge to edge, like the video
    dock.hiding = "none";
    dock.opacity = "translucent";                 // see-through like the status bar (material-shell pins it)
    dock.lengthMode = "fill";
    // a spacer each side keeps Start and the apps in the middle of the full-width bar
    function centringSpacer(panel) {
        var sp = panel.addWidget("org.kde.plasma.panelspacer");
        sp.currentConfigGroup = ["General"];
        sp.writeConfig("expanding", true);
    }
    centringSpacer(dock);
    dock.addWidget("org.materialos.launcher");
    var tasks = dock.addWidget("org.materialos.taskbar");
    tasks.currentConfigGroup = ["General"];
    tasks.writeConfig("launchers", launchers);
    centringSpacer(dock);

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
