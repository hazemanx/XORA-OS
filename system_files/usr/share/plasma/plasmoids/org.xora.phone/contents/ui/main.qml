// XORA Phone: the phone icon on the right of the top bar.
// Pair once over Bluetooth, like a car; after that the phone's backups,
// texts and screen are a click away. The work is done by
// /usr/libexec/xora/phone and /usr/libexec/xora/phone-sync; this menu only
// asks them, and only while it's open.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    Plasmoid.icon: "file:///usr/share/xora/phone.svg"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: "Phone"
    toolTipSubText: root.summary()

    readonly property string helper: "/usr/libexec/xora/phone"
    property var st: ({ bluetooth: false, iphone: { paired: false }, android: { paired: false } })
    property string messages: ""
    property bool loadingMessages: false

    function summary() {
        if (st.iphone && st.iphone.paired) return st.iphone.name + (st.iphone.connected ? " · Connected" : " · Not nearby")
        if (st.android && st.android.paired) return st.android.name + (st.android.reachable ? " · Connected" : " · Not nearby")
        return "No phone paired"
    }
    function ago(secs) {
        if (!secs) return "Never backed up"
        const m = Math.round((Date.now() / 1000 - secs) / 60)
        if (m < 2) return "Backed up just now"
        if (m < 60) return "Backed up " + m + " minutes ago"
        const h = Math.round(m / 60)
        if (h < 24) return "Backed up " + h + (h === 1 ? " hour ago" : " hours ago")
        return "Backed up " + Qt.formatDate(new Date(secs * 1000), "MMM d")
    }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            const out = data["stdout"] || ""
            if (source === root.helper + " status") {
                try { root.st = JSON.parse(out) } catch (e) {}
            } else if (source.indexOf(root.helper + " messages") === 0) {
                root.messages = out.trim()
                root.loadingMessages = false
            }
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }
    function refresh() { shell.run(helper + " status") }
    function act(cmd, close) {
        if (close) root.expanded = false
        shell.run(cmd)
        refreshSoon.restart()
    }
    Timer { id: refreshSoon; interval: 1500; onTriggered: root.refresh() }
    // While the menu is open, keep it current (connection, battery).
    Timer { interval: 10000; repeat: true; running: root.expanded; onTriggered: root.refresh() }

    onExpandedChanged: {
        if (!expanded) return
        refresh()
        if (st.iphone && st.iphone.paired && st.canText && messages === "") {
            loadingMessages = true
            shell.run(helper + " messages 5")
        }
    }
    // The activate action (used by /usr/libexec/xora/open-widget) only exists
    // once the widget has a shortcut, so it gets one nobody would press.
    Component.onCompleted: {
        if (Plasmoid.globalShortcut.toString() === "")
            Plasmoid.globalShortcut = "Meta+Ctrl+Alt+Shift+F10"
        refresh()
    }

    component Section: PlasmaComponents3.Label {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing
        leftPadding: Kirigami.Units.largeSpacing
        font.pixelSize: 11
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.6
        opacity: 0.55
    }
    component Choice: PlasmaComponents3.ItemDelegate {
        Layout.fillWidth: true
        leftPadding: Kirigami.Units.largeSpacing
    }
    // One phone: picture, name, status line.
    component PhoneHeader: RowLayout {
        property string name
        property string line
        property bool online
        Layout.fillWidth: true
        Layout.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing
        Rectangle {
            width: 40; height: 40; radius: 12
            color: parent.online ? "#6d28d9" : Qt.rgba(1, 1, 1, 0.08)
            Kirigami.Icon { anchors.centerIn: parent; width: 24; height: 24; source: "smartphone"; color: "white"; isMask: true }
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            PlasmaComponents3.Label { text: parent.parent.name; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
            PlasmaComponents3.Label { text: parent.parent.line; opacity: 0.6; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
        }
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small
            height: width
            source: Plasmoid.icon
            active: parent.containsMouse
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Phone"
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 18
        Layout.preferredHeight: column.implicitHeight + Kirigami.Units.smallSpacing * 2
        collapseMarginsHint: true

        ColumnLayout {
            id: column
            anchors.fill: parent
            spacing: 0

            // ---- Nothing paired yet ------------------------------------
            ColumnLayout {
                visible: !root.st.iphone.paired && !root.st.android.paired
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing * 2
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    width: 48; height: 48; source: "smartphone"
                }
                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No phone paired"; font.weight: Font.DemiBold
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    opacity: 0.6; font.pixelSize: 11
                    text: root.st.bluetooth
                        ? "Pair once, like a car. Your phone then connects by itself whenever it's near."
                        : "This computer has no Bluetooth. Android phones can still pair over Wi-Fi."
                }
            }

            // ---- iPhone -----------------------------------------------
            PhoneHeader {
                visible: root.st.iphone.paired
                name: root.st.iphone.name || "iPhone"
                online: !!root.st.iphone.connected
                line: root.st.iphone.connected ? "Connected over Bluetooth" : "Not nearby"
            }
            Choice {
                visible: root.st.iphone.paired && root.st.canMirrorIphone
                icon.name: "video-display"
                text: root.st.mirroringIphone ? "Stop Mirroring" : "Mirror Screen"
                onClicked: root.act(root.helper + " mirror-iphone", true)
            }
            Section { visible: root.st.iphone.paired && root.st.canText; text: "Messages" }
            PlasmaComponents3.Label {
                visible: root.st.iphone.paired && root.st.canText
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                wrapMode: Text.WordWrap
                maximumLineCount: 10
                elide: Text.ElideRight
                font.pixelSize: 12
                opacity: root.messages === "" ? 0.6 : 1
                text: root.loadingMessages ? "Loading…"
                    : (root.messages !== "" ? root.messages : "No new messages")
            }
            RowLayout {
                visible: root.st.iphone.paired && root.st.canText
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                PlasmaComponents3.TextField { id: toField; placeholderText: "To"; Layout.preferredWidth: Kirigami.Units.gridUnit * 5 }
                PlasmaComponents3.TextField { id: bodyField; placeholderText: "Text Message"; Layout.fillWidth: true
                    onAccepted: sendBtn.clicked() }
                PlasmaComponents3.Button {
                    id: sendBtn
                    icon.name: "document-send"
                    enabled: toField.text !== "" && bodyField.text !== ""
                    onClicked: {
                        root.act(root.helper + " send " + root.q(toField.text) + " " + root.q(bodyField.text), false)
                        bodyField.text = ""
                    }
                }
            }

            // ---- Android ----------------------------------------------
            PhoneHeader {
                visible: root.st.android.paired
                name: root.st.android.name || "Android phone"
                online: !!root.st.android.reachable
                line: (root.st.android.reachable
                        ? ("Connected" + (root.st.android.charge !== null && root.st.android.charge !== undefined
                            ? " · " + root.st.android.charge + "%" + (root.st.android.charging ? " charging" : "") : ""))
                        : "Not nearby") + " · " + root.ago(root.st.android.lastBackup)
            }
            Choice {
                visible: root.st.android.paired
                enabled: !!root.st.android.reachable && !root.st.android.busy
                icon.name: "backup"
                text: root.st.android.busy ? "Backing Up…" : "Back Up Now"
                onClicked: root.act("/usr/libexec/xora/phone-sync now", false)
            }
            Choice {
                visible: root.st.android.paired && root.st.canMirrorAndroid
                icon.name: "video-display"
                text: "Mirror Screen"
                onClicked: root.act(root.helper + " mirror-android", true)
            }
            Choice {
                visible: root.st.android.paired
                icon.name: "folder-cloud"
                text: "Open Phone Backup"
                onClicked: root.act("/usr/libexec/xora/xora-hub phone", true)
            }

            Kirigami.Separator { Layout.fillWidth: true; Layout.topMargin: Kirigami.Units.smallSpacing }

            // ---- Pairing and settings ---------------------------------
            Choice {
                icon.name: "preferences-system-bluetooth"
                text: (root.st.iphone.paired || root.st.android.paired) ? "Pair Another Phone…" : "Pair a Phone…"
                enabled: root.st.bluetooth
                onClicked: root.act(root.helper + " pair", true)
            }
            Choice {
                icon.name: "configure"
                text: "Phone Settings…"
                onClicked: root.act("systemsettings kcm_kdeconnect", true)
            }
        }
    }
}
