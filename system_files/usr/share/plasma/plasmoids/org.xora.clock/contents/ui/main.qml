import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.xora.ui

// XORA Clock card: the time is the biggest thing on the card; the date sits
// quietly above it. Ticks once a minute, on the minute, and sleeps when hidden.
PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property date now: new Date()
    readonly property bool twelveHour: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat))

    function msToNextMinute() {
        const d = new Date();
        return 60000 - (d.getSeconds() * 1000 + d.getMilliseconds()) + 30;
    }
    // Repeats while visible; each tick re-aims at the start of the next minute.
    Timer {
        id: tick
        repeat: true
        running: root.visible
        interval: root.msToNextMinute()
        onTriggered: { root.now = new Date(); interval = root.msToNextMinute(); }
    }
    // Waking from sleep or becoming visible again: catch up at once.
    onVisibleChanged: if (visible) { now = new Date(); tick.interval = msToNextMinute(); }

    fullRepresentation: Card {
        Layout.minimumWidth: 260
        Layout.minimumHeight: 150

        Column {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: Qt.formatDate(root.now, "dddd, MMMM d")
                color: Theme.text
                opacity: Theme.secondaryOpacity
                font.family: Theme.family
                font.pixelSize: 15
                font.weight: Font.Medium
            }
            Row {
                spacing: 8
                Text {
                    id: time
                    // Qt only gives 12-hour hours when AP is in the same pattern, so format
                    // with it and drop it here; the small AM/PM label sits beside.
                    text: root.twelveHour ? Qt.formatTime(root.now, "h:mm AP").split(" ")[0]
                                          : Qt.formatTime(root.now, "HH:mm")
                    color: Theme.text
                    font.family: Theme.family
                    font.pixelSize: 68
                    font.weight: Font.Bold
                    font.letterSpacing: -2
                    font.features: ({ "tnum": 1 })
                }
                Text {
                    visible: root.twelveHour
                    anchors.baseline: time.baseline
                    text: Qt.formatTime(root.now, "AP")
                    color: Theme.text
                    opacity: Theme.secondaryOpacity
                    font.family: Theme.family
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
            }
        }
        Accessible.name: Qt.formatDateTime(root.now, "dddd, MMMM d, h:mm AP")
    }
}
