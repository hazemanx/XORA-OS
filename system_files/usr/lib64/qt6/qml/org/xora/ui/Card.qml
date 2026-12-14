import QtQuick

// A XORA card: tinted glass, a hairline edge and a soft top highlight.
// Draws nothing that needs a graphics chip, so it looks the same everywhere.
Rectangle {
    id: card
    default property alias content: inner.data
    property alias contentItem: inner

    radius: Theme.cardRadius
    color: Theme.glass
    border.width: 1
    border.color: Theme.glassEdge

    // Light catching the top edge of the glass.
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: parent.radius
        radius: parent.radius - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.glassHighlight }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: Theme.cardPadding
    }
}
