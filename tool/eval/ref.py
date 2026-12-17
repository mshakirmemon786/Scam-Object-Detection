"""Independent Python reference of the app's detection pipeline + scoring.
Run with: python -I tool/eval/ref.py   (uses ai-edge-litert, numpy, pillow)"""
import json, os, sys, math
import numpy as np
from PIL import Image, ImageOps
from ai_edge_litert.interpreter import Interpreter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
CAM = os.path.join(ROOT, 'assets', 'camera')
IMG = os.path.join(ROOT, 'test_images')
SSD_LABELS = [l.strip() for l in open(os.path.join(CAM, 'ssd_mobilenet.txt'))]
YOLO_LABELS = [l.strip() for l in open(os.path.join(CAM, 'yolov2_tiny.txt'))]
PRETTY = {'motorbike': 'motorcycle', 'aeroplane': 'airplane', 'pottedplant': 'potted plant',
          'diningtable': 'dining table', 'tvmonitor': 'tv', 'sofa': 'couch'}
pretty = lambda s: PRETTY.get(s, s)


def load_upright(path):
    im = Image.open(path)
    im = ImageOps.exif_transpose(im)
    return im.convert('RGB')


_ssd = None
_yolo = None


def ssd_model():
    global _ssd
    if _ssd is None:
        _ssd = Interpreter(model_path=os.path.join(CAM, 'ssd_mobilenet.tflite'), num_threads=4)
        _ssd.allocate_tensors()
    return _ssd


def yolo_model():
    global _yolo
    if _yolo is None:
        _yolo = Interpreter(model_path=os.path.join(CAM, 'yolov2_tiny.tflite'), num_threads=4)
        _yolo.allocate_tensors()
    return _yolo


def ssd_run(im, resize='stretch', order='RGB'):
    """Raw model output: up to 10 detections (model-side NMS). box = x0,y0,x1,y1 normalised."""
    it = ssd_model()
    x = np.asarray(im.resize((300, 300), Image.BILINEAR), dtype=np.uint8)
    if order == 'BGR':
        x = x[..., ::-1]
    it.set_tensor(it.get_input_details()[0]['index'], x[None])
    it.invoke()
    o = it.get_output_details()
    boxes = it.get_tensor(o[0]['index'])[0]
    cls = it.get_tensor(o[1]['index'])[0]
    sc = it.get_tensor(o[2]['index'])[0]
    n = int(it.get_tensor(o[3]['index'])[0])
    out = []
    for i in range(n):
        y0, x0, y1, x1 = np.clip(boxes[i], 0, 1)
        out.append(dict(cls=pretty(SSD_LABELS[int(round(cls[i])) + 1]), score=float(sc[i]),
                        box=(float(x0), float(y0), float(x1), float(y1))))
    return out


ANCH = [0.57273, 0.677385, 1.87446, 2.06253, 3.33843, 5.47434, 7.88282, 3.52778, 9.77052, 9.16828]


def yolo_run(im, thr=0.1):
    """Pre-NMS candidates above thr (score = class prob * objectness), best class per anchor."""
    it = yolo_model()
    x = np.asarray(im.resize((416, 416), Image.BILINEAR), dtype=np.float32) / 255.0
    it.set_tensor(it.get_input_details()[0]['index'], x[None])
    it.invoke()
    out = it.get_tensor(it.get_output_details()[0]['index'])[0].reshape(13, 13, 5, 85)
    sig = lambda v: 1 / (1 + np.exp(-v))
    res = []
    for gy in range(13):
        for gx in range(13):
            for b in range(5):
                v = out[gy, gx, b]
                conf = sig(v[4])
                p = np.exp(v[5:] - v[5:].max()); p /= p.sum()
                c = int(p.argmax()); s = float(p[c] * conf)
                if s <= thr:
                    continue
                cx = (gx + sig(v[0])) / 13; cy = (gy + sig(v[1])) / 13
                w = math.exp(v[2]) * ANCH[2 * b] / 13; h = math.exp(v[3]) * ANCH[2 * b + 1] / 13
                res.append(dict(cls=pretty(YOLO_LABELS[c]), score=s,
                                box=(max(0, cx - w / 2), max(0, cy - h / 2), min(1, cx + w / 2), min(1, cy + h / 2))))
    return res


