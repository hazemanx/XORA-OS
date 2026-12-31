import QtQuick
import org.xora.ui

Column {
    id: page
    spacing: 14
    property var s: ({})
    property bool looking: false
    property string note: ""
    readonly property bool ready: s.current !== undefined
    readonly property int apps: ready ? s.apps.filter((a) => a.kind === "app").length : 0
    readonly property bool something: ready && (!!s.system || s.apps.length > 0)
    readonly property bool restart: ready && !!s.waiting && !s.running

    function refresh() { hub.run("u-status", "update", ["status"]) }
    function look() { looking = true; note = ""; hub.run("u-check", "update", ["check"]) }
    function act(what) { note = ""; hub.run("u-act", "update", what) }
    Component.onCompleted: look()

    Connections {
        target: hub
        function onAnswered(tag, d) {
            if (tag === "u-check" || tag === "u-status") {
                if (d.current !== undefined) page.s = d
                if (tag === "u-check") page.looking = false
            } else if (tag === "u-act") {
                page.note = d.message || ""
                page.refresh()
            }
        }
    }
    // Follow along only while something is being installed.
    Timer { interval: 2000; repeat: true; running: page.s.running === true; onTriggered: page.refresh() }

    Panel {
        Title {
            width: parent.width
            text: !page.ready ? (page.looking ? "Looking for updates…" : "Software Update isn't available here")
                : page.s.running ? "Updating…"
                : page.restart ? (page.s.goingBack ? "Restart to go back" : "Restart to finish updating")
                : page.s.system ? "XORA " + page.s.system.version + " is ready"
                : page.something ? "App updates are ready"
                : page.looking ? "Looking for updates…" : page.s.error ? "Couldn't look for updates" : "XORA is up to date"
        }
        Body {
            width: parent.width
            visible: text !== ""
            text: !page.ready ? ""
                : page.s.running ? page.s.message + ". You can keep using your computer, or close this window."
                : page.restart ? (page.s.goingBack ? "Version " + page.s.waiting.version + " starts the next time you restart. Your files stay as they are."
                                                   : "Version " + page.s.waiting.version + " is installed and starts the next time you restart.")
                : page.s.error ? page.s.error
                : "You have version " + page.s.current.version + (page.s.checked ? ". Last looked " + hub.when(page.s.checked) + "." : ".")
        }
        // Moving bar: the download can't say how far along it is.
        Rectangle {
            visible: page.s.running === true
            width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.10); clip: true
            Rectangle {
                width: parent.width * 0.3; height: 6; radius: 3; color: Theme.accent
                SequentialAnimation on x {
                    running: page.s.running === true; loops: Animation.Infinite
                    NumberAnimation { from: -200; to: 560; duration: 1600; easing.type: Easing.InOutQuad }
                }
            }
        }
        Column {
            visible: page.ready && !page.s.running && !page.restart && page.something
            width: parent.width; spacing: 6
            Repeater {
                model: page.s.system ? page.s.system.notes.slice(0, 6) : []     // the newest ones; a longer list pushes the button away
                Body { required property string modelData; width: parent.width; text: "•  " + modelData }
            }
            Body {
                width: parent.width
                visible: page.ready && page.s.apps.length > 0
                text: page.apps > 0 ? "•  Apps: " + page.s.apps.filter((a) => a.kind === "app").map((a) => a.name).join(", ")
                                    : "•  Shared app parts"
            }
            Body { width: parent.width; visible: !!page.s.system && page.s.system.size !== ""; text: page.s.system ? "Up to " + page.s.system.size + " to download" : "" }
        }
        Body { width: parent.width; visible: !page.s.running && page.s.phase === "failed" && !page.restart; text: page.s.message || ""; opacity: 1; color: "#ffb4a8" }
        Body { width: parent.width; visible: page.note !== ""; text: page.note; opacity: 1; color: "#ffb4a8" }
        Row {
            spacing: 10
            visible: page.ready && !page.s.running
            XButton { primary: true; visible: page.restart; text: "Restart Now"; onClicked: page.act(["restart"]) }
            XButton { primary: true; visible: page.something && !page.restart; text: "Update Now"; onClicked: page.act(["install"]) }
            XButton { visible: !page.restart; enabled: !page.looking; text: page.looking ? "Looking…" : "Look Again"; onClicked: page.look() }
        }
    }
    Panel {
        visible: page.ready
        Check {
            checked: page.s.auto === true
            text: "Install updates automatically"
            onToggled: page.act(["auto", page.s.auto ? "off" : "on"])
        }
        Body { width: parent.width; text: "Off unless you turn it on, which asks for your password. When it's off, XORA only tells you an update is ready." }
    }
    Panel {
        visible: page.ready && !!page.s.previous && !page.restart && !page.s.running
        Title { width: parent.width; font.pixelSize: 15; text: "Something wrong after an update?" }
        Body { width: parent.width; text: page.s.previous ? "Version " + page.s.previous.version + " is still on this computer. Going back keeps your files and apps." : "" }
        XButton { text: "Go Back to the Previous Version"; onClicked: page.act(["rollback"]) }
    }
    Panel {
        visible: page.ready && !page.restart && !page.s.running
        Title { width: parent.width; font.pixelSize: 15; text: page.s.kept ? "Kept: version " + page.s.kept.version : "Keep a version you trust" }
        Body {
            width: parent.width
            text: !page.s.kept ? "Updates normally leave only the last version to go back to. A kept version stays until you say otherwise."
                : page.s.kept.booted ? "This is the version you're using. It stays on this computer no matter how many updates come after it."
                : "Still on this computer, ready to go back to. Going back keeps your files and apps."
        }
        Row {
            spacing: 10
            XButton { visible: !!page.s.kept && !page.s.kept.booted; text: page.s.kept ? "Go Back to " + page.s.kept.version : ""; onClicked: page.act(["use-kept"]) }
            XButton { visible: !page.s.kept || !page.s.kept.booted; text: "Keep This Version"; onClicked: page.act(["keep"]) }
            XButton { visible: !!page.s.kept; text: "Stop Keeping It"; onClicked: page.act(["let-go"]) }
        }
    }
}
