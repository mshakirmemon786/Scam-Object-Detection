# Picks ~38 COCO val2017 photos (licences: CC BY, CC BY-SA, no-known-copyright, US-Gov only)
# indoor/home/table scenes with several small objects. Ground truth = COCO human annotations.
import json, sys, urllib.request, os, hashlib
ann = json.load(open(sys.argv[1])); out = sys.argv[2]
cats = {c['id']: c['name'] for c in ann['categories']}
lic = {l['id']: l['name'] for l in ann['licenses']}
home = {'cup','bottle','bowl','book','laptop','remote','cell phone','chair','couch','dining table','potted plant','vase','clock','scissors','keyboard','mouse','tv','cat','dog','bed','fork','knife','spoon','wine glass','banana','apple','orange','toothbrush','teddy bear','sink','refrigerator','oven','microwave','toaster','handbag','backpack'}
by = {}
for a in ann['annotations']:
    if a['iscrowd']: continue
    by.setdefault(a['image_id'], []).append(a)
cand = []
for im in ann['images']:
    if im['license'] not in (4, 5, 7, 8): continue
    A = by.get(im['id'], []); 
    names = [cats[a['category_id']] for a in A]
    if not names or any(n not in home and n != 'person' for n in names) and sum(n in home for n in names) < 4: continue
    small = [a for a in A if cats[a['category_id']] in home and a['area'] < 0.02*im['width']*im['height']]
    kinds = len({n for n in names if n in home})
    if len(small) >= 4 and kinds >= 3: cand.append((len(small)+kinds, im['id']))
cand.sort(reverse=True)
chosen = [39769] + [i for _, i in cand[:80]]
# spread: take every 2nd to avoid near-duplicates of same photographer
chosen = [chosen[0]] + chosen[1::2][:37]
meta = {i['id']: i for i in ann['images']}
os.makedirs(out, exist_ok=True)
gt = {}; srcs = ['file,source_url,license,license_url']
for cid in chosen:
    im = meta[cid]; fn = f"coco_{cid:012d}.jpg"
    p = os.path.join(out, fn)
    if not os.path.exists(p): urllib.request.urlretrieve(im['coco_url'], p)
    gt[fn] = [{'cls': cats[a['category_id']], 'bbox': a['bbox'], 'area': a['area']} for a in by.get(cid, [])]
    srcs.append(f"{fn},{im['flickr_url']},{lic[im['license']]['name'] if isinstance(lic[im['license']],dict) else lic[im['license']]},{ [l['url'] for l in ann['licenses'] if l['id']==im['license']][0] }")
json.dump(gt, open(os.path.join(out, '_coco_gt.json'), 'w'))
open(os.path.join(out, 'SOURCES.csv'), 'w').write('\n'.join(srcs) + '\n')
print(len(chosen))
