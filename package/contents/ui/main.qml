import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: compactRepresentation
    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 12

    property var data_: null
    // until a unit is picked, follow the system's region
    readonly property bool fahrenheit: unit === "fahrenheit"
    readonly property string unit: Plasmoid.configuration.temperatureUnit || (Qt.locale().measurementSystem === Locale.ImperialUSSystem ? "fahrenheit" : "celsius")
    readonly property bool hasHome: Plasmoid.configuration.placeName !== ""
    readonly property string family: Qt.fontFamilies().indexOf("Inter") >= 0 ? "Inter" : Kirigami.Theme.defaultFont.family
    readonly property var now: data_ ? data_.current : null
    readonly property var look: now ? describe(now.weather_code, now.is_day) : ["weather-none-available", "Weather unavailable"]

    // a searched place is only looked at: the bar keeps showing home
    property var place: null
    property var placeData: null
    readonly property var shown: place ? placeData : data_
    readonly property var shownNow: shown ? shown.current : null
    readonly property var shownLook: shownNow ? describe(shownNow.weather_code, shownNow.is_day) : ["weather-none-available", place && !placeData ? "Loading…" : "Weather unavailable"]
    property bool searching: false
    property var matches: []
    property string searchNote: ""
    property int searchNumber: 0

    function find(text) {
        var number = ++searchNumber
        matches = []
        if (text.trim().length < 2) { searchNote = "Type a city or postal code"; return }
        searchNote = "Searching…"
        var req = new XMLHttpRequest()
        req.onreadystatechange = function() {
            if (req.readyState !== XMLHttpRequest.DONE || number !== root.searchNumber) return
            if (req.status !== 200) { root.searchNote = "Search is unavailable right now"; return }
            root.matches = JSON.parse(req.responseText).results || []
            root.searchNote = root.matches.length ? "" : "No places found"
        }
        req.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=7&language=en&name=" + encodeURIComponent(text.trim()))
        req.send()
    }
    function look_up(result) {
        placeData = null
        place = result
        searching = false
        if (!hasHome) { placeData = null; Plasmoid.configuration.latitude = result.latitude; Plasmoid.configuration.longitude = result.longitude; Plasmoid.configuration.placeName = result.name; place = null }
        load()
    }
    function makeMain() {
        if (!place) return
        Plasmoid.configuration.placeName = place.name
        Plasmoid.configuration.latitude = place.latitude
        Plasmoid.configuration.longitude = place.longitude
        data_ = placeData
        goHome()
        load()
    }
    function skyKind(code) {
        if (code === 0) return "clear"
        if (code <= 2) return "partly"
        if (code === 3) return "cloudy"
        if (code <= 48) return "fog"
        if (code <= 57) return "drizzle"
        if (code <= 67) return "rain"
        if (code <= 77) return "snow"
        if (code <= 82) return "rain"
        if (code <= 86) return "snow"
        return "storm"
    }
    function goHome() { place = null; placeData = null }

    toolTipMainText: hasHome ? Plasmoid.configuration.placeName : "Skypane Weather"
    toolTipSubText: !hasHome ? "Click to choose your city" : now ? look[1] + ", " + degrees(now.temperature_2m) : look[1]

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.fahrenheit ? "Show temperature in °C" : "Show temperature in °F"
            onTriggered: {
                Plasmoid.configuration.temperatureUnit = root.fahrenheit ? "celsius" : "fahrenheit"
                root.data_ = null
                root.placeData = null
                root.load()
            }
        }
    ]

    toolTipItem: Item {
        implicitWidth: tip.implicitWidth + 40
        implicitHeight: tip.implicitHeight + 28
        Layout.minimumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        ColumnLayout {
            id: tip
            anchors.centerIn: parent; spacing: 2
            Label { text: root.toolTipMainText; color: Kirigami.Theme.textColor; font.pixelSize: 15; font.weight: Font.DemiBold }
            Label { text: root.toolTipSubText; color: Kirigami.Theme.disabledTextColor }
        }
    }

    onExpandedChanged: {
        if (root.expanded) { load(); if (!hasHome) Qt.callLater(function() { root.searching = true; root.searchNote = "Type your city to get started" }) }
        else { searching = false; goHome() }
    }

    function degrees(t) { return Math.round(t) + "°" }

    // own icons on the sky, so they read the same under every icon theme
    function art(name) { return Qt.resolvedUrl("../icons/" + name + ".svg") }

    // WMO weather codes, as returned by Open-Meteo
    function describe(code, day) {
        var night = day ? "" : "-night"
        if (code === 0) return ["weather-clear" + night, "Clear"]
        if (code <= 2) return ["weather-few-clouds" + night, "Partly cloudy"]
        if (code === 3) return ["weather-overcast", "Overcast"]
        if (code <= 48) return ["weather-fog", "Fog"]
        if (code <= 57) return ["weather-showers-scattered", "Drizzle"]
        if (code <= 67) return ["weather-showers", "Rain"]
        if (code <= 77) return ["weather-snow", "Snow"]
        if (code <= 82) return ["weather-showers", "Rain showers"]
        if (code <= 86) return ["weather-snow-scattered", "Snow showers"]
        return ["weather-storm", "Thunderstorm"]
    }

    // Times arrive as local time of the place, so they are read as text, not converted
    function hourLabel(iso) {
        var h = Number(iso.slice(11, 13))
        if (Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().indexOf("a") < 0) return iso.slice(11, 13) + ":00"
        return (h % 12 || 12) + (h < 12 ? " AM" : " PM")
    }
    function dayLabel(iso, index) {
        if (index === 0) return "Today"
        var p = iso.split("-")
        return Qt.formatDate(new Date(p[0], p[1] - 1, p[2]), "ddd")
    }

    function hours() {
        if (!shown) return []
        var h = shown.hourly, out = [], from = shown.current.time.slice(0, 13)
        for (var i = 0; i < h.time.length && out.length < 24; i++) {
            if (h.time[i].slice(0, 13) < from) continue
            out.push({ time: h.time[i], temp: h.temperature_2m[i], code: h.weather_code[i], day: h.is_day[i], rain: h.precipitation_probability[i] })
        }
        if (out.length) out[0].temp = shown.current.temperature_2m
        return out
    }
    function days() {
        if (!shown) return []
        var d = shown.daily
        return d.time.map(function(t, i) {
            return { time: t, high: d.temperature_2m_max[i], low: d.temperature_2m_min[i], code: d.weather_code[i], rain: d.precipitation_probability_max[i] }
        })
    }

    function fetch(latitude, longitude, done) {
        var req = new XMLHttpRequest()
        req.onreadystatechange = function() {
            if (req.readyState === XMLHttpRequest.DONE && req.status === 200) done(JSON.parse(req.responseText))
        }
        req.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + latitude + "&longitude=" + longitude
                 + "&current=temperature_2m,apparent_temperature,weather_code,is_day"
                 + "&hourly=temperature_2m,weather_code,is_day,precipitation_probability"
                 + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
                 + "&timezone=auto&forecast_days=7&temperature_unit=" + unit)
        req.send()
    }
    function load() {
        if (hasHome)
            fetch(Plasmoid.configuration.latitude, Plasmoid.configuration.longitude, function(reply) { root.data_ = reply })
        var wanted = place
        if (wanted) fetch(wanted.latitude, wanted.longitude, function(reply) { if (root.place === wanted) root.placeData = reply })
    }

    Timer {
        interval: root.data_ ? 900000 : 30000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.load()
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth
        Layout.maximumWidth: Layout.minimumWidth
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Rectangle {
            anchors.fill: parent; anchors.topMargin: 4; anchors.bottomMargin: 4; anchors.leftMargin: -4; anchors.rightMargin: -8; radius: 12
            color: root.expanded ? Qt.alpha(Kirigami.Theme.highlightColor, 0.2) : parent.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.09) : "transparent"
        }
        Row {
            id: row
            anchors.centerIn: parent; anchors.horizontalCenterOffset: 3; spacing: 6
            Kirigami.Icon { width: 22; height: 22; source: root.look[0] }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.now ? root.degrees(root.now.temperature_2m) + (root.fahrenheit ? "F" : "C") : "–"
                color: Kirigami.Theme.textColor; font.family: root.family; font.pixelSize: 14; font.weight: Font.Medium
                renderType: Text.CurveRendering
            }
        }
    }

    component Label: Text { color: "#f5f7fa"; font.family: root.family; font.pixelSize: 14; renderType: Text.CurveRendering }
    component Caption: Label { color: Qt.rgba(1, 1, 1, 0.68); font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.8 }
    component Card: Rectangle { radius: 20; color: Qt.rgba(6/255, 14/255, 32/255, 0.24); border.color: Qt.rgba(1, 1, 1, 0.10) }
    component Divider: Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.08) }

    component Degrees: Item {
        id: deg
        property real value: NaN
        property int size: 14
        property int weight: Font.Normal
        implicitHeight: digits.implicitHeight
        implicitWidth: digits.implicitWidth + 2 * sign.implicitWidth
        Label { id: digits; anchors.horizontalCenter: parent.horizontalCenter; text: isNaN(deg.value) ? "–" : Math.round(deg.value); font.pixelSize: deg.size; font.weight: deg.weight }
        Label { id: sign; anchors.left: digits.right; visible: !isNaN(deg.value); text: "°"; font.pixelSize: deg.size; font.weight: deg.weight }
    }

    function tempColor(t) {
        var f = fahrenheit ? t : t * 9 / 5 + 32
        if (f < 40) return "#64b5ff"
        if (f < 55) return "#5ed6d0"
        if (f < 70) return "#8fdc7a"
        if (f < 82) return "#ffd25e"
        return "#ff9452"
    }
    readonly property real weekLow: shown ? Math.min.apply(null, shown.daily.temperature_2m_min) : 0
    readonly property real weekHigh: shown ? Math.max.apply(null, shown.daily.temperature_2m_max) : 1
    function along(t) { return Math.max(0, Math.min(1, (t - weekLow) / Math.max(1, weekHigh - weekLow))) }

    fullRepresentation: Item {
        Layout.minimumWidth: 372; Layout.preferredWidth: 372
        Layout.minimumHeight: Math.max(column.implicitHeight + 36, root.searching ? 540 : 0); Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Layout.minimumHeight

        Sky {
            anchors.fill: parent
            radius: 12
            kind: root.shownNow ? root.skyKind(root.shownNow.weather_code) : "none"
            day: root.shownNow ? !!root.shownNow.is_day : true
            calm: root.searching
        }

        ColumnLayout {
            id: column
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.margins: 18
            spacing: 14
            opacity: root.searching ? 0 : 1
            enabled: !root.searching

            // current conditions
            ColumnLayout {
                Layout.fillWidth: true; Layout.topMargin: 6; Layout.bottomMargin: 6
                spacing: 2
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: root.place ? root.place.name : root.hasHome ? Plasmoid.configuration.placeName : "Choose your city"; elide: Text.ElideRight; leftPadding: 40; rightPadding: 40; font.pixelSize: 20; font.weight: Font.Medium }
                Degrees { Layout.fillWidth: true; value: root.shownNow ? root.shownNow.temperature_2m : NaN; size: 64; weight: Font.Thin }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: root.shownLook[1]; font.pixelSize: 15; color: Qt.rgba(1, 1, 1, 0.92) }
                Label {
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; Layout.topMargin: 2
                    visible: !!root.shown
                    color: Qt.rgba(1, 1, 1, 0.68); font.pixelSize: 13
                    text: root.shown ? "H:" + root.degrees(root.shown.daily.temperature_2m_max[0]) + "   L:" + root.degrees(root.shown.daily.temperature_2m_min[0]) + "   Feels like " + root.degrees(root.shownNow.apparent_temperature) : ""
                }

                // shown while looking at a searched place
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 10
                    visible: !!root.place && (root.place.latitude !== Plasmoid.configuration.latitude || root.place.longitude !== Plasmoid.configuration.longitude)
                    implicitWidth: mainText.implicitWidth + 28; implicitHeight: 32; radius: 16
                    color: mainArea.containsMouse ? "#a5defd" : "#7dd3fc"
                    Label { id: mainText; anchors.centerIn: parent; text: "Set as main city"; color: "#0b0f17"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea { id: mainArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.makeMain() }
                }
            }

            Card {
                Layout.fillWidth: true
                implicitHeight: hourlyColumn.implicitHeight + 28
                ColumnLayout {
                    id: hourlyColumn
                    anchors.fill: parent; anchors.margins: 14
                    spacing: 10
                    Caption { text: "HOURLY FORECAST" }
                    Divider {}
                    ListView {
                        id: hourly
                        Layout.fillWidth: true; implicitHeight: 92
                        orientation: ListView.Horizontal; clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        snapMode: ListView.SnapToItem
                        model: root.hours()
                        // Mouse wheel. Touchpad swipes are handled by the scroll plugin.
                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: event => {
                                var x = event.angleDelta.x, y = event.angleDelta.y
                                var d = Math.abs(x) > Math.abs(y) ? x : y
                                hourly.contentX = Math.max(0, Math.min(hourly.contentWidth - hourly.width, hourly.contentX - d))
                            }
                        }
                        delegate: Item {
                            required property var modelData
                            required property int index
                            width: hourly.width / 6; height: hourly.height
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: index === 0 ? "Now" : root.hourLabel(modelData.time); font.pixelSize: 12; font.weight: Font.DemiBold }
                            Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 25; width: 26; height: 26; source: root.art(root.describe(modelData.code, modelData.day)[0]) }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; y: 52; visible: modelData.rain >= 20; text: modelData.rain + "%"; color: "#a9e4ff"; font.pixelSize: 10; font.weight: Font.DemiBold }
                            Degrees { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; value: modelData.temp; size: 16 }
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                implicitHeight: dailyColumn.implicitHeight + 20
                ColumnLayout {
                    id: dailyColumn
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 14; anchors.bottomMargin: 6
                    spacing: 0
                    Caption { text: "7-DAY FORECAST"; Layout.bottomMargin: 10 }
                    Repeater {
                        model: root.days()
                        delegate: ColumnLayout {
                            id: dayRow
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true; spacing: 0
                            Divider {}
                            RowLayout {
                                Layout.preferredHeight: 38; spacing: 10
                                Label { Layout.preferredWidth: 46; text: root.dayLabel(dayRow.modelData.time, dayRow.index); font.weight: Font.Medium }
                                Item {
                                    Layout.preferredWidth: 32; Layout.fillHeight: true
                                    readonly property bool wet: dayRow.modelData.rain >= 20
                                    Kirigami.Icon { anchors.horizontalCenter: parent.horizontalCenter; y: parent.wet ? 3 : 8; width: 22; height: 22; source: root.art(root.describe(dayRow.modelData.code, true)[0]) }
                                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 25; visible: parent.wet; text: dayRow.modelData.rain + "%"; color: "#a9e4ff"; font.pixelSize: 9; font.weight: Font.DemiBold }
                                }
                                Label { Layout.preferredWidth: 30; horizontalAlignment: Text.AlignRight; text: root.degrees(dayRow.modelData.low); color: Qt.rgba(1, 1, 1, 0.68) }
                                Rectangle {
                                    id: track
                                    Layout.fillWidth: true; implicitHeight: 5; radius: 2.5
                                    color: Qt.rgba(0, 0, 0, 0.35)
                                    Rectangle {
                                        x: root.along(dayRow.modelData.low) * track.width
                                        width: Math.max(height, (root.along(dayRow.modelData.high) - root.along(dayRow.modelData.low)) * track.width)
                                        height: parent.height; radius: 2.5
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0; color: root.tempColor(dayRow.modelData.low) }
                                            GradientStop { position: 1; color: root.tempColor(dayRow.modelData.high) }
                                        }
                                    }
                                    Rectangle {
                                        visible: dayRow.index === 0 && !!root.shownNow
                                        x: (root.shownNow ? root.along(root.shownNow.temperature_2m) : 0) * (track.width - width)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 9; height: 9; radius: 4.5
                                        color: "#ffffff"; border.width: 2; border.color: "#141821"
                                    }
                                }
                                Label { Layout.preferredWidth: 30; horizontalAlignment: Text.AlignRight; text: root.degrees(dayRow.modelData.high) }
                            }
                        }
                    }
                }
            }

            Label {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                text: "Weather data by Open-Meteo.com"; font.pixelSize: 10; color: Qt.rgba(1, 1, 1, 0.55)
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally("https://open-meteo.com/") }
            }
        }

        component Round: Rectangle {
            id: round
            property string shape
            signal clicked()
            implicitWidth: 32; implicitHeight: 32; radius: 16
            color: roundArea.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(6/255, 14/255, 32/255, 0.28)
            Shape {
                anchors.centerIn: parent; width: 16; height: 16
                preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: "#f1f5f9"; strokeWidth: 1.8; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: round.shape } }
            }
            MouseArea { id: roundArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: round.clicked() }
        }

        Round {
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 18
            visible: !root.searching
            shape: "M11 7A4 4 0 1 1 3 7a4 4 0 0 1 8 0z M10 10l3.5 3.5"
            onClicked: { root.searching = true; root.matches = []; root.searchNote = "Type a city or postal code"; query.text = ""; query.forceActiveFocus() }
        }
        Round {
            anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 18
            visible: !root.searching && !!root.place
            shape: "M10 3L5 8l5 5"
            onClicked: root.goHome()
        }

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 18
            visible: root.searching
            spacing: 10

            RowLayout {
                spacing: 8
                QQC.TextField {
                    id: query
                    onVisibleChanged: if (visible) forceActiveFocus()
                    Layout.fillWidth: true; implicitHeight: 36; leftPadding: 14; rightPadding: 14
                    color: "#f5f7fa"; placeholderText: "Search for a city"; placeholderTextColor: "#6f7c91"
                    font.family: root.family; font.pixelSize: 14
                    background: Rectangle { radius: 12; color: Qt.rgba(0, 0, 0, 0.28); border.color: query.activeFocus ? "#7dd3fc" : Qt.rgba(1, 1, 1, 0.10) }
                    onTextChanged: if (root.searching) pause.restart()
                    onAccepted: if (root.matches.length) root.look_up(root.matches[0])
                    Keys.onEscapePressed: root.searching = false
                }
                Round { shape: "M4 4l8 8 M12 4l-8 8"; onClicked: root.searching = false }
            }
            Timer { id: pause; interval: 300; onTriggered: root.find(query.text) }

            Label { Layout.fillWidth: true; visible: text !== ""; text: root.searchNote; horizontalAlignment: Text.AlignHCenter; color: Qt.rgba(1, 1, 1, 0.68) }

            Repeater {
                model: root.matches
                delegate: Card {
                    required property var modelData
                    Layout.fillWidth: true; implicitHeight: 52; radius: 14
                    color: hit.containsMouse ? "#2b3554" : "#1b2340"
                    Column {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 14
                        anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Label { width: parent.width; elide: Text.ElideRight; text: modelData.name; font.weight: Font.Medium }
                        Label { width: parent.width; elide: Text.ElideRight; text: [modelData.admin1, modelData.country].filter(x => x).join(", "); color: Qt.rgba(1, 1, 1, 0.68); font.pixelSize: 12 }
                    }
                    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.look_up(parent.modelData) }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
