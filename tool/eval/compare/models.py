"""Model wrappers for the detector comparison. Each model: .run(PIL image) -> raw detections
[{'lab': native label, 'score': float, 'box': (x0,y0,x1,y1) normalised}] with a LOW score floor (0.05);
thresholds / merging / tiling are applied later, identically for every model.
Models dir: env MODELS (default ./models). Run python with -I."""
import os, json
import numpy as np
from PIL import Image

MODELS = os.environ.get('MODELS', 'models')
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
COCO91 = [l.strip() for l in open(os.path.join(ROOT, 'assets', 'camera', 'ssd_mobilenet.txt'))]
PRETTY = {'motorbike': 'motorcycle', 'aeroplane': 'airplane', 'pottedplant': 'potted plant',
          'diningtable': 'dining table', 'tvmonitor': 'tv', 'sofa': 'couch'}
COCO80 = ['person', 'bicycle', 'car', 'motorcycle', 'airplane', 'bus', 'train', 'truck', 'boat', 'traffic light',
          'fire hydrant', 'stop sign', 'parking meter', 'bench', 'bird', 'cat', 'dog', 'horse', 'sheep', 'cow',
          'elephant', 'bear', 'zebra', 'giraffe', 'backpack', 'umbrella', 'handbag', 'tie', 'suitcase', 'frisbee',
          'skis', 'snowboard', 'sports ball', 'kite', 'baseball bat', 'baseball glove', 'skateboard', 'surfboard',
          'tennis racket', 'bottle', 'wine glass', 'cup', 'fork', 'knife', 'spoon', 'bowl', 'banana', 'apple',
          'sandwich', 'orange', 'broccoli', 'carrot', 'hot dog', 'pizza', 'donut', 'cake', 'chair', 'couch',
          'potted plant', 'bed', 'dining table', 'toilet', 'tv', 'laptop', 'mouse', 'remote', 'keyboard', 'cell phone',
          'microwave', 'oven', 'toaster', 'sink', 'refrigerator', 'book', 'clock', 'vase', 'scissors', 'teddy bear',
          'hair drier', 'toothbrush']
FLOOR = 0.05


def _tf(path, threads=4):
    from ai_edge_litert.interpreter import Interpreter
    it = Interpreter(model_path=path, num_threads=threads)
    it.allocate_tensors()
    return it


def _resize(im, size, mode='stretch', fill=114):
    """-> (HxWx3 uint8, scale_x, scale_y): model px -> original px. mode 'letter' = aspect kept, top-left, padded."""
    W, H = im.size
    if mode == 'stretch':
        return np.asarray(im.resize((size[1], size[0]), Image.BILINEAR)), W / size[1], H / size[0]
    r = min(size[0] / H, size[1] / W)
    nw, nh = int(round(W * r)), int(round(H * r))
    canvas = np.full((size[0], size[1], 3), fill, np.uint8)
    canvas[:nh, :nw] = np.asarray(im.resize((nw, nh), Image.BILINEAR))
    return canvas, 1 / r, 1 / r


class TfliteNMS:
    """TFLite detector with in-graph NMS: boxes[n,4] (ymin,xmin,ymax,xmax), classes, scores, count."""
    def __init__(self, path, size, off=1, resize='stretch', box_px=False):
        self.it = _tf(path); self.size = size; self.off = off; self.resize = resize; self.box_px = box_px
        self.indt = self.it.get_input_details()[0]
        outs = self.it.get_output_details()
        self.ob = [o for o in outs if len(o['shape']) == 3][0]['index']
        two = [o['index'] for o in outs if len(o['shape']) == 2]
        self.o2 = two
        self.oc = [o['index'] for o in outs if len(o['shape']) == 1][0]

    def run(self, im):
        W, H = im.size
        x, sx, sy = _resize(im, self.size, self.resize)
        self.it.set_tensor(self.indt['index'], x.astype(self.indt['dtype'])[None]); self.it.invoke()
        g = lambda i: self.it.get_tensor(i)[0]
        boxes, a, b, n = g(self.ob), g(self.o2[0]), g(self.o2[1]), int(g(self.oc))
        isint = lambda v: bool(np.all(v[:n] == np.round(v[:n])))
        cls, sc = (b, a) if (isint(b) and not isint(a)) else (a, b)   # classes are integer-valued, scores are not
        out = []
        for i in range(n):
            if sc[i] < FLOOR: continue
            y0, x0, y1, x1 = boxes[i]
            if self.box_px:
                x0 *= sx / W; x1 *= sx / W; y0 *= sy / H; y1 *= sy / H
            lab = COCO91[int(round(cls[i])) + self.off]
            out.append(dict(lab=PRETTY.get(lab, lab), score=float(sc[i]),
                            box=tuple(float(np.clip(v, 0, 1)) for v in (x0, y0, x1, y1))))
        return out


