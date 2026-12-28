#!/usr/bin/env python3
"""Converts CC0 MakeHuman data (from the MPFB2 repository) into assets/human/human.bin
and bakes skin/eye/hair textures. Usage: build_human.py <mpfb2 data dir> <project dir>"""
import sys, json, gzip, os, struct
import numpy as np
from PIL import Image, ImageFilter

D, P = sys.argv[1], sys.argv[2]
V, VT, groups, g = [], [], {}, None
for l in open(f'{D}/3dobjs/base.obj'):
    p = l.split()
    if not p: continue
    if p[0] == 'v': V.append([float(x) for x in p[1:4]])
    elif p[0] == 'vt': VT.append([float(p[1]), 1.0 - float(p[2])])
    elif p[0] == 'g': g = p[1]; groups.setdefault(g, [])
    elif p[0] == 'f': groups[g].append([tuple(int(a) - 1 for a in c.split('/')[:2]) for c in p[1:]])
V = np.array(V, np.float32); VT = np.array(VT, np.float32); NV = len(V)

def tris(names):
    out = []
    for n in names:
        for f in groups[n]:
            for i in range(1, len(f) - 1):
                out.append((f[0], f[i], f[i + 1]))
    return out

PARTS = {'body': ['body'], 'eyes': ['helper-l-eye', 'helper-r-eye'],
         'teeth': ['helper-upper-teeth', 'helper-lower-teeth', 'helper-tongue'], 'skirt': ['helper-skirt']}

# ---- skeleton
rig = json.load(open(f'{D}/rigs/standard/rig.game_engine.json'))
bones = rig.get('bones', rig)
order = []
def add(n):
    if n in order: return
    par = bones[n]['parent']
    if par: add(par)
    order.append(n)
for n in bones: add(n)
def joint_verts(spec):
    if spec['strategy'] == 'CUBE':
        return sorted({i for f in groups[spec['cube_name']] for i, _ in f})
    if 'vertex_indices' in spec: return spec['vertex_indices']
    if 'vertex_index' in spec: return [spec['vertex_index']]
    raise ValueError(spec)
W = json.load(open(f'{D}/rigs/standard/weights.game_engine.json'))['weights']
infl = [[] for _ in range(NV)]
for name, lst in W.items():
    if name not in order: continue
    b = order.index(name)
    for i, w in lst: infl[i].append((w, b))
BI = np.zeros((NV, 4), np.uint8); BW = np.zeros((NV, 4), np.float32)
for i, l in enumerate(infl):
    l.sort(reverse=True); l = l[:4]
    s = sum(w for w, _ in l)
    if s <= 0: BW[i, 0] = 1; continue
    for k, (w, b) in enumerate(l): BI[i, k] = b; BW[i, k] = w / s

# ---- morph targets
def load(path):
    idx, d = [], []
    for l in gzip.open(path, 'rt'):
        p = l.split()
        if len(p) != 4 or p[0].startswith('#'): continue
        idx.append(int(p[0])); d.append([float(x) for x in p[1:]])
    return np.array(idx, np.int64), np.array(d, np.float32).reshape(-1, 3)
targets = {}
def tget(name, path, sign=1.0):
    f = f'{D}/targets/{path}.target.gz'
    if not os.path.exists(f): print('missing', path); return
    i, d = load(f)
    full = targets.setdefault(name, np.zeros((NV, 3), np.float32))
    np.add.at(full, i, d * sign)
for ge in ['female', 'male']:
    for age in ['young', 'old']:
        for wt in ['min', 'average', 'max']:
            tget(f'u_{ge}_{age}_{wt}', f'macrodetails/universal-{ge}-{age}-averagemuscle-{wt}weight')
        for race in ['african', 'asian', 'caucasian']:
            tget(f'r_{race}_{ge}_{age}', f'macrodetails/{race}-{ge}-{age}')
    for h in ['min', 'max']:
        tget(f'h_{ge}_{h}', f'macrodetails/height/{ge}-young-averagemuscle-averageweight-{h}height')
FEATURES = [('nose', 'nose/nose-scale-horiz'), ('nose_len', 'nose/nose-scale-vert'), ('nose_curve', ('nose/nose-curve-concave', 'nose/nose-curve-convex')),
    ('chin_w', 'chin/chin-width'), ('chin_h', 'chin/chin-height'), ('jaw', 'chin/chin-bones'), ('chin_p', 'chin/chin-prominent'),
    ('head_w', 'head/head-scale-horiz'), ('head_h', 'head/head-scale-vert'), ('head_fat', 'head/head-fat'),
    ('mouth_w', 'mouth/mouth-scale-horiz'), ('lip_u', 'mouth/mouth-upperlip-volume'), ('lip_l', 'mouth/mouth-lowerlip-volume'),
    ('cheek', 'cheek/l-cheek-volume'), ('cheek_r', 'cheek/r-cheek-volume'), ('cheekb', 'cheek/l-cheek-bones'), ('cheekb_r', 'cheek/r-cheek-bones'),
    ('eye', 'eyes/l-eye-scale'), ('eye_r', 'eyes/r-eye-scale'), ('brow', 'forehead/forehead-scale-vert'), ('ear', 'ears/l-ear-scale'), ('ear_r', 'ears/r-ear-scale')]
