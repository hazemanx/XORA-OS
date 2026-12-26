import QtQuick
import org.xora.ui

Column {
    id: page
    spacing: 14
    property var s: ({})
    property var drives: []
    property bool choosing: false
    property bool started: false
    property string note: ""
    property string folder: ""          // last folder something was restored into
    // browsing an old backup
    property var dates: []
    property bool browsing: false
    property int at: 0
    property string dir: ""
    property var items: []
    property bool loading: false
    readonly property bool ready: s.set !== undefined
    readonly property bool running: s.running === true || started

    function refresh() { hub.run("b-status", "backup", ["status"]) }
    function findDrives() { choosing = true; hub.run("b-drives", "backup", ["drives"]) }
    function show(path) { dir = path; loading = true; hub.run("b-list", "backup", ["list", dates[at].id, path]) }
    Component.onCompleted: refresh()

    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "b-status") {
                if (d.set === undefined) return
                page.s = d; page.started = false
                if (!d.set && !page.choosing) page.findDrives()
            } else if (tag === "b-drives") page.drives = d.drives || []
            else if (tag === "b-choose") { page.choosing = !d.ok; page.note = d.message || ""; page.refresh() }
            else if (tag === "b-simple") page.refresh()
            else if (tag === "b-dates") {
                page.note = d.message || ""; page.dates = d.dates || []; page.at = 0
                page.browsing = page.dates.length > 0
                if (page.browsing) page.show(page.dates[0].home)
            } else if (tag === "b-list") { page.items = d.items || []; page.loading = false; page.note = d.message || "" }
            else if (tag === "b-restore") { page.loading = false; page.folder = d.folder || ""; page.note = d.ok ? "" : d.message }
        }
    }
    Timer { interval: 2000; repeat: true; running: page.running || (page.ready && page.s.set && !page.s.present) || page.choosing
        onTriggered: { if (page.choosing) hub.run("b-drives", "backup", ["drives"]); else page.refresh() } }

    // ---- choose a drive
    Panel {
        visible: page.choosing
        Title { width: parent.width; text: page.drives.length ? "Which drive should hold your backups?" : "Plug in a drive to back up to" }
        Body { width: parent.width; text: "Any USB drive works. XORA adds its own folder and leaves everything else on the drive alone. Backups aren't locked: anyone who has the drive can open them." }
        Repeater {
            model: page.drives
            Row {
                required property var modelData
                spacing: 12
                XButton { primary: true; text: "Use " + modelData.name; onClicked: hub.run("b-choose", "backup", ["choose", modelData.uuid]) }
                Body { anchors.verticalCenter: parent.verticalCenter; text: hub.size(modelData.size) + (modelData.free ? ", " + hub.size(modelData.free) + " free" : "") }
            }
        }
        XButton { visible: page.s.set === true; text: "Cancel"; onClicked: page.choosing = false }
    }
    // ---- normal view
    Panel {
        visible: page.ready && page.s.set && !page.choosing && !page.browsing
        Title {
            width: parent.width
            text: page.running ? "Backing up…" : page.s.last ? "Backed up " + hub.when(page.s.last) : "Ready for the first backup"
        }
        Body {
            width: parent.width
            text: (page.s.present ? "To " + page.s.name + (page.s.free ? ", " + hub.size(page.s.free) + " free" : "")
                                  : page.s.name + " isn't connected. Plug it in to back up") + "."
                + (page.s.last && !page.running ? " " + page.s.files + (page.s.files === 1 ? " file" : " files") + " new or changed last time." : "")
        }
        Body { width: parent.width; visible: !!page.s.error; text: page.s.error || ""; opacity: 1; color: "#ffb4a8" }
        Row {
            spacing: 10
            XButton { primary: true; enabled: page.s.present === true && !page.running; text: "Back Up Now"
                onClicked: { page.started = true; hub.runDetached("xora-backup-now", "backup", ["now"]) } }
            XButton { enabled: page.s.present === true && !!page.s.last && !page.running; text: "Bring Back Files…"
                onClicked: { page.folder = ""; hub.run("b-dates", "backup", ["dates"]) } }
            XButton { enabled: !page.running; text: "Change Drive"; onClicked: page.findDrives() }
        }
        Check {
            checked: page.s.auto === true
            text: "Back up by itself whenever the drive is connected"
            onToggled: hub.run("b-simple", "backup", ["toggle"])
        }
    }
    // ---- bring files back
    Panel {
        visible: page.browsing
        Title { width: parent.width; text: page.dates.length ? "Your files from " + hub.when(page.dates[page.at].time) : "" }
        Row {
            spacing: 10
            XButton { text: "‹ Older"; enabled: page.at < page.dates.length - 1; onClicked: { page.at++; page.show(page.dir) } }
            XButton { text: "Newer ›"; enabled: page.at > 0; onClicked: { page.at--; page.show(page.dir) } }
            XButton { text: "Up a Folder"; enabled: page.dates.length > 0 && page.dir !== page.dates[page.at].home
                onClicked: page.show(page.dir.substring(0, page.dir.lastIndexOf("/"))) }
            XButton { text: "Done"; onClicked: { page.browsing = false; page.note = ""; page.refresh() } }
        }
        Body { width: parent.width; text: page.dates.length ? "Home" + page.dir.substring(page.dates[page.at].home.length).replace(/\//g, "  ›  ") : "" }
        Body { visible: page.loading || page.items.length === 0; text: page.loading ? "One moment…" : "Nothing here in this backup." }
        Repeater {
            model: page.browsing ? page.items : []
            Item {
                required property var modelData
                width: parent.width; height: 38
                Text { width: parent.width - 220; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name + (modelData.dir ? "  ›" : ""); color: Theme.text; font.family: Theme.family; font.pixelSize: 13
                    font.weight: modelData.dir ? Font.DemiBold : Font.Normal
                    MouseArea { anchors.fill: parent; enabled: modelData.dir; onClicked: page.show(modelData.path) } }
                Body { anchors { right: bring.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: modelData.dir ? "" : hub.size(modelData.size) }
                XButton { id: bring; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "Bring Back"
                    onClicked: { page.loading = true; hub.run("b-restore", "backup", ["restore", page.dates[page.at].id, modelData.path]) } }
            }
        }
    }
    Panel {
        visible: page.folder !== "" || page.note !== ""
        Body { width: parent.width; opacity: 1; color: page.folder !== "" ? Theme.text : "#ffb4a8"
            text: page.folder !== "" ? "Done. It's in your Restored folder; nothing you have now was changed." : page.note }
        XButton { visible: page.folder !== ""; text: "Show Me"; onClicked: hub.openFolder(page.folder) }
    }
}
