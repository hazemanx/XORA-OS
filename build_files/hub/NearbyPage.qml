import QtQuick
import QtQuick.Dialogs
import org.xora.ui

// XORA Nearby: pick files, pick how they should arrive, click a person.
Column {
    id: page
    spacing: 14
    property var s: ({})
    property var files: hub.files
    property var formats: []
    property string format: "original"
    property string note: ""
    property bool naming: false
    property bool writing: false
    property string joining: ""
    // Only replaced when something changed, so tiles don't blink every second.
    property var people: []
    property var jobs: []
    property string was: ""
    property string wasJobs: ""
    function heard(d) {
        s = { ok: true, name: d.name, always: d.always, online: d.online }
        const p = JSON.stringify(d.people), j = JSON.stringify(d.jobs)
        if (p !== was) { was = p; people = d.people }
        if (j !== wasJobs) { wasJobs = j; jobs = d.jobs }
    }

    function cmd(args) { hub.run("n-do", "nearby", args) }
    function setFiles(list) {
        files = list; format = "original"; formats = []; note = ""; writing = false
        if (list.length) hub.run("n-formats", "nearby", ["formats"].concat(list))
    }
    function name(path) { return path.split("/").pop() }
    function pick(p) {
        note = ""
        if (joining !== "") { if (joining !== p.id) cmd(["join", joining, p.id]); joining = ""; return }
        if (writing) {
            if (message.text.trim() === "") { note = "Write something first."; return }
            cmd(["text", p.id, message.text]); message.text = ""; writing = false
        } else if (files.length) cmd(["send", p.id, format].concat(files))
        else { note = "Choose what to send first."; chooser.open() }
    }
    Component.onCompleted: { hub.run("n-status", "nearby", ["status"]); if (files.length) setFiles(files) }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: hub.run("n-status", "nearby", ["status"]) }
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "n-status") { if (d.ok && d.people) page.heard(d) }
            else if (tag === "n-formats") page.formats = d.formats || []
            else if (tag === "n-do") { if (d.ok === false) page.note = d.message || ""; hub.run("n-status", "nearby", ["status"]) }
        }
    }
    FileDialog { id: chooser; fileMode: FileDialog.OpenFiles; title: "Choose what to send"
        onAccepted: page.setFiles(selectedFiles.map((u) => hub.localPath(u))) }

    // Someone wants to send you something.
    Repeater {
        model: page.jobs.filter((j) => j.state === "asking")
        Panel {
            required property var modelData
            color: Qt.rgba(0.545, 0.361, 0.965, 0.22)
            Title { width: parent.width; text: modelData.who + " wants to send you " + (modelData.files.length === 1 ? modelData.files[0] : modelData.files.length + " files") }
            Body { width: parent.width; text: (modelData.total ? hub.size(modelData.total) + ". " : "") + (modelData.pin ? "Check that their phone shows the code " + modelData.pin + "." : "Only say yes to someone you know.") }
            Row { spacing: 10
                XButton { primary: true; text: "Accept"; onClicked: page.cmd(["answer", modelData.id, "accept"]) }
                XButton { text: "Decline"; onClicked: page.cmd(["answer", modelData.id, "decline"]) }
            }
        }
    }

    // What to send.
    Panel {
        id: what
        DropArea {
            parent: what; anchors.fill: parent
            onDropped: (d) => { if (d.hasUrls) page.setFiles(d.urls.map((u) => hub.localPath(u)).filter((f) => f !== "")) }
        }
        Title { width: parent.width
            text: page.writing ? "Send a message" : page.files.length === 0 ? "Send something"
                : page.files.length === 1 ? page.name(page.files[0]) : page.name(page.files[0]) + " and " + (page.files.length - 1) + " more" }
        Body { width: parent.width; visible: !page.writing && page.files.length === 0; text: "Drop files here, or choose them. They go straight to the other device: no account, no cloud." }
        Field { id: message; visible: page.writing; width: parent.width; label: "Your message, or a link" }
        Row { spacing: 8; visible: !page.writing && page.formats.length > 1
            Body { height: 30; verticalAlignment: Text.AlignVCenter; text: "Send as" }
            Repeater { model: page.formats
                Chip { required property var modelData; text: modelData.name; on: page.format === modelData.id; onClicked: page.format = modelData.id } }
        }
        Row { spacing: 10
            XButton { visible: !page.writing; primary: page.files.length === 0; text: page.files.length ? "Choose Others" : "Choose Files"; onClicked: chooser.open() }
            XButton { visible: page.files.length > 0 || page.writing; text: "Clear"; onClicked: { page.setFiles([]) } }
            XButton { visible: !page.writing && page.files.length === 0; text: "Write a Message"; onClicked: { page.writing = true; page.note = "" } }
        }
        Body { width: parent.width; visible: page.note !== ""; opacity: 1; color: "#ffb4a8"; text: page.note }
    }

    // The pool.
    Panel {
        Title { width: parent.width; text: page.joining !== "" ? "Click the same person's other device" : page.people.length ? "Click who gets it" : "Looking for people nearby…" }
        Body { width: parent.width; visible: page.people.length === 0
            text: page.s.online === false ? "Connect to Wi-Fi first." : "Both of you need to be on the same Wi-Fi. On Android, open Quick Share and choose Everyone. On an iPhone or a computer, open the free LocalSend app. Another XORA computer just needs Nearby open." }
        Flow {
            width: parent.width; spacing: 10
            Repeater {
                model: page.people
                Rectangle {
                    id: who
                    required property var modelData
                    width: 112; height: 118; radius: 16
                    activeFocusOnTab: true
                    color: Qt.rgba(1, 1, 1, wm.containsMouse ? 0.12 : 0.04)
                    border { width: activeFocus || page.joining === modelData.id ? 2 : 0; color: page.joining === modelData.id ? Theme.accent : "#ffffff" }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.name
                    Accessible.onPressAction: page.pick(modelData)
                    Keys.onReturnPressed: page.pick(modelData)
                    Keys.onSpacePressed: page.pick(modelData)
                    Rectangle {
                        id: dot
                        anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 54; height: 54; radius: 27
                        color: Qt.hsva((modelData.name.length * 37 + modelData.name.charCodeAt(0) * 13) % 360 / 360, 0.45, 0.72, 1)
                        Text { anchors.centerIn: parent; text: modelData.name.charAt(0).toUpperCase(); color: "white"; font.family: Theme.family; font.pixelSize: 23; font.weight: Font.Bold }
                    }
                    Text { x: 6; y: 72; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; text: modelData.name; color: Theme.text; elide: Text.ElideRight; font.family: Theme.family; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { x: 6; y: 91; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; text: modelData.kind === "phone" ? "Phone" : "Computer"; color: Theme.text; opacity: Theme.labelOpacity; font.family: Theme.family; font.pixelSize: 11 }
                    MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; onClicked: page.pick(modelData) }
                }
            }
        }
        Row { spacing: 10
            XButton { text: "Look Again"; onClicked: page.cmd(["scan"]) }
            XButton { visible: page.people.length > 1; text: page.joining === "" ? "Same Person Twice?" : "Never Mind"; onClicked: page.joining = page.joining === "" ? page.people[0].id : "" }
        }
    }

    // On its way, or done.
    Repeater {
        model: page.jobs.filter((j) => j.state !== "asking")
        Panel {
            id: job
            required property var modelData
            readonly property bool going: ["getting ready", "converting", "waiting", "sending", "receiving"].indexOf(modelData.state) >= 0
            Title {
                width: parent.width; font.pixelSize: 14
                text: (modelData.way === "out" ? "To " : "From ") + modelData.who + ": " + (modelData.files.length === 1 ? modelData.files[0] : modelData.files.length + " files")
            }
            Body {
                width: parent.width
                text: modelData.message || ({ "getting ready": "Getting ready…", converting: "Making a copy in the format you chose…",
                    waiting: "Waiting for " + modelData.who + " to say yes" + (modelData.pin ? ". Their screen should show " + modelData.pin : "") + "…",
                    sending: hub.size(modelData.done) + " of " + hub.size(modelData.total), receiving: hub.size(modelData.done) + " of " + hub.size(modelData.total),
                    sent: "Sent", received: modelData.text ? modelData.text : "In your Downloads", declined: "You said no.", stopped: "Stopped.", failed: "It didn't go through." })[modelData.state]
            }
            Bar { visible: modelData.state === "sending" || modelData.state === "receiving"; part: modelData.total ? modelData.done / modelData.total : 0 }
            Row { spacing: 10
                XButton { visible: modelData.state === "received" && !!modelData.folder; text: "Show"; onClicked: hub.openFolder(modelData.folder) }
                XButton { visible: modelData.state === "received" && !!modelData.text; text: "Copy"; onClicked: hub.copy(modelData.text) }
                XButton { visible: modelData.state === "received" && /^https?:\/\/\S+$/.test((modelData.text || "").trim()); text: "Open Link"; onClicked: hub.openUrl(modelData.text.trim()) }
                XButton { text: job.going ? "Stop" : "Clear"; onClicked: page.cmd(["cancel", modelData.id]) }
            }
        }
    }

    Panel {
        Body { width: parent.width; visible: !page.naming; opacity: 1; text: "Others see you as " + (page.s.name || "…") }
        Field { id: newName; visible: page.naming; width: parent.width; label: "The name others see" }
        Row { spacing: 10
            XButton { visible: !page.naming; text: "Change Name"; onClicked: { newName.text = page.s.name || ""; page.naming = true } }
            XButton { visible: page.naming; primary: true; text: "Save"; onClicked: { page.cmd(["name", newName.text]); page.naming = false } }
        }
        Check { checked: page.s.always === true; text: "Let people find me while this window is closed"; onToggled: page.cmd(["always", page.s.always ? "off" : "on"]) }
        Body { width: parent.width; text: "Off, XORA is only visible while Nearby is open, and nothing runs after you close it. Either way, nothing arrives until you accept." }
    }
}
