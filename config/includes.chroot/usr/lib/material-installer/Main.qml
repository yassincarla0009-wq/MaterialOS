// Material OS installer — Material You 3 (dark). Pages: welcome, install type, disk setup
// (alongside / manual), account, review, installing, done / error.
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: Math.min(1180, Screen.desktopAvailableWidth - 24); height: Math.min(760, Screen.desktopAvailableHeight - 90)
    minimumWidth: 860; minimumHeight: 560
    visible: true
    visibility: autostarted ? Window.Maximized : Window.AutomaticVisibility
    title: "Install Material OS"
    color: c.surface
    font.family: "Roboto"

    Material.theme: Material.Dark
    Material.accent: c.primary
    Material.primary: c.primary
    Material.background: c.surface
    Material.foreground: c.text
    Material.roundedScale: Material.FullScale

    // Material 3 dark scheme (seed #6750A4). No names starting with "on": QML would read
    // "onSurface" next to "surface" as a signal handler, not a color.
    QtObject {
        id: c
        readonly property color surface: "#141218"
        readonly property color containerLow: "#1D1B20"
        readonly property color container: "#211F26"
        readonly property color containerHigh: "#2B2930"
        readonly property color containerHighest: "#36343B"
        readonly property color primary: "#D0BCFF"
        readonly property color primaryText: "#381E72"
        readonly property color primaryContainer: "#4F378B"
        readonly property color primaryContainerText: "#EADDFF"
        readonly property color secondaryContainer: "#4A4458"
        readonly property color secondaryContainerText: "#E8DEF8"
        readonly property color tertiaryContainer: "#633B48"
        readonly property color tertiaryContainerText: "#FFD8E4"
        readonly property color error: "#F2B8B5"
        readonly property color errorContainer: "#8C1D18"
        readonly property color errorContainerText: "#F9DEDC"
        readonly property color text: "#E6E0E9"
        readonly property color textVariant: "#CAC4D0"
        readonly property color outline: "#938F99"
        readonly property color outlineVariant: "#49454F"
    }

    // ------------------------------------------------------------------ state
    property var probe: null
    property string probeError: ""
    property int diskIndex: 0
    readonly property var disk: probe && probe.disks && probe.disks.length ? probe.disks[diskIndex] : null
    property string mode: ""                 // erase | alongside | manual
    property string alongsideHow: ""         // free | shrink
    property real rootSize: 0                // alongside+shrink: size of the new Material OS partition
    property var manualRows: []
    property bool manualNewTable: false
    property var manualDeletes: []

    property string fullName: ""
    property string userName: ""
    property bool userNameEdited: false
    property string hostName: "material-os"
    property string password: ""
    property string password2: ""
    property string timezone: "UTC"
    property bool autologin: false

    property int page: 0                     // 0 welcome 1 type 2 disk 3 account 4 review 5 installing 6 done 7 error
    property int progress: 0
    property string progressStep: ""
    property string logText: ""
    property string errorText: ""
    property string errorDetail: ""

    readonly property var steps: ["Welcome", "Install type", "Disk", "Your account", "Review", "Install"]
    readonly property int stepIndex: page >= 5 ? 5 : page

    // ------------------------------------------------------------------ helpers
    function size(b) {
        if (b >= Math.pow(1024, 4)) return (b / Math.pow(1024, 4)).toFixed(1) + " TB"
        if (b >= Math.pow(1024, 3)) return Math.round(b / Math.pow(1024, 3)) + " GB"
        return Math.round(b / Math.pow(1024, 2)) + " MB"
    }
    function prettyOs(name) {
        if (!name) return ""
        if (/windows/i.test(name)) return "Windows"
        return name.replace(/ \(.*\)$/, "")
    }
    function otherOs() { return disk && disk.systems.length ? prettyOs(disk.systems[0]) : "" }
    function biggestFree() {
        if (!disk) return null
        var g = null
        for (var i = 0; i < disk.free.length; i++) if (!g || disk.free[i].size > g.size) g = disk.free[i]
        return g
    }
    function shrinkCandidate() {
        if (!disk) return null
        var best = null
        for (var i = 0; i < disk.partitions.length; i++) {
            var p = disk.partitions[i]
            if (p.shrink && p.shrink.maxFree >= probe.minRoot && (!best || p.shrink.maxFree > best.shrink.maxFree)) best = p
        }
        return best
    }
    function shrinkBlockedReason() {
        if (!disk) return ""
        for (var i = 0; i < disk.partitions.length; i++) if (disk.partitions[i].shrinkBlocked) return disk.partitions[i].shrinkBlocked
        return ""
    }
    function canAlongside() {
        var g = biggestFree()
        return (g && g.size >= probe.minRoot) || shrinkCandidate() !== null
    }
    function bootModeWarning() {
        if (!probe || !disk || !disk.systems.length) return ""
        var hasEsp = disk.partitions.some(function (p) { return p.esp })
        if (probe.firmware === "uefi" && disk.label === "dos")
            return otherOs() + " on this disk starts in legacy (BIOS) mode, but this USB started in UEFI mode. To keep both, restart and pick the USB's legacy/BIOS entry in the boot menu."
        if (probe.firmware === "bios" && disk.label === "gpt" && hasEsp)
            return otherOs() + " on this disk starts in UEFI mode, but this USB started in legacy mode. To keep both, restart and pick the USB's UEFI entry in the boot menu."
        return ""
    }
    function diskTitle(d) { return d.model + "  ·  " + size(d.size) + "  ·  " + d.path.replace("/dev/", "") }

    // manual partitioning: rows are existing partitions + free space, edited in place
    function initManual() {
        var rows = []
        for (var i = 0; i < disk.partitions.length; i++) {
            var p = disk.partitions[i]
            if (p.extended) continue
            rows.push({ kind: "part", path: p.path, start: p.start, size: p.size, fstype: p.fstype,
                        label: p.label || p.os, isNew: false, use: "", format: false, esp: p.esp, biosboot: p.biosboot })
        }
        for (var j = 0; j < disk.free.length; j++)
            rows.push({ kind: "free", start: disk.free[j].start, size: disk.free[j].size })
        rows.sort(function (a, b) { return a.start - b.start })
        manualRows = rows; manualDeletes = []; manualNewTable = false
    }
    function mergeFree(rows) {
        var out = []
        for (var i = 0; i < rows.length; i++) {
            var r = rows[i], last = out.length ? out[out.length - 1] : null
            if (r.kind === "free" && last && last.kind === "free") last.size = r.start + r.size - last.start
            else out.push(Object.assign({}, r))
        }
        return out
    }
    function manualNewTableAll() {
        var mib = 1024 * 1024
        manualDeletes = []; manualNewTable = true
        manualRows = [{ kind: "free", start: mib, size: disk.size - 2 * mib }]
    }
    function manualDelete(i) {
        var rows = manualRows.slice(), r = rows[i]
        if (!r.isNew) manualDeletes = manualDeletes.concat([r.path])
        rows[i] = { kind: "free", start: r.start, size: r.size }
        manualRows = mergeFree(rows)
    }
    function manualCreate(i, bytes, kind) {
        var rows = manualRows.slice(), f = rows[i]
        bytes = Math.min(bytes, f.size)
        var names = { root: "Material OS (/)", home: "Home (/home)", esp: "EFI boot", swap: "Swap", biosboot: "BIOS boot" }
        var fs = { root: "ext4", home: "ext4", esp: "vfat", swap: "swap", biosboot: "" }
        var mount = { root: "/", home: "/home", esp: "/boot/efi", swap: "swap", biosboot: "" }
        var made = { kind: "part", isNew: true, newKind: kind, start: f.start, size: bytes, fstype: fs[kind],
                     label: names[kind], use: mount[kind], format: true, esp: kind === "esp", biosboot: kind === "biosboot" }
        var rest = f.size - bytes
        rows.splice(i, 1, made)
        if (rest >= 16 * 1024 * 1024) rows.splice(i + 1, 0, { kind: "free", start: f.start + bytes, size: rest })
        manualRows = rows
    }
    function manualSetUse(i, use, format) {
        var rows = manualRows.slice(), r = Object.assign({}, rows[i])
        r.use = use; r.format = (use === "/") ? true : format
        rows[i] = r; manualRows = rows
    }
    function manualProblems() {
        var probs = [], roots = 0, rootSize = 0, esp = false, bios = false, count = 0
        for (var i = 0; i < manualRows.length; i++) {
            var r = manualRows[i]
            if (r.kind !== "part") continue
            count++
            if (r.use === "/") { roots++; rootSize = r.size }
            if (r.use === "/boot/efi") esp = true
            if (r.biosboot) bios = true
        }
        if (roots === 0) probs.push("Choose a partition for Material OS (/).")
        if (roots > 1) probs.push("Only one partition can be Material OS (/).")
        if (roots === 1 && rootSize < probe.minRootManual) probs.push("The Material OS (/) partition needs at least " + size(probe.minRootManual) + ".")
        if (probe.firmware === "uefi" && !esp) probs.push("This PC uses UEFI: add or pick an EFI boot partition (/boot/efi).")
        var label = manualNewTable ? (probe.firmware === "uefi" ? "gpt" : "dos") : disk.label
        if (probe.firmware === "bios" && label === "gpt" && !bios) probs.push("Legacy BIOS on a GPT disk needs a 1 MB BIOS boot partition.")
        if (label === "dos" && count > 4) probs.push("This disk's old (MBR) layout allows at most 4 partitions.")
        return probs
    }

    function planJson() {
        var plan = { mode: mode, disk: disk.path, timezone: timezone, locale: "en_US.UTF-8",
                     user: { fullName: fullName, username: userName, password: password, hostname: hostName, autologin: autologin } }
        if (mode === "alongside" && alongsideHow === "shrink") {
            var p = shrinkCandidate()
            plan.shrink = { partition: p.path, newSize: Math.floor(p.size - rootSize) }
        }
        if (mode === "manual") {
            var creates = [], uses = []
            for (var i = 0; i < manualRows.length; i++) {
                var r = manualRows[i]
                if (r.kind !== "part") continue
                if (r.isNew) creates.push({ start: r.start, size: r.size, kind: r.newKind })
                else if (r.use) uses.push({ dev: r.path, mount: r.use, format: r.format })
            }
            plan.manual = { newTable: manualNewTable, deletes: manualDeletes, creates: creates, uses: uses }
        }
        return JSON.stringify(plan)
    }

    function accountProblems() {
        var p = []
        if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(userName)) p.push("Username: lowercase letters, numbers, - and _ only, starting with a letter.")
        else if (userName === "root" || userName === "material") p.push("Pick a different username.")
        if (!/^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$/.test(hostName)) p.push("Computer name: letters, numbers and - only.")
        if (password.length === 0) p.push("Choose a password.")
        else if (password !== password2) p.push("The passwords don't match.")
        return p
    }

    function canNext() {
        switch (page) {
        case 0: return true
        case 1: return disk !== null && mode !== "" && (mode !== "alongside" || canAlongside())
        case 2: return mode === "manual" ? manualProblems().length === 0 : alongsideHow !== ""
        case 3: return accountProblems().length === 0
        case 4: return true
        }
        return false
    }
    function goNext() {
        if (page === 1) {
            if (mode === "erase") { page = 3; return }
            if (mode === "manual") initManual()
            if (mode === "alongside") {
                var g = biggestFree(), s = shrinkCandidate()
                alongsideHow = (g && g.size >= probe.minRoot) ? "free" : "shrink"
                if (s) rootSize = Math.max(probe.minRoot, Math.min(s.shrink.maxFree, Math.round(s.size * 0.3)))
            }
        }
        if (page === 4) { startInstall(); return }
        page = page + 1
    }
    function goBack() {
        if (page === 3 && mode === "erase") { page = 1; return }
        page = Math.max(0, page - 1)
    }
    function startInstall() {
        page = 5; progress = 0; progressStep = "Starting"; logText = ""
        installer.install(planJson())
    }

    Connections {
        target: installer
        function onProbed(json) {
            var d = JSON.parse(json)
            if (d.error) { probeError = d.error + (d.detail ? "\n" + d.detail : ""); return }
            probe = d; probeError = ""
        }
        function onProgress(pct, stepText) { progress = pct; progressStep = stepText }
        function onLogLine(line) { logText += line + "\n" }
        function onFinished(ok, msg, detail) {
            if (ok) page = 6
            else { errorText = msg; errorDetail = detail; page = 7 }
        }
    }

    Component.onCompleted: {
        installer.probe()
        tzModel = installer.timezones()
        timezone = installer.currentTimezone()
    }
    property var tzModel: []

    // ------------------------------------------------------------------ screenshots (development)
    property var shotPages: ["1-welcome", "2-type", "3-alongside", "4-manual", "5-account", "6-review", "7-installing", "8-done", "9-error"]
    property string shotState: ""
    onShotStateChanged: {
        if (!probe) return
        if (shotState === "1-welcome") page = 0
        if (shotState === "2-type") { page = 1; mode = "alongside" }
        if (shotState === "3-alongside") { mode = "alongside"; page = 1; goNext() }
        if (shotState === "4-manual") { mode = "manual"; page = 1; goNext(); manualCreate(manualRows.length - 1, 20 * Math.pow(1024, 3), "root"); manualSetUse(0, "/boot/efi", false) }
        if (shotState === "5-account") { mode = "alongside"; page = 3; fullName = "Alex"; userName = "alex"; hostName = "alex-laptop"; password = "x"; password2 = "y" }
        if (shotState === "6-review") { password2 = "x"; page = 4 }
        if (shotState === "7-installing") { page = 5; progress = 42; progressStep = "Copying Material OS"; logText = "$ unsquashfs -f -percentage -d /target /run/live/medium/live/filesystem.squashfs\n" }
        if (shotState === "8-done") page = 6
        if (shotState === "9-error") { page = 7; errorText = "Windows didn't fully shut down (Fast Startup)."; errorDetail = "ntfsresize: The NTFS partition is hibernated." }
    }

    // ------------------------------------------------------------------ reusable bits
    // Material 3 filled button (pill), drawn by hand so it looks the same everywhere
    component FilledButton: Button {
        id: fb
        property color fill: c.primary
        property color ink: c.primaryText
        implicitHeight: 48
        leftPadding: 28; rightPadding: 28
        contentItem: Label {
            text: fb.text
            font.pixelSize: 15; font.weight: Font.Medium
            color: fb.enabled ? fb.ink : Qt.rgba(c.text.r, c.text.g, c.text.b, 0.38)
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: !fb.enabled ? Qt.rgba(c.text.r, c.text.g, c.text.b, 0.12)
                 : fb.down ? Qt.darker(fb.fill, 1.15) : fb.hovered ? Qt.lighter(fb.fill, 1.06) : fb.fill
        }
    }
    component Headline: Label {
        Layout.fillWidth: true
        font.pixelSize: 32; font.weight: Font.Normal
        color: c.text
        wrapMode: Text.WordWrap
    }
    component Body: Label {
        Layout.fillWidth: true
        font.pixelSize: 16
        color: c.textVariant
        wrapMode: Text.WordWrap
        lineHeight: 1.25
    }

    // a selectable Material 3 card (radio-like)
    component OptionCard: Rectangle {
        id: card
        property string title
        property string subtitle
        property string badge
        property bool selected
        property bool danger: false
        property bool available: true
        signal picked()
        Layout.fillWidth: true
        implicitHeight: cardRow.implicitHeight + 40
        radius: 20
        opacity: available ? 1 : 0.45
        color: selected ? c.secondaryContainer : (cardMouse.containsMouse && available ? c.containerHigh : c.containerLow)
        border.width: selected ? 2 : 1
        border.color: selected ? c.primary : c.outlineVariant
        Behavior on color { ColorAnimation { duration: 120 } }
        RowLayout {
            id: cardRow
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 20 }
            spacing: 18
            Rectangle {
                Layout.alignment: Qt.AlignTop
                width: 44; height: 44; radius: 14
                color: card.danger ? c.tertiaryContainer : c.primaryContainer
                Label {
                    anchors.centerIn: parent
                    text: card.badge
                    font.pixelSize: 20; font.weight: Font.Medium
                    color: card.danger ? c.tertiaryContainerText : c.primaryContainerText
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Label { text: card.title; font.pixelSize: 18; font.weight: Font.Medium; color: card.selected ? c.secondaryContainerText : c.text; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                Label { text: card.subtitle; font.pixelSize: 14; color: c.textVariant; Layout.fillWidth: true; wrapMode: Text.WordWrap; visible: text !== "" }
            }
            // radio dot
            Rectangle {
                width: 22; height: 22; radius: 11
                color: "transparent"
                border.width: 2; border.color: card.selected ? c.primary : c.outline
                Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: c.primary; visible: card.selected }
            }
        }
        MouseArea { id: cardMouse; anchors.fill: parent; hoverEnabled: true; enabled: card.available; onClicked: card.picked() }
    }

    component Banner: Rectangle {
        property string text
        property bool warn: true
        Layout.fillWidth: true
        visible: text !== ""
        implicitHeight: bannerLabel.implicitHeight + 28
        radius: 16
        color: warn ? c.tertiaryContainer : c.secondaryContainer
        Label {
            id: bannerLabel
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
            text: parent.text
            wrapMode: Text.WordWrap
            font.pixelSize: 14
            color: parent.warn ? c.tertiaryContainerText : c.secondaryContainerText
        }
    }

    // ------------------------------------------------------------------ layout
    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 16

        // navigation rail: logo + steps
        ColumnLayout {
            Layout.preferredWidth: 248
            Layout.maximumWidth: 248
            Layout.fillWidth: false      // layouts fill by default; the rail keeps its width
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.leftMargin: 12; Layout.topMargin: 16; Layout.bottomMargin: 28
                spacing: 14
                Rectangle {
                    width: 44; height: 44; radius: 14; color: c.primary
                    Label { anchors.centerIn: parent; text: "M"; font.pixelSize: 26; font.weight: Font.Bold; color: c.primaryContainer }
                }
                Label { text: "Material OS"; font.pixelSize: 22; font.weight: Font.Medium; color: c.text }
            }
            Repeater {
                model: win.steps
                delegate: Rectangle {
                    Layout.fillWidth: true
                    height: 52; radius: 26
                    color: index === win.stepIndex ? c.secondaryContainer : "transparent"
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 16 }
                        spacing: 14
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: index < win.stepIndex ? c.primary : "transparent"
                            border.width: index < win.stepIndex ? 0 : 2
                            border.color: index === win.stepIndex ? c.secondaryContainerText : c.outline
                            Label {
                                anchors.centerIn: parent
                                text: index < win.stepIndex ? "✓" : (index + 1)
                                font.pixelSize: 13; font.weight: Font.Medium
                                color: index < win.stepIndex ? c.primaryText : (index === win.stepIndex ? c.secondaryContainerText : c.outline)
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData
                            font.pixelSize: 15; font.weight: index === win.stepIndex ? Font.Medium : Font.Normal
                            color: index === win.stepIndex ? c.secondaryContainerText : c.textVariant
                        }
                    }
                }
            }
            Item { Layout.fillHeight: true }
            Label {
                Layout.leftMargin: 16; Layout.bottomMargin: 8
                text: probe ? (probe.firmware === "uefi" ? "Started in UEFI mode" : "Started in legacy BIOS mode") : ""
                font.pixelSize: 12; color: c.outline
            }
        }

        // content card
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 28
            color: c.container

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 40
                spacing: 24

                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: win.page

                    // 0 — welcome
                    ColumnLayout {
                        spacing: 18
                        Item { Layout.preferredHeight: 20 }
                        Rectangle {
                            width: 96; height: 96; radius: 30; color: c.primary
                            Label { anchors.centerIn: parent; text: "M"; font.pixelSize: 56; font.weight: Font.Bold; color: c.primaryContainer }
                        }
                        Headline { text: "Install Material OS"; font.pixelSize: 44 }
                        Body {
                            Layout.maximumWidth: 640
                            text: "A fast, clean system with a Material You desktop, Android apps, Flatpak and .deb support. "
                                + "This takes about 10 minutes. You can keep Windows or another system and choose which one to start each time."
                        }
                        Item { Layout.fillHeight: true }
                        Banner {
                            warn: false
                            text: "Tip: plug in the charger before you start, and back up anything important."
                        }
                    }

                    // 1 — install type
                    ColumnLayout {
                        spacing: 16
                        Headline { text: "How do you want to install?" }
                        RowLayout {
                            Layout.fillWidth: true
                            visible: probe !== null && probe.disks.length > 0
                            spacing: 12
                            Label { text: "Disk"; color: c.textVariant; font.pixelSize: 15 }
                            ComboBox {
                                Layout.fillWidth: true
                                model: probe ? probe.disks.map(diskTitle) : []
                                currentIndex: win.diskIndex
                                onActivated: function (i) { win.diskIndex = i; win.mode = "" }
                            }
                        }
                        BusyIndicator { running: probe === null && probeError === ""; visible: running; Layout.alignment: Qt.AlignHCenter }
                        Body { visible: probe === null && probeError === ""; text: "Looking at your disks…"; horizontalAlignment: Text.AlignHCenter }
                        Banner { text: probeError }
                        Banner { text: probe && probe.disks.length === 0 ? "No disk found to install on. If your drive is missing, check that the BIOS storage mode is AHCI (not RAID/RST)." : "" }

                        OptionCard {
                            visible: disk !== null
                            badge: "1"; danger: true
                            title: "Erase disk and install Material OS"
                            subtitle: disk ? ("Deletes everything on " + disk.model + (disk.systems.length ? ", including " + disk.systems.map(prettyOs).join(" and ") : "") + ".") : ""
                            selected: win.mode === "erase"
                            onPicked: win.mode = "erase"
                        }
                        OptionCard {
                            visible: disk !== null
                            badge: "2"
                            available: disk !== null && canAlongside()
                            title: otherOs() ? "Install alongside " + otherOs() : "Install alongside what's on this disk"
                            subtitle: !disk ? "" : canAlongside()
                                ? "Keeps your files. Each time you turn on the computer, you pick which system to start."
                                : "Not possible right now: " + (shrinkBlockedReason() || "there isn't 20 GB of space to free up.")
                            selected: win.mode === "alongside"
                            onPicked: win.mode = "alongside"
                        }
                        OptionCard {
                            visible: disk !== null
                            badge: "3"
                            title: "Manual partitioning"
                            subtitle: "Create, delete and choose partitions yourself. For experts."
                            selected: win.mode === "manual"
                            onPicked: win.mode = "manual"
                        }
                        Banner { text: win.mode === "alongside" ? bootModeWarning() : "" }
                        Item { Layout.fillHeight: true }
                    }

                    // 2 — disk setup (alongside slider, or manual editor)
                    Loader {
                        sourceComponent: win.mode === "manual" ? manualPage : alongsidePage
                    }

                    // 3 — account
                    ScrollView {
                        contentWidth: availableWidth
                        ColumnLayout {
                            width: parent.width
                            spacing: 14
                            Headline { text: "Create your account" }
                            Body { text: "You'll use this name and password to sign in and to make changes to the system." }
                            GridLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                columns: 2; columnSpacing: 16; rowSpacing: 10
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: "Your name"
                                    text: win.fullName
                                    onTextEdited: {
                                        win.fullName = text
                                        if (!win.userNameEdited) win.userName = text.toLowerCase().replace(/[^a-z0-9_-]/g, "").replace(/^[^a-z_]+/, "").slice(0, 32)
                                    }
                                }
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: "Username"
                                    text: win.userName
                                    onTextEdited: { win.userName = text; win.userNameEdited = true }
                                }
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: "Password"
                                    echoMode: TextInput.Password
                                    text: win.password
                                    onTextEdited: win.password = text
                                }
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: "Confirm password"
                                    echoMode: TextInput.Password
                                    text: win.password2
                                    onTextEdited: win.password2 = text
                                }
                                TextField {
                                    Layout.fillWidth: true
                                    placeholderText: "Computer name"
                                    text: win.hostName
                                    onTextEdited: win.hostName = text
                                }
                                ComboBox {
                                    Layout.fillWidth: true
                                    model: win.tzModel
                                    editable: true
                                    currentIndex: win.tzModel.indexOf(win.timezone)
                                    onActivated: function (i) { win.timezone = win.tzModel[i] }
                                    onAccepted: { var i = find(editText); if (i >= 0) { currentIndex = i; win.timezone = win.tzModel[i] } }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label { Layout.fillWidth: true; text: "Sign in automatically (no password at startup)"; color: c.text; font.pixelSize: 15 }
                                Switch { checked: win.autologin; onToggled: win.autologin = checked }
                            }
                            Repeater {
                                model: (win.userName || win.password || win.password2) ? accountProblems() : []
                                delegate: Label { text: "•  " + modelData; color: c.error; font.pixelSize: 14; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                            }
                        }
                    }

                    // 4 — review
                    ColumnLayout {
                        spacing: 14
                        Headline { text: "Ready to install" }
                        Body { text: "Check this over. Nothing has changed on your computer yet." }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: reviewCol.implicitHeight + 40
                            radius: 20; color: c.containerLow
                            border.width: 1; border.color: c.outlineVariant
                            ColumnLayout {
                                id: reviewCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                                spacing: 10
                                Repeater {
                                    model: win.page === 4 ? reviewLines() : []
                                    delegate: RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 14
                                        Label { text: modelData[0]; color: c.textVariant; font.pixelSize: 15; Layout.preferredWidth: 150 }
                                        Label { text: modelData[1]; color: c.text; font.pixelSize: 15; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                    }
                                }
                            }
                        }
                        Banner {
                            text: mode === "erase" ? "Everything on " + (disk ? disk.model : "") + " will be permanently deleted. This can't be undone."
                                : mode === "alongside" && alongsideHow === "shrink" ? "Your " + (otherOs() || "existing") + " partition will be made smaller. Your files stay, but a backup is always a good idea."
                                : mode === "manual" ? "The partition changes above will be written to the disk. Deleted partitions can't be recovered." : ""
                        }
                        Item { Layout.fillHeight: true }
                    }

                    // 5 — installing
                    ColumnLayout {
                        spacing: 16
                        Headline { text: "Installing Material OS" }
                        Body { text: win.progressStep }
                        ProgressBar { Layout.fillWidth: true; from: 0; to: 100; value: win.progress }
                        Label { text: win.progress + "%"; color: c.textVariant; font.pixelSize: 14 }
                        Body { text: "You can keep using the live system while this runs. Don't turn off the computer." }
                        Button {
                            id: logToggle
                            flat: true; checkable: true
                            text: checked ? "Hide details" : "Show details"
                        }
                        ScrollView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            visible: logToggle.checked
                            TextArea {
                                readOnly: true
                                text: win.logText
                                font.family: "monospace"; font.pixelSize: 12
                                color: c.textVariant
                                wrapMode: TextEdit.WrapAnywhere
                                onTextChanged: cursorPosition = length
                                background: Rectangle { radius: 12; color: c.containerLow }
                            }
                        }
                        Item { Layout.fillHeight: !logToggle.checked }
                    }

                    // 6 — done
                    ColumnLayout {
                        spacing: 18
                        Item { Layout.preferredHeight: 20 }
                        Rectangle {
                            width: 96; height: 96; radius: 48; color: c.primaryContainer
                            Label { anchors.centerIn: parent; text: "✓"; font.pixelSize: 48; color: c.primaryContainerText }
                        }
                        Headline { text: "Material OS is installed"; font.pixelSize: 40 }
                        Body {
                            text: "Restart and remove the USB stick when the screen goes dark. "
                                + (mode === "alongside" ? "When the computer starts, choose Material OS or " + (otherOs() || "your other system") + " from the menu." : "")
                        }
                        Item { Layout.fillHeight: true }
                    }

                    // 7 — error
                    ColumnLayout {
                        spacing: 14
                        Headline { text: "Installation stopped" }
                        Banner { text: win.errorText }
                        Body { text: "Nothing more will be changed. Here's what happened — the details help if you ask for help:" }
                        ScrollView {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            TextArea {
                                readOnly: true
                                text: win.errorDetail + (win.logText ? "\n\n--- log ---\n" + win.logText : "")
                                font.family: "monospace"; font.pixelSize: 12
                                color: c.textVariant
                                wrapMode: TextEdit.WrapAnywhere
                                background: Rectangle { radius: 12; color: c.containerLow }
                            }
                        }
                    }
                }

                // footer buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Button {
                        text: "Back"
                        flat: true
                        visible: win.page > 0 && win.page < 5
                        onClicked: win.goBack()
                    }
                    Item { Layout.fillWidth: true }
                    Button {
                        text: "Quit"
                        flat: true
                        visible: win.page < 5 || win.page === 7
                        onClicked: installer.quit()
                    }
                    Button {
                        text: "Keep trying Material OS"
                        flat: true
                        visible: win.page === 6
                        onClicked: installer.quit()
                    }
                    FilledButton {
                        text: win.page === 0 ? "Get started" : win.page === 4 ? (mode === "erase" ? "Erase and install" : "Install") : "Next"
                        visible: win.page < 5
                        enabled: win.canNext()
                        fill: (win.page === 4 && mode === "erase") ? c.error : c.primary
                        ink: (win.page === 4 && mode === "erase") ? "#601410" : c.primaryText
                        onClicked: win.goNext()
                    }
                    FilledButton {
                        text: "Restart now"
                        visible: win.page === 6
                        onClicked: installer.reboot()
                    }
                }
            }
        }
    }

    function reviewLines() {
        var l = [["Disk", disk ? diskTitle(disk) : ""]]
        if (mode === "erase") l.push(["Install type", "Erase the whole disk and install Material OS"])
        if (mode === "alongside") {
            if (alongsideHow === "free") l.push(["Install type", "Alongside " + (otherOs() || "your other system") + ", in " + size(biggestFree().size) + " of free space"])
            else {
                var p = shrinkCandidate()
                l.push(["Install type", "Alongside " + (otherOs() || "your other system")])
                l.push(["Resize", (p.label || p.path) + ": " + size(p.size) + " → " + size(p.size - rootSize)])
                l.push(["Material OS gets", size(rootSize)])
            }
        }
        if (mode === "manual") {
            if (manualNewTable) l.push(["Partition table", "New (everything on the disk is erased)"])
            if (manualDeletes.length) l.push(["Delete", manualDeletes.join(", ")])
            for (var i = 0; i < manualRows.length; i++) {
                var r = manualRows[i]
                if (r.kind === "part" && (r.isNew || r.use))
                    l.push([r.isNew ? "New " + size(r.size) : r.path.replace("/dev/", ""),
                            (r.use || r.label) + (r.format ? " (format)" : " (keep files)")])
            }
        }
        l.push(["Account", (fullName ? fullName + " · " : "") + userName + (autologin ? " · signs in automatically" : "")])
        l.push(["Computer name", hostName])
        l.push(["Time zone", timezone])
        return l
    }

    // ------------------------------------------------------------------ alongside page
    Component {
        id: alongsidePage
        ColumnLayout {
            spacing: 16
            readonly property var gap: win.biggestFree()
            readonly property var cand: win.shrinkCandidate()
            readonly property bool hasGap: gap !== null && gap.size >= probe.minRoot
            Headline { text: "Make room for Material OS" }
            Body { text: "Material OS goes next to " + (win.otherOs() || "what's already on this disk") + ". Nothing gets deleted." }

            OptionCard {
                visible: hasGap
                badge: "A"
                title: "Use the free space (" + (hasGap ? win.size(gap.size) : "") + ")"
                subtitle: "The safest choice: nothing else on the disk is touched."
                selected: win.alongsideHow === "free"
                onPicked: win.alongsideHow = "free"
            }
            OptionCard {
                visible: cand !== null
                badge: "B"
                title: "Shrink " + (cand ? (cand.label || cand.path.replace("/dev/", "")) : "") + " and use that space"
                subtitle: "Drag the divider to choose how much space each system gets."
                selected: win.alongsideHow === "shrink"
                onPicked: win.alongsideHow = "shrink"
            }

            // split bar + slider
            ColumnLayout {
                Layout.fillWidth: true
                visible: win.alongsideHow === "shrink" && cand !== null
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    height: 72; radius: 20; color: c.containerHighest; clip: true
                    Rectangle {
                        id: otherPart
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: cand ? parent.width * (cand.size - win.rootSize) / cand.size : 0
                        radius: 20; color: c.secondaryContainer
                        Label {
                            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                            text: (win.otherOs() || "Other") + "\n" + (cand ? win.size(cand.size - win.rootSize) : "")
                            color: c.secondaryContainerText; font.pixelSize: 14
                        }
                    }
                    Rectangle {
                        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; left: otherPart.right; leftMargin: 4 }
                        radius: 20; color: c.primaryContainer
                        Label {
                            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                            horizontalAlignment: Text.AlignRight
                            text: "Material OS\n" + win.size(win.rootSize)
                            color: c.primaryContainerText; font.pixelSize: 14; font.weight: Font.Medium
                        }
                    }
                }
                Slider {
                    Layout.fillWidth: true
                    from: cand ? cand.size - probe.minRoot : 0
                    to: cand ? cand.size - cand.shrink.maxFree : 1
                    // the slider is the "other system" size, so dragging right gives it more
                    value: cand ? cand.size - win.rootSize : 0
                    onMoved: win.rootSize = cand.size - value
                    stepSize: 1024 * 1024 * 1024
                }
                Body {
                    font.pixelSize: 13
                    text: cand ? ("Material OS needs at least " + win.size(probe.minRoot) + ". " + (win.otherOs() || "The other system")
                                  + " keeps at least " + win.size(cand.shrink.minSize) + " (what it uses now plus 10 GB).") : ""
                }
            }
            Banner {
                visible: cand === null && !hasGap
                text: win.shrinkBlockedReason()
            }
            Item { Layout.fillHeight: true }
        }
    }

    // ------------------------------------------------------------------ manual page
    Component {
        id: manualPage
        ColumnLayout {
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Headline { text: "Partitions"; Layout.fillWidth: true }
                Button { text: "New partition table"; flat: true; onClicked: confirmTable.open() }
            }
            Body { text: (disk ? diskTitle(disk) : "") + "  ·  " + (win.manualNewTable ? (probe.firmware === "uefi" ? "GPT (new)" : "MBR (new)") : (disk ? disk.label.toUpperCase().replace("DOS", "MBR") : "")); font.pixelSize: 14 }

            // proportional disk map
            Row {
                Layout.fillWidth: true
                height: 28; spacing: 3
                Repeater {
                    model: win.manualRows
                    delegate: Rectangle {
                        width: Math.max(6, (parent.width - 3 * (win.manualRows.length - 1)) * modelData.size / disk.size)
                        height: 28; radius: 8
                        color: modelData.kind === "free" ? c.containerHighest
                             : modelData.use === "/" ? c.primary
                             : modelData.use ? c.primaryContainer : c.secondaryContainer
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: win.manualRows
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 64; radius: 16
                    color: modelData.kind === "free" ? "transparent" : c.containerLow
                    border.width: 1; border.color: c.outlineVariant
                    Item {
                        anchors { fill: parent; leftMargin: 18; rightMargin: 10 }
                        ColumnLayout {
                            anchors { left: parent.left; right: rowButtons.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Label {
                                text: modelData.kind === "free" ? "Free space"
                                    : (modelData.isNew ? "New partition" : modelData.path.replace("/dev/", ""))
                                      + (modelData.label ? "  ·  " + modelData.label : "")
                                font.pixelSize: 15; font.weight: Font.Medium
                                color: modelData.kind === "free" ? c.textVariant : c.text
                            }
                            Label {
                                text: win.size(modelData.size)
                                      + (modelData.kind === "part" && modelData.fstype ? "  ·  " + modelData.fstype : "")
                                      + (modelData.use ? "  ·  used as " + modelData.use + (modelData.format ? ", formatted" : ", files kept") : "")
                                font.pixelSize: 13; color: c.textVariant
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                        }
                        Row {
                            id: rowButtons
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 4
                            Button {
                                visible: modelData.kind === "free"
                                text: "Create"; flat: true
                                onClicked: { createDialog.row = index; createDialog.open() }
                            }
                            Button {
                                visible: modelData.kind === "part" && !modelData.isNew && !modelData.biosboot
                                text: "Use as…"; flat: true
                                onClicked: { useDialog.row = index; useDialog.open() }
                            }
                            Button {
                                visible: modelData.kind === "part"
                                text: "Delete"; flat: true
                                Material.foreground: c.error
                                onClicked: win.manualDelete(index)
                            }
                        }
                    }
                }
            }
            Repeater {
                model: win.manualProblems()
                delegate: Label { text: "•  " + modelData; color: c.error; font.pixelSize: 14; Layout.fillWidth: true; wrapMode: Text.WordWrap }
            }

            Dialog {
                id: confirmTable
                anchors.centerIn: Overlay.overlay
                modal: true
                title: "Start with an empty disk?"
                standardButtons: Dialog.Cancel | Dialog.Ok
                Label { text: "Every partition on this disk will be removed when you install."; wrapMode: Text.WordWrap; width: 380 }
                onAccepted: win.manualNewTableAll()
            }

            Dialog {
                id: createDialog
                property int row: 0
                readonly property var free: win.manualRows[row] || { size: 0 }
                anchors.centerIn: Overlay.overlay
                modal: true
                title: "New partition"
                standardButtons: Dialog.Cancel | Dialog.Ok
                onAboutToShow: { kindBox.currentIndex = 0; sizeBox.value = Math.floor(free.size / Math.pow(1024, 3)) }
                onAccepted: {
                    var kinds = ["root", "home", "esp", "swap", "biosboot"]
                    var k = kinds[kindBox.currentIndex]
                    var bytes = k === "esp" ? 512 * 1024 * 1024 : k === "biosboot" ? 1024 * 1024 : sizeBox.value * Math.pow(1024, 3)
                    win.manualCreate(row, bytes, k)
                }
                ColumnLayout {
                    width: 380
                    spacing: 12
                    ComboBox {
                        id: kindBox
                        Layout.fillWidth: true
                        model: ["Material OS (/)", "Home folder (/home)", "EFI boot (512 MB)", "Swap", "BIOS boot (1 MB)"]
                    }
                    RowLayout {
                        visible: kindBox.currentIndex < 2 || kindBox.currentIndex === 3
                        SpinBox {
                            id: sizeBox
                            from: 1; to: Math.max(1, Math.floor(createDialog.free.size / Math.pow(1024, 3)))
                            editable: true
                        }
                        Label { text: "GB of " + win.size(createDialog.free.size); color: c.textVariant }
                    }
                }
            }

            Dialog {
                id: useDialog
                property int row: 0
                readonly property var part: win.manualRows[row] || {}
                anchors.centerIn: Overlay.overlay
                modal: true
                title: "Use " + (part.path ? part.path.replace("/dev/", "") : "") + " as…"
                standardButtons: Dialog.Cancel | Dialog.Ok
                readonly property var uses: ["", "/", "/home", "/boot/efi", "swap"]
                onAboutToShow: {
                    useBox.currentIndex = Math.max(0, uses.indexOf(part.use || ""))
                    formatBox.checked = !!part.format
                }
                onAccepted: win.manualSetUse(row, uses[useBox.currentIndex], formatBox.checked)
                ColumnLayout {
                    width: 380
                    spacing: 8
                    ComboBox {
                        id: useBox
                        Layout.fillWidth: true
                        model: ["Don't use", "Material OS (/)", "Home folder (/home)", "EFI boot (/boot/efi)", "Swap"]
                    }
                    CheckBox {
                        id: formatBox
                        text: useBox.currentIndex === 1 ? "Format (required)" : "Format (erases this partition)"
                        enabled: useBox.currentIndex > 1
                        checked: useBox.currentIndex === 1
                    }
                    Label {
                        visible: useBox.currentIndex === 3 && !formatBox.checked
                        text: "Keeping the existing EFI partition is right for dual boot: Windows' boot files stay."
                        wrapMode: Text.WordWrap; Layout.fillWidth: true; color: c.textVariant; font.pixelSize: 13
                    }
                }
            }
        }
    }
}
