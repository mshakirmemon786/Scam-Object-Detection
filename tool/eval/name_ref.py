"""Python reference for MobileNet, on the same 224x224 pixels as the app.

  python tool/eval/name_ref.py make <out_dir>        writes the parity PNGs
  python tool/eval/name_ref.py compare <out_dir> <app_log>
Needs ai-edge-litert, numpy, pillow."""
import glob, json, os, sys
import numpy as np
from PIL import Image
from ai_edge_litert.interpreter import Interpreter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ref import CAM, IMG, load_upright

NAMES = ['extra/new_fan1.jpg', 'extra/new_fan2.jpg', 'extra/new_printer1.jpg',
         'extra/new_printer2.jpg', 'extra/new_printer3.jpg', 'extra/new_hand1.jpg',
         'extra/new_hand2.jpg', 'coco_000000039769.jpg']
LABELS = [l.strip() for l in open(os.path.join(CAM, 'mobilenet_v1_1.0_224.txt'))]


def top3(it, rgb, mean, std):
    x = (np.asarray(rgb, np.float32) - mean) / std
    it.set_tensor(it.get_input_details()[0]['index'], x[None].astype(np.float32))
    it.invoke()
    p = it.get_tensor(it.get_output_details()[0]['index'])[0]
    return [(LABELS[i], float(p[i])) for i in np.argsort(-p)[:3]]


if __name__ == '__main__':
    mode, out = sys.argv[1], sys.argv[2]
    if mode == 'make':
        os.makedirs(out, exist_ok=True)
        for n in NAMES:
            png = os.path.basename(n).replace('.jpg', '.png')
            load_upright(os.path.join(IMG, n)).resize((224, 224), Image.BILINEAR).save(os.path.join(out, png))
        print(len(NAMES), 'written')
    else:
        it = Interpreter(model_path=os.path.join(CAM, 'mobilenet_v1_1.0_224.tflite'), num_threads=4)
        it.allocate_tensors()
        app = {}
        for line in open(sys.argv[3], encoding='utf-8', errors='replace'):
            if 'DUMP {' in line:
                d = json.loads(line[line.index('DUMP ') + 5:])
                if 'parity' in d:
                    app[d['parity']] = d['top']
        worst = 0.0
        for f in sorted(glob.glob(os.path.join(out, '*.png'))):
            n = os.path.basename(f)
            rgb = Image.open(f).convert('RGB')
            ref = top3(it, rgb, 127.5, 127.5)
            old = top3(it, rgb, 117.0, 1.0)
            a = app[n]
            diff = max(abs(x[1] - y[1]) for x, y in zip(ref, a))
            same = [x[0] for x in ref] == [x[0] for x in a]
            worst = max(worst, diff)
            fmt = lambda t: f'{t[0][0]} {t[0][1]:.3f}'
            print(f'{n:28s} old-scaling: {fmt(old):26s} app: {fmt(a):24s} python: {fmt(ref):24s} top3 same={same} diff={diff:.4f}')
        print('largest probability difference:', round(worst, 5))
