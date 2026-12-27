import QtQuick
import org.xora.ui
// One choice in a row of a few.
Rectangle {
    id: c
    property string text
    property bool on: false
    signal clicked()
    width: t.implicitWidth + 24; height: 30; radius: 15
    activeFocusOnTab: true
    color: on ? Theme.accentStrong : Qt.rgba(1, 1, 1, m.containsMouse ? 0.14 : 0.08)
    border { width: activeFocus ? 2 : 0; color: "#ffffff" }
    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Accessible.checked: on
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Text { id: t; anchors.centerIn: parent; text: c.text; color: "white"; font.family: Theme.family; font.pixelSize: 12; font.weight: Font.DemiBold }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: c.clicked() }
}
