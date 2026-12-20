// XORA Control Center: the everyday switches in one panel, like the Mac's
// Control Center and Windows' Quick Settings (Super+A).
//   Wi-Fi · Bluetooth · Nearby Share · Do Not Disturb · Night Light ·
//   Shortcuts · Capture
//   Display brightness (when the screen has adjustable brightness) · Sound
// It talks to the same system parts as Plasma's own Wi-Fi, Bluetooth,
// brightness, sound and notification widgets. Nothing runs while closed.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.bluezqt as BluezQt
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.private.volume
import org.kde.plasma.private.brightnesscontrolplugin
import org.kde.plasma.plasma5support as P5Support
import org.xora.ui

PlasmoidItem {
    id: root

    Plasmoid.icon: "file:///usr/share/xora/controlcenter.svg"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: "Control Center"
    toolTipSubText: "Wi-Fi, Bluetooth, Do Not Disturb, brightness and sound"

    // Super+A opens it, like Quick Settings on Windows. The key comes from
    // /usr/share/applications/xora-control-center.desktop; see Capture's
    // main.qml for why the widget itself carries an unlikely shortcut.
    Component.onCompleted: {
        if (Plasmoid.globalShortcut.toString() === "")
            Plasmoid.globalShortcut = "Meta+Ctrl+Alt+Shift+F12"
    }

    // System connections (the same ones Plasma's own widgets use).
    PlasmaNM.EnabledConnections { id: wifiState }
    PlasmaNM.NetworkStatus { id: netStatus }
    PlasmaNM.Handler { id: nm }
    PlasmaNM.AvailableDevices { id: devices }
    NotificationManager.Settings { id: notifySettings }
    ScreenBrightnessControl { id: brightness; isSilent: root.expanded }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (source === root.nightQuery)
                root.nightOn = (data["stdout"] || "").trim() === "true"
            disconnectSource(source)
        }
        function run(cmd) { connectSource(cmd) }
    }

    // Night Light: warmer colors after dark. On here means on until turned off
    // (like the Mac's "until tomorrow"); the schedule lives in Settings.
    readonly property string nightQuery: "kreadconfig6 --file kwinrc --group NightColor --key Active"
    property bool nightOn: false
    function setNight(on) {
        root.nightOn = on
        shell.run("kwriteconfig6 --file kwinrc --group NightColor --key Mode Constant; "
                  + "kwriteconfig6 --file kwinrc --group NightColor --key Active " + (on ? "true" : "false") + "; "
                  + "dbus-send --session --dest=org.kde.KWin --type=method_call /KWin org.kde.KWin.reconfigure")
    }
    onExpandedChanged: if (expanded) shell.run(nightQuery)

    readonly property bool wifiOn: wifiState.wirelessEnabled
    readonly property bool btAvailable: BluezQt.Manager.bluetoothBlocked || BluezQt.Manager.adapters.length > 0
    readonly property bool btOn: BluezQt.Manager.bluetoothOperational
    readonly property bool dndOn: {
        const until = notifySettings.notificationsInhibitedUntil
        return !!until && until > new Date()
    }
    readonly property var sink: PreferredDevice.sink

    function setBluetooth(on) {
        BluezQt.Manager.bluetoothBlocked = !on
        BluezQt.Manager.adapters.forEach(a => { a.powered = on })
    }
    function setDnd(on) {
        if (on) {
            const until = new Date()
            until.setFullYear(until.getFullYear() + 1)
            notifySettings.notificationsInhibitedUntil = until
        } else {
            notifySettings.notificationsInhibitedUntil = undefined
            notifySettings.revokeApplicationInhibitions()
        }
        notifySettings.save()
    }
    // Wi-Fi's own status only (a wired connection isn't Wi-Fi). Plasma lists
    // active connections one per line as "Name: state".
    function wifiDetail() {
        if (!devices.wirelessDeviceAvailable) return "Not available"
        if (!wifiOn) return "Off"
        const lines = (netStatus.activeConnections || "").split("\n")
        for (const line of lines) {
            if (line.length > 0 && !/^Wired|Ethernet/i.test(line))
                return line.split(":")[0]
        }
        return "Not Connected"
    }

    // One round tile: a filled circle with an icon, a name, and a status line.
    component Tile: MouseArea {
        id: tile
        property string iconName
        property string title
        property string detail
        property bool on: false
        property bool available: true
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 2.6
        enabled: available
        opacity: available ? 1 : 0.45
        hoverEnabled: true
        Accessible.role: Accessible.Button
        Accessible.name: title + ", " + detail
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 2
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.8
                Layout.preferredHeight: width
                radius: width / 2
                color: tile.on ? Theme.accent : Qt.rgba(1, 1, 1, tile.containsMouse ? 0.16 : 0.10)
                scale: tile.pressed ? 0.92 : 1
                Behavior on color { ColorAnimation { duration: Theme.normal } }
                Behavior on scale { NumberAnimation { duration: Theme.fast } }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: tile.iconName
                    color: "white"
                    isMask: true
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: tile.title
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: tile.detail
                    font.pixelSize: Theme.labelSize
                    opacity: 0.6
                    elide: Text.ElideRight
                }
            }
        }
    }

    // A labeled slider row: icon, slider.
    component SliderRow: ColumnLayout {
        id: sliderRow
        property alias title: label.text
        property alias iconName: icon.source
        property alias from: slider.from
        property alias to: slider.to
        property alias value: slider.value
        property alias stepSize: slider.stepSize
        signal moved(real value)
        signal iconClicked()
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        PlasmaComponents3.Label {
            id: label
            font.pixelSize: Theme.labelSize
            font.weight: Font.DemiBold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 0.6
            opacity: 0.55
        }
        RowLayout {
            Layout.fillWidth: true
            Kirigami.Icon {
                id: icon
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: width
                MouseArea { anchors.fill: parent; onClicked: sliderRow.iconClicked() }
            }
            PlasmaComponents3.Slider {
                id: slider
                Layout.fillWidth: true
                onMoved: sliderRow.moved(value)
            }
        }
    }

    // A rounded group, like the Mac's Control Center modules.
    component Group: Rectangle {
        default property alias content: inner.data
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Theme.cardRadius - 8
        color: Qt.rgba(1, 1, 1, 0.06)
        border.color: Qt.rgba(1, 1, 1, 0.07)
        ColumnLayout {
            id: inner
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing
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
        Accessible.name: "Control Center"
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: page.implicitHeight + Kirigami.Units.largeSpacing * 2
        collapseMarginsHint: true

        ColumnLayout {
            id: page
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                Group {
                    Layout.preferredWidth: 1
                    Tile {
                        iconName: root.wifiOn ? "network-wireless-symbolic" : "network-wireless-disconnected-symbolic"
                        title: "Wi-Fi"
                        detail: root.wifiDetail()
                        on: root.wifiOn && devices.wirelessDeviceAvailable
                        available: devices.wirelessDeviceAvailable
                        onClicked: nm.enableWireless(!root.wifiOn)
                    }
                    Tile {
                        iconName: "network-bluetooth-symbolic"
                        title: "Bluetooth"
                        detail: !root.btAvailable ? "Not available" : (root.btOn ? "On" : "Off")
                        on: root.btOn
                        available: root.btAvailable
                        onClicked: root.setBluetooth(!root.btOn)
                    }
                    Tile {
                        iconName: "file:///usr/share/xora/nearby.svg"
                        title: "Nearby Share"
                        detail: "Send and receive"
                        onClicked: { root.expanded = false; shell.run("flatpak run org.localsend.localsend_app") }
                    }
                    Tile {
                        iconName: "smartphone"
                        title: "Back Up Phone"
                        detail: "Photos and files"
                        onClicked: { root.expanded = false; shell.run("/usr/libexec/xora/phone-sync now") }
                    }
                }

                ColumnLayout {
                    Layout.preferredWidth: 1
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: Kirigami.Units.largeSpacing
                    Group {
                        Tile {
                            iconName: "notifications-disabled-symbolic"
                            title: "Do Not Disturb"
                            detail: root.dndOn ? "On" : "Off"
                            on: root.dndOn
                            onClicked: root.setDnd(!root.dndOn)
                        }
                    }
                    Group {
                        Tile {
                            iconName: "redshift-status-on"
                            title: "Night Light"
                            detail: root.nightOn ? "On" : "Off"
                            on: root.nightOn
                            onClicked: root.setNight(!root.nightOn)
                        }
                    }
                    Group {
                        Tile {
                            iconName: "input-keyboard-symbolic"
                            title: "Shortcuts"
                            detail: "See, change or create"
                            onClicked: { root.expanded = false; shell.run("systemsettings kcm_keys") }
                        }
                    }
                    Group {
                        Tile {
                            iconName: "camera-photo-symbolic"
                            title: "Capture"
                            detail: "Screenshot or record"
                            onClicked: { root.expanded = false; shell.run("/usr/libexec/xora/open-widget org.xora.capture") }
                        }
                    }
                }
            }

            Group {
                visible: brightnessRepeater.count > 0
                Repeater {
                    id: brightnessRepeater
                    model: brightness.displays
                    delegate: SliderRow {
                        required property string displayName
                        required property int brightness
                        required property int maxBrightness
                        title: "Display"
                        iconName: "video-display-brightness-symbolic"
                        from: 0
                        to: maxBrightness
                        stepSize: Math.max(1, maxBrightness / 100)
                        value: brightness
                        onMoved: v => root.brightnessSet(displayName, v)
                    }
                }
            }

            Group {
                visible: !!root.sink
                SliderRow {
                    title: "Sound"
                    iconName: root.sink && root.sink.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                    from: 0
                    to: PulseAudio.NormalVolume
                    stepSize: PulseAudio.NormalVolume / 100
                    value: root.sink ? root.sink.volume : 0
                    onMoved: v => { if (root.sink) { root.sink.volume = Math.round(v); root.sink.muted = false } }
                    onIconClicked: if (root.sink) root.sink.muted = !root.sink.muted
                }
            }
        }
    }

    function brightnessSet(name, value) { brightness.setBrightness(name, Math.round(value)) }
}
