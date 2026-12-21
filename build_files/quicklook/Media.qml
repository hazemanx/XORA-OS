// Video and audio, in their own file so a computer without Qt Multimedia
// still gets the rest of Quick Look (this part just shows the file icon).
import QtQuick
import QtMultimedia

Item {
    id: media
    property url source
    property bool audioOnly: false
    implicitWidth: audioOnly ? 520 : 960
    implicitHeight: audioOnly ? 150 : 540

    MediaPlayer {
        id: player
        source: media.source
        videoOutput: video
        audioOutput: AudioOutput {}
        Component.onCompleted: play()
    }
    VideoOutput { id: video; anchors.fill: parent; visible: !media.audioOnly }

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
        height: 40; radius: 20
        color: Qt.rgba(0, 0, 0, 0.55)
        Text {
            id: playBtn
            anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
            text: player.playbackState === MediaPlayer.PlayingState ? "❚❚" : "▶"
            color: "white"; font.pixelSize: 16
            MouseArea { anchors.fill: parent; anchors.margins: -8
                onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play() }
        }
        Rectangle {
            id: track
            anchors { left: playBtn.right; right: parent.right; leftMargin: 16; rightMargin: 20; verticalCenter: parent.verticalCenter }
            height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.25)
            Rectangle { height: parent.height; radius: 2; color: "#8b5cf6"
                width: player.duration > 0 ? parent.width * player.position / player.duration : 0 }
            MouseArea { anchors.fill: parent; anchors.margins: -10
                onClicked: (m) => { if (player.duration > 0) player.position = player.duration * m.x / width } }
        }
    }
}
