# Builds the ground-truth file for test_images/: COCO human annotations (COCO photos),
# hand-written boxes for the user's own photo, and synthetic "nothing here" images.
import json, os, sys, hashlib
import numpy as np
from PIL import Image
import pillow_avif  # noqa
d = sys.argv[1]
gt = json.load(open(os.path.join(d, '_coco_gt.json')))
# synthetic images: no object may be reported
w, h = 640, 480
x = np.linspace(0, 1, w)[None, :]; y = np.linspace(0, 1, h)[:, None]
X = np.broadcast_to(x, (h, w)); Y = np.broadcast_to(y, (h, w))
g = np.stack([X * 255, (1 - Y) * 200 + 20, (X + Y) * 120], -1).clip(0, 255).astype("uint8")
Image.fromarray(g).save(os.path.join(d, 'synthetic_gradient.jpg'), quality=92)
Image.fromarray(np.full((h, w, 3), 128, 'uint8')).save(os.path.join(d, 'synthetic_flat.jpg'), quality=92)
gt['synthetic_gradient.jpg'] = []
gt['synthetic_flat.jpg'] = []
# user's photo (740x493): boxes by eye. phone is a retro handset: not clearly a "cell phone" -> optional.
gt['my_photo.jpg'] = [
    {'cls': 'potted plant', 'bbox': [105, 118, 105, 260], 'area': 105 * 260},
    {'cls': 'donut', 'bbox': [476, 270, 100, 52], 'area': 5200},
    {'cls': 'book', 'bbox': [65, 372, 318, 121], 'area': 38000},
    {'cls': 'dining table', 'bbox': [0, 230, 740, 263], 'area': 190000},
    {'cls': 'cell phone', 'bbox': [380, 318, 246, 96], 'area': 23000, 'optional': True},
]
# optional extra truth notes
gt['coco_000000039769.jpg'] = [g for g in gt['coco_000000039769.jpg']]
holdout = sorted([f for f in gt if f.startswith('coco_') and f != 'coco_000000039769.jpg'],
                 key=lambda f: hashlib.sha1(f.encode()).hexdigest())[:10]
json.dump({'gt': gt, 'holdout': holdout}, open(os.path.join(d, '_truth.json'), 'w'), indent=1)
print(len(gt), 'images,', len(holdout), 'holdout')
