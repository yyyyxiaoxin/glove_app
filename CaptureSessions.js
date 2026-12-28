.pragma library

const fields = [
    ["感知模型", "perception_ms"], ["候选重排", "rerank_ms"], ["组句", "llm_generation_ms"],
    ["模型全流程", "model_pipeline_ms"], ["中英翻译", "translate_ms"],
    ["千夏首包（服务端）", "first_ms"], ["千夏合成（含首包）", "cloud_ms"],
    ["连接至请求头发出", "connect_ms"], ["请求至响应头", "header_ms"],
    ["请求至左手首包", "board_first_ms"], ["请求至首次写入 I2S", "write_ms"],
    ["请求至整段接收完成", "request_ms"], ["ESP 本地合成", "local_ms"],
    ["停录至开始播报", "start_ms"], ["扬声器播放", "play_ms"], ["停录至播报结束", "total_ms"]
]

function duration(value) {
    return Number.isFinite(value) && value >= 0
}

function phaseName(phase) {
    return ({connecting: "连接眼镜", recording: "开始采集", draining: "上传并等待识别",
             synth: "合成语音", playing: "开始播报", error: "处理失败",
             done: "识别完成", idle: "待机"})[phase] || phase || "等待上报"
}

// Both stores are newest first. Never associate events by proximity in time.
function group(history, events) {
    const byId = new Map()
    const rows = []
    function add(item) {
        const row = Object.assign({}, item, {order: rows.length, steps: [], received: item.received || ""})
        if (item.session) byId.set(item.session, row)
        rows.push(row)
        return row
    }
    for (const item of history) {
        if (!item.session || !byId.has(item.session)) add(item)
    }
    for (const event of events) {
        if (!event.session || !event.phase || event.phase === "idle") continue
        const row = byId.get(event.session) || add({session: event.session, received: event.received})
        if (!duration(row.latency_ms) && duration(event.latency_ms)) row.latency_ms = event.latency_ms
        const last = row.steps[row.steps.length - 1]
        if (last && last.phase === event.phase && last.error === event.error) continue
        row.steps.push(event)
    }
    for (const row of rows) {
        row.hasTiming = fields.some(pair => duration(row.timing?.[pair[1]]))
        row.steps.reverse()
        row.phase = row.steps[row.steps.length - 1]?.phase || (row.text ? "done" : "")
    }
    return rows.sort((a, b) => b.received.localeCompare(a.received) || a.order - b.order)
}

function filter(rows, translationsOnly, days, now) {
    const start = new Date(now)
    start.setDate(start.getDate() - days + 1)
    start.setHours(0, 0, 0, 0)
    return rows.filter(row => {
        if (translationsOnly && !row.text?.trim()) return false
        if (!days) return true
        const at = Date.parse(row.received.replace(" ", "T"))
        return at >= start.getTime() && at <= now
    })
}
