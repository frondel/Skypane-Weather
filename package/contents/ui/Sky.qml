import QtQuick
import org.kde.kirigami as Kirigami

// Animated sky for the current conditions, painted inside rounded corners.
Canvas {
    id: sky
    property string kind: "none"   // clear, partly, cloudy, fog, drizzle, rain, snow, storm, none
    property bool day: true
    property real radius: 20
    property real time: 0
    property bool calm: false      // text on top (search): no sun or moon, the rest dimmed
    property var bits: []          // fixed random positions for stars, drops and flakes
    readonly property bool moving: Kirigami.Units.longDuration > 0

    renderStrategy: Canvas.Cooperative
    onKindChanged: requestPaint()
    onDayChanged: requestPaint()
    onCalmChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: {
        var list = []
        for (var i = 0; i < 160; i++) list.push({ x: Math.random(), y: Math.random(), s: Math.random(), p: Math.random() * 6.28 })
        bits = list
    }

    Timer {
        interval: 40; repeat: true
        running: sky.moving && sky.visible && !!sky.Window.window && sky.Window.window.visible
        onTriggered: { sky.time += 0.04; sky.requestPaint() }
    }

    // top and bottom colours; kept deep enough for white text
    function colors() {
        if (kind === "none") return ["#1c2436", "#141a28"]
        if (kind === "clear" || kind === "partly") return day ? ["#1f6fc4", "#4a93cf"] : ["#0a1030", "#2a3566"]
        if (kind === "cloudy") return day ? ["#4a6282", "#6d829c"] : ["#141b2c", "#2c374d"]
        if (kind === "fog") return day ? ["#5b6b7d", "#808d9b"] : ["#1f2733", "#3d4754"]
        if (kind === "snow") return day ? ["#52709a", "#7b92b4"] : ["#1b2440", "#43547a"]
        if (kind === "storm") return ["#141726", "#343a52"]
        return day ? ["#32495f", "#55697e"] : ["#0e1524", "#27344a"]   // rain, drizzle
    }

    function blob(c, x, y, r, rgb, alpha) {
        var g = c.createRadialGradient(x, y, 0, x, y, r)
        g.addColorStop(0, "rgba(" + rgb + "," + alpha + ")")
        g.addColorStop(0.55, "rgba(" + rgb + "," + alpha * 0.6 + ")")
        g.addColorStop(1, "rgba(" + rgb + ",0)")
        c.fillStyle = g
        c.beginPath(); c.arc(x, y, r, 0, 6.2832); c.fill()
    }

    function cloud(c, x, y, scale, rgb, alpha) {
        var puffs = [[-70, 12, 46], [-30, -6, 60], [20, -14, 68], [66, 6, 52], [8, 18, 64]]
        for (var i = 0; i < puffs.length; i++)
            blob(c, x + puffs[i][0] * scale, y + puffs[i][1] * scale, puffs[i][2] * scale, rgb, alpha)
    }

    // a band of clouds drifting left to right and wrapping around
    function clouds(c, count, rgb, alpha) {
        for (var i = 0; i < count; i++) {
            var b = bits[i], span = width + 320
            var x = (b.x * span + time * (5 + 9 * b.s)) % span - 160
            cloud(c, x, 30 + (i / count) * height * 0.42 + b.y * 40, 0.8 + b.s * 0.7, rgb, alpha)
        }
    }

    onPaint: {
        var c = getContext("2d"), w = width, h = height, r = radius, i, b, x, y
        c.reset()
        c.beginPath()
        c.moveTo(r, 0); c.arcTo(w, 0, w, h, r); c.arcTo(w, h, 0, h, r); c.arcTo(0, h, 0, 0, r); c.arcTo(0, 0, w, 0, r)
        c.closePath(); c.clip()

        var top = colors(), g = c.createLinearGradient(0, 0, 0, h)
        g.addColorStop(0, top[0]); g.addColorStop(1, top[1])
        c.fillStyle = g; c.fillRect(0, 0, w, h)
        if (kind === "none" || !bits.length) return

        var fair = kind === "clear" || kind === "partly"
        if (fair && !day) {   // stars stay when calm
            for (i = 0; i < 90; i++) {
                b = bits[i]
                c.fillStyle = "rgba(255,255,255," + (0.25 + 0.55 * Math.abs(Math.sin(time * (0.4 + b.s) + b.p))) * (1 - b.y * 0.6) + ")"
                c.beginPath(); c.arc(b.x * w, b.y * h * 0.62, 0.5 + b.s * 1.1, 0, 6.2832); c.fill()
            }
            if (!calm) {
            blob(c, w * 0.16, 118, 70, "200,215,255", 0.22)
            // a true crescent, so nothing dark is painted over the glow
            c.save(); c.translate(w * 0.16, 118); c.rotate(-0.5)
            c.fillStyle = "#e8edfa"
            c.beginPath(); c.arc(0, 0, 19, -1.5708, 1.5708, false); c.bezierCurveTo(11, 11, 11, -11, 0, -19); c.fill()
            c.restore()
            }
        }
        if (fair && day && !calm) {
            var pulse = 1 + 0.05 * Math.sin(time * 1.2)
            blob(c, w * 0.15, 112, 200 * pulse, "255,226,150", 0.42)
            blob(c, w * 0.15, 112, 62 * pulse, "255,240,190", 0.95)
            c.save(); c.translate(w * 0.15, 112); c.rotate(time * 0.06)
            c.strokeStyle = "rgba(255,240,200,0.14)"; c.lineWidth = 9; c.lineCap = "round"
            for (i = 0; i < 12; i++) {
                c.rotate(0.5236)
                c.beginPath(); c.moveTo(48, 0); c.lineTo(i % 2 ? 100 : 130, 0); c.stroke()
            }
            c.restore()
        }

        if (kind === "partly") clouds(c, 4, day ? "255,255,255" : "150,165,200", day ? 0.20 : 0.13)
        if (kind === "cloudy") clouds(c, 8, day ? "225,232,242" : "130,142,170", day ? 0.19 : 0.14)
        if (kind === "rain" || kind === "drizzle" || kind === "storm") clouds(c, 6, "150,165,188", 0.20)
        if (kind === "snow") clouds(c, 5, "225,235,250", 0.16)

        if (kind === "fog") {
            for (i = 0; i < 7; i++) {
                b = bits[i]
                x = w / 2 + Math.sin(time * (0.12 + b.s * 0.12) + b.p) * w * 0.35
                c.save(); c.translate(x, h * (0.08 + i * 0.13)); c.scale(1, 0.2)
                blob(c, 0, 0, w * 0.8, "230,235,242", 0.28)
                c.restore()
            }
        }

        if (kind === "rain" || kind === "drizzle" || kind === "storm") {
            var drizzle = kind === "drizzle"
            c.lineWidth = drizzle ? 1 : 1.3; c.lineCap = "round"
            for (i = 0; i < (drizzle ? 60 : 130); i++) {
                b = bits[i]
                var speed = (drizzle ? 190 : 420) * (0.75 + b.s * 0.5), len = drizzle ? 7 : 16
                y = (b.y * (h + 40) + time * speed) % (h + 40) - 20
                x = (b.x * (w + 60) - y * 0.14 + w + 60) % (w + 60) - 30
                c.strokeStyle = "rgba(190,215,255," + (0.18 + b.s * 0.30) + ")"
                c.beginPath(); c.moveTo(x, y); c.lineTo(x - len * 0.14, y + len); c.stroke()
            }
        }

        if (kind === "snow") {
            for (i = 0; i < 120; i++) {
                b = bits[i]
                y = (b.y * (h + 20) + time * (22 + b.s * 40)) % (h + 20) - 10
                x = b.x * w + Math.sin(time * (0.6 + b.s) + b.p) * 14
                c.fillStyle = "rgba(255,255,255," + (0.35 + b.s * 0.5) + ")"
                c.beginPath(); c.arc(x, y, 1 + b.s * 2.2, 0, 6.2832); c.fill()
            }
        }

        if (kind === "storm") {
            var beat = time % 6.5   // a double flash every few seconds
            var flash = beat < 0.12 ? 0.34 : (beat > 0.24 && beat < 0.34 ? 0.2 : 0)
            if (flash && moving && !calm) { c.fillStyle = "rgba(215,225,255," + flash + ")"; c.fillRect(0, 0, w, h) }
        }

        if (calm) { c.fillStyle = "rgba(6,12,28,0.55)"; c.fillRect(0, 0, w, h) }
    }
}
