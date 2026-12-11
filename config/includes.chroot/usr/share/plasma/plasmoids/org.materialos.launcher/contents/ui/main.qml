/*
 * Material OS launcher — a round button on the shelf that opens a Pixel-style app drawer:
 * a pill search bar and every app, A–Z, on tonal Material circles. Icons cascade in when it opens.
 * Typing searches apps, settings and more (KRunner). The Meta (Windows) key opens it.
 * Colors follow the wallpaper (Material.qml).
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker

PlasmoidItem {
    id: root

    Material { id: materialColors }          // a child, so it hears about color changes
    readonly property Item m: materialColors
    property string query: ""
    property int openCount: 0
    property double openedAt: 0

    // All apps, flat and sorted: the root model's "All Applications" row is the biggest one
    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        appletInterface: root
        autoPopulate: true
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: false
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        appNameFormat: 0
        onRefreshed: root.pickAllApps()
        onCountChanged: root.pickAllApps()
    }
    property var allApps: null
    function pickAllApps() {
        let best = null, bestCount = -1
        for (let i = 0; i < rootModel.count; i++) {
            const model = rootModel.modelForRow(i)
            if (model && model.count > bestCount) { best = model; bestCount = model.count }
        }
        allApps = best
    }
    Component.onCompleted: pickAllApps()

    readonly property Kicker.RunnerModel runner: Kicker.RunnerModel {
        appletInterface: root
        mergeResults: true
        query: root.query
    }
    readonly property var results: query !== "" && runner.count > 0 ? runner.modelForRow(0) : null

    Plasmoid.icon: "applications-all"
    Plasmoid.title: "Apps"
    toolTipMainText: "Apps"
    toolTipSubText: "Search and open apps"
    preferredRepresentation: compactRepresentation
    fullRepresentation: Item { }        // never shown: the drawer lives in its own centred dialog below
    activationTogglesExpanded: false

    // open state of the drawer (not Plasma's "expanded": that would anchor a popup to the Start button)
    property bool drawerOpen: false
    property Item centerMark: null
    onDrawerOpenChanged: {
        if (root.drawerOpen) {
            root.openCount++
            root.openedAt = Date.now()
            if (root.centerMark) root.centerMark.moveToMiddle()
        } else {
            root.query = ""
        }
        dialog.visible = root.drawerOpen
    }
    // Meta, Alt+Space and the search key ask Plasma to expand the launcher's own popup: send that
    // to the centred drawer instead, and keep Plasma's popup shut
    onExpandedChanged: {
        if (root.expanded) {
            root.expanded = false
            root.drawerOpen = !root.drawerOpen
        }
    }

    // ---------------------------------------------------------------- shelf button
    compactRepresentation: MouseArea {
        id: button
        readonly property var m: root.m
        Component.onCompleted: root.centerMark = mark
        // an invisible 1 px item at the middle of the dock (the dock is centred on the screen), so the
        // drawer, anchored to it, opens in the middle of the screen
        Item {
            id: mark
            width: 1; height: button.height
            function moveToMiddle() {
                const win = button.Window.window
                if (!win) return
                const here = button.mapToItem(null, 0, 0)
                x = Math.round(win.width / 2 - here.x)
            }
        }
        readonly property color base: root.drawerOpen ? m.primary : m.primaryContainer
        readonly property color ink: root.drawerOpen ? m.primaryText : m.primaryContainerText
        Layout.minimumWidth: height
        Layout.preferredWidth: height
        Layout.fillHeight: true
        hoverEnabled: true
        onClicked: root.drawerOpen = !root.drawerOpen

        Rectangle {
            id: circle
            anchors.centerIn: parent
            width: Math.max(30, Math.min(parent.height - 10, 42)); height: width
            // circle when closed, rounded square while the drawer is open (M3 Expressive morph)
            radius: root.drawerOpen ? width * 0.32 : width / 2
            Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
            color: button.pressed ? button.m.press(button.base, button.ink)
                 : button.containsMouse ? button.m.hover(button.base, button.ink) : button.base
            Behavior on color { ColorAnimation { duration: button.m.medium2 } }
            scale: button.pressed ? 0.9 : 1
            Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }

            // 3 × 3 dots that turn a little when the drawer opens
            Grid {
                anchors.centerIn: parent
                columns: 3
                spacing: circle.width * 0.1
                rotation: root.drawerOpen ? 45 : 0
                Behavior on rotation { SpringAnimation { spring: 3; damping: 0.3; epsilon: 0.2 } }
                Repeater {
                    model: 9
                    Rectangle {
                        width: circle.width * 0.11; height: width; radius: width / 2
                        color: button.ink
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- app drawer
    // The drawer lives in a dialog of its own, placed in the middle of the screen (like the video).
    // As a plasmoid popup, Plasma would hang it off the Start button, which sits left of the dock's
    // middle, so the whole menu leaned to one side.
    PlasmaCore.Dialog {
        id: dialog
        visualParent: root.centerMark
        location: Plasmoid.location            // the dock's edge: the drawer opens above it
        hideOnWindowDeactivate: true
        onVisibleChanged: {
            if (visible) requestActivate()
            else root.drawerOpen = false
        }

        mainItem: Item {
        id: drawer
        readonly property var m: root.m
        readonly property int columns: 6
        width: Kirigami.Units.gridUnit * 38
        height: Kirigami.Units.gridUnit * 29

        Connections {
            target: root
            function onOpenCountChanged() {
                search.text = ""
                search.forceActiveFocus()
                grid.currentIndex = -1
                grid.positionViewAtBeginning()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 16

            // search bar (pill), drops in when the drawer opens
            QQC2.TextField {
                id: search
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                placeholderText: "Search apps, settings and files"
                placeholderTextColor: drawer.m.textVariant
                color: drawer.m.text
                font { family: drawer.m.font; pixelSize: 16 }
                leftPadding: 56; rightPadding: 20
                focus: true
                onTextChanged: root.query = text
                background: Rectangle {
                    radius: height / 2
                    color: drawer.m.containerHigh
                    border.width: search.activeFocus ? 2 : 0
                    border.color: drawer.m.primary
                    Kirigami.Icon {
                        anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
                        width: 22; height: 22
                        source: "search"
                        isMask: true
                        color: drawer.m.textVariant
                    }
                }
                Keys.onEscapePressed: root.drawerOpen = false
                Keys.onReturnPressed: drawer.launch(0)
                Keys.onEnterPressed: drawer.launch(0)
                Keys.onDownPressed: { grid.forceActiveFocus(); grid.currentIndex = 0 }
                AppearAnim { target: search; trigger: root.openCount; fromScale: 0.92 }
            }

            Text {
                text: root.query === "" ? "All apps" : (root.results ? "Results" : "No results")
                color: drawer.m.textVariant
                font { family: drawer.m.font; pixelSize: 14; weight: Font.Medium }
                Layout.leftMargin: 10
            }

            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: root.query === "" ? root.allApps : root.results
                cellWidth: Math.floor(width / drawer.columns)
                cellHeight: 120
                keyNavigationEnabled: true
                currentIndex: -1
                boundsBehavior: Flickable.DragAndOvershootBounds
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                Keys.onReturnPressed: drawer.launch(currentIndex)
                Keys.onEnterPressed: drawer.launch(currentIndex)
                Keys.onEscapePressed: root.drawerOpen = false

                // crossfade when switching between all apps and search results
                onModelChanged: { opacity = 0; fadeIn.restart() }
                NumberAnimation { id: fadeIn; target: grid; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutCubic }

                delegate: Item {
                    id: cell
                    width: grid.cellWidth
                    height: grid.cellHeight
                    readonly property bool hot: cellArea.containsMouse || GridView.isCurrentItem
                    readonly property int row: Math.floor(index / drawer.columns)
                    readonly property int col: index % drawer.columns

                    // cascade in only for the cells visible when the drawer opens (not while scrolling)
                    Component.onCompleted: {
                        if (Date.now() - root.openedAt < 400 && row < 5) {
                            cellBody.opacity = 0
                            cascade.start()
                        }
                    }
                    SequentialAnimation {
                        id: cascade
                        ScriptAction { script: { cellBody.opacity = 0; cellBody.scale = 0.82; cellShift.y = 24 } }
                        PauseAnimation { duration: 40 + cell.row * 45 + cell.col * 14 }
                        ParallelAnimation {
                            NumberAnimation { target: cellBody; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutCubic }
                            NumberAnimation { target: cellBody; property: "scale"; to: 1; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                            NumberAnimation { target: cellShift; property: "y"; to: 0; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                        }
                    }

                    Item {
                        id: cellBody
                        anchors.fill: parent
                        transform: Translate { id: cellShift }

                        Rectangle {
                            anchors { fill: parent; margins: 4 }
                            radius: 24
                            color: cellArea.pressed ? Qt.rgba(drawer.m.text.r, drawer.m.text.g, drawer.m.text.b, 0.12)
                                 : cell.hot ? Qt.rgba(drawer.m.text.r, drawer.m.text.g, drawer.m.text.b, 0.08) : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                        ColumnLayout {
                            anchors { fill: parent; margins: 10 }
                            spacing: 8
                            scale: cellArea.pressed ? 0.9 : 1
                            Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }
                            // tonal circle behind every icon, so mixed icon styles look like one set
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 58; implicitHeight: 58; radius: 29
                                color: drawer.m.containerHigh
                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: 38; height: 38
                                    source: model.decoration
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                text: model.display
                                color: drawer.m.text
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignTop
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font { family: drawer.m.font; pixelSize: 13 }
                            }
                        }
                    }
                    MouseArea {
                        id: cellArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: drawer.launch(index)
                    }
                }
            }
        }

        function launch(i) {
            const model = grid.model
            if (!model || i < 0 || i >= grid.count) return
            model.trigger(i, "", null)
            root.drawerOpen = false
        }
        }
    }
}
