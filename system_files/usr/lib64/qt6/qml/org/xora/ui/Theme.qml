pragma Singleton
import QtQuick

// XORA design tokens: one place for color, type, spacing, corners and motion.
// Shared by every XORA card, and later by the phone OS.
QtObject {
    // Color
    readonly property color accent: "#8B5CF6"
    readonly property color accentStrong: "#7C3AED"
    readonly property color text: "#F4F2FA"
    readonly property real secondaryOpacity: 0.64
    readonly property real labelOpacity: 0.52
    readonly property color glass: Qt.rgba(18 / 255, 14 / 255, 30 / 255, 0.62)
    readonly property color glassEdge: Qt.rgba(1, 1, 1, 0.09)
    readonly property color glassHighlight: Qt.rgba(1, 1, 1, 0.10)

    // Type
    readonly property string family: "Manrope"
    readonly property int labelSize: 11
    readonly property int secondarySize: 13
    readonly property int bodySize: 16

    // Space and corners (inner radius = outer radius - padding)
    readonly property int cardRadius: 26
    readonly property int cardPadding: 16
    readonly property int innerRadius: cardRadius - cardPadding
    readonly property int gap: 12

    // Motion
    readonly property int fast: 120
    readonly property int normal: 200
}
