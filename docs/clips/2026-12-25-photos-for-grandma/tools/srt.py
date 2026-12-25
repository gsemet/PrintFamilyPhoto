"""Export English subtitles from events.json ('sub' events) to subtitles_en.srt."""
import json
import os
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = json.load(open(os.path.join(HERE, 'events.json'), encoding='utf-8'))
FROM = float(sys.argv[1]) if len(sys.argv) > 1 else 0.0


def ts(t: float) -> str:
    t = max(0.0, t)
    h = int(t // 3600)
    m = int((t % 3600) // 60)
    s = t % 60
    return f"{h:02d}:{m:02d}:{s:06.3f}".replace('.', ',')


out = []
subs = [e for e in D['ev'] if e['type'] == 'sub']
for i, e in enumerate(subs, 1):
    t0, t1 = e['t'] - FROM, e['t1'] - FROM
    out.append(f"{i}\n{ts(t0)} --> {ts(t1)}\n{e['en']}\n")

dest = os.path.join(HERE, 'subtitles_en.srt')
with open(dest, 'w', encoding='utf-8') as fh:
    fh.write('\n'.join(out))
shortest = min((e['t1'] - e['t']) for e in subs) if subs else 0.0
print(f"srt cues: {len(out)}, shortest: {shortest:.2f} s -> {dest}")