feature_names = []
for name, path in FEATURES:
    if isinstance(path, tuple): neg, pos = path
    else: neg, pos = path + '-decr', path + '-incr'
    before = len(targets)
    tget(name + '-', neg); tget(name + '+', pos)
    if len(targets) > before: feature_names.append(name)
for s in ['square', 'round', 'oval', 'triangular', 'diamond', 'rectangular']:
    tget(f'shape_{s}', f'head/head-{s}')
EXPR = {'blink': ['eye-left-closure', 'eye-right-closure'], 'talk': ['mouth-open'], 'smile': ['mouth-corner-puller'],
        'frown': ['mouth-depression'], 'worry': ['eyebrows-left-inner-up', 'eyebrows-right-inner-up'],
        'angry': ['eyebrows-left-down', 'eyebrows-right-down']}
for name, lst in EXPR.items():
    for t in lst:
        for race in ['caucasian', 'african', 'asian']:
            f = f'expression/units/{race}/{t}'
            if os.path.exists(f'{D}/targets/{f}.target.gz'):
                tget('x_' + name, f); break

# ---- write
blob = bytearray(); head = {'nv': NV, 'bones': [], 'parts': {}, 'targets': {}, 'features': feature_names}
def put(a):
    while len(blob) % 4: blob.append(0)
    o = len(blob); blob.extend(a.tobytes()); return [o, int(a.size)]
head['pos'] = put(V); head['bi'] = put(BI); head['bw'] = put(BW)
for n in order:
    head['bones'].append({'name': n, 'parent': order.index(bones[n]['parent']) if bones[n]['parent'] else -1,
                          'head': joint_verts(bones[n]['head']), 'tail': joint_verts(bones[n]['tail'])})
for pn, gs in PARTS.items():
    corner = {}; src = []; uv = []; idx = []
    for t in tris(gs):
        for c in t:
            if c not in corner:
                corner[c] = len(src); src.append(c[0]); uv.append(VT[c[1]])
            idx.append(corner[c])
    head['parts'][pn] = {'src': put(np.array(src, np.int32)), 'uv': put(np.array(uv, np.float32)), 'idx': put(np.array(idx, np.int32))}
for n, full in targets.items():
    nz = np.nonzero(np.abs(full).max(axis=1) > 0.0004)[0]
    head['targets'][n] = {'i': put(nz.astype(np.int32)), 'd': put(full[nz].astype(np.float32))}
hj = json.dumps(head, separators=(',', ':')).encode()
while (len(hj) + 4) % 4: hj += b' '
open(f'{P}/assets/human/human.bin', 'wb').write(struct.pack('<I', len(hj)) + hj + bytes(blob))
print('human.bin', (len(hj) + len(blob)) // 1024, 'KB,', len(order), 'bones,', len(targets), 'targets')

# ---- skin textures: paint in 3D, bake to UV
S = 1024
rng = np.random.default_rng(7)
def raster(part_tris, pos):
    img = np.full((S, S, 3), np.nan, np.float32)
    for t in part_tris:
        p = np.array([VT[c[1]] for c in t]) * S; q = pos[[c[0] for c in t]]
        x0, y0 = np.floor(p.min(0) - 1).astype(int); x1, y1 = np.ceil(p.max(0) + 1).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, S - 1), min(y1, S - 1)
        if x1 < x0 or y1 < y0: continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
        a, b, c = p
        den = (b[1]-c[1])*(a[0]-c[0]) + (c[0]-b[0])*(a[1]-c[1])
        if abs(den) < 1e-9: continue
        l1 = ((b[1]-c[1])*(xs-c[0]) + (c[0]-b[0])*(ys-c[1])) / den
        l2 = ((c[1]-a[1])*(xs-c[0]) + (a[0]-c[0])*(ys-c[1])) / den
        l3 = 1 - l1 - l2
        m = (l1 >= -.08) & (l2 >= -.08) & (l3 >= -.08)
        val = l1[..., None]*q[0] + l2[..., None]*q[1] + l3[..., None]*q[2]
        sub = img[y0:y1+1, x0:x1+1]; sub[m] = val[m]
    return img