def _iou(a, b):
    iw = max(0, min(a[2], b[2]) - max(a[0], b[0])); ih = max(0, min(a[3], b[3]) - max(a[1], b[1]))
    i = iw * ih
    u = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - i
    return i / u if u > 0 else 0


def _nms_per_class(dets, thr=0.45):
    keep = []
    for d in sorted(dets, key=lambda d: -d['score']):
        if any(k['lab'] == d['lab'] and _iou(k['box'], d['box']) > thr for k in keep): continue
        keep.append(d)
    return keep


def _ort(file):
    import onnxruntime as ort
    o = ort.SessionOptions(); o.intra_op_num_threads = 4
    return ort.InferenceSession(os.path.join(MODELS, file), o, providers=['CPUExecutionProvider'])


class Yolox:
    """Megvii YOLOX ONNX (raw head, decoded here). Letterbox 114, BGR, 0-255 (as in the official demo)."""
    def __init__(self, file, size):
        self.s = _ort(file); self.size = size
        g, st_ = [], []
        for st in (8, 16, 32):
            n = size // st
            yy, xx = np.meshgrid(np.arange(n), np.arange(n), indexing='ij')
            g.append(np.stack([xx, yy], -1).reshape(-1, 2)); st_.append(np.full((n * n, 1), st))
        self.grid = np.concatenate(g); self.strd = np.concatenate(st_).astype(np.float32)

    def run(self, im):
        W, H = im.size
        x, sx, sy = _resize(im, (self.size, self.size), 'letter', 114)
        x = np.ascontiguousarray(x[..., ::-1].transpose(2, 0, 1)[None].astype(np.float32))
        o = self.s.run(None, {'images': x})[0][0]
        xy = (o[:, :2] + self.grid) * self.strd; wh = np.exp(o[:, 2:4]) * self.strd
        x0 = (xy[:, 0] - wh[:, 0] / 2) * sx / W; x1 = (xy[:, 0] + wh[:, 0] / 2) * sx / W
        y0 = (xy[:, 1] - wh[:, 1] / 2) * sy / H; y1 = (xy[:, 1] + wh[:, 1] / 2) * sy / H
        sc = o[:, 4:5] * o[:, 5:]
        dets = [dict(lab=COCO80[c], score=float(sc[i, c]),
                     box=tuple(float(np.clip(v, 0, 1)) for v in (x0[i], y0[i], x1[i], y1[i])))
                for i, c in np.argwhere(sc > FLOOR)]
        return _nms_per_class(dets)


class Dfine:
    """D-FINE ONNX (set prediction, no NMS), Objects365 classes. Stretch to 640, /255, no mean/std (preprocessor_config.json)."""
    def __init__(self, file, size=640):
        self.s = _ort(file); self.size = size
        self.labels = json.load(open(os.path.join(MODELS, 'dfine_cfg.json')))['id2label']

    def run(self, im):
        x = np.asarray(im.resize((self.size, self.size), Image.BILINEAR), np.float32).transpose(2, 0, 1)[None] / 255.0
        logits, boxes = self.s.run(None, {'pixel_values': np.ascontiguousarray(x)})
        p = 1 / (1 + np.exp(-logits[0])); b = boxes[0]
        flat = p.reshape(-1); out = []
        for t in np.argsort(-flat)[:100]:
            if flat[t] < FLOOR: break
            q, c = divmod(int(t), p.shape[1])
            cx, cy, w, h = b[q]
            out.append(dict(lab=self.labels[str(c)], score=float(flat[t]),
                            box=tuple(float(np.clip(v, 0, 1)) for v in (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2))))
        return out


def build(name):
    m = lambda f: os.path.join(MODELS, f)
    t = {
        'ssd_v1': lambda: TfliteNMS(os.path.join(ROOT, 'assets', 'camera', 'ssd_mobilenet.tflite'), (300, 300)),
        'ssdlite_v3': lambda: TfliteNMS(m('ssd_mnv3.tflite'), (320, 320)),
        'effdet_lite2': lambda: TfliteNMS(m('efficientdet_lite2_int8.tflite'), (448, 448)),
        'yolox_tiny': lambda: Yolox('yolox_tiny.onnx', 416),
        'yolox_s': lambda: Yolox('yolox_s.onnx', 640),
        'dfine_s_o365': lambda: Dfine('dfine_s_obj365_model.onnx'),
    }
    return t[name]()
