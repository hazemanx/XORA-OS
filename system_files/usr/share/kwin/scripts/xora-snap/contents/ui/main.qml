// XORA Snap Picker: Super+Z shows four layouts at the top of the screen;
// click a zone and the window you were using fills it. Super+Z again, Esc,
// or a click elsewhere closes it. Our own code; the zones match the ones
// Snap Layouts offers when you drag a window to the top.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin

Item {
    id: root
    property var target: null
    readonly property int gap: 8

    // Each layout is a list of zones in percent: [x, y, width, height].
    readonly property var layouts: [
        [[0, 0, 50, 100], [50, 0, 50, 100]],
        [[0, 0, 66.67, 100], [66.67, 0, 33.33, 100]],
        [[0, 0, 33.33, 100], [33.33, 0, 33.34, 100], [66.67, 0, 33.33, 100]],
        [[0, 0, 50, 50], [50, 0, 50, 50], [0, 50, 50, 50], [50, 50, 50, 50]]
    ]

    function show() {
        const w = Workspace.activeWindow
        if (!w || !w.normalWindow || w.fullScreen) return
        target = w
        const area = Workspace.clientArea(KWin.MaximizeArea, w)
        picker.visible = true
        picker.x = area.x + Math.round((area.width - picker.width) / 2)
        picker.y = area.y + 12
        hideTimer.restart()
    }
    function hide() { picker.visible = false; target = null }

    function place(zone) {
        const w = target
        hide()
        if (!w) return
        const a = Workspace.clientArea(KWin.MaximizeArea, w)
        if (w.maximizable && (w.maximizeMode || 0) !== 0) w.setMaximize(false, false)
        w.frameGeometry = Qt.rect(
            Math.round(a.x + a.width * zone[0] / 100 + gap),
            Math.round(a.y + a.height * zone[1] / 100 + gap),
            Math.round(a.width * zone[2] / 100 - 2 * gap),
            Math.round(a.height * zone[3] / 100 - 2 * gap))
        Workspace.activeWindow = w
    }

    ShortcutHandler {
        name: "XORA: Snap layouts"
        text: "Show snap layouts for the active window"
        sequence: "Meta+Z"
        onActivated: picker.visible ? root.hide() : root.show()
    }

    Timer { id: hideTimer; interval: 10000; onTriggered: root.hide() }

    PlasmaCore.Dialog {
        id: picker
        visible: false
        type: PlasmaCore.Dialog.OnScreenDisplay
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.Popup
        location: PlasmaCore.Types.Floating
        outputOnly: false
        onVisibleChanged: if (!visible) root.target = null

        mainItem: Item {
            width: row.implicitWidth + 24
            height: row.implicitHeight + 24
            focus: true
            Keys.onEscapePressed: root.hide()

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 14
                Repeater {
                    model: root.layouts
                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        width: 120; height: 76; radius: 10
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        Repeater {
                            model: card.modelData
                            delegate: Rectangle {
                                required property var modelData
                                x: 4 + (card.width - 8) * modelData[0] / 100 + 2
                                y: 4 + (card.height - 8) * modelData[1] / 100 + 2
                                width: (card.width - 8) * modelData[2] / 100 - 4
                                height: (card.height - 8) * modelData[3] / 100 - 4
                                radius: 6
                                color: zoneMouse.containsMouse ? "#7c3aed" : Qt.rgba(1, 1, 1, 0.18)
                                MouseArea {
                                    id: zoneMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.place(parent.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
