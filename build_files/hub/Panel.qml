import QtQuick
// A plain group of content that is as tall as what's in it.
Rectangle {
    id: panel
    default property alias content: col.data
    property alias spacing: col.spacing
    width: parent ? parent.width : 0
    height: col.implicitHeight + 36
    radius: 16
    color: Qt.rgba(1, 1, 1, 0.05)
    border { width: 1; color: Qt.rgba(1, 1, 1, 0.07) }
    Column { id: col; x: 18; y: 18; width: panel.width - 36; spacing: 10 }
}
