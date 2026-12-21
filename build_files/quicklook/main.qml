// XORA Quick Look window. Plain look for now; the design phase restyles it.
import QtQuick
import QtQuick.Window

Window {
    id: win
    title: look.fileName(current)
    color: "#17161c"
    visible: true

    property int index: look.start
    readonly property string current: look.files[index]
    readonly property string kind: look.kind(current)
    readonly property int maxW: Math.round(Screen.desktopAvailableWidth * 0.8)
    readonly property int maxH: Math.round(Screen.desktopAvailableHeight * 0.8)

    // Runs after the index change has reached every binding (callLater), so
    // the view picked always matches the file shown.
    function load() {
        const k = look.kind(look.files[index])
        content.source = ""
        content.sourceComponent = undefined
        if (k === "video" || k === "audio") content.source = "qrc:/Media.qml"
        else content.sourceComponent = k === "image" ? imageView
                                     : k === "pdf" ? pdfView
                                     : k === "text" ? textView : infoView
    }
    onIndexChanged: Qt.callLater(load)
    Component.onCompleted: load()

    // Size the window to what's shown, like the Mac: big photos and pages
    // fill most of the screen, small things get a small window.
    function fit() {
        const c = content.item
        let w = c && c.implicitWidth > 0 ? c.implicitWidth : 520
        let h = c && c.implicitHeight > 0 ? c.implicitHeight : 360
        const scale = Math.min(1, maxW / w, (maxH - bar.height) / h)
        width = Math.max(420, Math.round(w * scale))
        height = Math.max(300, Math.round(h * scale) + bar.height)
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Space || e.key === Qt.Key_Escape) { Qt.quit(); e.accepted = true }
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { win.index = (win.index + 1) % look.files.length; e.accepted = true }
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) { win.index = (win.index - 1 + look.files.length) % look.files.length; e.accepted = true }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { look.open(win.current); Qt.quit() }
        }

        Rectangle {
            id: bar
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 44
            color: "#1f1e26"
            Column {
                anchors { left: parent.left; leftMargin: 16; right: openBtn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                Text {
                    width: parent.width; elide: Text.ElideMiddle
                    text: look.fileName(win.current) + (look.files.length > 1 ? "   " + (win.index + 1) + " of " + look.files.length : "")
                    color: "white"; font.pixelSize: 13; font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: look.typeName(win.current) + " · " + look.details(win.current)
                    color: "#a09cb0"; font.pixelSize: 11
                }
            }
            Rectangle {
                id: openBtn
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                width: openText.implicitWidth + 28; height: 28; radius: 14
                color: openMouse.containsMouse ? "#7c3aed" : "#6d28d9"
                Text { id: openText; anchors.centerIn: parent; text: "Open"; color: "white"; font.pixelSize: 12; font.weight: Font.DemiBold }
                MouseArea { id: openMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { look.open(win.current); Qt.quit() } }
            }
        }

        Loader {
            id: content
            anchors { left: parent.left; right: parent.right; top: bar.bottom; bottom: parent.bottom }
            onLoaded: {
                if (win.kind === "video" || win.kind === "audio") {
                    item.audioOnly = win.kind === "audio"
                    item.source = look.url(win.current)
                }
                win.fit()
            }
            onStatusChanged: if (status === Loader.Error) { source = ""; sourceComponent = infoView }
        }
    }

    Component {
        id: imageView
        Item {
            implicitWidth: img.sourceSize.width > 0 ? img.sourceSize.width : 800
            implicitHeight: img.sourceSize.height > 0 ? img.sourceSize.height : 600
            Image {
                id: img
                anchors.fill: parent; anchors.margins: 0
                source: look.url(win.current)
                fillMode: Image.PreserveAspectFit
                asynchronous: false; autoTransform: true; smooth: true; mipmap: true
            }
        }
    }

    Component {
        id: pdfView
        ListView {
            id: pages
            implicitWidth: 900; implicitHeight: 1160
            clip: true; spacing: 12
            topMargin: 12; bottomMargin: 12
            model: look.pdfPages(win.current)
            delegate: Image {
                required property string modelData
                x: 12; width: pages.width - 24
                source: modelData; fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
        }
    }

    Component {
        id: textView
        Flickable {
            id: flick
            implicitWidth: 820; implicitHeight: Math.min(900, txt.implicitHeight + 40)
            clip: true
            contentWidth: width
            contentHeight: txt.implicitHeight + 40
            Text {
                id: txt
                x: 20; y: 20; width: flick.width - 40
                text: look.readText(win.current)
                textFormat: Text.PlainText; wrapMode: Text.Wrap
                color: "#e8e6f0"; font.family: "monospace"; font.pixelSize: 13
            }
        }
    }

    Component {
        id: infoView
        Item {
            implicitWidth: 520; implicitHeight: 320
            Column {
                anchors.centerIn: parent; spacing: 14
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: "image://icon/" + look.iconName(win.current)
                    sourceSize: Qt.size(160, 160)
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: look.typeName(win.current); color: "#a09cb0"; font.pixelSize: 13
                }
            }
        }
    }
}
