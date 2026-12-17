"""App engine dump vs the Python reference (EfficientDet-Lite2, gallery pipeline) on the same images.
python -I tool/eval/compare/app_vs_python.py dump.jsonl [--set holdout|dev|all]   (env CACHE=dir with effdet_lite2.json)"""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..'))
import compare as C
dump = {}
for l in open(sys.argv[1]): dump.update(json.loads(l))
cache = json.load(open(os.path.join(os.environ['CACHE'], 'effdet_lite2.json')))
truth, dev, hold, extra = C.image_list()
names = {'holdout': hold, 'dev': dev}.get(sys.argv[sys.argv.index('--set') + 1] if '--set' in sys.argv else 'holdout', hold + dev)
THR, TILE = 0.35, 0.45
tot = ok_imgs = 0; maxd = 0; napp = npy = nmatch = 0; far = []
for n in names:
    py = C.process('effdet_lite2', cache[n], THR, TILE, True)
    app = [dict(lab=d[0], score=d[1], box=tuple(d[2:6])) for d in dump[n]['dets']]
    used = set(); diffs = []
    for a in sorted(app, key=lambda d: -d['score']):
        best, bi = 0, None
        for i, p in enumerate(py):
            if i in used or p['lab'] != a['lab']: continue
            v = C.ref.iou(a['box'], p['box'])
            if v > best: best, bi = v, i
        if bi is not None and best >= 0.7: used.add(bi); diffs.append(abs(a['score'] - py[bi]['score']))
        elif a['score'] >= THR + 0.1: far.append((n, 'app-only', a['lab'], round(a['score'], 2)))
    far += [(n, 'python-only', p['lab'], round(p['score'], 2)) for i, p in enumerate(py) if i not in used and p['score'] >= THR + 0.1]
    nmatch += len(diffs); napp += len(app); npy += len(py)
    tot += 1; ok_imgs += (len(diffs) == len(app) == len(py)); maxd = max([maxd] + diffs)
print(f'{tot} images | app {napp} dets, python {npy} dets, matched {nmatch} (same label, IoU>=0.7) | images fully identical: {ok_imgs}')
print(f'max score diff on matched: {maxd:.3f} | unmatched but clearly above threshold (score >= thr+0.1): {len(far)}')
for r in far[:10]: print(' ', r)
