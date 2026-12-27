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
    // picking a drive: open or locked
    property var picked: null
    property var found: []              // backups other computers made on it
    property bool locking: false
    property string from: ""            // looking through another computer's backups
    property bool asking: false         // for the password or recovery key
    property string what: ""            // "", "check" or "password": a small form
    property string good: ""
    property string kind: "home"        // what's being looked through: "home", "phone" or "" for all
    property bool freeing: false        // the "big things" list is open
    property var big: null              // null while it's being worked out
    property var archives: []
    property string jobFolder: ""
    property string sure: ""            // waiting for a second click on this one
    property bool jobAsked: false
    property real jobSeen: 0            // when the last finished job ended
    readonly property string job: s.job || (jobAsked ? "Getting ready" : "")
    function startJob(what, x) { sure = ""; note = ""; good = ""; folder = ""; jobFolder = ""; jobSeen = s.jobAt || 0; jobAsked = true; hub.runDetached("xora-backup-job", "backup", [what, x]) }
    function loadArchives() { hub.run("b-archives", "backup", ["archives"]) }
    function args(a) { return from === "" ? a : a.concat(["--from", from]) }
    function openDates(k) { kind = k === undefined ? (from === "" ? "home" : "") : k; folder = ""; note = ""; hub.run("b-dates", "backup", args(["dates"])) }
    function startLock(id) { note = ""; picked = null; choosing = false; locking = true; lockSteps.begin(id) }
    readonly property bool plain: !choosing && !browsing && !locking && !asking && picked === null
    readonly property bool ready: s.set !== undefined
    readonly property bool running: s.running === true || started

    function refresh() { hub.run("b-status", "backup", ["status"]) }
    function findDrives() { choosing = true; hub.run("b-drives", "backup", ["drives"]) }
    function show(path) { dir = path; loading = true; hub.run("b-list", "backup", args(["list", dates[at].id, path])) }
    Component.onCompleted: refresh()

    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "b-status") {
                if (d.set === undefined) return
                const was = page.s.job || ""
                const first = page.s.set === undefined
                page.s = d; page.started = false
                if (d.job) page.jobAsked = false
                else if (was !== "" || (page.jobAsked && d.jobAt !== page.jobSeen)) {
                    page.jobAsked = false
                    page.note = d.jobOk ? "" : d.jobDone; page.good = d.jobOk ? d.jobDone : ""
                    page.jobFolder = d.jobFolder || ""
                    page.loadArchives()
                    if (page.freeing) { page.big = null; hub.run("b-big", "backup", ["biggest"]) }
                }
                if (first && d.set && d.present && !d.needsKey) page.loadArchives()
                if (!d.set && page.plain) page.findDrives()
                if (d.needsKey && d.present && page.plain) page.asking = true
            } else if (tag === "b-drives") page.drives = d.drives || []
            else if (tag === "b-choose") { page.choosing = !d.ok; page.picked = null; page.note = d.message || ""; page.refresh() }
            else if (tag === "b-found") page.found = d.names || []
            else if (tag === "b-unlock") {
                page.note = d.message || ""
                if (d.ok) { secretIn.text = ""; page.asking = false; if (page.from !== "") page.openDates(); else page.refresh() }
            } else if (tag === "b-form") {
                page.good = d.ok ? d.message : ""; page.note = d.ok ? "" : d.message || ""
                if (d.ok) { page.what = ""; formIn.text = "" }
            }
            else if (tag === "b-big") page.big = d.items || []
            else if (tag === "b-archives") page.archives = d.items || []
            else if (tag === "b-simple") page.refresh()
            else if (tag === "b-dates") {
                if (d.needsKey) { page.asking = true; return }
                page.note = d.message || ""; page.dates = (d.dates || []).filter((x) => page.kind === "" || x.kind === page.kind); page.at = 0
                page.browsing = page.dates.length > 0
                if (page.browsing) page.show(page.dates[0].home)
            } else if (tag === "b-list") { page.items = d.items || []; page.loading = false; page.note = d.message || "" }
            else if (tag === "b-restore") { page.loading = false; page.folder = d.folder || ""; page.note = d.ok ? "" : d.message }
        }
    }
    Timer { interval: 2000; repeat: true; running: page.plain && (page.running || page.job !== "" || (page.ready && page.s.set && !page.s.present)) || page.choosing
        onTriggered: { if (page.choosing) hub.run("b-drives", "backup", ["drives"]); else page.refresh() } }

    // ---- choose a drive
    Panel {
        visible: page.choosing
        Title { width: parent.width; text: page.drives.length ? "Which drive should hold your backups?" : "Plug in a drive to back up to" }
        Body { width: parent.width; text: "Any USB drive works. XORA adds its own folder and leaves everything else on the drive alone." }
        Repeater {
            model: page.drives
            Row {
                required property var modelData
                spacing: 12
                XButton { primary: true; text: "Use " + modelData.name; onClicked: { page.note = ""; page.found = []; page.picked = modelData; page.choosing = false; hub.run("b-found", "backup", ["found", modelData.uuid]) } }
                Body { anchors.verticalCenter: parent.verticalCenter; text: hub.size(modelData.size) + (modelData.free ? ", " + hub.size(modelData.free) + " free" : "") }
            }
        }
        XButton { visible: page.s.set === true; text: "Cancel"; onClicked: page.choosing = false }
    }
    // ---- open or locked
    Panel {
        visible: page.picked !== null
        Title { width: parent.width; text: page.picked ? "Back up to " + page.picked.name + "?" : "" }
        Body { width: parent.width; text: "XORA backs up by itself whenever the drive is connected, and keeps about a month of older versions." }
        Body { width: parent.width; text: "Anyone who has the drive can see your files. If that worries you, you can lock them with a password." }
        Row {
            spacing: 10
            XButton { primary: true; text: "Start"; onClicked: hub.run("b-choose", "backup", ["choose", page.picked.uuid]) }
            XButton { text: "Lock with a Password…"; onClicked: page.startLock(page.picked.uuid) }
            XButton { text: "Cancel"; onClicked: { page.picked = null; page.refresh() } }
        }
    }
    Panel {
        visible: page.picked !== null && page.found.length > 0
        Title { width: parent.width; font.pixelSize: 15; text: "This drive already has backups" }
        Body { width: parent.width; text: "From another computer, or from before this one was set up. You can bring files back from them." }
        Repeater {
            model: page.found
            XButton { required property string modelData; text: "Look in " + modelData; onClicked: { page.from = modelData; page.picked = null; page.openDates() } }
        }
    }
    LockSteps {
        id: lockSteps
        visible: page.locking
        onDone: { page.locking = false; page.good = "Your backups are locked. Keep your password and recovery key somewhere safe."; page.refresh() }
        onCancelled: { page.locking = false; page.refresh() }
    }
    // ---- password or recovery key
    Panel {
        visible: page.asking
        Title { width: parent.width; text: "These backups are locked" }
        Field { id: secretIn; label: "Password or recovery key"; secret: true; onAccepted: letIn.clicked() }
        Row {
            spacing: 10
            XButton { id: letIn; primary: true; enabled: secretIn.text !== ""; text: "Open"; onClicked: { page.note = ""; hub.run("b-unlock", "backup", page.args(["unlock"]), secretIn.text + "\n") } }
            XButton { text: page.from !== "" ? "Cancel" : "Change Drive"; onClicked: { page.asking = false; page.note = ""; secretIn.text = ""; page.from = ""; page.findDrives() } }
        }
    }
    // ---- normal view
    Panel {
        visible: page.ready && page.s.set && page.plain
        Title {
            width: parent.width
            text: page.running && page.job === "" ? "Backing up…" : page.s.last ? "Backed up " + hub.when(page.s.last) : "Ready for the first backup"
        }
        Body {
            width: parent.width
            text: (page.s.present ? (page.s.locked ? "Locked, on " : "To ") + page.s.name + (page.s.free ? ", " + hub.size(page.s.free) + " free" : "")
                                  : page.s.name + " isn't connected. Plug it in to back up") + "."
                + (page.s.last && !page.running ? " " + page.s.files + (page.s.files === 1 ? " file" : " files") + " new or changed last time." : "")
        }
        Body { width: parent.width; visible: !!page.s.error; text: page.s.error || ""; opacity: 1; color: "#ffb4a8" }
        Row {
            spacing: 10
            XButton { primary: true; enabled: page.s.present === true && !page.running; text: "Back Up Now"
                onClicked: { page.started = true; hub.runDetached("xora-backup-now", "backup", ["now"]) } }
            XButton { enabled: page.s.present === true && !!page.s.last && !page.running; text: "Bring Back Files…"
                onClicked: page.openDates("home") }
            XButton { visible: page.s.phones === true; enabled: page.s.present === true && !page.running; text: "Phone Files…"
                onClicked: page.openDates("phone") }
            XButton { enabled: !page.running; text: "Change Drive"; onClicked: page.findDrives() }
        }
        Check {
            checked: page.s.auto === true
            text: "Back up by itself whenever the drive is connected"
            onToggled: hub.run("b-simple", "backup", ["toggle"])
        }
    }
    // ---- free up space: big things move to the drive and come back on a click
    Panel {
        visible: page.ready && page.s.set && page.plain
        Title { width: parent.width; font.pixelSize: 15; text: page.job !== "" ? page.job + "…" : "Free up space" }
        Body { width: parent.width
            text: page.job !== "" ? "Leave the drive plugged in. You can close this window."
                : "Move big things to the drive and bring them back when you need them. XORA checks the copy before it frees any space here." }
        XButton { visible: page.job === "" && !page.freeing; enabled: page.s.present === true && !page.running; text: "Show Big Files"
            onClicked: { page.freeing = true; page.big = null; hub.run("b-big", "backup", ["biggest"]) } }
        Body { visible: page.freeing && page.job === "" && (page.big === null || page.big.length === 0); width: parent.width
            text: page.big === null ? "Looking…" : "Nothing big here. This computer is already light." }
        Repeater {
            model: page.freeing && page.job === "" && page.big !== null ? page.big : []
            Item {
                required property var modelData
                width: parent.width; height: 38
                Text { width: parent.width - 270; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name + "  ·  " + modelData.place; color: Theme.text; font.family: Theme.family; font.pixelSize: 13 }
                Body { anchors { right: move.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: hub.size(modelData.size) }
                XButton { id: move; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    primary: page.sure === modelData.path; enabled: page.s.present === true && !page.running
                    text: page.sure === modelData.path ? "Yes, Move It" : "Move to Drive"
                    onClicked: { if (page.sure === modelData.path) page.startJob("archive", modelData.path); else page.sure = modelData.path } }
            }
        }
        Body { visible: page.freeing && page.job === "" && page.sure !== "" && page.sure.charAt(0) === "/"; width: parent.width; opacity: 1
            text: "It leaves this computer, so the drive will hold the only copy. If the drive is lost or breaks, it's gone." }
    }
    Panel {
        visible: page.ready && page.s.set && page.plain && page.s.present === true && page.archives.length > 0
        Title { width: parent.width; font.pixelSize: 15; text: "Archived on the drive" }
        Repeater {
            model: page.archives
            Item {
                required property var modelData
                width: parent.width; height: 38
                Text { width: parent.width - 330; elide: Text.ElideMiddle; anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name; color: Theme.text; font.family: Theme.family; font.pixelSize: 13 }
                Body { anchors { right: acts.left; rightMargin: 12; verticalCenter: parent.verticalCenter } text: hub.size(modelData.size) }
                Row {
                    id: acts
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    XButton { enabled: page.job === "" && !page.running; text: "Bring Back"; onClicked: page.startJob("bringback", modelData.id) }
                    XButton { enabled: page.job === "" && !page.running; text: page.sure === modelData.id ? "Delete for Good?" : "Delete"
                        onClicked: { if (page.sure === modelData.id) page.startJob("drop", modelData.id); else page.sure = modelData.id } }
                }
            }
        }
    }
    Panel {
        visible: page.ready && page.s.set && page.plain
        Title { width: parent.width; font.pixelSize: 15; text: page.s.locked ? "Locked" : "Not locked" }
        Body { width: parent.width
            text: page.s.locked ? "Your password, your recovery key or this computer opens these backups. Lose all three and they're gone for good, so keep the password and key written down somewhere safe."
                                : "Anyone who has the drive can open these backups." }
        Field { id: formIn; visible: page.what !== ""; secret: true; label: page.what === "check" ? "Password or recovery key" : "New password (at least 8 characters)"; onAccepted: formGo.clicked() }
        Row {
            spacing: 10; visible: page.what !== ""
            XButton { id: formGo; primary: true; enabled: formIn.text !== ""; text: page.what === "check" ? "Try It" : "Set Password"
                onClicked: { page.note = ""; page.good = ""; hub.run("b-form", "backup", [page.what], formIn.text + "\n") } }
            XButton { text: "Cancel"; onClicked: { page.what = ""; page.note = ""; formIn.text = "" } }
        }
        Row {
            spacing: 10; visible: page.what === ""
            XButton { visible: !page.s.locked; enabled: page.s.present === true && !page.running; text: "Lock My Backups…"; onClicked: page.startLock("") }
            XButton { visible: page.s.locked === true; enabled: page.s.present === true; text: "Test My Password"; onClicked: { page.good = ""; page.what = "check"; formIn.focusHere() } }
            XButton { visible: page.s.locked === true; enabled: page.s.present === true && !page.running; text: "Set a New Password"; onClicked: { page.good = ""; page.what = "password"; formIn.focusHere() } }
        }
    }
    // ---- bring files back
    Panel {
        visible: page.browsing
        Title { width: parent.width; text: page.dates.length ? (page.dates[page.at].kind === "home" ? "Your files from " : page.dates[page.at].name + ", ") + hub.when(page.dates[page.at].time) : "" }
        Row {
            spacing: 10
            XButton { text: "‹ Older"; enabled: page.at < page.dates.length - 1; onClicked: { page.at++; page.show(page.dir.startsWith(page.dates[page.at].home) ? page.dir : page.dates[page.at].home) } }
            XButton { text: "Newer ›"; enabled: page.at > 0; onClicked: { page.at--; page.show(page.dir.startsWith(page.dates[page.at].home) ? page.dir : page.dates[page.at].home) } }
            XButton { text: "Up a Folder"; enabled: page.dates.length > 0 && page.dir !== page.dates[page.at].home
                onClicked: page.show(page.dir.substring(0, page.dir.lastIndexOf("/"))) }
            XButton { text: "Done"; onClicked: { page.browsing = false; page.note = ""; if (page.from !== "") { page.from = ""; page.findDrives() } else page.refresh() } }
        }
        Body { width: parent.width; text: page.dates.length ? page.dates[page.at].name + page.dir.substring(page.dates[page.at].home.length).replace(/\//g, "  ›  ") : "" }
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
                    onClicked: { page.loading = true; hub.run("b-restore", "backup", page.args(["restore", page.dates[page.at].id, modelData.path])) } }
            }
        }
    }
    Panel {
        visible: page.folder !== "" || page.note !== "" || page.good !== ""
        Body { width: parent.width; opacity: 1; color: page.note !== "" ? "#ffb4a8" : Theme.text
            text: page.note !== "" ? page.note : page.folder !== "" ? "Done. It's in your Restored folder; nothing you have now was changed." : page.good }
        XButton { visible: page.folder !== "" || page.jobFolder !== ""; text: "Show Me"; onClicked: hub.openFolder(page.folder !== "" ? page.folder : page.jobFolder) }
    }
}