# neutral young face used as the painting reference
ref = V + 0.5*(targets['u_male_young_average'] + targets['u_female_young_average'])
P3 = raster(tris(['body']), ref)
valid = ~np.isnan(P3[..., 0]); P3 = np.nan_to_num(P3, nan=999.0)
X, Y, Z = P3[..., 0], P3[..., 1], P3[..., 2]
def center(n): return ref[sorted({i for f in groups[n] for i, _ in f})].mean(0)
eyeL, eyeR = center('helper-l-eye'), center('helper-r-eye')

def noise3(scale, seed):
    r = np.random.default_rng(seed); tab = r.random(4096).astype(np.float32)
    q = P3 * scale; i = np.floor(q).astype(np.int64); f = (q - i).astype(np.float32); f = f*f*(3-2*f)
    def h(a, b, c): return tab[((a*73856093) ^ (b*19349663) ^ (c*83492791)) % 4096]
    ix, iy, iz = i[..., 0], i[..., 1], i[..., 2]; fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    def lerp(a, b, t): return a + (b-a)*t
    return lerp(lerp(lerp(h(ix, iy, iz), h(ix+1, iy, iz), fx), lerp(h(ix, iy+1, iz), h(ix+1, iy+1, iz), fx), fy),
                lerp(lerp(h(ix, iy, iz+1), h(ix+1, iy, iz+1), fx), lerp(h(ix, iy+1, iz+1), h(ix+1, iy+1, iz+1), fx), fy), fz)
n1, n2, n3, n4 = noise3(1.6, 1), noise3(6, 2), noise3(28, 3), noise3(75, 4)
def mask(name):
    return np.asarray(Image.open(f'{D}/textures/{name}').convert('L').resize((S, S)), np.float32) / 255.0
lips, nails = mask('mpfb_lips.jpg'), np.maximum(mask('mpfb_fingernails.jpg'), mask('mpfb_toenails.jpg'))
def soft(d, r): return np.clip(1.5 - d / r * 1.5, 0, 1)
def dist(c, sx=1.0, sy=1.0, sz=1.0): return np.sqrt(((X-c[0])*sx)**2 + ((Y-c[1])*sy)**2 + ((Z-c[2])*sz)**2)
mouth = center('helper-upper-teeth'); mouth[2] = 1.5; mouth[1] = 6.55

def paint(kind):
    old = 'old' in kind; male = not kind.startswith('female'); zombie = kind == 'zombie'
    c = np.ones((S, S, 3), np.float32) * np.array([0.80, 0.66, 0.57], np.float32)
    def blend(col, a): c[:] = c*(1-a[..., None]) + np.array(col, np.float32)*a[..., None]
    c *= (1 + (n1-.5)*.10 + (n2-.5)*.09 + (n3-.5)*.07 + (n4-.5)*.06)[..., None]
    blend((0.74, 0.46, 0.42), np.clip((n2-.55)*1.3, 0, 1)*.35)
    for e in (eyeL, eyeR):
        sgn = np.sign(e[0])
        blend((0.62, 0.42, 0.40), soft(dist((e[0], e[1]-.17, e[2]), 1, 2.2, 1), .30)*(.55 if old or zombie else .25))
        cheek = (e[0]*1.45, e[1]-.62, e[2]-.15)
        blend((0.78, 0.42, 0.40), soft(dist(cheek), .48)*(.10 if male else .22))
        # eyelid shade and lash line
        blend((0.55, 0.38, 0.33), soft(np.abs(dist((e[0], e[1], e[2]), 1, 1.9, .6)-.19), .07)*(Z > 1.0)*.45)
        blend((0.16, 0.10, 0.08), soft(np.abs(Y-(e[1]+.085-((X-e[0])**2)*2.2)), .028)*soft(np.abs(X-e[0]), .17)*(Z > 1.2)*(.55 if male else .85))
        # eyebrows
        arc = e[1] + .30 - ((X - e[0] - sgn*.05)**2)*1.15
        strands = np.clip((noise3(55, 11)-.25)*2.0, 0, 1)
        brow = soft(np.abs(Y-arc), .055 if male else .038) * soft(np.abs(X - e[0] - sgn*.03), .24) * (Z > 1.1)
        blend((0.40, 0.36, 0.33) if old else (0.20, 0.13, 0.09), np.clip(brow*(0.45+strands), 0, 1)*.9)
    blend((0.72, 0.46, 0.43), soft(dist((0, 6.98, 1.75)), .25)*.25)  # nose tip
    lipcol = (0.60, 0.33, 0.33) if male else (0.66, 0.24, 0.27)
    if old: lipcol = (0.64, 0.42, 0.40)
    blend(lipcol, lips*(.72 if male else .9))
    blend((0.82, 0.68, 0.66), nails*.45)
    if male and not zombie:
        jaw = soft(dist((0, 6.25, 1.15), .75, 1.0, .75), .62) * (Y < 6.92) * (Z > .35) * (1-lips)
        stub = np.clip((noise3(60, 5)-.42)*4, 0, 1)
        blend((0.33, 0.30, 0.30), jaw*(.12 + .30*stub))
    if old:
        wr = np.abs(noise3(5.5, 21) - .5)
        lines = np.clip(1 - wr*22, 0, 1) * soft(dist((0, 7.2, 1.0), .7, .7, 1), 1.5)
        c *= (1 - lines*.055)[..., None]
        for k in range(5):
            y = 7.62 + k*.11
            c *= (1 - soft(np.abs(Y - y - (n2-.5)*.06), .022)*soft(np.abs(X), .45)*(Z > 1.0)*.10)[..., None]
        for sx in (-1, 1):
            c *= (1 - soft(np.abs((X*sx) - (.19 + (6.95-Y)*.45)), .035)*(Y < 7.0)*(Y > 6.35)*(Z > 1.2)*.14)[..., None]
        blend((0.55, 0.38, 0.28), np.clip((noise3(9, 31)-.78)*5, 0, 1)*.28)
    if zombie:
        g = c.mean(axis=2, keepdims=True)
        c[:] = (g*.55 + c*.45) * np.array([0.84, 0.90, 0.80])
        veins = np.clip(1 - np.abs(noise3(3.2, 41)-.5)*24, 0, 1)*np.clip((noise3(.9, 42)-.35)*3, 0, 1)
        blend((0.22, 0.20, 0.33), veins*.7)
        blend((0.30, 0.10, 0.09), np.clip((noise3(2.1, 43)-.66)*7, 0, 1)*.85)
        blend((0.35, 0.36, 0.26), np.clip((noise3(1.1, 44)-.6)*3, 0, 1)*.6)
        for e in (eyeL, eyeR): blend((0.30, 0.18, 0.22), soft(dist(e, 1, 1.4, 1), .34)*.6)
        blend((0.33, 0.04, 0.03), soft(dist((.08, 6.42, 1.55)), .35)*(n2+.2))
    img = Image.fromarray((np.clip(c, 0, 1)*255).astype(np.uint8))
    img.save(f'{P}/assets/textures/skin_{kind}.jpg', quality=90)

