import QtQuick

// A round button holding one of XORA's line icons.
// Dims on hover, shrinks slightly on press; the filled style is the card's one accent.
Item {
    id: button
    property string icon: ""
    property bool filled: false
    property string label: ""
    signal clicked()

    implicitWidth: filled ? 44 : 36
    implicitHeight: implicitWidth
    Accessible.role: Accessible.Button
    Accessible.name: label

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: button.filled ? Theme.accentStrong
             : (mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    Image {
        anchors.centerIn: parent
        width: button.filled ? 20 : 20
        height: width
        sourceSize: Qt.size(40, 40)
        source: Qt.resolvedUrl("icons/" + button.icon + ".svg")
        opacity: mouse.containsMouse || button.filled ? 1 : 0.82
    }
    scale: mouse.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
