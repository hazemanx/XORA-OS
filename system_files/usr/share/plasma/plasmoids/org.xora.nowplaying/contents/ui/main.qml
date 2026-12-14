import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.xora.ui

// XORA Now Playing card. Follows whatever app is playing (XORA Music, the
// browser, any player) through the standard media connection. It updates when
// the player says something changed; the progress bar moves on its own clock,
// once a second, only while playing and visible.
PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Mpris.Mpris2Model { id: players }
    readonly property var player: players.currentPlayer
    readonly property bool hasPlayer: !!player && track !== ""
    readonly property string track: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property string art: player?.artUrl ?? ""
    readonly property string source: player?.identity ?? ""
    readonly property bool playing: (player?.playbackStatus ?? 0) === Mpris.PlaybackStatus.Playing
    readonly property real length: player?.length ?? 0        // microseconds
    property real shownPosition: player?.position ?? 0

    Connections {
        target: root.player
        function onPositionChanged() { root.shownPosition = root.player.position }
        function onTrackChanged() { root.shownPosition = root.player.position }
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.playing && root.visible && root.length > 0
        onTriggered: root.shownPosition = Math.min(root.length, root.shownPosition + 1000000 * (root.player?.rate ?? 1))
    }

    fullRepresentation: Card {
        id: card
        Layout.minimumWidth: 320
        Layout.minimumHeight: 150

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.gap

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gap

                // Album art, or a quiet placeholder. Corners follow the card's.
                Rectangle {
                    Layout.preferredWidth: 60
                    Layout.preferredHeight: 60
                    radius: Theme.innerRadius
                    color: Qt.rgba(139 / 255, 92 / 255, 246 / 255, 0.28)
                    clip: true
                    Image {
                        anchors.centerIn: parent
                        width: 26; height: 26
                        sourceSize: Qt.size(52, 52)
                        source: Qt.resolvedUrl("file:///usr/lib64/qt6/qml/org/xora/ui/icons/note.svg")
                        opacity: 0.8
                        visible: artImage.status !== Image.Ready
                    }
                    Image {
                        id: artImage
                        anchors.fill: parent
                        source: root.art
                        sourceSize: Qt.size(120, 120)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.player?.canRaise ?? false
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.player.Raise()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: root.hasPlayer ? root.source.toUpperCase() : "NOW PLAYING"
                        color: Theme.text
                        opacity: Theme.labelOpacity
                        font.family: Theme.family
                        font.pixelSize: Theme.labelSize
                        font.weight: Font.Bold
                        font.letterSpacing: 1.2
                        elide: Text.ElideRight
                    }
                    Text {
                        id: trackText
                        Layout.fillWidth: true
                        text: root.hasPlayer ? root.track : "Not Playing"
                        color: Theme.text
                        font.family: Theme.family
                        font.pixelSize: Theme.bodySize
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        // A new song crossfades in.
                        Behavior on text { SequentialAnimation {
                            NumberAnimation { target: trackText; property: "opacity"; to: 0; duration: Theme.normal / 2 }
                            PropertyAction { target: trackText; property: "text" }
                            NumberAnimation { target: trackText; property: "opacity"; to: 1; duration: Theme.normal / 2 }
                        } }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.hasPlayer ? root.artist : "Music you play shows up here"
                        color: Theme.text
                        opacity: Theme.secondaryOpacity
                        font.family: Theme.family
                        font.pixelSize: Theme.secondarySize
                        elide: Text.ElideRight
                    }
                }
            }

            // Progress, then controls. Same size whether or not anything plays.
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 3
                visible: root.length > 0
                Rectangle { anchors.fill: parent; radius: 1.5; color: Qt.rgba(1, 1, 1, 0.14) }
                Rectangle {
                    height: parent.height; radius: 1.5; color: Theme.text
                    width: parent.width * Math.max(0, Math.min(1, root.shownPosition / root.length))
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 18
                opacity: root.hasPlayer ? 1 : 0
                enabled: root.hasPlayer
                IconButton {
                    icon: "previous"; label: "Previous"
                    enabled: root.player?.canGoPrevious ?? false
                    onClicked: root.player.Previous()
                }
                IconButton {
                    icon: root.playing ? "pause" : "play"; filled: true
                    label: root.playing ? "Pause" : "Play"
                    onClicked: root.player.PlayPause()
                }
                IconButton {
                    icon: "next"; label: "Next"
                    enabled: root.player?.canGoNext ?? false
                    onClicked: root.player.Next()
                }
            }
        }
    }
}
