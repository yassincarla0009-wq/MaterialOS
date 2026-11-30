// Pixel-style entrance: fade in while scaling up with Material's emphasized-decelerate curve.
// Restarts whenever `trigger` changes (the panel bumps it each time it opens). Stagger with `delay`.
import QtQuick

SequentialAnimation {
    id: a
    property Item target
    property int delay: 0
    property real fromScale: 0.88
    property int trigger: 0
    onTriggerChanged: if (target) restart()

    ScriptAction { script: { a.target.opacity = 0; a.target.scale = a.fromScale } }
    PauseAnimation { duration: a.delay }
    ParallelAnimation {
        NumberAnimation {
            target: a.target; property: "opacity"; to: 1
            duration: 220; easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: a.target; property: "scale"; to: 1
            duration: 480
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
        }
    }
}
