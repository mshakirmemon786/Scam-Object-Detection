"""Score an app-engine dump (from run_dump.sh) against the truth. python -I tool/eval/score_dump.py dump.jsonl"""
import sys, json, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ref import *
dump = {}
for l in open(sys.argv[1]): dump.update(json.loads(l))
truth = load_truth(); dev, hold = split(truth)
for nm, names in (('DEV', dev), ('HOLDOUT', hold), ('ALL', dev + hold)):
    if nm == 'HOLDOUT' and '--holdout' not in sys.argv and nm != 'ALL': continue
    if nm == 'ALL' and '--holdout' not in sys.argv: continue
    T = F = M = 0
    for n in names:
        req, ign = truth_for(n, truth, dump[n]['size'])
        dets = [dict(cls=d[0], score=d[1], box=tuple(d[2:6])) for d in dump[n]['dets']]
        tp, w, m = score_image(dets, req, ign); T += tp; F += len(w); M += len(m)
    print(nm.ljust(8), fmt(T, F, M))
for n in ('coco_000000039769.jpg', 'my_photo.jpg', 'synthetic_gradient.jpg', 'synthetic_flat.jpg'):
    print(n, [(d[0], round(d[1], 2)) for d in dump[n]['dets']], f"{dump[n]['ms']} ms")
ms = sorted(v['ms'] for k, v in dump.items() if k.startswith('coco_'))
print('gallery time per COCO photo (emulator): median', ms[len(ms)//2], 'ms, max', ms[-1], 'ms')
