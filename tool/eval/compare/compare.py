"""Compare detectors on the same test set with the same scoring and the same post-processing.
  python -I tool/eval/compare/compare.py cache <model>...   # run each model once on every image (+ 2x2 tiles), save raw detections
  python -I tool/eval/compare/compare.py eval  <model>...   # tune thresholds on DEV only, then report DEV / HOLDOUT / EXTRA
Env: MODELS=<dir with model files>  CACHE=<dir for cache json>  OUT=<results.json path>"""
import sys, os, json, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..'))
import numpy as np
from PIL import Image, ImageOps
import ref                       # truth_for / load_truth / split / iou  (same scoring as before)
from steps import dedupe, cross, TILE_AREA, TILE_FRAC, EDGE

IMG = ref.IMG
EXTRA = os.path.join(IMG, 'extra')
CACHE = os.environ.get('CACHE', 'cache')
THRS = [round(0.15 + 0.05 * i, 2) for i in range(14)]          # 0.15 .. 0.80
TILE_ADD = [0.0, 0.1, 0.2]                                       # tile threshold = thr + add

# ---- Objects365 label -> COCO name (only so the COCO-labelled test set can score D-FINE; unmapped = ignored in main set)
O2C = {'Person': 'person', 'Bicycle': 'bicycle', 'Car': 'car', 'SUV': 'car', 'Van': 'car', 'Sports Car': 'car',
       'Motorcycle': 'motorcycle', 'Airplane': 'airplane', 'Bus': 'bus', 'Train': 'train', 'Truck': 'truck',
       'Pickup Truck': 'truck', 'Heavy Truck': 'truck', 'Boat': 'boat', 'Sailboat': 'boat', 'Traffic Light': 'traffic light',
       'Fire Hydrant': 'fire hydrant', 'Stop Sign': 'stop sign', 'Parking meter': 'parking meter', 'Bench': 'bench',
       'Wild Bird': 'bird', 'Cat': 'cat', 'Dog': 'dog', 'Horse': 'horse', 'Sheep': 'sheep', 'Cow': 'cow',
       'Elephant': 'elephant', 'Bear': 'bear', 'Zebra': 'zebra', 'Giraffe': 'giraffe', 'Backpack': 'backpack',
       'Umbrella': 'umbrella', 'Handbag/Satchel': 'handbag', 'Tie': 'tie', 'Luggage': 'suitcase', 'Frisbee': 'frisbee',
       'Skiboard': 'skis', 'Snowboard': 'snowboard', 'Other Balls': 'sports ball', 'Soccer': 'sports ball',
       'Basketball': 'sports ball', 'Kite': 'kite', 'Baseball Bat': 'baseball bat', 'Baseball Glove': 'baseball glove',
       'Skateboard': 'skateboard', 'Surfboard': 'surfboard', 'Tennis Racket': 'tennis racket', 'Bottle': 'bottle',
       'Wine Glass': 'wine glass', 'Cup': 'cup', 'Fork': 'fork', 'Knife': 'knife', 'Spoon': 'spoon', 'Bowl/Basin': 'bowl',
       'Banana': 'banana', 'Apple': 'apple', 'Sandwich': 'sandwich', 'Orange/Tangerine': 'orange', 'Broccoli': 'broccoli',
       'Carrot': 'carrot', 'Hot dog': 'hot dog', 'Pizza': 'pizza', 'Donut': 'donut', 'Cake': 'cake', 'Chair': 'chair',
       'Couch': 'couch', 'Potted Plant': 'potted plant', 'Bed': 'bed', 'Dinning Table': 'dining table', 'Toilet': 'toilet',
       'Monitor/TV': 'tv', 'Laptop': 'laptop', 'Mouse': 'mouse', 'Remote': 'remote', 'Keyboard': 'keyboard',
       'Cell Phone': 'cell phone', 'Microwave': 'microwave', 'Oven': 'oven', 'Toaster': 'toaster', 'Sink': 'sink',
       'Refrigerator': 'refrigerator', 'Book': 'book', 'Clock': 'clock', 'Vase': 'vase', 'Scissors': 'scissors',
       'Stuffed Toy': 'teddy bear', 'Hair Dryer': 'hair drier', 'Toothbrush': 'toothbrush'}
