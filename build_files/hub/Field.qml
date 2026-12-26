import QtQuick
import org.xora.ui
// One line to type in, with a label above it.
Column {
    id: f
    property string label
    property bool secret: false
    property bool shown: false
    property alias text: input.text
    signal accepted()
    function focusHere() { input.forceActiveFocus() }
    width: parent ? parent.width : 0; spacing: 6
    Body { width: parent.width; text: f.label }
    Rectangle {
        width: Math.min(f.width, 420); height: 36; radius: 10; color: Qt.rgba(1, 1, 1, 0.08)
        border { width: input.activeFocus ? 2 : 1; color: input.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.16) }
        TextInput {
            id: input
            anchors { left: parent.left; right: eye.left; leftMargin: 12; rightMargin: 8; verticalCenter: parent.verticalCenter }
            clip: true; activeFocusOnTab: true; selectByMouse: true
            color: Theme.text; selectionColor: Theme.accentStrong
            font.family: Theme.family; font.pixelSize: 14
            echoMode: f.secret && !f.shown ? TextInput.Password : TextInput.Normal
            inputMethodHints: f.secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase : Qt.ImhNoPredictiveText
            Accessible.name: f.label
            onAccepted: f.accepted()
        }
        Body {
            id: eye
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: f.secret ? (f.shown ? "Hide" : "Show") : ""
            MouseArea { anchors.fill: parent; anchors.margins: -8; enabled: f.secret; onClicked: f.shown = !f.shown }
        }
    }
}
