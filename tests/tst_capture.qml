import QtQuick
import QtTest
import ".."
import "../CaptureSessions.js" as Sessions

Item {
    width: 320
    height: 260
    GlassSelector {
        id: selector
        width: parent.width
        currentIndex: 0
        labels: ["词语分析", "时延趋势"]
        onSelected: index => currentIndex = index
    }
    LatencyChart {
        id: chart
        y: 60
        width: parent.width
        records: []
    }
    TestCase {
        name: "CaptureViews"
        when: windowShown
        function test_grouping() {
            const result = {session: "one", received: "2026-12-28 10:00:06",
                            text: "测试", timing: {write_ms: 0}}
            const phases = ["done", "playing", "synth", "draining", "recording"]
            const events = phases.map((phase, i) => ({phase, session: "one",
                received: "2026-12-28 10:00:0" + (6-i), latency_ms: i ? undefined : 551}))
            events.push({phase: "idle", session: ""})
            events.push({phase: "error", session: "two", received: "2026-12-27 10:00:01"})
            const rows = Sessions.group([result], events)
            compare(rows.length, 2)
            compare(rows[0].steps.length, 5)
            compare(rows[0].steps[0].phase, "recording")
            compare(rows[0].phase, "done")
            compare(rows[0].latency_ms, 551)
            verify(rows[0].hasTiming)
            verify(!rows[1].hasTiming)
            const now = new Date(2026, 11, 28, 12).getTime()
            compare(Sessions.filter(rows, false, 1, now).length, 1)
            compare(Sessions.filter(rows, false, 7, now).length, 2)
            compare(Sessions.filter(rows, true, 0, now).length, 1)
            compare(Sessions.filter(rows, false, 0, now).length, 2)
        }
        function test_noGuessedSessions() {
            const rows = Sessions.group([{text: "A"}, {text: "B"}],
                [{session: "", phase: "done"}, {session: "a", phase: "idle"}])
            compare(rows.length, 2)
            compare(rows[0].text, "A")
            compare(rows[0].steps.length, 0)
        }
        function test_selector() {
            mouseClick(selector, 240, 24)
            compare(selector.currentIndex, 1)
            mouseDrag(selector, 240, 24, -180, 0)
            compare(selector.currentIndex, 0)
            verify(!selector.interacting)
        }
        function test_pinnedPlayback() {
            chart.playback = true
            chart.records = [{timing: {start_ms: 850}}, {latency_ms: 534}, {timing: {start_ms: 1100}}]
            compare(chart.count, 2)
            mouseClick(chart, 6, 70)
            compare(chart.pinned, 0)
            compare(chart.value(chart.current), 1100)
            mouseClick(chart, 312, 70)
            compare(chart.pinned, 1)
            mouseClick(selector, 25, 24)
            tryCompare(chart, "pinned", -1)
            mouseClick(chart, 6, 70)
            chart.records = [{timing: {start_ms: 400}}].concat(chart.records)
            compare(chart.pinned, -1)
            compare(chart.value(chart.current), 400)
            chart.playback = false
        }
        function test_dragPlayback() {
            chart.playback = true
            chart.records = [860, 700, 940].map((n,i) => ({session: String(i), timing: {start_ms: n}}))
            mousePress(chart, 310, 65)
            verify(chart.scrubbing)
            compare(chart.value(chart.current), 860)
            mouseMove(chart, 160, 65)
            compare(chart.value(chart.current), 700)
            mouseRelease(chart, 160, 65)
            verify(!chart.scrubbing)
            compare(chart.pinned, 1)
            compare(chart.value(chart.current), 700)
            chart.records = [{session: "new", timing: {start_ms: 475}}].concat(chart.records)
            compare(chart.pinned, -1)
            compare(chart.value(chart.current), 475)
            mousePress(chart, 10, 65)
            chart.records = [{session: "next", timing: {start_ms: 500}}].concat(chart.records)
            mouseRelease(chart, 10, 65)
            compare(chart.pinned, -1)
            compare(chart.value(chart.current), 500)
            chart.playback = false
        }
        function test_history() {
            chart.records = [{}, {latency_ms: -1}]
            verify(!chart.visible)
            chart.records = [{latency_ms: 0}]
            compare(chart.count, 1)
            compare(chart.pointX(0), chart.width / 2)
            verify(Number.isFinite(chart.pointY(0)))
            chart.records = Array.from({length: 40}, (_, i) => ({latency_ms: 40 - i}))
            compare(chart.count, 30)
            compare(chart.current.latency_ms, 40)
            mousePress(chart, 6, 65)
            verify(chart.inspecting)
            compare(chart.current.latency_ms, 11)
            mouseMove(chart, 166, 65)
            compare(chart.current.latency_ms, 26)
            mouseRelease(chart, 166, 65)
            verify(chart.inspecting)
            verify(!chart.scrubbing)
            compare(chart.current.latency_ms, 26)
            mouseClick(chart, 6, 65)
            compare(chart.current.latency_ms, 11)
            chart.records = chart.records.slice()
            compare(chart.current.latency_ms, 11)
            chart.records = [{latency_ms: 54}].concat(chart.records)
            verify(!chart.inspecting)
            compare(chart.current.latency_ms, 54)
        }
    }
}
