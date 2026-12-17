"""Compare a device dump (app engine) with the Python reference on the same images.
python -I tool/eval/compare_dump.py dump.json [ssd-baseline]"""
import sys, json, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ref import *
dump = {}
for line in open(sys.argv[1]):
    dump.update(json.loads(line))
def base(im):
    seen = set(); out = []
    for d in ssd_run(im):
        if d['score'] < 0.1 or d['cls'] in seen: continue
        seen.add(d['cls']); out.append(d)
    return out
same = diff = 0; maxd = 0; rows = []
for n, v in sorted(dump.items()):
    im = load_upright(os.path.join(IMG, n)); ref = base(im)
    app = [dict(cls=d[0], score=d[1], box=tuple(d[2:6])) for d in v['dets']]
    ok = sorted(d['cls'] for d in app) == sorted(d['cls'] for d in ref)
    if ok:
        for a in app:
            r = [x for x in ref if x['cls'] == a['cls']][0]
            maxd = max(maxd, abs(a['score'] - r['score']))
            if iou(a['box'], r['box']) < .8: ok = False
    same += ok; diff += (not ok)
    if not ok: rows.append((n, [(d['cls'], round(d['score'], 2)) for d in app], [(d['cls'], round(d['score'], 2)) for d in ref]))
print('identical class set + boxes (IoU>=.8):', same, 'differ:', diff, 'max score diff (same-class):', round(maxd, 3))
for r in rows[:8]: print(r)
