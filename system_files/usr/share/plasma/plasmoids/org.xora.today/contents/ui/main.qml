// The clock in the top bar, and what's behind it: Notification Center.
//   Notifications · Weather · Calendar
// The clock wakes once a minute, on the minute. The weather asks Open-Meteo
// (no account) only when this is open, at most every half hour, and only for
// the town the user typed; XORA never looks up where the computer is.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.xora.ui

PlasmoidItem {
    id: root
    Plasmoid.icon: "preferences-system-time"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: Qt.formatDate(now, "dddd, MMMM d, yyyy")
    toolTipSubText: "Click for notifications, weather and calendar"
    // Super+N opens it; see org.xora.controlcenter for why this looks odd.
    Component.onCompleted: {
        if (Plasmoid.globalShortcut.toString() === "") Plasmoid.globalShortcut = "Meta+Ctrl+Alt+Shift+F11"
        try { wx = JSON.parse(Plasmoid.configuration.last) } catch (e) {}
    }

    // ---- time ----
    property date now: new Date()
    readonly property bool twelve: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))
    function toNextMinute() { const d = new Date(); return 60020 - (d.getSeconds() * 1000 + d.getMilliseconds()) }
    // One shot at a time, aimed again after every tick, so it can't drift
    // behind the way a plain repeating timer does.
    Timer {
        id: tick
        interval: root.toNextMinute(); running: true
        onTriggered: { root.now = new Date(); interval = root.toNextMinute(); restart() }
    }
    onExpandedChanged: if (expanded) { now = new Date(); tick.interval = toNextMinute(); tick.restart(); shown = new Date(now.getFullYear(), now.getMonth(), 1); getWeather() }

    // ---- calendar ----
    property date shown: new Date(now.getFullYear(), now.getMonth(), 1)
    function turn(n) { shown = new Date(shown.getFullYear(), shown.getMonth() + n, 1) }
    readonly property int firstDay: Qt.locale().firstDayOfWeek % 7

    // ---- weather ----
    property var wx: null
    property var towns: []
    property bool choosing: false
    property string wxNote: ""
    readonly property bool fahrenheit: Qt.locale().measurementSystem === Locale.ImperialUSSystem
    function ask(url, done) {
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            let d = null
            try { if (x.status === 200) d = JSON.parse(x.responseText) } catch (e) {}
            done(d)
        }
        x.open("GET", url); x.send()
    }
    function getWeather(force) {
        const c = Plasmoid.configuration
        if (c.place === "" || (!force && wx && Date.now() - wx.at < 30 * 60000)) return
        ask("https://api.open-meteo.com/v1/forecast?latitude=" + c.latitude.toFixed(2) + "&longitude=" + c.longitude.toFixed(2)
            + "&current=temperature_2m,apparent_temperature,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
            + "&timezone=auto&forecast_days=5&temperature_unit=" + (fahrenheit ? "fahrenheit" : "celsius"), (d) => {
                if (!d || !d.current) { wxNote = "Couldn't get the weather."; return }
                wxNote = ""
                wx = { at: Date.now(), t: Math.round(d.current.temperature_2m), feels: Math.round(d.current.apparent_temperature),
                       code: d.current.weather_code, day: d.current.is_day === 1,
                       days: d.daily.time.map((t, i) => ({ d: t, code: d.daily.weather_code[i], hi: Math.round(d.daily.temperature_2m_max[i]),
                                                          lo: Math.round(d.daily.temperature_2m_min[i]), rain: d.daily.precipitation_probability_max[i] })) }
                c.last = JSON.stringify(wx)
            })
    }
    function findTown(name) {
        if (name.trim().length < 2) return
        wxNote = "Looking…"
        ask("https://geocoding-api.open-meteo.com/v1/search?count=5&name=" + encodeURIComponent(name.trim()), (d) => {
            towns = d && d.results ? d.results : []
            wxNote = !d ? "Couldn't look that up. Are you online?" : towns.length ? "" : "No town by that name."
        })
    }
    function chooseTown(t) {
        const c = Plasmoid.configuration
        c.place = t.name; c.latitude = t.latitude; c.longitude = t.longitude
        towns = []; choosing = false; wx = null; getWeather(true)
    }
    function sky(code, day) {
        const n = day ? "" : "-night"
        if (code === 0) return ["Clear", "weather-clear" + n]
        if (code <= 2) return ["Partly cloudy", "weather-few-clouds" + n]
        if (code === 3) return ["Cloudy", "weather-overcast"]
        if (code <= 48) return ["Fog", "weather-fog"]
        if (code <= 57) return ["Drizzle", "weather-showers-scattered"]
        if (code <= 67) return ["Rain", "weather-showers"]
        if (code <= 77) return ["Snow", "weather-snow"]
        if (code <= 82) return ["Showers", "weather-showers"]
        if (code <= 86) return ["Snow showers", "weather-snow"]
        return ["Thunderstorms", "weather-storm"]
    }

    // ---- notifications (the same list Plasma keeps) ----
    NotificationManager.Notifications {
        id: notes
        showExpired: true
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        urgencies: NotificationManager.Notifications.CriticalUrgency | NotificationManager.Notifications.NormalUrgency
        limit: 30
    }
    function ago(t) {
        const m = Math.floor((now - t) / 60000)
        return m < 1 ? "now" : m < 60 ? m + " min ago" : m < 1440 ? Math.floor(m / 60) + " h ago" : Qt.formatDate(t, "MMM d")
    }

    compactRepresentation: MouseArea {
        id: bar
        hoverEnabled: true
        Layout.minimumWidth: label.implicitWidth + Kirigami.Units.largeSpacing * 2
        Layout.maximumWidth: Layout.minimumWidth
        onClicked: root.expanded = !root.expanded
        Accessible.role: Accessible.Button
        Accessible.name: label.text
        PlasmaComponents3.Label {
            id: label
            anchors.centerIn: parent
            text: Qt.formatDate(root.now, "ddd MMM d") + "  " + (root.twelve ? Qt.formatTime(root.now, "h:mm AP") : Qt.formatTime(root.now, "HH:mm"))
            font.features: ({ "tnum": 1 })
        }
    }

    component Label13: PlasmaComponents3.Label { font.pixelSize: 13; elide: Text.ElideRight }
    component Quiet: Label13 { opacity: 0.65; font.pixelSize: 12 }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 21
        Layout.preferredHeight: Kirigami.Units.gridUnit * 36
        collapseMarginsHint: true
        ColumnLayout {
            anchors { fill: parent; margins: Kirigami.Units.largeSpacing }
            spacing: Kirigami.Units.largeSpacing

            // Notifications
            RowLayout {
                Layout.fillWidth: true
                PlasmaExtras.Heading { level: 3; text: "Notifications"; Layout.fillWidth: true }
                PlasmaComponents3.ToolButton { visible: notes.count > 0; text: "Clear All"
                    onClicked: notes.clear(NotificationManager.Notifications.ClearExpired) }
            }
            PlasmaComponents3.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ListView {
                    id: list
                    model: notes
                    spacing: 6
                    clip: true
                    Quiet { anchors.centerIn: parent; visible: list.count === 0; text: "Nothing new" }
                    delegate: Rectangle {
                        required property var model
                        required property int index
                        width: ListView.view.width
                        height: words.implicitHeight + 20
                        radius: 12
                        color: Qt.rgba(1, 1, 1, hit.containsMouse ? 0.10 : 0.06)
                        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true
                            onClicked: { if (parent.model.hasDefaultAction) notes.invokeDefaultAction(notes.index(parent.index, 0)); root.expanded = false } }
                        RowLayout {
                            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 10 }
                            spacing: 10
                            Kirigami.Icon { Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignTop; source: model.applicationIconName || model.iconName || "preferences-desktop-notification" }
                            ColumnLayout {
                                id: words
                                Layout.fillWidth: true
                                spacing: 1
                                RowLayout {
                                    Quiet { Layout.fillWidth: true; text: model.applicationName || "" }
                                    Quiet { text: model.created ? root.ago(model.updated || model.created) : "" }
                                }
                                Label13 { Layout.fillWidth: true; font.weight: Font.DemiBold; text: model.summary || ""; textFormat: Text.PlainText }
                                Label13 { Layout.fillWidth: true; visible: text !== ""; text: (model.body || "").replace(/<[^>]*>/g, " ").trim(); textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 3; opacity: 0.8 }
                            }
                            PlasmaComponents3.ToolButton { icon.name: "window-close-symbolic"; Accessible.name: "Remove"; onClicked: notes.close(notes.index(index, 0)) }
                        }
                    }
                }
            }

            // Weather
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: sky.implicitHeight + 24
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.06)
                ColumnLayout {
                    id: sky
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
                    spacing: 8
                    RowLayout {
                        visible: !root.choosing && Plasmoid.configuration.place !== ""
                        spacing: 10
                        Kirigami.Icon { Layout.preferredWidth: 40; Layout.preferredHeight: 40; source: root.wx ? root.sky(root.wx.code, root.wx.day)[1] : "weather-none-available" }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            Label13 { Layout.fillWidth: true; font.weight: Font.DemiBold; text: Plasmoid.configuration.place }
                            Quiet { Layout.fillWidth: true; text: root.wx ? root.sky(root.wx.code, root.wx.day)[0] + ", feels like " + root.wx.feels + "°" : root.wxNote || "…" }
                        }
                        PlasmaComponents3.Label { text: root.wx ? root.wx.t + "°" : ""; font.pixelSize: 30; font.weight: Font.Bold }
                        PlasmaComponents3.ToolButton { icon.name: "document-edit-symbolic"; Accessible.name: "Change town"; onClicked: root.choosing = true }
                    }
                    RowLayout {
                        visible: !root.choosing && !!root.wx && Plasmoid.configuration.place !== ""
                        Layout.fillWidth: true
                        Repeater {
                            model: root.wx ? root.wx.days : []
                            ColumnLayout {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                spacing: 2
                                Quiet { Layout.alignment: Qt.AlignHCenter; text: index === 0 ? "Today" : Qt.formatDate(new Date(modelData.d + "T12:00"), "ddd") }
                                Kirigami.Icon { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 22; Layout.preferredHeight: 22; source: root.sky(modelData.code, true)[1] }
                                Quiet { Layout.alignment: Qt.AlignHCenter; opacity: 1; text: modelData.hi + "° " + modelData.lo + "°" }
                            }
                        }
                    }
                    ColumnLayout {
                        visible: root.choosing || Plasmoid.configuration.place === ""
                        Layout.fillWidth: true
                        Label13 { font.weight: Font.DemiBold; text: "Weather" }
                        RowLayout {
                            PlasmaComponents3.TextField { id: town; Layout.fillWidth: true; placeholderText: "Your town"; onAccepted: root.findTown(text) }
                            PlasmaComponents3.Button { text: "Find"; onClicked: root.findTown(town.text) }
                        }
                        Quiet { visible: root.wxNote !== ""; text: root.wxNote }
                        Repeater {
                            model: root.towns
                            PlasmaComponents3.ItemDelegate { required property var modelData; Layout.fillWidth: true
                                text: [modelData.name, modelData.admin1, modelData.country].filter((x) => x).join(", "); onClicked: root.chooseTown(modelData) }
                        }
                    }
                }
            }

            // Calendar
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    PlasmaExtras.Heading { level: 4; Layout.fillWidth: true; text: Qt.formatDate(root.shown, "MMMM yyyy") }
                    PlasmaComponents3.ToolButton { icon.name: "go-previous-symbolic"; Accessible.name: "Month before"; onClicked: root.turn(-1) }
                    PlasmaComponents3.ToolButton { text: "Today"; onClicked: root.shown = new Date(root.now.getFullYear(), root.now.getMonth(), 1) }
                    PlasmaComponents3.ToolButton { icon.name: "go-next-symbolic"; Accessible.name: "Month after"; onClicked: root.turn(1) }
                }
                GridLayout {
                    columns: 7; columnSpacing: 0; rowSpacing: 0
                    Layout.fillWidth: true
                    Repeater { model: 7; Quiet { required property int index; Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignHCenter; text: Qt.locale().dayName((root.firstDay + index) % 7, Locale.NarrowFormat) } }
                    Repeater {
                        model: 42
                        Item {
                            required property int index
                            readonly property date day: new Date(root.shown.getFullYear(), root.shown.getMonth(), 1 - (root.shown.getDay() - root.firstDay + 7) % 7 + index)
                            readonly property bool today: day.toDateString() === root.now.toDateString()
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 28
                            Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; visible: parent.today; color: Theme.accentStrong }
                            Label13 { anchors.centerIn: parent; text: parent.day.getDate(); opacity: parent.day.getMonth() === root.shown.getMonth() ? 1 : 0.35; font.weight: parent.today ? Font.Bold : Font.Normal }
                        }
                    }
                }
            }
        }
    }
}
