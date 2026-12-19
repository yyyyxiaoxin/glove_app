pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

GloveCard {
    id: table
    required property GlovePort glove
    required property bool showRaw
    required property bool showCorrected
    readonly property var readings: visible ? glove.readings : []
    readonly property var axes: ["AX", "AY", "AZ", "GX", "GY", "GZ"]

    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: qsTr("已校准 %1/11 路").arg(table.glove.status.calibrated)
            color: "#56656d"
        }
        Button {
            text: table.glove.status.calibrating ? qsTr("采样中…") : qsTr("校准陀螺仪")
            enabled: table.glove.status.streaming && !table.glove.status.calibrating
            onClicked: table.glove.calibrate()
        }
    }
    Label {
        Layout.fillWidth: true
        visible: text !== ""
        text: table.glove.status.error
        wrapMode: Text.Wrap
        color: "#9b451f"
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 7
        uniformCellWidths: true
        rowSpacing: 7
        columnSpacing: 5

        Label { text: qsTr("通道"); font.bold: true }
        Label {
            Layout.columnSpan: 3
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: table.accent
            text: qsTr("加速度（m/s^2）")
            font.bold: true
        }
        Label {
            Layout.columnSpan: 3
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: table.accent
            text: qsTr("角速度（°/s）")
            font.bold: true
        }
        Item { Layout.preferredHeight: 18 }
        Repeater {
            model: table.axes
            delegate: Label {
                required property string modelData
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: modelData
                color: "#56656d"
            }
        }
        Repeater {
            model: 77
            delegate: ColumnLayout {
                id: cell
                required property int index
                readonly property int channel: Math.floor(index / 7)
                readonly property int axis: index % 7 - 1
                readonly property var reading: table.readings[channel]
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: cell.axis < 0 ? Text.AlignLeft : Text.AlignRight
                    text: cell.axis < 0 ? "IMU" + cell.channel
                          : !cell.reading ? "—"
                          : table.showCorrected && cell.axis >= 3
                            ? (cell.reading.correctedGyro.length === 3
                               ? Number(cell.reading.correctedGyro[cell.axis - 3]).toFixed(2) : "—")
                            : Number(cell.reading.values[cell.axis]).toFixed(2)
                    color: cell.axis < 0 ? table.accent : "#162025"
                    font.family: "Consolas"
                }
                Label {
                    visible: table.showCorrected && cell.axis >= 3 && !!cell.reading
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    color: "#65737b"
                    font.family: "Consolas"
                    font.pixelSize: 11
                    text: visible ? qsTr("原 ") + Number(cell.reading.values[cell.axis]).toFixed(2) : ""
                }
                Label {
                    visible: table.showRaw && cell.axis >= 0
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    color: "#65737b"
                    font.family: "Consolas"
                    font.pixelSize: 11
                    text: cell.axis >= 0 && cell.reading ? String(cell.reading.raw[cell.axis]) : "—"
                }
            }
        }
    }
}
