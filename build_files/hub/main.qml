// XORA: Software Update, Backups, Phone, Nearby, Get Apps, Windows Apps, Migration. Plain look; the design phase restyles it.
import QtQuick
import QtQuick.Window
import org.xora.ui

Window {
    id: win
    width: 820; height: 660
    minimumWidth: 680; minimumHeight: 460
    visible: true
    color: "#17161c"
    title: usb ? "Check This Computer" : pages.find((p) => p.id === page).name
    // On the XORA USB only one thing makes sense here.
    readonly property bool usb: hub.page === "check"
    property string page: usb ? "migration" : pages.some((p) => p.id === hub.page) ? hub.page : "update"
    readonly property var pages: [
        { id: "update", name: "Software Update", file: "UpdatePage.qml" },
        { id: "backups", name: "Backups", file: "BackupPage.qml" },
        { id: "drive", name: "Drive Lock", file: "DrivePage.qml" },
        { id: "phone", name: "Phone", file: "PhonePage.qml" },
        { id: "nearby", name: "Nearby", file: "NearbyPage.qml" },
        { id: "apps", name: "Get Apps", file: "AppsPage.qml" },
        { id: "windows", name: "Windows Apps", file: "WindowsPage.qml" },
        { id: "migration", name: "Migration", file: "MigrationPage.qml" },
        { id: "speed", name: "Speed Test", file: "SpeedPage.qml" }]

    Shortcut { sequences: [StandardKey.Close]; onActivated: Qt.quit() }

    Rectangle {
        id: side
        width: win.usb ? 0 : 190; visible: !win.usb; height: parent.height; color: "#1f1e26"
        Column {
            x: 12; y: 18; width: parent.width - 24; spacing: 4
            Repeater {
                model: win.pages
                Rectangle {
                    required property var modelData
                    readonly property bool here: win.page === modelData.id
                    width: parent.width; height: 36; radius: 10
                    color: here ? Theme.accentStrong : ma.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                    Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: "white"; font.family: Theme.family; font.pixelSize: 13; font.weight: parent.here ? Font.DemiBold : Font.Normal }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: win.page = modelData.id }
                }
            }
        }
    }
    Flickable {
        id: flick
        anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        contentWidth: width; contentHeight: body.height + 48
        clip: true; boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: body
            x: 28; y: 24; width: flick.width - 56
            source: "qrc:/" + win.pages.find((p) => p.id === win.page).file
        }
    }
}
