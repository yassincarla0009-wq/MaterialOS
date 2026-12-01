/*
 * Material OS taskbar — every pinned and open app sits on a tonal circle. The focused app's circle
 * fills with the primary color and morphs into a rounded square; open apps get a small indicator,
 * the focused one a wider pill. Click to open / focus / minimize, middle-click for a new window,
 * right-click to pin, unpin or close. Colors follow the wallpaper (Material.qml).
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root
    Material { id: materialColors }          // a child, so it hears about color changes
    readonly property Item m: materialColors
    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }

    TaskManager.TasksModel {
        id: tasksModel
        virtualDesktop: desktopInfo.currentDesktop
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity
        filterByVirtualDesktop: true
        filterByActivity: true
        hideActivatedLaunchers: true            // a pinned app that's open shows once, as the open app
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
    }

    fullRepresentation: Item {
        id: bar
        readonly property real cell: Math.max(36, Math.min(height, 56))
        Layout.minimumWidth: row.implicitWidth
        Layout.preferredWidth: row.implicitWidth
        Layout.fillHeight: true

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 4
            add: Transition {           // new apps pop in
                NumberAnimation { property: "scale"; from: 0.4; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 }
            }
            move: Transition {
                NumberAnimation { property: "x"; duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
            }

            Repeater {
                model: tasksModel
                delegate: Item {
                    id: task
                    required property int index
                    required property var model
                    readonly property bool launcherOnly: model.IsLauncher === true
                    readonly property bool active: model.IsActive === true
                    readonly property bool attention: model.IsDemandingAttention === true
                    readonly property var modelIndex: tasksModel.makeModelIndex(index)
                    readonly property color base: active ? root.m.primaryContainer : root.m.containerHigh
                    readonly property color ink: active ? root.m.primaryContainerText : root.m.text
                    width: bar.cell
                    height: bar.height

                    // the circle (rounded square while focused)
                    Rectangle {
                        id: circle
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        width: bar.cell - 12; height: width
                        radius: task.active ? width * 0.3 : width / 2
                        Behavior on radius { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.25 } }
                        color: area.pressed ? root.m.press(task.base, task.ink)
                             : area.containsMouse ? root.m.hover(task.base, task.ink) : task.base
                        Behavior on color { ColorAnimation { duration: root.m.medium2 } }
                        scale: area.pressed ? 0.88 : 1
                        Behavior on scale { SpringAnimation { spring: 5; damping: 0.28; epsilon: 0.002 } }

                        Kirigami.Icon {
                            id: icon
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.62); height: width
                            source: task.model.decoration
                            // starting up: a gentle bounce until the window appears
                            transform: Translate { id: bounce }
                            SequentialAnimation {
                                running: task.model.IsStartup === true
                                loops: Animation.Infinite
                                onStopped: bounce.y = 0
                                NumberAnimation { target: bounce; property: "y"; to: -5; duration: 260; easing.type: Easing.OutQuad }
                                NumberAnimation { target: bounce; property: "y"; to: 0; duration: 260; easing.type: Easing.InQuad }
                            }
                        }
                    }

                    // open-app indicator: dot when open, wider pill when focused, error color when it wants attention
                    Rectangle {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                        visible: !task.launcherOnly
                        height: 4; radius: 2
                        width: task.active ? 16 : 6
                        Behavior on width { SpringAnimation { spring: 4; damping: 0.3; epsilon: 0.2 } }
                        color: task.attention ? root.m.error : task.active ? root.m.primary : root.m.outline
                    }

                    PlasmaCore.ToolTipArea {
                        anchors.fill: parent
                        mainText: task.model.display || ""
                        subText: task.launcherOnly ? "Pinned" : (task.model.ChildCount > 1 ? task.model.ChildCount + " windows" : "")
                    }

                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                menu.visualParent = task
                                menu.target = task
                                menu.openRelative()
                            } else if (mouse.button === Qt.MiddleButton) {
                                tasksModel.requestNewInstance(task.modelIndex)
                            } else if (task.active && !task.launcherOnly && !task.model.IsGroupParent) {
                                tasksModel.requestToggleMinimized(task.modelIndex)
                            } else {
                                tasksModel.requestActivate(task.modelIndex)
                            }
                        }
                    }
                }
            }
        }

        // right-click menu
        PlasmaExtras.Menu {
            id: menu
            property Item target: null
            readonly property url launcherUrl: target ? target.model.LauncherUrlWithoutIcon : ""
            readonly property bool pinned: target ? tasksModel.launcherPosition(launcherUrl) !== -1 : false
            placement: PlasmaExtras.Menu.TopPosedLeftAlignedPopup

            PlasmaExtras.MenuItem {
                text: "New window"
                icon: "window-new"
                onClicked: tasksModel.requestNewInstance(menu.target.modelIndex)
            }
            PlasmaExtras.MenuItem {
                text: menu.pinned ? "Unpin" : "Pin to shelf"
                icon: menu.pinned ? "window-unpin" : "window-pin"
                onClicked: menu.pinned ? tasksModel.requestRemoveLauncher(menu.launcherUrl)
                                       : tasksModel.requestAddLauncher(menu.launcherUrl)
            }
            PlasmaExtras.MenuItem {
                visible: menu.target ? !menu.target.launcherOnly : false
                text: menu.target && menu.target.model.ChildCount > 1 ? "Close all windows" : "Close"
                icon: "window-close"
                onClicked: tasksModel.requestClose(menu.target.modelIndex)
            }
        }
    }
}
