import QtQuick
import org.xora.ui
// A text button. Works with the mouse, and with Tab and Enter or Space.
Rectangle {
    id: b
    property string text
    property bool primary: false
    signal clicked()
    width: label.implicitWidth + 34; height: 34; radius: 17
    activeFocusOnTab: enabled
    opacity: enabled ? 1 : 0.4
    color: primary ? (mouse.containsMouse ? Theme.accent : Theme.accentStrong)
                   : Qt.rgba(1, 1, 1, mouse.containsMouse ? 0.16 : 0.10)
    border { width: activeFocus ? 2 : 0; color: "#ffffff" }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: b.clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Text { id: label; anchors.centerIn: parent; text: b.text; color: "white"; font.family: Theme.family; font.pixelSize: 13; font.weight: Font.DemiBold }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
