"""Timing, tables and result images from the cache + results.json.
python -I tool/eval/compare/report.py   (env MODELS CACHE OUT(results.json) PICS(output dir))"""
import sys, os, json, time, statistics
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..'))
from PIL import Image, ImageDraw, ImageFont
import compare as C, models
from compare import ALL_MODELS

PICS = os.environ.get('PICS', 'pics'); os.makedirs(PICS, exist_ok=True)
R = json.load(open(os.environ.get('OUT', 'results.json')))
NAMES = {'ssd_v1': 'SSD MobileNet v1 (current)', 'ssdlite_v3': 'SSD MobileNetV3-large', 'effdet_lite2': 'EfficientDet-Lite2 (int8)',
         'yolox_tiny': 'YOLOX-Tiny', 'yolox_s': 'YOLOX-S', 'dfine_s_o365': 'D-FINE-S Objects365'}
FILES = {'ssd_v1': os.path.join(C.ref.ROOT, 'assets', 'camera', 'ssd_mobilenet.tflite'), 'ssdlite_v3': 'ssd_mnv3.tflite',
         'effdet_lite2': 'efficientdet_lite2_int8.tflite', 'yolox_tiny': 'yolox_tiny.onnx', 'yolox_s': 'yolox_s.onnx',
         'dfine_s_o365': 'dfine_s_obj365_model.onnx'}
M = os.environ['MODELS']


def best_cfg(mn):
    p, t = R[mn]['plain'], R[mn]['tiled']
    return ('tiled', t) if t['dev']['f1'] >= p['dev']['f1'] else ('plain', p)


def timing():
    im = C.load(os.path.join(C.IMG, 'coco_000000039769.jpg')); out = {}
    for mn in ALL_MODELS:
        m = models.build(mn); m.run(im); ts = []
        for _ in range(15):
            t = time.perf_counter(); m.run(im); ts.append((time.perf_counter() - t) * 1000)
        p = FILES[mn] if os.path.isabs(FILES[mn]) else os.path.join(M, FILES[mn])
        out[mn] = dict(ms=round(statistics.median(ts)), mb=round(os.path.getsize(p) / 1e6, 1))
        print(mn, out[mn], flush=True)
    json.dump(out, open(os.path.join(PICS, 'timing.json'), 'w'))
    return out


def knows():
    """which of the nine words each model has a class for (native label sets)"""
    import json as j
    o365 = [v for v in j.load(open(os.path.join(M, 'dfine_cfg.json')))['id2label'].values()]
    coco = set(models.COCO80)
    want = {'glass': ['wine glass', 'Wine Glass'], 'cup': ['cup', 'Cup'], 'spoon': ['spoon', 'Spoon'], 'remote': ['remote', 'Remote'],
            'phone': ['cell phone', 'Cell Phone', 'Telephone'], 'key': ['Key'], 'book': ['book', 'Book'],
            'carpet': ['Carpet'], 'cabinet': ['Cabinet/shelf']}
    res = {}
    for k, ws in want.items():
        res[k] = dict(coco=any(w in coco for w in ws), o365=any(w in o365 for w in ws))
    return res


def draw(im, dets, title):
    im = im.copy(); d = ImageDraw.Draw(im); W, H = im.size
    f = ImageFont.load_default(size=max(12, W // 40))
    for x in dets:
        b = x['box']; c = (255, 140, 0) if x['cls'].startswith('x:') else (0, 200, 90)
        xy = (b[0] * W, b[1] * H, b[2] * W, b[3] * H); d.rectangle(xy, outline=c, width=max(2, W // 200))
        d.text((xy[0] + 3, xy[1] + 2), f"{x['lab']} {int(x['score'] * 100)}", fill=(255, 255, 255), font=f, stroke_width=2, stroke_fill=(0, 0, 0))
    d.rectangle((0, 0, W, f.size + 8), fill=(0, 0, 0)); d.text((4, 3), title, fill=(255, 255, 0), font=f)
    return im


def pics():
    cache = {mn: json.load(open(os.path.join(os.environ['CACHE'], mn + '.json'))) for mn in ALL_MODELS}
    imgs = {'two_cats': 'coco_000000039769.jpg', 'my_photo': 'my_photo.jpg'}
    for tag, fn in imgs.items():
        im = C.load(os.path.join(C.IMG, fn)); im.thumbnail((640, 640)); tiles = []
        for mn in ALL_MODELS:
            k, r = best_cfg(mn)
            ds = C.process(mn, cache[mn][fn], r['thr'], r['tile_thr'] or r['thr'], k == 'tiled')
            t = draw(im, ds, f"{NAMES[mn]} [{k}, thr {r['thr']}]"); tiles.append(t); t.save(os.path.join(PICS, f'{tag}_{mn}.jpg'), quality=88)
        w, h = tiles[0].size; S = Image.new('RGB', (w * 3, h * 2))
        for i, t in enumerate(tiles): S.paste(t, ((i % 3) * w, (i // 3) * h))
        S.save(os.path.join(PICS, f'{tag}_all.jpg'), quality=85)


if __name__ == '__main__':
    what = sys.argv[1:] or ['timing', 'knows', 'pics']
    if 'timing' in what: timing()
    if 'knows' in what: print(json.dumps(knows()))
    if 'pics' in what: pics()
