"""Expose compact word scores in the existing authenticated capture response."""
import sys
from pathlib import Path

path = Path(sys.argv[1]) / "backend/jobs.py"
source = path.read_text(encoding="utf-8")
anchor = "        return {k: task.get(k) for k in ('id', 'session', 'status', 'stage', 'text', 'code', 'message', 'timing')}"
replacement = """
        public = {k: task.get(k) for k in ('id', 'session', 'status', 'stage', 'text', 'code', 'message', 'timing')}
        if task['status'] == 'done':
            public['selected_words'] = task.get('selected_words', [])
            segments = (task.get('segmentation') or {}).get('segments', [])
            public['word_confidences'] = [
                round(item['avg_conf'], 4) if isinstance(item.get('avg_conf'), (int, float)) else None
                for item in segments
            ]
        return public
""".strip("\n")
old = replacement
replacement = old.replace("        return public", """
            public['word_alternatives'] = [
                [dict(word=alt['word'], score=round(alt['score'], 4))
                 for alt in segment.get('alternatives', [])
                 if alt.get('word') and alt['word'] != selected and isinstance(alt.get('score'), (int, float))][:2]
                for selected, segment in zip(public['selected_words'], segments)
            ]
        return public""")
server = path.with_name("server.py")
runtime = server.read_text(encoding="utf-8")
strip_alternatives = "segments=[{k: v for k, v in s.items() if k != 'alternatives'} for s in selected['segments']]"
keep_alternatives = "segments=selected['segments']"
if keep_alternatives not in runtime and runtime.count(strip_alternatives) != 1:
    raise SystemExit("Expected selected segments in backend/server.py")
if replacement not in source:
    anchor = old if old in source else anchor
    if source.count(anchor) != 1:
        raise SystemExit("Expected capture response in backend/jobs.py")
    path.write_text(source.replace(anchor, replacement), encoding="utf-8")
if strip_alternatives in runtime:
    server.write_text(runtime.replace(strip_alternatives, keep_alternatives), encoding="utf-8")
