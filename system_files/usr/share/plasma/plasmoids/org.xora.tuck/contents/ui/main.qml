// XORA Tuck: the small arrow to the left of the status icons in the top bar.
// Pointing right: click to tuck the icons away (Phone, Capture and the
// status icons). Pointing left: click to bring them back. Control Center
// and the clock always stay. Remembered between sign-ins.
//
// The top bar already hides any widget whose status is "hidden"; this only
// sets that status on its neighbours, so nothing extra runs.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property var tucked: ["org.xora.phone", "org.xora.capture", "org.kde.plasma.systemtray"]
    readonly property bool collapsed: Plasmoid.configuration.collapsed
    // Each tucked widget's own status, to give back when shown again.
    property var before: ({})

    Plasmoid.icon: collapsed ? "go-previous" : "go-next"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: collapsed ? "Show Icons" : "Hide Icons"
    toolTipSubText: ""
    preferredRepresentation: fullRepresentation

    function neighbours() {
        const list = Plasmoid.containment ? Plasmoid.containment.applets : []
        return list.filter(a => a && root.tucked.indexOf(a.pluginName) >= 0)
    }
    function apply() {
        for (const a of neighbours()) {
            if (collapsed) {
                if (a.status !== PlasmaCore.Types.HiddenStatus) {
                    before[a.pluginName] = a.status
                    a.status = PlasmaCore.Types.HiddenStatus
                }
            } else if (a.status === PlasmaCore.Types.HiddenStatus) {
                a.status = before[a.pluginName] !== undefined ? before[a.pluginName]
                                                             : PlasmaCore.Types.ActiveStatus
            }
        }
    }
    onCollapsedChanged: apply()
    Component.onCompleted: Qt.callLater(apply)

    // A tucked widget may change its own status later (the status icons do
    // when something needs attention); keep it tucked until shown again.
    Instantiator {
        model: Plasmoid.containment ? Plasmoid.containment.applets : []
        delegate: Connections {
            required property var modelData
            target: modelData
            function onStatusChanged() {
                if (root.collapsed && root.tucked.indexOf(modelData.pluginName) >= 0
                        && modelData.status !== PlasmaCore.Types.HiddenStatus) {
                    root.before[modelData.pluginName] = modelData.status
                    Qt.callLater(root.apply)
                }
            }
        }
    }
    Connections {
        target: Plasmoid.containment
        function onAppletsChanged() { Qt.callLater(root.apply) }
    }

    fullRepresentation: MouseArea {
        id: area
        Layout.minimumWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
        Layout.maximumWidth: Layout.minimumWidth
        hoverEnabled: true
        onClicked: Plasmoid.configuration.collapsed = !root.collapsed
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.small
            height: width
            source: Plasmoid.icon
            active: area.containsMouse
            opacity: area.containsMouse ? 1 : 0.7
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Accessible.role: Accessible.Button
        Accessible.name: root.toolTipMainText
    }
}