# ---- the seven "everyday" concepts of the extra photos (native label -> concept)
CONCEPT = {'cup': 'glass', 'wine glass': 'glass', 'cell phone': 'phone', 'telephone': 'phone', 'remote': 'remote',
           'spoon': 'spoon', 'cabinet/shelf': 'cabinet', 'carpet': 'carpet', 'key': 'key'}
ALL_MODELS = ['ssd_v1', 'ssdlite_v3', 'effdet_lite2', 'yolox_tiny', 'yolox_s', 'dfine_s_o365']
OBJ365 = {'dfine_s_o365'}


def load(path):
    return ImageOps.exif_transpose(Image.open(path)).convert('RGB')


def image_list():
    truth = ref.load_truth(); dev, hold = ref.split(truth)
    extra = sorted(json.load(open(os.path.join(EXTRA, '_extra_truth.json'))))
    return truth, dev, hold, extra


def tiles_for(model, im):
    W, H = im.size; tw, th = int(W * TILE_FRAC), int(H * TILE_FRAC); out = []
    for x0 in (0, W - tw):
        for y0 in (0, H - th):
            for d in model.run(im.crop((x0, y0, x0 + tw, y0 + th))):
                b = d['box']
                if (b[0] < EDGE and x0 > 0) or (b[1] < EDGE and y0 > 0) or (b[2] > 1 - EDGE and x0 + tw < W) or (b[3] > 1 - EDGE and y0 + th < H): continue
                nb = ((x0 + b[0] * tw) / W, (y0 + b[1] * th) / H, (x0 + b[2] * tw) / W, (y0 + b[3] * th) / H)
                if (nb[2] - nb[0]) * (nb[3] - nb[1]) > TILE_AREA: continue
                out.append(dict(d, box=nb))
    return out


def do_cache(names):
    import models
    truth, dev, hold, extra = image_list()
    os.makedirs(CACHE, exist_ok=True)
    for mn in names:
        m = models.build(mn); res = {}
        t0 = time.time()
        for sub, files in (('', dev + hold), ('extra', extra)):
            for f in files:
                im = load(os.path.join(IMG, sub, f))
                res[f] = dict(size=im.size, full=m.run(im), tiles=tiles_for(m, im))
        json.dump(res, open(os.path.join(CACHE, mn + '.json'), 'w'))
        print(mn, 'cached', len(res), 'images', f'{time.time() - t0:.0f}s', flush=True)


# ----------------------------------------------------------------------------- post-processing + scoring
def process(mn, rec, thr, tile_thr, use_tiles):
    ds = [dict(d) for d in rec['full'] if d['score'] >= thr]
    if use_tiles:
        ds += [dict(d) for d in rec['tiles'] if d['score'] >= max(tile_thr, thr)]
    out = []
    for d in ds:
        c = O2C.get(d['lab']) if mn in OBJ365 else d['lab']
        d['cls'] = c if c else 'x:' + d['lab'].lower()
        out.append(d)
    return cross(dedupe(out))


def score_main(dets, req, ign, W, H, small_px=64 * 64, iou_thr=0.4):
    """as ref.score_image, but also returns per-truth hit flags (for small-object recall)."""
    dets = [d for d in dets if not d['cls'].startswith('x:')]
    used = set(); wrong = 0
    for d in sorted(dets, key=lambda d: -d['score']):
        best, bi = 0, None
        for i, (c, b) in enumerate(req):
            if i in used or c != d['cls']: continue
            v = ref.iou(d['box'], b)
            if v > best: best, bi = v, i
        if bi is not None and best >= iou_thr: used.add(bi); continue
        if any(c == d['cls'] and ref.iou(d['box'], b) >= iou_thr for c, b in ign): continue
        wrong += 1
    small = [(i in used) for i, (c, b) in enumerate(req) if (b[2] - b[0]) * W * (b[3] - b[1]) * H < small_px]
    return len(used), wrong, len(req) - len(used), sum(small), len(small)


def f1(T, F, M):
    p = T / (T + F) if T + F else 0; r = T / (T + M) if T + M else 0
    return 2 * p * r / (p + r) if p + r else 0


