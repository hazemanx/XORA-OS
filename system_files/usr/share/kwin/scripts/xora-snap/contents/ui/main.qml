// XORA Snap Picker: Super+Z shows four layouts at the top of the screen;
// click a zone and the window you were using fills it. Super+Z again, Esc,
// or a click elsewhere closes it. Our own code; the zones match the ones
// Snap Layouts offers when you drag a window to the top.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin
import org.kde.kirigami as Kirigami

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

    function geometry(w, zone) {
        const a = Workspace.clientArea(KWin.MaximizeArea, w)
        return Qt.rect(
            Math.round(a.x + a.width * zone[0] / 100 + gap),
            Math.round(a.y + a.height * zone[1] / 100 + gap),
            Math.round(a.width * zone[2] / 100 - 2 * gap),
            Math.round(a.height * zone[3] / 100 - 2 * gap))
    }
    function moveTo(w, zone) {
        if ((w.maximizeMode || 0) !== 0) w.setMaximize(false, false)
        if (w.minimized) w.minimized = false
        w.frameGeometry = geometry(w, zone)
    }

    // Snap Assist state: the zones still empty, and the screen they're on.
    property var emptyZones: []
    property var assistScreenOf: null
    property var placed: []

    function place(layout, zoneIndex) {
        const w = target
        hide()
        if (!w) return
        const zones = layouts[layout]
        moveTo(w, zones[zoneIndex])
        Workspace.activeWindow = w
        placed = [w]
        assistScreenOf = w
        emptyZones = zones.filter((z, i) => i !== zoneIndex)
        offerNext()
    }
    function candidates() {
        const out = []
        const list = Workspace.stackingOrder
        for (let i = list.length - 1; i >= 0; --i) {
            const c = list[i]
            if (!c || !c.normalWindow || c.skipSwitcher || placed.indexOf(c) >= 0) continue
            if (c.output !== assistScreenOf.output) continue
            out.push(c)
        }
        return out
    }
    function offerNext() {
        const list = emptyZones.length ? candidates() : []
        if (!list.length) { assist.visible = false; emptyZones = []; return }
        assist.windows = list
        const r = geometry(assistScreenOf, emptyZones[0])
        assist.zoneRect = r
        assist.visible = true
        assist.x = r.x
        assist.y = r.y
        assistTimer.restart()
    }
    function assistPick(c) {
        moveTo(c, emptyZones[0])
        placed = placed.concat([c])
        emptyZones = emptyZones.slice(1)
        Workspace.activeWindow = c
        offerNext()
    }
    function assistClose() { assist.visible = false; emptyZones = [] }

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
                        required property int index
                        readonly property int layoutIndex: index
                        width: 120; height: 76; radius: 10
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        Repeater {
                            model: card.modelData
                            delegate: Rectangle {
                                id: zoneBox
                                required property var modelData
                                required property int index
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
                                    onClicked: root.place(card.layoutIndex, zoneBox.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Timer { id: assistTimer; interval: 15000; onTriggered: root.assistClose() }

    // Snap Assist: fills the empty zone with the other open windows.
    PlasmaCore.Dialog {
        id: assist
        property var windows: []
        property rect zoneRect
        visible: false
        type: PlasmaCore.Dialog.OnScreenDisplay
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint | Qt.Popup
        location: PlasmaCore.Types.Floating
        outputOnly: false
        onVisibleChanged: if (!visible) root.emptyZones = []

        mainItem: Item {
            width: assist.zoneRect.width
            height: assist.zoneRect.height
            focus: true
            Keys.onEscapePressed: root.assistClose()

            Rectangle { anchors.fill: parent; radius: 14; color: Qt.rgba(0.07, 0.06, 0.1, 0.55) }

            Flow {
                id: flow
                anchors.fill: parent
                anchors.margins: 20
                spacing: 16
                Repeater {
                    model: assist.windows
                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        readonly property int tileW: Math.max(160, Math.min(320, (flow.width - 16) / 2))
                        width: tileW; height: Math.round(tileW * 0.62) + 32
                        radius: 10
                        color: tileMouse.containsMouse ? Qt.rgba(0.49, 0.23, 0.93, 0.45) : Qt.rgba(1, 1, 1, 0.07)
                        border.color: tileMouse.containsMouse ? "#8b5cf6" : Qt.rgba(1, 1, 1, 0.12)

                        WindowThumbnail {
                            id: thumb
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                            height: parent.height - 40
                            client: tile.modelData
                        }
                        Row {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
                            spacing: 6
                            Kirigami.Icon { width: 18; height: 18; source: tile.modelData.icon }
                            Text {
                                width: parent.width - 24; elide: Text.ElideRight
                                text: tile.modelData.caption
                                color: "white"; font.pixelSize: 12
                            }
                        }
                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.assistPick(tile.modelData)
                        }
                    }
                }
            }
        }
    }
}
