import QtQuick
import org.xora.ui
// Locking backups, one step at a time: what it means, the password, the
// recovery key, and a check that the key was really written down.
Panel {
    id: steps
    property string uuid: ""        // a drive being picked, or "" for the one in use
    property int step: 0
    property string key: ""
    property bool agreed: false
    property bool busy: false
    property string note: ""
    signal done()
    signal cancelled()
    function begin(id) { uuid = id; step = 0; key = ""; agreed = false; busy = false; note = ""; one.text = ""; two.text = ""; typed.text = "" }
    function next() {
        note = ""
        if (step === 0) { if (!agreed) return; step = 1; one.focusHere() }
        else if (step === 1) {
            if (one.text.length < 8) note = "Use at least 8 characters."
            else if (one.text !== two.text) note = "The two passwords don't match."
            else { step = 2; if (key === "") hub.run("l-key", "backup", ["newkey"]) }
        } else if (step === 2) { step = 3; typed.focusHere() }
        else if (!busy) {
            busy = true
            hub.run("l-lock", "backup", uuid === "" ? ["lock"] : ["lock", uuid], one.text + "\n" + key + "\n" + typed.text + "\n")
        }
    }
    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "l-key") steps.key = d.key || ""
            else if (tag === "l-save") { steps.note = d.message || ""; if (d.ok) hub.openFolder(d.folder) }
            else if (tag === "l-lock") {
                steps.busy = false; steps.note = d.message || ""
                if (d.ok) { steps.begin(""); steps.done() }
            }
        }
    }

    Title {
        width: parent.width
        text: ["Before you lock your backups", "Choose a password", "Write down your recovery key", "Check your recovery key"][steps.step]
    }
    // 1. What it means
    Column {
        visible: steps.step === 0; width: parent.width; spacing: 10
        Body { width: parent.width; opacity: 1; font.weight: Font.DemiBold
            text: "If you lose your password, your recovery key and this computer, your backups are gone for good. Nobody can open them, not even XORA." }
        Body { width: parent.width; text: "•  Write your password on paper as soon as you choose it." }
        Body { width: parent.width; text: "•  Keep that paper somewhere safe, like a drawer that locks. Not with the drive, and not only on this computer." }
        Body { width: parent.width; text: "•  XORA also gives you a recovery key. Write that down too. It opens your backups if you forget your password." }
        Check { checked: steps.agreed; text: "I understand that XORA can't get my backups back if I lose all three"; onToggled: steps.agreed = !steps.agreed }
    }
    // 2. Password
    Column {
        visible: steps.step === 1; width: parent.width; spacing: 10
        Body { width: parent.width; text: "It can be different from the password you sign in with. Use at least 8 characters." }
        Field { id: one; label: "Password"; secret: true; onAccepted: two.focusHere() }
        Field { id: two; label: "Password again"; secret: true; onAccepted: steps.next() }
        Body { width: parent.width; opacity: 1; text: "Write it down now, and keep it somewhere safe." }
    }
    // 3. Recovery key
    Column {
        visible: steps.step === 2; width: parent.width; spacing: 10
        Body { width: parent.width; text: "This opens your backups if you forget your password. XORA shows it only once." }
        Rectangle {
            width: parent.width; height: 56; radius: 12; color: Qt.rgba(0, 0, 0, 0.35)
            TextEdit { anchors.centerIn: parent; readOnly: true; selectByMouse: true; text: steps.key; color: "white"; font.family: "monospace"; font.pixelSize: 18 }
        }
        Body { width: parent.width; text: "Copy it onto paper, or save a file and print it. Keep it away from this computer and the drive." }
        XButton { text: "Save a File to Print"; enabled: steps.key !== ""; onClicked: hub.run("l-save", "backup", ["savekey"], steps.key + "\n") }
    }
    // 4. Check
    Column {
        visible: steps.step === 3; width: parent.width; spacing: 10
        Body { width: parent.width; text: "Look at what you wrote down, and type the last 8 letters and numbers." }
        Field { id: typed; label: "Last 8 of your recovery key"; onAccepted: steps.next() }
    }
    Body { width: parent.width; visible: steps.note !== ""; text: steps.note; opacity: 1; color: "#ffb4a8" }
    Row {
        spacing: 10
        XButton { primary: true; enabled: !steps.busy && (steps.step !== 0 || steps.agreed) && (steps.step !== 2 || steps.key !== "")
            text: steps.busy ? "Locking…" : ["Continue", "Continue", "I Wrote It Down", "Lock My Backups"][steps.step]; onClicked: steps.next() }
        XButton { visible: steps.step > 0; enabled: !steps.busy; text: "Back"; onClicked: { steps.note = ""; steps.step-- } }
        XButton { enabled: !steps.busy; text: "Cancel"; onClicked: { steps.begin(""); steps.cancelled() } }
    }
}
