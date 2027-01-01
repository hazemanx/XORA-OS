import QtQuick
import org.xora.ui
// The lock on this computer's own drive, and its recovery key.
Column {
    id: page
    spacing: 14
    property var s: ({})
    property int step: 0            // 0 nothing open, 1 the key, 2 the check
    property string key: ""
    property bool busy: false
    property string note: ""
    property string good: ""
    readonly property bool has: s.recovery === true
    function begin() { note = ""; good = ""; key = ""; typed.text = ""; step = 1; hub.run("d-key", "drive", ["newkey"]) }
    function finish() {
        if (busy || typed.text === "") return
        busy = true; note = ""
        hub.run("d-recovery", "drive", ["recovery"], key + "\n" + typed.text + "\n")
    }
    Component.onCompleted: hub.run("d-status", "drive", ["status"])
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "d-status") page.s = d
            else if (tag === "d-key") page.key = d.key || ""
            else if (tag === "d-recovery") {
                page.busy = false
                if (d.ok) { page.step = 0; page.key = ""; typed.text = ""; page.good = d.message; hub.run("d-status", "drive", ["status"]) }
                else page.note = d.message || "That didn't work. Try again."
            }
        }
    }
    Panel {
        visible: page.s.ok === true && page.step === 0
        Title { width: parent.width; text: page.s.locked ? "This computer is locked" : "This computer's drive isn't locked" }
        Body { width: parent.width
            text: page.s.locked ? "If it's lost or stolen, nobody can read your files without your password. You type the password when the computer starts, and it's the same one you sign in with. If you change it in Settings, sign out and back in so the start-up password changes too."
                                : "XORA locks the drive when it's installed. This one was set up before that, or the disk was divided up by hand. To lock it, back up your files and install XORA again." }
    }
    Panel {
        visible: page.s.locked === true && page.step === 0
        Title { width: parent.width; font.pixelSize: 15; text: page.has ? "You have a recovery key" : "Write down a recovery key" }
        Body { width: parent.width; text: "It opens this computer if you forget your password." }
        Body { width: parent.width; opacity: 1; font.weight: Font.DemiBold
            text: page.has ? "Lose both, and your files are gone for good. If you can't find your key, make a new one now. The old one stops working."
                           : "Without one, a forgotten password means your files are gone for good. Nobody can open them, not even XORA." }
        XButton { primary: !page.has; text: page.has ? "Make a New Key…" : "Get My Recovery Key"; onClicked: page.begin() }
    }
    Panel {
        visible: page.step === 1
        Title { width: parent.width; text: "Write down your recovery key" }
        Body { width: parent.width; text: "XORA shows it only once. It has no letter I, L, O or U, so a round one is always a zero and a straight one is always a one." }
        Rectangle {
            width: parent.width; height: 56; radius: 12; color: Qt.rgba(0, 0, 0, 0.35)
            TextEdit { anchors.centerIn: parent; readOnly: true; selectByMouse: true; text: page.key; color: "white"; font.family: "monospace"; font.pixelSize: 20; Accessible.name: "Recovery key" }
        }
        Body { width: parent.width; text: "Use paper. At start-up you type it exactly like this, with the capitals and the dashes. Keep it somewhere safe, and don't save it on this computer: if it won't open, you can't get to it." }
        Row {
            spacing: 10
            XButton { primary: true; enabled: page.key !== ""; text: "I Wrote It Down"; onClicked: { page.step = 2; typed.focusHere() } }
            XButton { text: "Cancel"; onClicked: { page.step = 0; page.key = "" } }
        }
    }
    Panel {
        visible: page.step === 2
        Title { width: parent.width; text: "Check your recovery key" }
        Body { width: parent.width; text: "Look at what you wrote down, and type the last 8 letters and numbers. XORA then asks for your password." }
        Field { id: typed; label: "Last 8 of your recovery key"; onAccepted: page.finish() }
        Row {
            spacing: 10
            XButton { primary: true; enabled: !page.busy && typed.text !== ""; text: page.busy ? "One moment…" : "Finish"; onClicked: page.finish() }
            XButton { enabled: !page.busy; text: "Show the Key Again"; onClicked: { page.note = ""; page.step = 1 } }
            XButton { enabled: !page.busy; text: "Cancel"; onClicked: { page.step = 0; page.key = ""; page.note = ""; typed.text = "" } }
        }
    }
    Panel {
        visible: page.note !== "" || page.good !== ""
        Body { width: parent.width; opacity: 1; color: page.note !== "" ? "#ffb4a8" : Theme.text; text: page.note !== "" ? page.note : page.good }
    }
}