def eval_set(mn, cache, truth, names, thr, tile_thr, use_tiles):
    T = F = M = ST = SN = 0; empty_fp = 0
    for n in names:
        rec = cache[n]; W, H = rec['size']
        req, ign = ref.truth_for(n, truth, (W, H))
        dets = process(mn, rec, thr, tile_thr, use_tiles)
        t, w, m, st, sn = score_main(dets, req, ign, W, H)
        T += t; F += w; M += m; ST += st; SN += sn
    return dict(T=T, F=F, M=M, f1=round(f1(T, F, M), 4), small_hit=ST, small_n=SN,
                precision=round(T / (T + F), 3) if T + F else 0, recall=round(T / (T + M), 3) if T + M else 0)


def tune(mn, cache, truth, dev, use_tiles):
    best = None
    for thr in THRS:
        for add in (TILE_ADD if use_tiles else [0.0]):
            r = eval_set(mn, cache, truth, dev, thr, thr + add, use_tiles)
            key = (r['f1'], thr)       # ties -> higher threshold (fewer false alarms)
            if best is None or key > best[0]: best = (key, thr, thr + add, r)
    return best[1], best[2]


def eval_extra(mn, cache, extra, ex_truth, thr, tile_thr, use_tiles):
    per = {}; falses = 0
    for f in extra:
        rec = cache[f]
        dets = [d for d in process(mn, rec, thr, tile_thr, use_tiles) if CONCEPT.get(d['lab'].lower())]
        for d in dets: d['con'] = CONCEPT[d['lab'].lower()]
        used = set(); usedl = set()
        for i, t in enumerate(ex_truth[f]):
            for d in sorted(dets, key=lambda d: -d['score']):
                if d['con'] == t['cls'] and ref.iou(d['box'], t['box']) >= 0.4: used.add(i); break
            for d in sorted(dets, key=lambda d: -d['score']):
                if d['con'] == t['cls'] and ref.iou(d['box'], t['box']) >= 0.2: usedl.add(i); break
        tcon = {t['cls'] for t in ex_truth[f]}
        falses += sum(1 for d in dets if not any(d['con'] == t['cls'] and ref.iou(d['box'], t['box']) >= 0.2 for t in ex_truth[f]))
        for i, t in enumerate(ex_truth[f]):
            p = per.setdefault(t['cls'], [0, 0, 0]); p[0] += 1; p[1] += i in used; p[2] += i in usedl
    return dict(per_concept={k: dict(n=v[0], found_iou40=v[1], found_iou20=v[2]) for k, v in per.items()},
                n=sum(v[0] for v in per.values()), found40=sum(v[1] for v in per.values()),
                found20=sum(v[2] for v in per.values()), concept_false=falses)


def do_eval(names):
    truth, dev, hold, extra = image_list(); ex_truth = json.load(open(os.path.join(EXTRA, '_extra_truth.json')))
    out = {}
    for mn in names:
        cache = json.load(open(os.path.join(CACHE, mn + '.json'))); out[mn] = {}
        for tiles in (False, True):
            thr, tthr = tune(mn, cache, truth, dev, tiles)
            key = 'tiled' if tiles else 'plain'
            out[mn][key] = dict(thr=thr, tile_thr=tthr if tiles else None,
                                dev=eval_set(mn, cache, truth, dev, thr, tthr, tiles),
                                holdout=eval_set(mn, cache, truth, hold, thr, tthr, tiles),
                                extra=eval_extra(mn, cache, extra, ex_truth, thr, tthr, tiles))
            r = out[mn][key]
            print(mn.ljust(13), key.ljust(6), f"thr={thr} tile={tthr if tiles else '-'}",
                  'DEV', r['dev']['T'], r['dev']['F'], r['dev']['M'], r['dev']['f1'],
                  '| HOLD', r['holdout']['T'], r['holdout']['F'], r['holdout']['M'], r['holdout']['f1'],
                  '| EXTRA', f"{r['extra']['found40']}/{r['extra']['n']}", 'fp', r['extra']['concept_false'], flush=True)
    json.dump(out, open(os.environ.get('OUT', 'results.json'), 'w'), indent=1)


if __name__ == '__main__':
    cmd, names = sys.argv[1], (sys.argv[2:] or ALL_MODELS)
    {'cache': do_cache, 'eval': do_eval}[cmd](names)
