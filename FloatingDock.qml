pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: dock
    required property Item backdrop
    required property real position
    required property var labels
    signal selected(int index)
    function indexAt(point) {
        return Math.max(0, Math.min(labels.length - 1, (point.x - 6) / slotWidth - 0.5))
    }
    implicitHeight: 56
    readonly property real slotWidth: (width - 12) / labels.length
    readonly property real stretch: Math.abs(Math.sin(Math.PI * position))
    readonly property bool blurAvailable: GraphicsInfo.api !== GraphicsInfo.Software

    // Only sample the strip behind the capsule, never the dock itself.
    ShaderEffectSource {
        id: sample
        anchors.fill: parent
        visible: false
        sourceItem: dock.blurAvailable ? dock.backdrop : null
        sourceRect: Qt.rect(dock.x - dock.backdrop.x, dock.y, width, height)
        textureSize: Qt.size(Math.ceil(width / 2), Math.ceil(height / 2))
        smooth: true
    }
    Rectangle {
        id: capsule
        anchors.fill: parent
        radius: height / 2
        visible: false
        layer.enabled: dock.blurAvailable
    }
    RectangularShadow {
        anchors.fill: parent
        radius: height / 2
        blur: 24
        offset: Qt.vector2d(0, 6)
        color: "#25133236"
        visible: dock.blurAvailable
    }
    MultiEffect {
        anchors.fill: parent
        visible: dock.blurAvailable
        source: sample
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 24
        blur: 0.95
        saturation: 0.35
        maskEnabled: true
        maskSource: capsule
    }
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        border.color: AppTheme.glassEdge
        gradient: Gradient {
            GradientStop { position: 0; color: AppTheme.dark ? "#ef292f3a" : "#eaffffff" }
            GradientStop { position: 1; color: AppTheme.dark
                ? (dock.blurAvailable ? "#d01d222c" : "#1d222c")
                : (dock.blurAvailable ? "#baf7fcfc" : "#fff7fcfc") }
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: dock.slotWidth * (1 + 0.18 * dock.stretch)
        x: 6 + (dock.position + 0.5) * dock.slotWidth - width / 2
        height: parent.height - 8 - 3 * dock.stretch
        radius: height / 2
        border.color: AppTheme.glassEdge
        gradient: Gradient {
            GradientStop { position: 0; color: AppTheme.dark ? "#ce255048" : "#b0c5f7eb" }
            GradientStop { position: 1; color: AppTheme.dark ? "#da213e40" : "#d4d7f2ed" }
        }
    }
    Row {
        x: 6
        Repeater {
            model: dock.labels
            delegate: MobileNavButton {
                required property int index
                required property string modelData
                width: dock.slotWidth
                height: dock.height
                text: modelData
                iconIndex: index
                selection: Math.max(0, 1 - Math.abs(index - dock.position))
                onClicked: dock.selected(index)
            }
        }
    }
}
