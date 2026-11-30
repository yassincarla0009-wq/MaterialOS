// Material Files — the Material You 3 file manager of Material OS.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import "../material-settings/components"

QQC2.ApplicationWindow {
    id: app
    width: Math.min(1240, Screen.desktopAvailableWidth - 24); height: Math.min(800, Screen.desktopAvailableHeight - 90)
    minimumWidth: 760; minimumHeight: 460
    visible: true
    color: md.surface
    font.family: "Roboto"
    title: (folder === homeDir ? "Home" : folderName(folder)) + " — Files"

    Palette { id: md; source: backend }

    readonly property string homeDir: home
    readonly property string trashDir: home + "/.local/share/Trash/files"
    property string folder: startFolder
    property var back: []
    property var forward: []
    property bool grid: true
    property bool showHidden: false
    property var selected: ({})
    property int selectedCount: 0
    property int anchorIndex: -1
    property int generation: 0          // bumps on every folder change (drives the cascade)
    property double changedAt: 0
    property var places: []
    property var drives: []
    readonly property bool inTrash: folder === trashDir

    function folderName(p) { return p === "/" ? "Computer" : p.split("/").filter(s => s).pop() }
    function go(path, record) {
        if (!path || path === folder) return
        if (record !== false) { back = back.concat([folder]); forward = [] }
        folder = path
        clearSelection()
        search.text = ""
        generation++
        changedAt = Date.now()
    }
    function goBack() { if (back.length) { forward = [folder].concat(forward); const p = back[back.length - 1]; back = back.slice(0, -1); go(p, false) } }
    function goForward() { if (forward.length) { back = back.concat([folder]); const p = forward[0]; forward = forward.slice(1); go(p, false) } }
    function goUp() { if (folder !== "/") go(folder.substring(0, folder.lastIndexOf("/")) || "/") }

    // only when something changed: rebuilding the list would swallow a click in progress
    property string drivesJson: ""
    function refreshDrives() {
        const j = backend.drives()
        if (j !== drivesJson) { drivesJson = j; drives = JSON.parse(j) }
    }

    function clearSelection() { selected = ({}); selectedCount = 0; anchorIndex = -1 }
    function isSelected(p) { return selected[p] === true }
    function select(p, on) { const s = Object.assign({}, selected); if (on) s[p] = true; else delete s[p]; selected = s; selectedCount = Object.keys(s).length }
    function selectedPaths() { return Object.keys(selected) }
    function clickItem(index, path, mods) {
        if (mods & Qt.ControlModifier) { select(path, !isSelected(path)); anchorIndex = index }
        else if ((mods & Qt.ShiftModifier) && anchorIndex >= 0) {
            const s = {}
            for (let i = Math.min(anchorIndex, index); i <= Math.max(anchorIndex, index); i++) s[fm.get(i, "filePath")] = true
            selected = s; selectedCount = Object.keys(s).length
        } else { selected = ({ [path]: true }); selectedCount = 1; anchorIndex = index }
    }
    function selectAll() { const s = {}; for (let i = 0; i < fm.count; i++) s[fm.get(i, "filePath")] = true; selected = s; selectedCount = fm.count }
    function openItem(path, isDir) {
        if (isDir) go(path)
        else if (!inTrash) backend.open(path)
    }

    // clipboard (shared with other apps)
    function copySel(cut) { if (selectedCount) { backend.setClipboard(selectedPaths(), cut); toast(selectedCount + (cut ? " to move" : " copied")) } }
    function pasteHere() {
        const c = JSON.parse(backend.clipboard())
        if (c.paths.length) backend.paste(c.paths, folder, c.cut)
    }
    function trashSel() {
        if (!selectedCount) return
        if (inTrash) { confirm.ask("Delete forever?", selectedCount + " item(s) will be deleted. This can't be undone.", "Delete", () => backend.deleteForever(selectedPaths())) }
        else backend.trash(selectedPaths())
        clearSelection()
    }

    Component.onCompleted: {
        places = JSON.parse(backend.places())
        refreshDrives()
        changedAt = Date.now()
    }
    Connections {
        target: backend
        function onOpDone(op, ok, message) { if (message) app.toast(message) }
        function onDrivesChanged() { app.refreshDrives() }
    }
    Timer { interval: 4000; running: true; repeat: true; onTriggered: app.refreshDrives() }

    FolderListModel {
        id: fm
        folder: "file://" + encodeURI(app.folder)
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: app.showHidden
        caseSensitive: false
        sortCaseSensitive: false
        nameFilters: search.text ? ["*" + search.text + "*"] : []
    }

    // ------------------------------------------------------------------ keyboard
    Shortcut { sequences: [StandardKey.Back, "Alt+Left", "Backspace"]; onActivated: app.goBack() }
    Shortcut { sequences: [StandardKey.Forward, "Alt+Right"]; onActivated: app.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: app.goUp() }
    Shortcut { sequence: "Alt+Home"; onActivated: app.go(app.homeDir) }
    Shortcut { sequences: [StandardKey.Copy]; onActivated: app.copySel(false) }
    Shortcut { sequences: [StandardKey.Cut]; onActivated: app.copySel(true) }
    Shortcut { sequences: [StandardKey.Paste]; onActivated: app.pasteHere() }
    Shortcut { sequences: [StandardKey.SelectAll]; onActivated: app.selectAll() }
    Shortcut { sequences: [StandardKey.Delete]; onActivated: app.trashSel() }
    Shortcut { sequence: "Shift+Del"; onActivated: if (app.selectedCount) confirm.ask("Delete forever?", app.selectedCount + " item(s) will be deleted. This can't be undone.", "Delete", () => { backend.deleteForever(app.selectedPaths()); app.clearSelection() }) }
    Shortcut { sequence: "F2"; onActivated: if (app.selectedCount === 1) renameDialog.ask(app.selectedPaths()[0]) }
    Shortcut { sequence: "Ctrl+H"; onActivated: app.showHidden = !app.showHidden }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: newFolderDialog.ask() }
    Shortcut { sequences: [StandardKey.Find]; onActivated: search.forceActiveFocus() }
    Shortcut { sequence: "Esc"; onActivated: { if (search.text) search.text = ""; else app.clearSelection() } }

    // ------------------------------------------------------------------ layout
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ---- places rail
        ColumnLayout {
            Layout.preferredWidth: 270
            Layout.maximumWidth: 270
            Layout.fillWidth: false
            Layout.fillHeight: true
            Layout.margins: 12
            spacing: 4

            Text {
                Layout.leftMargin: 16; Layout.topMargin: 12; Layout.bottomMargin: 10
                text: "Files"
                color: md.text
                font { family: md.font; pixelSize: 32 }
            }
            MButton {
                Layout.leftMargin: 4; Layout.bottomMargin: 10
                text: "New folder"; icon: "folder-new"; style: "tonal"
                enabled: !app.inTrash
                onClicked: newFolderDialog.ask()
            }
            // places and drives scroll, so drives stay reachable on small screens
            Flickable {
                id: railFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: rail.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            ColumnLayout {
            id: rail
            width: railFlick.width
            spacing: 4
            Repeater {
                model: app.places
                delegate: MItem {
                    required property var modelData
                    icon: modelData.icon
                    title: modelData.name
                    clickable: true
                    selected: app.folder === modelData.path
                    radius: 28
                    implicitHeight: app.height < 740 ? 44 : 52
                    iconFill: selected ? md.primaryContainer : "transparent"
                    iconInk: selected ? md.primaryContainerText : md.textVariant
                    onClicked: app.go(modelData.path)
                }
            }
            MSection { text: "Devices"; visible: app.drives.length > 0 }
            Repeater {
                model: app.drives
                delegate: MItem {
                    required property var modelData
                    icon: modelData.icon
                    title: modelData.name
                    subtitle: modelData.mounted ? "" : "Not open"
                    clickable: true
                    selected: modelData.mounted !== "" && app.folder.startsWith(modelData.mounted)
                    radius: 28
                    iconFill: "transparent"; iconInk: md.textVariant
                    onClicked: {
                        const mp = modelData.mounted || backend.mount(modelData.device)
                        if (mp) app.go(mp)
                        app.refreshDrives()
                    }
                    Rectangle {
                        visible: modelData.removable && modelData.mounted !== ""
                        implicitWidth: 36; implicitHeight: 36; radius: 18
                        color: ej.containsMouse ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.1) : "transparent"
                        Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: "media-eject"; isMask: true; color: md.textVariant }
                        MouseArea {
                            id: ej
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { if (app.folder.startsWith(modelData.mounted)) app.go(app.homeDir); backend.eject(modelData.device) }
                        }
                    }
                }
            }
            }
            }
            // free space on the current drive
            ColumnLayout {
                id: freeBox
                Layout.fillWidth: true
                Layout.margins: 12
                spacing: 6
                property var fs: { app.folder; app.generation; return JSON.parse(backend.freeSpace(app.folder)) }
                visible: freeBox.fs.total !== undefined
                Text { text: app.size(freeBox.fs.free) + " free of " + app.size(freeBox.fs.total); color: md.textVariant; font { family: md.font; pixelSize: 13 } }
                Rectangle {
                    Layout.fillWidth: true
                    height: 6; radius: 3
                    color: md.containerHighest
                    Rectangle {
                        height: parent.height; radius: 3
                        width: parent.width * (freeBox.fs.total ? 1 - freeBox.fs.free / freeBox.fs.total : 0)
                        color: md.primary
                    }
                }
            }
        }

        // ---- main area
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 12; Layout.rightMargin: 12; Layout.bottomMargin: 12
            spacing: 12

            // toolbar: back / forward / up, breadcrumbs, search, view
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                RoundIcon { icon: "go-previous"; enabled: app.back.length > 0; onClicked: app.goBack() }
                RoundIcon { icon: "go-next"; enabled: app.forward.length > 0; onClicked: app.goForward() }
                RoundIcon { icon: "go-up"; enabled: app.folder !== "/"; onClicked: app.goUp() }

                // breadcrumb chips
                Flickable {
                    id: crumbsFlick
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    contentWidth: crumbs.implicitWidth
                    clip: true
                    flickableDirection: Flickable.HorizontalFlick
                    onContentWidthChanged: contentX = Math.max(0, contentWidth - width)
                    Row {
                        id: crumbs
                        height: parent.height
                        spacing: 2
                        readonly property var parts: {
                            const f = app.folder
                            const inHome = f === app.homeDir || f.startsWith(app.homeDir + "/")
                            const base = inHome ? app.homeDir : ""
                            const rest = (inHome ? f.substring(app.homeDir.length) : f).split("/").filter(s => s)
                            const out = [{ name: inHome ? "Home" : "Computer", path: inHome ? app.homeDir : "/" }]
                            let acc = base
                            for (const r of rest) { acc += "/" + r; out.push({ name: r, path: acc }) }
                            return out
                        }
                        Repeater {
                            model: crumbs.parts
                            delegate: Row {
                                required property var modelData
                                required property int index
                                height: crumbs.height
                                spacing: 2
                                Kirigami.Icon {
                                    visible: index > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16; height: 16; source: "go-next"; isMask: true; color: md.outline
                                }
                                Rectangle {
                                    readonly property bool last: index === crumbs.parts.length - 1
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: crumbText.implicitWidth + 28; height: 40; radius: 20
                                    color: last ? md.secondaryContainer : (ca.containsMouse ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.08) : "transparent")
                                    Text {
                                        id: crumbText
                                        anchors.centerIn: parent
                                        text: modelData.name
                                        color: parent.last ? md.secondaryContainerText : md.textVariant
                                        font { family: md.font; pixelSize: 15; weight: parent.last ? Font.Medium : Font.Normal }
                                    }
                                    MouseArea { id: ca; anchors.fill: parent; hoverEnabled: true; onClicked: app.go(modelData.path) }
                                }
                            }
                        }
                    }
                }

                MField {
                    id: search
                    Layout.preferredWidth: 260
                    implicitHeight: 44
                    placeholderText: "Search this folder"
                    leftPadding: 44
                    background: Rectangle {
                        radius: height / 2
                        color: md.containerHigh
                        border.width: search.activeFocus ? 2 : 0
                        border.color: md.primary
                        Kirigami.Icon { anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
width: 18; height: 18; source: "search"; isMask: true; color: md.textVariant }
                    }
                }
                RoundIcon { icon: app.grid ? "view-list-details" : "view-list-icons"; onClicked: app.grid = !app.grid }
                RoundIcon { id: moreButton; icon: "view-more-symbolic"; onClicked: viewMenu.openAt(moreButton, 0, moreButton.height) }
            }

            // trash banner
            Rectangle {
                visible: app.inTrash
                Layout.fillWidth: true
                implicitHeight: 56; radius: 20
                color: md.tertiaryContainer
                RowLayout {
                    anchors { fill: parent; leftMargin: 18; rightMargin: 8 }
                    Text { Layout.fillWidth: true; text: "Items in Trash can be restored, or deleted forever."; color: md.tertiaryContainerText; font { family: md.font; pixelSize: 14 } }
                    MButton { text: "Empty trash"; style: "text"; enabled: fm.count > 0; onClicked: confirm.ask("Empty trash?", "Everything in Trash will be deleted forever.", "Empty", () => backend.emptyTrash()) }
                }
            }

            // the files
            Rectangle {
                id: surface
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 32
                color: md.container
                clip: true

                // folder change: Material fade-through
                transform: Scale { id: surfaceScale; origin.x: surface.width / 2; origin.y: 0 }
                Connections {
                    target: app
                    function onGenerationChanged() { fadeThrough.restart() }
                }
                SequentialAnimation {
                    id: fadeThrough
                    ScriptAction { script: { views.opacity = 0; surfaceScale.xScale = surfaceScale.yScale = 0.985 } }
                    ParallelAnimation {
                        NumberAnimation { target: views; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: surfaceScale; properties: "xScale,yScale"; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    }
                }

                // click on empty space: clear selection / menu for the folder
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        app.clearSelection()
                        if (mouse.button === Qt.RightButton) folderMenu.openAt(this, mouse.x, mouse.y)
                    }
                }

                Item {
                    id: views
                    anchors.fill: parent
                    anchors.margins: 12

                    GridView {
                        id: gridView
                        visible: app.grid
                        anchors.fill: parent
                        model: fm
                        clip: true
                        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 150)))
                        cellHeight: 168
                        boundsBehavior: Flickable.DragAndOvershootBounds
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                        delegate: FileCell { width: gridView.cellWidth; height: gridView.cellHeight; gridMode: true }
                    }
                    ListView {
                        id: listView
                        visible: !app.grid
                        anchors.fill: parent
                        model: fm
                        clip: true
                        spacing: 2
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                        delegate: FileCell { width: listView.width; height: 56; gridMode: false }
                    }

                    // empty folder
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: fm.status === FolderListModel.Ready && fm.count === 0
                        spacing: 12
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: 112; implicitHeight: 112; radius: 36
                            color: md.containerHigh
                            Kirigami.Icon { anchors.centerIn: parent; width: 56; height: 56; source: app.inTrash ? "user-trash" : search.text ? "search" : "folder-open"; isMask: true; color: md.outline }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: search.text ? "Nothing matches “" + search.text + "”" : app.inTrash ? "Trash is empty" : "This folder is empty"
                            color: md.textVariant
                            font { family: md.font; pixelSize: 16 }
                        }
                    }
                }
            }

            // status line
            Text {
                Layout.leftMargin: 16
                text: fm.count + " item" + (fm.count === 1 ? "" : "s") + (app.selectedCount ? "  ·  " + app.selectedCount + " selected" : "")
                color: md.textVariant
                font { family: md.font; pixelSize: 13 }
            }
        }
    }

    // ------------------------------------------------------------------ pieces
    function size(b) {
        if (b === undefined) return ""
        if (b >= 1e12) return (b / 1e12).toFixed(1) + " TB"
        if (b >= 1e9) return (b / 1e9).toFixed(1) + " GB"
        if (b >= 1e6) return (b / 1e6).toFixed(1) + " MB"
        if (b >= 1e3) return Math.round(b / 1e3) + " KB"
        return b + " bytes"
    }
    readonly property var imageExts: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif", "heic", "ico"]

    component RoundIcon: Rectangle {
        id: ri
        property string icon
        signal clicked()
        implicitWidth: 44; implicitHeight: 44; radius: 22
        opacity: enabled ? 1 : 0.38
        color: ria.pressed ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.12) : ria.containsMouse ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.08) : "transparent"
        scale: ria.pressed ? 0.9 : 1
        Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }
        Kirigami.Icon { anchors.centerIn: parent; width: 22; height: 22; source: ri.icon; isMask: true; color: md.text }
        MouseArea { id: ria; anchors.fill: parent; hoverEnabled: true; enabled: ri.enabled; onClicked: ri.clicked() }
    }

    // one file or folder, as a grid tile or a list row
    component FileCell: Item {
        id: cell
        required property int index
        required property string fileName
        required property string filePath
        required property bool fileIsDir
        required property var fileSize
        required property var fileModified
        required property string fileSuffix
        property bool gridMode: true
        readonly property bool sel: app.isSelected(filePath)
        readonly property bool isImage: !fileIsDir && app.imageExts.indexOf(fileSuffix.toLowerCase()) >= 0
        readonly property string iconName: backend.iconFor(filePath)

        // cascade in after a folder change (first screenful only)
        Component.onCompleted: if (Date.now() - app.changedAt < 350 && index < 36) cascade.start()
        SequentialAnimation {
            id: cascade
            ScriptAction { script: { body.opacity = 0; body.scale = 0.9 } }
            PauseAnimation { duration: 20 + cell.index * 14 }
            ParallelAnimation {
                NumberAnimation { target: body; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                NumberAnimation { target: body; property: "scale"; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
            }
        }

        Item {
            id: body
            anchors.fill: parent

            Rectangle {     // selection / hover background
                anchors { fill: parent; margins: cell.gridMode ? 4 : 0 }
                radius: cell.gridMode ? 24 : 20
                color: cell.sel ? md.secondaryContainer
                     : area.pressed ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.12)
                     : area.containsMouse ? Qt.rgba(md.text.r, md.text.g, md.text.b, 0.06) : "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            // the tile: thumbnail for images, icon on a tonal shape otherwise
            Item {
                id: tile
                readonly property int s: cell.gridMode ? 96 : 40
                width: s; height: s
                x: cell.gridMode ? (cell.width - s) / 2 : 12
                y: cell.gridMode ? 12 : (cell.height - s) / 2
                scale: area.pressed ? 0.93 : 1
                Behavior on scale { SpringAnimation { spring: 5; damping: 0.3; epsilon: 0.002 } }

                Rectangle {
                    anchors.fill: parent
                    visible: !thumbReady.visible
                    radius: cell.fileIsDir ? tile.s * 0.28 : tile.s * 0.24
                    color: cell.sel ? Qt.rgba(md.secondaryContainerText.r, md.secondaryContainerText.g, md.secondaryContainerText.b, 0.1)
                         : cell.fileIsDir ? md.primaryContainer : md.containerHighest
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: tile.s * 0.56; height: width
                        source: cell.fileIsDir ? "folder" : cell.iconName
                        isMask: cell.fileIsDir
                        color: md.primaryContainerText
                    }
                }
                Image {
                    id: thumb
                    anchors.fill: parent
                    visible: false
                    source: cell.isImage ? "file://" + encodeURI(cell.filePath) : ""
                    sourceSize.width: 256; sourceSize.height: 256
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                }
                Kirigami.ShadowedTexture {
                    id: thumbReady
                    anchors.fill: parent
                    visible: cell.isImage && thumb.status === Image.Ready
                    source: thumb
                    radius: tile.s * 0.2
                }
            }

            // names
            Text {
                visible: cell.gridMode
                anchors { left: parent.left; right: parent.right; top: tile.bottom; topMargin: 10; leftMargin: 10; rightMargin: 10 }
                text: cell.fileName
                color: cell.sel ? md.secondaryContainerText : md.text
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 2
                elide: Text.ElideMiddle
                font { family: md.font; pixelSize: 13 }
            }
            RowLayout {
                visible: !cell.gridMode
                anchors { left: tile.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 20 }
                spacing: 16
                Text { Layout.fillWidth: true; text: cell.fileName; elide: Text.ElideMiddle; color: cell.sel ? md.secondaryContainerText : md.text; font { family: md.font; pixelSize: 15 } }
                Text { Layout.preferredWidth: 90; horizontalAlignment: Text.AlignRight; text: cell.fileIsDir ? "" : app.size(cell.fileSize); color: md.textVariant; font { family: md.font; pixelSize: 13 } }
                Text { Layout.preferredWidth: 150; horizontalAlignment: Text.AlignRight; text: Qt.formatDateTime(cell.fileModified, "d MMM yyyy, hh:mm"); color: md.textVariant; font { family: md.font; pixelSize: 13 } }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (!cell.sel) app.clickItem(cell.index, cell.filePath, 0)
                    itemMenu.target = cell
                    itemMenu.openAt(area, mouse.x, mouse.y)
                } else {
                    app.clickItem(cell.index, cell.filePath, mouse.modifiers)
                }
            }
            onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) app.openItem(cell.filePath, cell.fileIsDir) }
        }
    }

    // ------------------------------------------------------------------ menus
    MMenu {
        id: itemMenu
        property Item target
        readonly property bool many: app.selectedCount > 1
        entries: app.inTrash ? [
            { icon: "edit-undo", text: "Restore", action: () => { backend.restore(app.selectedPaths()); app.clearSelection() } },
            { icon: "edit-delete", text: "Delete forever", danger: true, action: () => app.trashSel() }
        ] : [
            { icon: "document-open", text: "Open", enabled: !many, action: () => app.openItem(target.filePath, target.fileIsDir) },
            { icon: "document-open-folder", text: "Open with…", enabled: !many && target && !target.fileIsDir, action: () => backend.openWith(target.filePath) },
            { separator: true },
            { icon: "edit-cut", text: "Cut", action: () => app.copySel(true) },
            { icon: "edit-copy", text: "Copy", action: () => app.copySel(false) },
            { icon: "edit-rename", text: "Rename", enabled: !many, action: () => renameDialog.ask(target.filePath) },
            { icon: "edit-copy-path", text: "Copy path", enabled: !many, action: () => { backend.copyText(target.filePath); app.toast("Path copied") } },
            { icon: "documentinfo", text: "Details", enabled: !many, action: () => details.show(target.filePath) },
            { separator: true },
            { icon: "user-trash", text: "Move to Trash", danger: true, action: () => app.trashSel() }
        ]
    }
    MMenu {
        id: folderMenu
        entries: app.inTrash ? [
            { icon: "trash-empty", text: "Empty trash", danger: true, action: () => confirm.ask("Empty trash?", "Everything in Trash will be deleted forever.", "Empty", () => backend.emptyTrash()) }
        ] : [
            { icon: "folder-new", text: "New folder", action: () => newFolderDialog.ask() },
            { icon: "edit-paste", text: "Paste", action: () => app.pasteHere() },
            { icon: "edit-select-all", text: "Select all", action: () => app.selectAll() },
            { separator: true },
            { icon: "utilities-terminal", text: "Open terminal here", action: () => backend.terminalHere(app.folder) },
            { icon: "edit-copy-path", text: "Copy folder path", action: () => { backend.copyText(app.folder); app.toast("Path copied") } }
        ]
    }
    MMenu {
        id: viewMenu
        entries: [
            { icon: app.grid ? "view-list-details" : "view-list-icons", text: app.grid ? "List view" : "Grid view", action: () => app.grid = !app.grid },
            { icon: app.showHidden ? "view-hidden" : "view-visible", text: app.showHidden ? "Hide hidden files" : "Show hidden files", action: () => app.showHidden = !app.showHidden },
            { separator: true },
            { icon: "sort-name", text: "Sort by name", action: () => fm.sortField = FolderListModel.Name },
            { icon: "view-sort-descending", text: "Sort by date", action: () => fm.sortField = FolderListModel.Time },
            { icon: "view-sort", text: "Sort by size", action: () => fm.sortField = FolderListModel.Size },
            { icon: "view-sort-ascending", text: "Sort by type", action: () => fm.sortField = FolderListModel.Type }
        ]
    }

    // ------------------------------------------------------------------ dialogs
    component MDialog: QQC2.Popup {
        id: dlg
        property string heading
        default property alias body: bodyCol.data
        anchors.centerIn: QQC2.Overlay.overlay
        modal: true
        focus: true
        padding: 24
        width: 420
        QQC2.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.45) }
        background: Kirigami.ShadowedRectangle { radius: 28; color: md.containerHigh; shadow.size: 24; shadow.color: Qt.rgba(0, 0, 0, 0.4) }
        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 150 }
                NumberAnimation { property: "scale"; from: 0.88; to: 1; duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
            }
        }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 120 } }
        contentItem: ColumnLayout {
            id: bodyCol
            spacing: 16
            Text { text: dlg.heading; color: md.text; font { family: md.font; pixelSize: 24 } }
        }
    }

    MDialog {
        id: newFolderDialog
        heading: "New folder"
        function ask() { nameField.text = "New folder"; open(); nameField.forceActiveFocus(); nameField.selectAll() }
        function done() { const n = backend.newFolder(app.folder, nameField.text); close(); if (n) app.toast("Created “" + n + "”") }
        MField { id: nameField; Layout.fillWidth: true; onAccepted: newFolderDialog.done() }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            MButton { text: "Cancel"; style: "text"; onClicked: newFolderDialog.close() }
            MButton { text: "Create"; onClicked: newFolderDialog.done() }
        }
    }
    MDialog {
        id: renameDialog
        property string path
        heading: "Rename"
        function ask(p) {
            path = p
            const name = p.split("/").pop()
            renameField.text = name
            open()
            renameField.forceActiveFocus()
            const dot = name.lastIndexOf(".")
            if (dot > 0) renameField.select(0, dot); else renameField.selectAll()   // keep the extension
        }
        function done() { if (backend.rename(path, renameField.text)) app.clearSelection(); close() }
        MField { id: renameField; Layout.fillWidth: true; onAccepted: renameDialog.done() }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            MButton { text: "Cancel"; style: "text"; onClicked: renameDialog.close() }
            MButton { text: "Rename"; onClicked: renameDialog.done() }
        }
    }
    MDialog {
        id: confirm
        property string message
        property string actionText
        property var onYes
        function ask(h, msg, act, fn) { heading = h; message = msg; actionText = act; onYes = fn; open() }
        Text { Layout.fillWidth: true; text: confirm.message; wrapMode: Text.WordWrap; color: md.textVariant; font { family: md.font; pixelSize: 15 } }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            MButton { text: "Cancel"; style: "text"; onClicked: confirm.close() }
            MButton { text: confirm.actionText; danger: true; onClicked: { confirm.close(); confirm.onYes() } }
        }
    }
    MDialog {
        id: details
        property var d: ({})
        function show(p) { d = JSON.parse(backend.details(p)); heading = p.split("/").pop(); open() }
        Repeater {
            model: [["Type", details.d.kind], ["Size", app.size(details.d.size) + (details.d.count ? " · " + details.d.count + " items" : "")],
                    ["Modified", details.d.modified ? Qt.formatDateTime(new Date(details.d.modified), "d MMMM yyyy, hh:mm") : ""], ["Location", details.d.path]]
            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 2
                Text { text: modelData[0]; color: md.primary; font { family: md.font; pixelSize: 13; weight: Font.Medium } }
                Text { Layout.fillWidth: true; text: modelData[1] || ""; wrapMode: Text.WrapAnywhere; color: md.text; font { family: md.font; pixelSize: 15 } }
            }
        }
        MButton { Layout.alignment: Qt.AlignRight; text: "Close"; style: "text"; onClicked: details.close() }
    }

    // ------------------------------------------------------------------ snackbar (M3)
    function toast(text) { snackText.text = text; snack.shown = true; snackTimer.restart() }
    Rectangle {
        id: snack
        property bool shown: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: shown ? parent.height - height - 28 : parent.height + 10
        Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] } }
        width: snackText.implicitWidth + 48; height: 48; radius: 12
        color: md.dark ? "#E6E0E9" : "#322F35"
        Text { id: snackText; anchors.centerIn: parent; color: md.dark ? "#322F35" : "#F5EFF7"; font { family: md.font; pixelSize: 14 } }
        Timer { id: snackTimer; interval: 3000; onTriggered: snack.shown = false }
    }
}
