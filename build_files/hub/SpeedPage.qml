import QtQuick
import org.xora.ui

// Speed Test: this computer next to an M1 Mac and XORA's own goals.
Column {
    id: page
    spacing: 14
    property var s: ({})
    property bool started: false
    property string note: ""
    readonly property bool working: started || s.busy === true
    readonly property var goals: s.goals || []
    function go(what) { started = true; note = ""; hub.runDetached("xora-speed-" + Date.now(), "speed", what); wait.restart() }
    Component.onCompleted: hub.run("s-status", "speed", ["status"])
    Timer { id: wait; interval: 1800; onTriggered: hub.run("s-status", "speed", ["status"]) }
    Timer { interval: 2000; repeat: true; running: page.working && !wait.running; onTriggered: hub.run("s-status", "speed", ["status"]) }
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "s-status" && d.ok) { page.s = d; if (!wait.running && !d.busy) page.started = false }
            else if (tag === "s-save") page.note = d.message || ""
        }
    }
    Panel {
        Title { width: parent.width; text: page.s.computer ? page.s.computer.name || page.s.computer.chip : "This computer" }
        Body { width: parent.width; text: page.s.computer ? page.s.computer.chip + ", " + page.s.computer.cores + " cores, " + page.s.computer.memory_gb + " GB" : "" }
        Body { width: parent.width; visible: !page.working; text: page.goals.length ? "1,000 is one core of an M1 Mac." : "See how fast this computer is next to an M1 Mac. It takes about a minute. A few windows will open and close. Close your other apps first." }
        Body { width: parent.width; visible: page.working; opacity: 1; text: (page.s.step || "Starting") + "…" }
        Body { width: parent.width; visible: !page.working && !!page.s.error; opacity: 1; color: "#ffb4a8"; text: page.s.error || "" }
        Row { spacing: 10; visible: !page.working
            XButton { primary: true; text: page.goals.length ? "Test Again" : "Start"; onClicked: page.go(["run"]) }
            XButton { visible: page.goals.length > 0; text: "Save"; onClicked: hub.run("s-save", "speed", ["save"]) }
        }
        Body { width: parent.width; visible: page.note !== ""; opacity: 1; text: page.note }
    }
    Panel {
        visible: page.goals.length > 0 && !page.working
        Repeater { model: page.goals
            Item { required property var modelData; width: parent.width; height: Math.max(l.height, r.height) + 6
                Column { id: l; width: parent.width - r.width - 12
                    Body { width: parent.width; opacity: 1; font.weight: Font.DemiBold; text: modelData.name }
                    Body { width: parent.width; text: (modelData.good === null ? "" : "Goal: ") + modelData.goal } }
                Title { id: r; anchors.right: parent.right; font.pixelSize: 16; text: modelData.value
                    color: modelData.good === null || modelData.good === undefined ? "#e8e6f0" : modelData.good ? "#8fe3b0" : "#ffd88a" } } }
    }
    Panel {
        visible: (page.s.jobs || []).length > 0 && !page.working
        Title { width: parent.width; font.pixelSize: 14; text: "One core, job by job" }
        Flow { width: parent.width; spacing: 8
            Repeater { model: page.s.jobs || []
                Chip { required property var modelData; text: modelData.name + "  " + Number(modelData.score).toLocaleString(Qt.locale(), "f", 0) } } }
    }
    Panel {
        visible: !page.working
        Title { width: parent.width; font.pixelSize: 14; text: "Longer tests" }
        Body { width: parent.width; text: "Heat keeps every core busy for 10 minutes to see how much speed is left." + (page.s.song ? " Export a Song has FL Studio do real work, for several minutes." : "") + (page.s.battery ? " Battery needs the charger unplugged." : "") }
        Flow { width: parent.width; spacing: 10
            XButton { text: "Heat"; onClicked: page.go(["heat", "10"]) }
            XButton { visible: page.s.song === true; text: "Export a Song"; onClicked: page.go(["song"]) }
            XButton { visible: page.s.battery === true; text: "Battery"; onClicked: page.go(["battery"]) }
            XButton { visible: page.s.battery === true; text: page.s.waiting ? "I'm Back" : "Overnight"; onClicked: page.go(["night"]) }
        }
        Body { width: parent.width; visible: page.s.battery === true; text: page.s.waiting ? "Close the lid and let it sleep. When you're back, press I'm Back before you plug it in." : "Overnight shows what sleep uses." }
    }
}
