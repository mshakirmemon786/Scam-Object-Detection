"""Before/after table: each fix added on top of the previous one (SSD MobileNet, gallery path).
python -I tool/eval/steps.py [--holdout]    (holdout = the 10 images kept for the final check)"""
import sys
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from ref import *

THR, TILE_THR, TILE_AREA, TILE_FRAC, EDGE = 0.5, 0.6, 0.10, 0.6, 0.02
MERGE_IOU, MERGE_IOS, CROSS_IOU = 0.5, 0.85, 0.7


def ios(a, b):
    iw = max(0, min(a[2], b[2]) - max(a[0], b[0])); ih = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    return iw * ih / max(1e-9, min((a[2] - a[0]) * (a[3] - a[1]), (b[2] - b[0]) * (b[3] - b[1])))


def one_per_class(ds, thr):
    seen = set(); out = []
    for d in ds:
        if d['score'] < thr or d['cls'] in seen: continue
        seen.add(d['cls']); out.append(d)
    return out


def dedupe(ds):
    keep = []
    for d in sorted(ds, key=lambda d: -d['score']):
        if any(k['cls'] == d['cls'] and (iou(k['box'], d['box']) > MERGE_IOU or ios(k['box'], d['box']) > MERGE_IOS) for k in keep): continue
        keep.append(d)
    return keep


def cross(ds):
    keep = []
    for d in sorted(ds, key=lambda d: -d['score']):
        if any(k['cls'] != d['cls'] and iou(k['box'], d['box']) >= CROSS_IOU for k in keep): continue
        keep.append(d)
    return keep


def tiled(im):
    W, H = im.size; tw, th = int(W * TILE_FRAC), int(H * TILE_FRAC); out = []
    for x0 in (0, W - tw):
        for y0 in (0, H - th):
            for d in ssd_run(im.crop((x0, y0, x0 + tw, y0 + th))):
                b = d['box']
                if (b[0] < EDGE and x0 > 0) or (b[1] < EDGE and y0 > 0) or (b[2] > 1 - EDGE and x0 + tw < W) or (b[3] > 1 - EDGE and y0 + th < H): continue
                nb = ((x0 + b[0] * tw) / W, (y0 + b[1] * th) / H, (x0 + b[2] * tw) / W, (y0 + b[3] * th) / H)
                if (nb[2] - nb[0]) * (nb[3] - nb[1]) > TILE_AREA or d['score'] < TILE_THR: continue
                out.append(dict(d, box=nb))
    return out


STEPS = [
    ('0 before: 1 per class, thr 0.1', lambda im, s: one_per_class(s, .1)),
    ('1 no 1-per-class limit (thr 0.1)', lambda im, s: [d for d in s if d['score'] >= .1]),
    ('2 + threshold 0.5', lambda im, s: [d for d in s if d['score'] >= THR]),
    ('3 + merge duplicates', lambda im, s: dedupe([d for d in s if d['score'] >= THR])),
    ('4 + stronger label wins on same area', lambda im, s: cross(dedupe([d for d in s if d['score'] >= THR]))),
    ('5 + tiled small-object pass (final)', lambda im, s: cross(dedupe([d for d in s if d['score'] >= THR] + tiled(im)))),
]

if __name__ == '__main__':
    truth = load_truth(); dev, hold = split(truth)
    names = hold if '--holdout' in sys.argv else dev
    print('set:', 'HOLDOUT' if '--holdout' in sys.argv else 'DEV', len(names), 'images')
    cache = {n: (load_upright(os.path.join(IMG, n))) for n in names}
    raw = {n: ssd_run(cache[n]) for n in names}
    for title, f in STEPS:
        T = F = M = 0
        for n in names:
            req, ign = truth_for(n, truth, cache[n].size)
            tp, w, m = score_image(f(cache[n], raw[n]), req, ign); T += tp; F += len(w); M += len(m)
        print(title.ljust(42), fmt(T, F, M))
    # must-check images
    final = STEPS[-1][1]
    for n in ('coco_000000039769.jpg', 'synthetic_gradient.jpg', 'synthetic_flat.jpg', 'my_photo.jpg'):
        im = load_upright(os.path.join(IMG, n)); r = ssd_run(im)
        print(n, 'BEFORE', [(d['cls'], round(d['score'], 2)) for d in STEPS[0][1](im, r)],
              '\n   AFTER ', [(d['cls'], round(d['score'], 2)) for d in final(im, r)])