for k in ['male', 'female', 'male_old', 'female_old', 'zombie']:
    paint(k); print('skin', k)

# ---- eye textures (iris placement found from the eye geometry)
EP = raster(tris(['helper-l-eye', 'helper-r-eye']), ref)
ev = ~np.isnan(EP[..., 0]); EP = np.nan_to_num(EP, nan=999.0)
for name, iris, blood in [('brown', (.30, .17, .09), 0), ('dark', (.13, .08, .06), 0), ('blue', (.28, .42, .55), 0),
                          ('green', (.30, .40, .24), 0), ('red', (.30, .17, .09), 1), ('zombie', (.78, .76, .55), 1)]:
    c = np.ones((S, S, 3), np.float32)*np.array([.86, .84, .82], np.float32)
    nz = rng.random((128, 128)).astype(np.float32)
    nzi = np.asarray(Image.fromarray((nz*255).astype(np.uint8)).resize((S, S), 3), np.float32)/255
    for e in (eyeL, eyeR):
        m = ev & (np.sign(EP[..., 0]) == np.sign(e[0]))
        front = EP[..., 2][m].max()
        r = np.sqrt((EP[..., 0]-e[0])**2 + (EP[..., 1]-e[1])**2)
        fm = m & (EP[..., 2] > e[2])
        ir = fm & (r < .068)
        c[ir] = np.array(iris, np.float32) * (0.7 + 0.6*nzi[ir])[:, None]
        c[fm & (r >= .060) & (r < .072)] *= .55
        c[fm & (r < .026)] = (.03, .02, .02)
        c[fm & (((EP[..., 0]-e[0]-.022)**2 + (EP[..., 1]-e[1]-.022)**2) < .00015)] = (1, 1, 1)
    if blood:
        vein = (np.abs(nzi - .5) < .03) & (c[..., 0] > .7)
        c[vein] = (.72, .16, .14)
        c[c[..., 0] > .7] *= (1.0, .80, .78)
    Image.fromarray((np.clip(c, 0, 1)*255).astype(np.uint8)).resize((512, 512), 1).save(f'{P}/assets/textures/eye_{name}.jpg', quality=92)

# ---- hair strand texture (tileable, tinted in game)
h = np.zeros((512, 512), np.float32)
for x in range(512):
    h[:, x] = rng.uniform(.45, 1.0)
h = h + np.asarray(Image.fromarray((rng.random((24, 256))*255).astype(np.uint8)).resize((512, 512), 3), np.float32)/255*.5 - .25
Image.fromarray((np.clip(h, 0, 1)*255).astype(np.uint8)).convert('RGB').save(f'{P}/assets/textures/hair.jpg', quality=90)
print('done')
