pragma Singleton
import QtQuick

QtObject {
    property bool dark: false

    readonly property color background: dark ? "#101318" : "#eff1f3"
    readonly property color surface: dark ? "#1c2028" : "#ffffff"
    readonly property color raised: dark ? "#272d38" : "#f3f5fa"
    readonly property color track: dark ? "#202632" : "#e3e7e9"
    readonly property color selected: dark ? "#384252" : "#ffffff"
    readonly property color pressed: dark ? "#333b49" : "#dce0e3"
    readonly property color line: dark ? "#343c48" : "#e5e9ef"
    readonly property color edge: dark ? "#2e3541" : "#eceef0"
    readonly property color glassEdge: dark ? "#32ffffff" : "#ddffffff"

    readonly property color ink: dark ? "#e2e7f0" : "#192535"
    readonly property color heading: dark ? "#e5eaf2" : "#193832"
    readonly property color muted: dark ? "#acb6c7" : "#5c6b79"
    readonly property color subtle: dark ? "#97a3b6" : "#788493"
    readonly property color accent: dark ? "#acbbff" : "#505ebb"
    readonly property color purple: dark ? "#c0aafa" : "#6959a7"
    readonly property color positive: dark ? "#69d6b6" : "#137558"
    readonly property color warning: dark ? "#f6b980" : "#ad5800"
    readonly property color error: dark ? "#ff9399" : "#ba3939"

    readonly property color action: dark ? "#2a3352" : "#eff1fc"
    readonly property color actionPressed: dark ? "#3b476c" : "#dce1f7"
    readonly property color primary: dark ? "#425891" : "#505ebb"
    readonly property color primaryText: dark ? "#e9eeff" : "#ffffff"
}
