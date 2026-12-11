// A small line graph with a soft fill under it, for the side cards (CPU temperature, disk writes).
// values: newest last. maxValue: the value at the top edge (0 = fit to the data).
import QtQuick

Canvas {
    id: g
    property var values: []
    property real maxValue: 0
    property real minValue: 0
    property color line: "white"
    property int slots: 40              // how many samples fit across (2 minutes at one every 3 s)
    onValuesChanged: requestPaint()
    onLineChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const v = values || []
        if (v.length < 2 || width <= 0 || height <= 0) return
        let hi = maxValue, lo = minValue
        if (hi <= lo) { hi = Math.max.apply(null, v) + 1; lo = Math.min.apply(null, v) - 1 }     // fit to the data
        if (hi - lo < 1e-6) hi = lo + 1
        const step = width / Math.max(1, slots - 1)
        const x0 = width - (v.length - 1) * step
        const y = val => height - 3 - (height - 6) * Math.max(0, Math.min(1, (val - lo) / (hi - lo)))

        ctx.beginPath()
        ctx.moveTo(x0, y(v[0]))
        for (let i = 1; i < v.length; i++) ctx.lineTo(x0 + i * step, y(v[i]))
        ctx.lineWidth = 2.5
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        const rgb = Math.round(line.r * 255) + "," + Math.round(line.g * 255) + "," + Math.round(line.b * 255)
        ctx.strokeStyle = "rgb(" + rgb + ")"
        ctx.stroke()

        ctx.lineTo(x0 + (v.length - 1) * step, height)
        ctx.lineTo(x0, height)
        ctx.closePath()
        ctx.fillStyle = "rgba(" + rgb + ",0.16)"
        ctx.fill()
    }
}
