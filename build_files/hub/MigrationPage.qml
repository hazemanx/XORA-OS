import QtQuick
import QtQuick.Dialogs
import org.xora.ui

// Migration: looks at an old computer's drive and says what will work here.
// On the XORA USB it's "Check This Computer". Nothing on the drive changes.
Column {
    id: page
    spacing: 14
    property var s: ({})
    property var r: s.report || ({})
    property var drives: []
    property var pc: ({})
    property var file: ({})
    property bool started: false
    property bool pcOpen: false
    property string locked: ""
    property string note: ""
    property string show: ""
    property bool allApps: false
    readonly property var need: r.need || []
    readonly property var head: r.headline || ({})
    readonly property bool decided: !!head.title && head.state !== "ask"
    readonly property var pickable: (r.apps || []).slice().sort((a, b) => (need.indexOf(b.name) >= 0) - (need.indexOf(a.name) >= 0) || b.known - a.known || a.name.localeCompare(b.name))
    readonly property bool working: started || s.busy === true
    readonly property bool done: !working && r.ok === true
    readonly property var groups: [
        { id: "works", name: "Works", color: "#8fe3b0", say: "Open on XORA. Check your most important job in each one before you let go of the old computer." },
        { id: "partly", name: "Partly works", color: "#ffd88a", say: "There's a way, but it's a little different." },
        { id: "untested", name: "Not tested", color: "#c9c4dc", say: "XORA hasn't tried these. Keep the old computer until you know." },
        { id: "no", name: "Won't work", color: "#ffb4a8", say: "Keep the old computer for these, or read what to do first." }]
    function refresh() { hub.run("m-status", "migrate", ["status"]) }
    function look(where) { started = true; note = ""; show = ""; hub.runDetached("xora-migrate-" + Date.now(), "migrate", ["look", where]); wait.restart() }
    Component.onCompleted: { refresh(); hub.run("m-drives", "migrate", ["drives"]); hub.run("m-pc", "migrate", ["machine"]) }
    Timer { id: wait; interval: 1500; onTriggered: page.refresh() }
    Timer { interval: page.working ? 800 : 4000; repeat: true; running: true
        onTriggered: { if (!wait.running) page.refresh(); if (!page.working && !page.done) hub.run("m-drives", "migrate", ["drives"]) } }
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "m-status" && d.ok) { if (JSON.stringify(d) !== JSON.stringify(page.s)) page.s = d; if (!wait.running && !d.busy) page.started = false }
            else if (tag === "m-drives" && d.ok) { if (JSON.stringify(d.drives) !== JSON.stringify(page.drives)) page.drives = d.drives }
            else if (tag === "m-pc" && d.ok) page.pc = d
            else if (tag === "m-unlock") { if (d.ok) { page.locked = ""; page.look(d.dev) } else page.note = d.message || "That key didn't open the drive." }
            else if (tag === "m-file") page.file = d
            else if (tag === "m-need") { if (d.ok) page.s = d }
            else if (tag === "m-save") page.note = d.message || ""
        }
    }
    FolderDialog { id: folder; title: "Choose a folder from the old computer"; onAccepted: page.look(hub.localPath(selectedFolder)) }
    FolderDialog { id: saveTo; title: "Where should the report go?"; onAccepted: hub.run("m-save", "migrate", ["save", hub.localPath(selectedFolder)]) }
    FileDialog { id: app; title: "Choose an app or installer"; onAccepted: hub.run("m-file", "migrate", ["identify", hub.localPath(selectedFile)]) }

    // Before there's a report
    Panel {
        visible: !page.done && !page.working
        Title { width: parent.width; text: page.pc.live ? "See what works before you switch" : "Bring your old computer to XORA" }
        Body { width: parent.width; text: "XORA looks at the drive from a Windows PC or a Mac and tells you what works, what's different and what to keep the old computer for. It only looks. Nothing on the drive changes, and nothing leaves this computer." }
        Body { width: parent.width; visible: !!page.s.error; opacity: 1; color: "#ffb4a8"; text: page.s.error || "" }
    }
    Repeater {
        model: page.done || page.working ? [] : page.drives
        Panel {
            required property var modelData
            Title { width: parent.width; font.pixelSize: 14; text: modelData.name }
            Body { width: parent.width; text: [modelData.kind, hub.size(modelData.size), modelData.disk].filter((x) => x).join(", ")
                + (modelData.mac ? ". XORA can't open this kind of Mac drive. On the Mac, copy your files to a USB drive and choose that folder here." : modelData.locked ? ". It's locked with BitLocker, so XORA needs your recovery key." : "") }
            XButton { visible: !modelData.mac && page.locked !== modelData.dev; primary: true; text: modelData.locked ? "Unlock and Look" : "Look at This Drive"
                onClicked: { page.note = ""; if (modelData.locked) page.locked = modelData.dev; else page.look(modelData.dev) } }
            Column {
                visible: page.locked === modelData.dev; width: parent.width; spacing: 10
                Body { width: parent.width; text: "It's 48 numbers. Sign in at account.microsoft.com/devices/recoverykey on your phone to find it, or ask your work's IT team." }
                Field { id: key; label: "Recovery key"; onAccepted: hub.run("m-unlock", "migrate", ["unlock", modelData.dev], key.text) }
                Row { spacing: 10
                    XButton { primary: true; text: "Unlock"; onClicked: { page.note = ""; hub.run("m-unlock", "migrate", ["unlock", modelData.dev], key.text) } }
                    XButton { text: "Cancel"; onClicked: { page.locked = ""; page.note = "" } }
                }
                Body { width: parent.width; visible: page.note !== ""; opacity: 1; color: "#ffb4a8"; text: page.note }
            }
        }
    }
    Panel {
        visible: !page.done && !page.working
        Title { width: parent.width; font.pixelSize: 14; text: page.drives.length ? "Somewhere else?" : "No old drive found yet" }
        Body { width: parent.width; text: "Plug in a drive, or choose a folder you copied from the old computer." }
        XButton { text: "Choose a Folder"; onClicked: folder.open() }
    }

    // While looking
    Panel {
        visible: page.working
        Title { width: parent.width; text: (page.s.step || "Starting") + "…" }
        Body { width: parent.width; text: page.s.count ? Number(page.s.count).toLocaleString(Qt.locale(), "f", 0) + " files so far. Nothing is being changed." : "Nothing is being changed." }
    }

    // The answer first. Only the apps they need decide it.
    Panel {
        visible: page.done && page.decided
        Title { width: parent.width; font.pixelSize: 24; text: page.head.title || ""
            color: ({ ready: "#8fe3b0", change: "#ffd88a", wait: "#ffd88a", no: "#ffb4a8" })[page.head.state] || "#ffffff" }
        Body { width: parent.width; opacity: 1; text: page.head.say || "" }
        Repeater { model: page.r.counts || []
            Body { required property string modelData; width: parent.width; text: modelData } }
    }
    Panel {
        visible: page.done && page.pickable.length > 0
        Title { width: parent.width; text: page.decided ? "What you can't live without" : page.head.title || "" }
        Body { width: parent.width; text: page.decided ? "Tap to add or remove." : page.head.say || "" }
        Flow { width: parent.width; spacing: 8
            Repeater { model: page.allApps ? page.pickable : page.pickable.slice(0, 12)
                Chip { required property var modelData; text: modelData.name; on: page.need.indexOf(modelData.name) >= 0
                    onClicked: hub.run("m-need", "migrate", ["need", modelData.name, on ? "off" : "on"]) } }
        }
        XButton { visible: page.pickable.length > 12; text: page.allApps ? "Show Fewer" : "Show All " + page.pickable.length; onClicked: page.allApps = !page.allApps }
    }

    // The report
    Panel {
        visible: page.done
        Title { width: parent.width; text: page.r.system ? "Your " + page.r.system + " computer" : "Your folder" }
        Body { width: parent.width; visible: (page.r.people || []).length > 0; text: "Files of " + (page.r.people || []).join(", ") }
        Flow { width: parent.width; spacing: 8
            Repeater { model: page.r.kinds || []
                Chip { required property var modelData; text: modelData.name + "  " + Number(modelData.count).toLocaleString(Qt.locale(), "f", 0) + ", " + hub.size(modelData.size) } }
        }
        Body { width: parent.width; visible: (page.r.away || 0) > 0; opacity: 1; color: "#ffd88a"
            text: Number(page.r.away || 0).toLocaleString(Qt.locale(), "f", 0) + " OneDrive files are only online, not on this drive. Download them on the old computer first, or get them from OneDrive's website." }
        Body { width: parent.width; visible: (page.r.held || 0) > 0; opacity: 1; color: "#ffd88a"
            text: Number(page.r.held || 0).toLocaleString(Qt.locale(), "f", 0) + " files are managed by OneDrive and can only be opened there. Copy them out on the old computer, or get them from OneDrive's website." }
        Body { width: parent.width; visible: (page.r.unread || 0) > 0; text: page.r.unread + " folders or files couldn't be read." }
        Body { width: parent.width; visible: page.r.short === true; text: "This drive is very big, so XORA stopped counting early. The app list is complete." }
        Body { width: parent.width; visible: page.r.appsReadable === false; opacity: 1; color: "#ffd88a"; text: "XORA couldn't read this computer's list of apps, so the list below may be missing some." }
        Row { spacing: 10
            XButton { primary: true; text: "Save the Report"; onClicked: { page.note = ""; if (page.pc.live) saveTo.open(); else hub.run("m-save", "migrate", ["save"]) } }
            XButton { text: "Look Again"; onClicked: { page.note = ""; page.show = ""; page.s = ({}); hub.run("m-forget", "migrate", ["forget"]) } }
        }
        Body { width: parent.width; visible: page.pc.live === true && page.note === ""; text: "Save it to another USB drive. What's saved on this one is gone after a restart." }
        Body { width: parent.width; visible: page.note !== ""; opacity: 1; text: page.note }
    }
    Panel {
        visible: page.done && (page.r.work || []).length > 0
        Title { width: parent.width; text: "Your work files" }
        Repeater { model: page.r.work || []
            Column { required property var modelData; width: parent.width; spacing: 2
                Body { width: parent.width; opacity: 1; font.weight: Font.DemiBold; text: modelData.app + ": " + Number(modelData.count).toLocaleString(Qt.locale(), "f", 0) + (modelData.count === 1 ? " file" : " files") }
                Body { width: parent.width; text: modelData.say } }
        }
    }
    Repeater {
        model: page.done ? page.groups : []
        Panel {
            id: g
            required property var modelData
            readonly property var mine: (page.r.apps || []).filter((a) => a.group === modelData.id)
            readonly property bool open: page.show.indexOf(modelData.id) >= 0
            visible: mine.length > 0
            Title { width: parent.width; color: g.modelData.color; text: g.modelData.name + ": " + g.mine.length + (g.mine.length === 1 ? " app" : " apps") }
            Body { width: parent.width; text: g.modelData.say }
            Repeater { model: g.open ? g.mine : g.mine.slice(0, 4)
                Column { required property var modelData; width: parent.width; spacing: 2
                    Body { width: parent.width; opacity: 1; font.weight: Font.DemiBold; text: modelData.name }
                    Body { width: parent.width; text: modelData.say } }
            }
            XButton { visible: g.mine.length > 4; text: g.open ? "Show Fewer" : "Show All " + g.mine.length
                onClicked: page.show = g.open ? page.show.replace(g.modelData.id, "") : page.show + " " + g.modelData.id }
        }
    }

    // One app at a time, and this computer's own parts
    Panel {
        visible: !page.working
        Title { width: parent.width; font.pixelSize: 14; text: "Not sure about one app?" }
        Body { width: parent.width; text: page.file.ok ? page.file.name + ": " + page.file.say : page.file.message || "Choose its file and XORA tells you what it was made for. It won't be opened." }
        Row { spacing: 10
            XButton { text: "Check a File"; onClicked: app.open() }
            XButton { visible: page.file.opens === true && !page.pc.live; primary: true; text: "Go to Windows Apps"; onClicked: hub.runDetached("xora-hub-w-" + Date.now(), "xora-hub", ["windows"]) }
        }
    }
    Panel {
        visible: !page.working && (page.pc.parts || []).length > 0
        Title { width: parent.width; font.pixelSize: 14; text: "How XORA gets on with this computer" }
        Body { width: parent.width; text: page.pc.computer || "" ; visible: text !== "" }
        Repeater { model: page.pc.parts || []
            Body { required property var modelData; width: parent.width; opacity: 1; color: modelData.good ? "#e8e6f0" : "#ffd88a"; text: modelData.name + ": " + modelData.say } }
    }
}
