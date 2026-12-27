import QtQuick
import org.xora.ui
// How far along something is.
Rectangle {
    property real part: 0
    width: parent ? parent.width : 0; height: 6; radius: 3
    color: Qt.rgba(1, 1, 1, 0.10)
    Accessible.role: Accessible.ProgressBar
    Accessible.name: Math.round(part * 100) + " percent"
    Rectangle { width: Math.max(6, parent.width * Math.min(1, parent.part)); height: 6; radius: 3; color: Theme.accent }
}
