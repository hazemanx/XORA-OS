import QtQuick
import org.xora.ui
// A checkbox with a label. The tick shows what the system says, not the click:
// if a password is cancelled, the box stays as it was.
Item {
    id: c
    property bool checked: false
    property string text
    signal toggled()
    width: parent ? parent.width : 0; height: Math.max(22, t.implicitHeight)
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.checked: checked
    Accessible.onPressAction: c.toggled()
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: toggled()
    Rectangle {
        id: box
        width: 20; height: 20; radius: 6
        color: c.checked ? Theme.accentStrong : Qt.rgba(1, 1, 1, 0.10)
        border { width: c.activeFocus ? 2 : 1; color: c.activeFocus ? "#ffffff" : Qt.rgba(1, 1, 1, 0.22) }
        Text { anchors.centerIn: parent; visible: c.checked; text: "✓"; color: "white"; font.pixelSize: 13; font.bold: true }
    }
    Text { id: t; x: 32; width: c.width - 32; anchors.verticalCenter: box.verticalCenter; text: c.text; color: Theme.text; font.family: Theme.family; font.pixelSize: 13; wrapMode: Text.Wrap }
    MouseArea { anchors.fill: parent; onClicked: c.toggled() }
}
