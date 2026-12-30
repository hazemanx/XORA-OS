import QtQuick
import QtQuick.Dialogs
import org.xora.ui

// Windows Apps: an add-on. Nothing of it is on the computer until it's added.
Column {
    id: page
    spacing: 14
    property var s: ({})
    property bool started: false
    property string sure: ""
    property string note: ""
    function refresh() { hub.run("w-status", "windows-apps", ["status"]) }
    Component.onCompleted: refresh()
    Timer { interval: page.s.busy || page.started ? 1000 : 5000; repeat: true; running: true; onTriggered: page.refresh() }
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "w-status") { if (d.ok) { if (JSON.stringify(d) !== JSON.stringify(page.s)) page.s = d; if (d.busy || d.installed || d.error) page.started = false } }
            else if (tag === "w-remove") { page.sure = ""; page.note = d.message || ""; page.refresh() }
        }
    }
    FileDialog { id: chooser; title: "Choose a Windows app or installer"; nameFilters: ["Windows apps (*.exe *.msi *.EXE *.MSI)"]
        onAccepted: hub.runDetached("xora-windows-open-" + Date.now(), "windows-apps", ["open", hub.localPath(selectedFile)]) }

    Panel {
        visible: page.s.installed !== true
        Title { width: parent.width; text: page.s.busy || page.started ? (page.s.step || "Starting") + "…" : "Open Windows apps on XORA" }
        Body { width: parent.width
            text: page.s.supported === false ? "Windows apps aren't supported on this kind of computer."
                : page.s.busy || page.started ? "This happens once. You can close this window; it carries on."
                : "Adds what's needed to open .exe and .msi files. About " + (page.s.cost || "1 GB to download and 3 GB") + " on this computer. It runs only while a Windows app is open, and you can remove it any time." }
        Bar { visible: page.s.busy === true; part: page.s.part || 0 }
        Body { width: parent.width; visible: !!page.s.error && !page.s.busy && !page.started; opacity: 1; color: "#ffb4a8"; text: page.s.error || "" }
        XButton { primary: true; visible: page.s.supported !== false && !page.s.busy && !page.started; text: "Add Windows Apps"
            onClicked: { page.started = true; hub.runDetached("xora-windows-install", "windows-apps", ["install"]) } }
    }
    Panel {
        visible: page.s.installed === true
        Title { width: parent.width; text: "Double-click any .exe or .msi" }
        Body { width: parent.width; text: "Installers put their app with your other apps. Your Documents, Downloads and Pictures are shared with them. Not every Windows app works, and XORA says so when one closes right away." }
        XButton { primary: true; text: "Open a Windows App"; onClicked: chooser.open() }
        Body { width: parent.width; visible: page.note !== ""; opacity: 1; text: page.note }
    }
    Repeater {
        model: page.s.installed ? page.s.apps : []
        Panel {
            required property var modelData
            Title { width: parent.width; font.pixelSize: 14; text: modelData.name }
            Body { width: parent.width; text: page.sure === modelData.id ? "Remove " + modelData.name + " and its settings? Your own documents stay." : hub.size(modelData.size || 0) }
            Row { spacing: 10
                XButton { primary: true; visible: page.sure !== modelData.id; text: "Open"; onClicked: hub.runDetached("xora-windows-run-" + Date.now(), "windows-apps", ["run", modelData.id, "0"]) }
                XButton { text: "Remove"; onClicked: { if (page.sure === modelData.id) hub.run("w-remove", "windows-apps", ["remove", modelData.id]); else page.sure = modelData.id } }
                XButton { visible: page.sure === modelData.id; text: "Keep"; onClicked: page.sure = "" }
            }
        }
    }
    Panel {
        visible: page.s.installed === true
        Body { width: parent.width; text: page.sure === "all" ? "This removes every Windows app and their settings. Your own documents stay." : "Windows Apps itself takes up " + hub.size(page.s.engineSize || 0) + "." }
        Row { spacing: 10
            XButton { text: page.sure === "all" ? "Remove Everything" : "Remove Windows Apps"; onClicked: { if (page.sure === "all") hub.run("w-remove", "windows-apps", ["removeall"]); else page.sure = "all" } }
            XButton { visible: page.sure === "all"; text: "Keep"; onClicked: page.sure = "" }
        }
    }
}
