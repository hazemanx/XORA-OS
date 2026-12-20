// XORA Capture: the icon on the right of the top bar.
// Click it: Screenshot, Record Screen, and (on computers with a real
// graphics chip and the Clip add-on) Clip. Spectacle, already part of the
// system, does the capturing. Nothing here runs until a choice is clicked.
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

    Plasmoid.icon: "file:///usr/share/xora/capture.svg"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: "Capture"
    toolTipSubText: "Screenshot, record the screen, or clip"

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

    property bool clipAvailable: false
    property bool clipOn: false
    property string pending: ""

    // Runs a command once and forgets it.
    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (source === "/usr/libexec/xora/clip available") {
                root.clipAvailable = data["exit code"] === 0
            } else if (source === "/usr/libexec/xora/clip status") {
                root.clipOn = data["exit code"] === 0
            }
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }

    // Close the menu first, then capture, so the menu isn't in the picture.
    Timer {
        id: afterClose
        interval: 300
        onTriggered: { shell.run(root.pending); root.pending = "" }
    }
    function capture(cmd) {
        root.expanded = false
        root.pending = cmd
        afterClose.restart()
    }

    // Super+Shift+5 opens this menu, like Cmd+Shift+5 on the Mac. The key
    // itself comes from /usr/share/applications/xora-capture-menu.desktop
    // (Plasma's per-widget shortcuts didn't respond to key presses in
    // testing). That entry opens the menu through this widget's activate
    // action, which only exists once the widget has a shortcut, so it gets
    // one nobody would press by accident.
    Component.onCompleted: {
        if (Plasmoid.globalShortcut.toString() === "")
            Plasmoid.globalShortcut = "Meta+Ctrl+Alt+Shift+F11"
    }

    onExpandedChanged: {
        if (expanded) {
            shell.run("/usr/libexec/xora/clip available")
            shell.run("/usr/libexec/xora/clip status")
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
        Accessible.name: "Capture"
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 14
        Layout.preferredHeight: column.implicitHeight + Kirigami.Units.smallSpacing * 2
        collapseMarginsHint: true

        ColumnLayout {
            id: column
            anchors.fill: parent
            spacing: 0

            Section { text: "Screenshot" }
            Choice { icon.name: "select-rectangular"; text: "Selected Area…"; onClicked: root.capture("spectacle -r") }
            Choice { icon.name: "window";             text: "Window";         onClicked: root.capture("spectacle -a") }
            Choice { icon.name: "view-fullscreen";    text: "Whole Screen";   onClicked: root.capture("spectacle -f") }

            Section { text: "Record Screen" }
            Choice { icon.name: "select-rectangular"; text: "Selected Area…"; onClicked: root.capture("spectacle --record r") }
            Choice { icon.name: "window";             text: "Window…";        onClicked: root.capture("spectacle --record w") }
            Choice { icon.name: "view-fullscreen";    text: "Whole Screen";   onClicked: root.capture("spectacle --record s") }

            Section { text: "Clip"; visible: root.clipAvailable }
            PlasmaComponents3.SwitchDelegate {
                Layout.fillWidth: true
                leftPadding: Kirigami.Units.largeSpacing
                visible: root.clipAvailable
                text: "Keep the Last 30 Seconds"
                checked: root.clipOn
                onToggled: {
                    shell.run("/usr/libexec/xora/clip " + (checked ? "start" : "stop"))
                    root.clipOn = checked
                }
            }
            Choice {
                visible: root.clipAvailable
                enabled: root.clipOn
                icon.name: "media-record"
                text: "Save Clip"
                onClicked: { root.expanded = false; shell.run("/usr/libexec/xora/clip save") }
            }
        }
    }
}
