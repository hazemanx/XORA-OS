import QtQuick
import org.xora.ui

// Get Apps: a short, hand-picked list. The App Store has everything else.
Column {
    id: page
    spacing: 14
    property var apps: []
    property var busy: []
    property string was: ""
    property string note: ""
    property bool ready: false
    property bool online: true
    readonly property var kinds: apps.map((a) => a.category).filter((c, i, all) => all.indexOf(c) === i)
    function refresh() { hub.run("g-status", "get-apps", ["status"]) }
    function get(id) { note = ""; hub.runDetached("xora-get-" + Date.now(), "get-apps", ["get", id])
        busy = busy.concat(id.charAt(0) === "@" ? apps.filter((a) => "@" + a.category === id && !a.installed && a.runs).map((a) => a.id) : [id]); hold.restart() }
    Component.onCompleted: refresh()
    Timer { interval: 3000; repeat: true; running: true; onTriggered: page.refresh() }
    Timer { id: hold; interval: 6000 }      // give a click time to become a job
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "g-status" && d.ok) {
                page.ready = true; page.online = d.online
                const t = JSON.stringify(d.apps)
                if (t !== page.was) { page.was = t; page.apps = d.apps }
                if (!hold.running) page.busy = (d.now ? [d.now] : []).concat(d.queue || [])
                if (d.message) page.note = d.message
            } else if (tag === "g-remove") { page.note = d.message || ""; page.refresh() }
        }
    }
    Panel {
        Title { width: parent.width; text: page.ready ? "Good apps to start with" : "Looking…" }
        Body { width: parent.width; text: page.online ? "Free apps for making things and getting work done. Everything else is in the App Store." : "Connect to the internet to get apps." }
        Body { width: parent.width; visible: page.note !== ""; opacity: 1; text: page.note }
        XButton { text: "Open App Store"; onClicked: hub.openStore() }
    }
    Repeater {
        model: page.kinds
        Panel {
            id: kind
            required property string modelData
            readonly property var list: page.apps.filter((a) => a.category === modelData)
            readonly property var missing: list.filter((a) => !a.installed && a.runs && page.busy.indexOf(a.id) < 0)
            Item {
                width: parent.width; height: 34
                Title { anchors.verticalCenter: parent.verticalCenter; text: kind.modelData }
                XButton { anchors.right: parent.right; visible: kind.missing.length > 1; text: "Get All"; onClicked: page.get("@" + kind.modelData) }
            }
            Repeater {
                model: kind.list
                Item {
                    required property var modelData
                    readonly property bool coming: page.busy.indexOf(modelData.id) >= 0
                    width: parent.width; height: 46
                    Column {
                        anchors.verticalCenter: parent.verticalCenter; width: parent.width - 130; spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.name; color: Theme.text; font.family: Theme.family; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.runs ? modelData.what : "Not made for this kind of computer yet"; color: Theme.text; opacity: Theme.secondaryOpacity; font.family: Theme.family; font.pixelSize: 12 }
                    }
                    XButton {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: modelData.runs || modelData.installed
                        enabled: !parent.coming; primary: !modelData.installed
                        text: parent.coming ? "Getting…" : modelData.installed ? "Remove" : "Get"
                        onClicked: modelData.installed ? hub.run("g-remove", "get-apps", ["remove", modelData.id]) : page.get(modelData.id)
                    }
                }
            }
        }
    }
}
