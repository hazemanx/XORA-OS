import QtQuick
import org.xora.ui

Column {
    id: page
    spacing: 14
    property var a: ({})        // Android, over Wi-Fi (phone-sync)
    property var i: ({})        // iPhone, by cable
    property bool copying: false
    property bool asking: false
    property string note: ""
    function refresh() {
        hub.run("p-android", "phone-sync", ["status"])
        if (!copying && !asking) hub.run("p-iphone", "iphone-cable", ["status"])
    }
    function flip(what) { hub.run("p-flip", "phone-sync", ["toggle", what]) }
    Component.onCompleted: refresh()
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "p-android") { if (d.paired !== undefined) page.a = d }
            else if (tag === "p-iphone") { if (d.connected !== undefined) page.i = d }
            else if (tag === "p-flip") page.refresh()
            else if (tag === "p-trust") { page.asking = false; page.note = d.message || ""; page.refresh() }
            else if (tag === "p-copy") { page.copying = false; page.note = d.message || ""; page.refresh() }
        }
    }
    Timer { interval: 4000; repeat: true; running: true; onTriggered: page.refresh() }

    Panel {
        Title {
            width: parent.width
            text: page.copying || page.i.busy ? "Copying photos from your iPhone…"
                : page.i.trusted ? page.i.name + " is connected"
                : page.i.connected ? "iPhone connected" : "iPhone photos, by cable"
        }
        Body {
            width: parent.width
            text: page.i.tools === false ? "This part of XORA is missing."
                : page.copying || page.i.busy ? "Keep it plugged in. Closing this window stops the copy; it picks up where it left off."
                : page.i.trusted ? (page.i.toDrive ? "Copies new photos and videos straight to your backup drive, so they take no room here. Nothing on the phone is changed."
                                                    : "Copies new photos and videos into Phone Backup on this computer. Nothing on the phone is changed.")
                : page.i.connected ? "Unlock the phone, then tap Trust when it asks."
                : "Plug your iPhone in to save its photos and videos. No iCloud, no account."
        }
        Body { width: parent.width; visible: !!page.i.last; text: page.i.last ? "Last copied " + hub.when(page.i.last) + " from " + page.i.lastName + "." : "" }
        Body { width: parent.width; visible: page.note !== ""; text: page.note; opacity: 1; color: "#ffb4a8" }
        XButton {
            primary: true
            visible: page.i.connected === true && page.i.tools === true
            enabled: !page.copying && !page.asking && !page.i.busy
            text: page.i.trusted ? "Copy New Photos" : "Ask My iPhone"
            onClicked: {
                page.note = ""
                if (page.i.trusted) { page.copying = true; hub.run("p-copy", "iphone-cable", ["now"]) }
                else { page.asking = true; hub.run("p-trust", "iphone-cable", ["trust"]) }
            }
        }
    }
    Panel {
        Title { width: parent.width; text: page.a.paired ? page.a.name + (page.a.reachable ? " is nearby" : " isn't nearby") : "Android, over Wi-Fi" }
        Body {
            width: parent.width
            text: !page.a.paired ? "Pair an Android phone from the phone menu in the top bar, and it backs up by itself at home while your drive is connected."
                : page.a.busy ? "Backing up now…"
                : page.a.lastBackup ? "Last backed up " + hub.when(page.a.lastBackup) + "." : "Not backed up yet."
        }
        XButton { primary: true; visible: page.a.paired === true; enabled: page.a.reachable === true && !page.a.busy; text: "Back Up Now"
            onClicked: { hub.runDetached("xora-phone-backup-now", "phone-sync", ["now"]); page.a = Object.assign({}, page.a, { busy: true }) } }
        Check { visible: page.a.paired === true; checked: page.a.photos === true; text: "Photos and videos"; onToggled: page.flip("photos") }
        Check { visible: page.a.paired === true; checked: page.a.documents === true; text: "Documents and downloads"; onToggled: page.flip("documents") }
        Check { visible: page.a.paired === true; checked: page.a.music === true; text: "Music"; onToggled: page.flip("music") }
        Check { visible: page.a.paired === true; checked: page.a.onlyCharging === true; text: "Only while the phone is charging"; onToggled: page.flip("charging") }
    }
    Panel {
        Body { width: parent.width; text: page.a.toDrive === false ? "Phone copies go into the Phone Backup folder on this computer, and take up room here."
                                                                  : "Phone copies go straight to your backup drive. Find them in Backups, under Phone Files." }
        Check { checked: page.a.toDrive === false; text: "Keep phone copies on this computer instead"; onToggled: page.flip("computer") }
        XButton { visible: page.a.toDrive === false; text: "Open Phone Backup"; onClicked: hub.openFolder(hub.home() + "/Phone Backup") }
    }
}