def iou(a, b):
    iw = max(0, min(a[2], b[2]) - max(a[0], b[0])); ih = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    i = iw * ih
    u = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - i
    return i / u if u > 0 else 0


def nms(dets, thr=0.5, per_class=True):
    dets = sorted(dets, key=lambda d: -d['score'])
    keep = []
    for d in dets:
        if any((not per_class or k['cls'] == d['cls']) and iou(k['box'], d['box']) > thr for k in keep):
            continue
        keep.append(d)
    return keep


# ----------------------------------------------------------------- scoring
MIN_AREA = 24 * 24


def truth_for(name, truth, size):
    """-> (required, ignore) lists of (cls, box normalised x0,y0,x1,y1)."""
    W, H = size
    req, ign = [], []
    for g in truth['gt'][name]:
        x, y, w, h = g['bbox']
        b = (x / W, y / H, (x + w) / W, (y + h) / H)
        (ign if g.get('optional') or g['area'] < MIN_AREA else req).append((g['cls'], b))
    return req, ign


def score_image(dets, req, ign, iou_thr=0.4):
    """correct = detection matches a required truth (same class, IoU>=thr, one-to-one);
    wrong = detection matching nothing (ignored/optional truths do not count as wrong);
    missed = required truth with no detection."""
    used = set(); tp = 0; wrong = []
    for d in sorted(dets, key=lambda d: -d['score']):
        best, bi = 0, None
        for i, (c, b) in enumerate(req):
            if i in used or c != d['cls']:
                continue
            v = iou(d['box'], b)
            if v > best:
                best, bi = v, i
        if bi is not None and best >= iou_thr:
            used.add(bi); tp += 1; continue
        if any(c == d['cls'] and iou(d['box'], b) >= iou_thr for c, b in ign):
            continue
        wrong.append(d)
    missed = [req[i] for i in range(len(req)) if i not in used]
    return tp, wrong, missed


def evaluate(run, names, truth, verbose=False):
    T = F = M = 0; per = {}
    for n in names:
        im = load_upright(os.path.join(IMG, n))
        dets = run(im)
        req, ign = truth_for(n, truth, im.size)
        tp, wrong, missed = score_image(dets, req, ign)
        T += tp; F += len(wrong); M += len(missed)
        per[n] = (tp, [(w['cls'], round(w['score'], 2)) for w in wrong], [m[0] for m in missed], dets)
    return T, F, M, per


def load_truth():
    return json.load(open(os.path.join(IMG, '_truth.json')))


def split(truth):
    allnames = sorted(truth['gt'])
    hold = set(truth['holdout'])
    return [n for n in allnames if n not in hold], sorted(hold)


def fmt(T, F, M):
    p = T / (T + F) if T + F else 0; r = T / (T + M) if T + M else 0
    f = 2 * p * r / (p + r) if p + r else 0
    return f'correct={T} wrong={F} missed={M}  precision={p:.2f} recall={r:.2f} F1={f:.2f}'


if __name__ == '__main__':
    truth = load_truth(); dev, hold = split(truth)
    # BASELINE = what the app does today (gallery): SSD thr 0.1, max 1 per class
    def base(im):
        seen = set(); out = []
        for d in ssd_run(im):
            if d['score'] < 0.1 or d['cls'] in seen: continue
            seen.add(d['cls']); out.append(d)
        return out
    for nm, names in (('DEV(%d)' % len(dev), dev), ('HOLDOUT(%d)' % len(hold), hold)):
        T, F, M, per = evaluate(base, names, truth)
        print('baseline SSD', nm, fmt(T, F, M))
