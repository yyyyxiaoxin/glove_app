import QtQuick
import QtTest
import ".."

Item {
    width: 340
    height: 240
    ThemeButton {
        id: toggle
        onClicked: AppTheme.dark = !AppTheme.dark
    }
    GloveCard {
        id: card
        y: 55
        width: parent.width
        title: "设备"
    }
    MobileButton {
        id: primaryButton
        y: 150
        primary: true
        text: "连接"
    }
    TestCase {
        name: "Appearance"
        when: windowShown
        function cleanup() { AppTheme.dark = false }
        function luminance(c) {
            function linear(v) {
                return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
        }
        function checkContrast(text, fill) {
            const a = luminance(text)
            const b = luminance(fill)
            verify((Math.max(a,b) + 0.05) / (Math.min(a,b) + 0.05) >= 4.5, text + " on " + fill)
        }
        function test_toggle() {
            verify(!AppTheme.dark)
            compare(card.color, "#ffffff")
            mouseClick(toggle)
            verify(AppTheme.dark)
            compare(toggle.text, "切换到白天模式")
            compare(card.color, AppTheme.surface)
            verify(card.color.hslLightness < 0.2)
            verify(AppTheme.muted.hslLightness > 0.6)
            tryCompare(primaryButton.background, "color", AppTheme.primary)
            checkContrast(primaryButton.contentItem.color, primaryButton.background.color)
            checkContrast(AppTheme.muted, AppTheme.surface)
            checkContrast(AppTheme.accent, AppTheme.selected)
            checkContrast(AppTheme.heading, AppTheme.background)
            mouseClick(toggle)
            compare(toggle.text, "切换到夜间模式")
            compare(card.color, "#ffffff")
        }
    }
}
