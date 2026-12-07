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
if replacement not in source:
    if source.count(anchor) != 1:
        raise SystemExit("Expected capture response in backend/jobs.py")
    path.write_text(source.replace(anchor, replacement), encoding="utf-8")
