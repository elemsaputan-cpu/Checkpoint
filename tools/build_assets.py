#!/usr/bin/env python3
"""Generates all original environment textures, decals, icon and audio. Usage: build_assets.py <project dir>"""
import sys, os, subprocess, wave, tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
P = sys.argv[1]; T = f'{P}/assets/textures'; A = f'{P}/assets/audio'
rng = np.random.default_rng(11)
S = 512

def vnoise(cells, seed, w=S, h=S):
    r = np.random.default_rng(seed)
    g = r.random((cells, cells)).astype(np.float32)
    x = np.arange(w)*cells/w; y = np.arange(h)*cells/h
    xi, yi = x.astype(int), y.astype(int); fx, fy = x-xi, y-yi
    fx, fy = fx*fx*(3-2*fx), fy*fy*(3-2*fy)
    a = g[np.ix_(yi % cells, xi % cells)]; b = g[np.ix_(yi % cells, (xi+1) % cells)]
    c = g[np.ix_((yi+1) % cells, xi % cells)]; d = g[np.ix_((yi+1) % cells, (xi+1) % cells)]
    return (a+(b-a)*fx)*(1-fy[:, None]) + (c+(d-c)*fx)*fy[:, None]

def fbm(base, seed, octs=5):
    out = 0; amp = .5
    for o in range(octs):
        out = out + vnoise(base << o, seed+o)*amp; amp *= .5
    return out/(1-.5**octs)

def save(name, rgb, height=None, strength=2.0):
    Image.fromarray((np.clip(rgb, 0, 1)*255).astype(np.uint8)).save(f'{T}/{name}.jpg', quality=88)
    if height is not None:
        dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))*strength
        dy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))*strength
        n = np.dstack([-dx, dy, np.ones_like(height)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
        Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).save(f'{T}/{name}_n.jpg', quality=90)

def col(c): return np.array(c, np.float32)/255

def concrete():
    a, b, c = fbm(4, 1), fbm(16, 7), vnoise(256, 3)
    base = col((150, 147, 140))*(0.75+.45*a+.15*(b-.5))[..., None]
    base *= (1-.25*((c > .82)))[..., None]
    stain = np.clip((fbm(3, 20)-.55)*4, 0, 1)
    base = base*(1-.3*stain[..., None])
    save('concrete', base, a*.6+b*.5+c*.2, 3)
def asphalt():
    a, c, d = fbm(4, 31), vnoise(200, 32), vnoise(400, 33)
    base = col((62, 62, 65))*(.8+.35*a+.45*(c-.5)+.3*(d-.5))[..., None]
    crack = np.clip(1-np.abs(fbm(5, 34)-.5)*60, 0, 1)*np.clip((fbm(3, 35)-.45)*4, 0, 1)
    base *= (1-.6*crack)[..., None]
    save('asphalt', base, c*.5+d*.4-crack, 2.5)
def wood():
    y, x = np.mgrid[0:S, 0:S]/S
    warp = fbm(4, 41)*.6
    grain = np.sin((x*14+warp*5)*np.pi*2)*.5+.5
    fine = vnoise(256, 43, S, S)
    fine = np.asarray(Image.fromarray((vnoise(128, 44)*255).astype(np.uint8)).resize((S, S*8), 3).crop((0, 0, S, S)), np.float32)/255
    base = col((116, 76, 45))*(.78+.3*grain**2+.3*(fine-.5)+.2*(fbm(3, 45)-.5))[..., None]
    save('wood', base, grain*.15+fine*.1, 1.5)
def metal():
    a = fbm(3, 51); s = np.asarray(Image.fromarray((vnoise(256, 52)*255).astype(np.uint8)).resize((S*6, S), 3).crop((0, 0, S, S)), np.float32)/255
    base = col((158, 162, 168))*(.82+.2*a+.14*(s-.5))[..., None]
    save('metal', base, s*.12+a*.1, 1)
def rust():
    a, b, c = fbm(4, 61), fbm(8, 62), vnoise(200, 63)
    m = np.clip((a-.46)*6, 0, 1)[..., None]
    base = col((92, 96, 92))*(.85+.3*b)[..., None]*(1-m) + col((124, 68, 38))*(.6+.8*b+.3*(c-.5))[..., None]*m
    save('rust', base, a+c*.25*m[..., 0], 2)
def plaster():
    a, c = fbm(3, 71), fbm(64, 72, 2)
    base = col((214, 208, 196))*(.9+.14*a+.07*(c-.5))[..., None]
    save('plaster', base, c*.3+a*.2, 2)
def brick():
    y, x = np.mgrid[0:S, 0:S]
    bh, bw = 64, 128
    row = y//bh; xo = (x + (row % 2)*bw//2) % S
    mortar = ((y % bh) < 7) | ((xo % bw) < 7)
    tone = rng.random((8, 4))[row % 8, (xo//bw) % 4]
    n = fbm(16, 81)
    base = col((142, 74, 56))*(.7+.45*tone+.4*(n-.5))[..., None]
    base[mortar] = col((168, 160, 148))*(.8+.4*n[mortar])[:, None]
    save('brick', base, (~mortar)*.9+n*.4, 3)
def fabric():
    y, x = np.mgrid[0:S, 0:S]
    weave = (np.sin(x*np.pi/2)*np.sin(y*np.pi/2))*.5+.5
    a = fbm(8, 91)
    base = np.ones((S, S, 3))*(.88+.1*weave+.14*(a-.5))[..., None]
    save('fabric', base, weave*.35+fbm(6, 92)*.9, 2.2)
def tiles():
    y, x = np.mgrid[0:S, 0:S]
    g = ((x % 128) < 3) | ((y % 128) < 3)
    t = rng.random((4, 4))[(y//128) % 4, (x//128) % 4]
    base = col((196, 200, 198))*(.88+.08*t+.12*(fbm(6, 95)-.5))[..., None]
    base[g] *= .6
    save('tiles', base, (~g)*.6, 2)
def ground():
    a, b, c = fbm(4, 101), fbm(24, 102), vnoise(220, 103)
    base = col((108, 94, 74))*(.65+.55*a+.35*(b-.5)+.3*(c-.5))[..., None]
    grass = np.clip((fbm(5, 104)-.55)*5, 0, 1)[..., None]
    base = base*(1-grass) + col((86, 92, 52))*(.6+.8*b)[..., None]*grass
    save('ground', base, b+c*.5, 3)

def bite():
    im = Image.new('RGBA', (256, 256), (0, 0, 0, 0))
    halo = Image.new('RGBA', (256, 256), (0, 0, 0, 0)); d = ImageDraw.Draw(halo)
    d.ellipse((34, 44, 222, 212), fill=(120, 34, 50, 170)); halo = halo.filter(ImageFilter.GaussianBlur(20)); im.alpha_composite(halo)
    d = ImageDraw.Draw(im)
    for cy, sg in [(128, -1), (128, 1)]:
        for k in range(9):
            a = (k-4)*.27
            x = 128+np.sin(a)*78; y = cy+sg*np.cos(a)*56
            r = 8 if abs(k-4) < 3 else 6
            d.ellipse((x-r, y-r*1.3, x+r, y+r*1.3), fill=(62, 4, 6, 255))
            d.ellipse((x-r*.5, y-r*.6, x+r*.5, y+r*.6), fill=(150, 18, 14, 255))
            if rng.random() > .5: d.line((x, y, x+rng.integers(-8, 8), y+rng.integers(20, 55)), fill=(100, 6, 6, 220), width=3)
    im.filter(ImageFilter.GaussianBlur(.8)).save(f'{T}/bite.png')
    im = Image.new('RGBA', (256, 256), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for k in range(3):
        x = 70+k*55
        pts = [(x+t*.25+rng.normal(0, 3), 40+t) for t in range(0, 180, 12)]
        d.line(pts, fill=(160, 60, 58, 200), width=11); d.line(pts, fill=(96, 14, 14, 255), width=4)
    im.filter(ImageFilter.GaussianBlur(1)).save(f'{T}/scratch.png')
    im = Image.new('RGBA', (256, 256), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    def branch(x, y, a, w, n):
        for _ in range(n):
            a += rng.normal(0, .35); nx, ny = x+np.cos(a)*11, y+np.sin(a)*11
            d.line((x, y, nx, ny), fill=(48, 26, 66, 235), width=max(1, int(w))); x, y = nx, ny; w *= .9
            if w > 2 and rng.random() < .22: branch(x, y, a+rng.choice([-.9, .9]), w*.7, n//2)
    for k in range(5): branch(128, 128, k*1.26, 6, 10)
    im.filter(ImageFilter.GaussianBlur(.9)).save(f'{T}/veins.png')
    im = Image.new('RGBA', (256, 256), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for _ in range(70):
        x, y = rng.normal(128, 45), rng.normal(128, 45); r = rng.uniform(3, 10)
        d.ellipse((x-r, y-r, x+r, y+r), fill=(178, 52, 56, 215)); d.ellipse((x-r*.35, y-r*.35, x+r*.35, y+r*.35), fill=(224, 130, 110, 230))
    im.filter(ImageFilter.GaussianBlur(1)).save(f'{T}/rash.png')

def icon():
    s = 432
    y, x = np.mgrid[0:s, 0:s]/s
    bg = col((16, 26, 40))*(1-y[..., None]) + col((44, 66, 92))*y[..., None]
    im = Image.fromarray((bg*255).astype(np.uint8)).convert('RGBA'); d = ImageDraw.Draw(im)
    d.polygon([(216, 60), (340, 108), (322, 262), (216, 368), (110, 262), (92, 108)], fill=(214, 170, 80, 255))
    d.polygon([(216, 84), (318, 124), (303, 252), (216, 340), (129, 252), (114, 124)], fill=(24, 36, 54, 255))
    for i in range(5):
        x0 = 130+i*36
        d.polygon([(x0, 196), (x0+22, 196), (x0+4, 232), (x0-18, 232)] if False else [(x0, 198), (x0+20, 198), (x0+4, 230), (x0-16, 230)], fill=(232, 190, 90, 255))
    d.line([(160, 150), (202, 184), (280, 120)], fill=(236, 240, 244, 255), width=20, joint='curve')
    im.save(f'{P}/icon.png')

SR = 22050
def write(name, data, q=3):
    data = np.clip(data, -1, 1)
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as f: tmp = f.name
    with wave.open(tmp, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((data*32000).astype(np.int16).tobytes())
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp, '-c:a', 'libvorbis', '-q:a', str(q), f'{A}/{name}.ogg'], check=True)
    os.unlink(tmp)
def t(d): return np.arange(int(SR*d))/SR
def sine(f, d): return np.sin(2*np.pi*f*t(d))
def noise(d): return rng.uniform(-1, 1, int(SR*d))
def lp(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1/SR); X *= 1/(1+(f/fc)**4); return np.fft.irfft(X, len(x))
def hp(x, fc): return x-lp(x, fc)
def env(x, a=.005, r=.08):
    n = len(x); e = np.ones(n); na, nr = max(1, int(SR*a)), max(1, int(SR*r))
    e[:na] = np.linspace(0, 1, na); e[-nr:] *= np.linspace(1, 0, nr); return x*e
def decay(x, k): return x*np.exp(-t(len(x)/SR)[:len(x)]*k)
def norm(x, p=.8): return x/(np.abs(x).max()+1e-9)*p
def loopfade(x, d=1.0):
    n = int(SR*d); ramp = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = y[:n]*ramp + x[-n:]*(1-ramp); return y

def music(name, chords, bar, style):
    out = np.zeros(int(SR*(bar*len(chords))))
    def add(sig, at):
        i = int(at*SR) % len(out); idx = (np.arange(len(sig))+i) % len(out); np.add.at(out, idx, sig)
    for k, ch in enumerate(chords):
        for m in ch:
            f = 440*2**((m-69)/12)
            tt = t(bar+1.2)
            pad = sum(np.sin(2*np.pi*f*d*tt)*a for d, a in [(1, 1), (1.004, .7), (.996, .7), (2, .18), (3, .07)])
            add(env(pad, 1.1, 1.3)*.05, k*bar)
        root = 440*2**((ch[0]-12-69)/12)
        add(env(sine(root, bar)+.3*sine(root*2, bar), .05, .5)*.10, k*bar)
        if style in ('menu', 'pulse', 'tense'):
            steps = 8 if style != 'menu' else 4
            for s in range(steps):
                m = ch[s % len(ch)] + 12
                f = 440*2**((m-69)/12)
                if style == 'tense': m = ch[0]-12; f = 440*2**((m-69)/12)
                note = decay(sine(f, .6)+.35*sine(f*2, .6), 7)
                add(env(note, .004, .05)*(.07 if style != 'tense' else .13), k*bar+s*bar/steps)
        if style == 'tense':
            for s in (0, 3):
                add(decay(sine(52, .5), 9)*.32, k*bar+s*bar/8)
    write(name, norm(out, .7), 2)

def audio():
    music('music_menu', [[50, 57, 62, 65], [46, 53, 58, 62], [48, 55, 60, 64], [45, 52, 57, 60]], 4.0, 'menu')
    music('music_checkpoint', [[45, 52, 57, 60], [43, 50, 55, 59], [41, 48, 53, 57], [43, 50, 55, 58]], 3.6, 'pulse')
    music('music_zombie', [[38, 45, 50, 53], [39, 46, 51, 54], [38, 45, 50, 53], [36, 43, 48, 51]], 4.8, 'tense')
    music('music_border', [[40, 47, 52, 55], [43, 50, 55, 59], [38, 45, 50, 54], [40, 47, 52, 57]], 3.6, 'pulse')
    music('music_quarantine', [[52, 59, 64, 67], [50, 57, 62, 66], [48, 55, 60, 64], [50, 57, 62, 67]], 5.0, 'pad')
    d = 13
    wind = lp(noise(d), 500)*(0.5+.5*np.sin(2*np.pi*t(d)/6.0))
    murmur = lp(hp(noise(d), 180), 900)*np.clip(lp(noise(d), 4)*40, 0, 1)
    write('amb_office', loopfade(norm(lp(noise(d), 160), .25)+norm(murmur, .12)+sine(120, d)*.012), 2)
    groans = np.zeros(int(SR*d))
    def groan(f, dur):
        tt = t(dur); fm = f*(1+.12*np.sin(2*np.pi*2.3*tt)+.06*lp(noise(dur), 20)*8)
        ph = 2*np.pi*np.cumsum(fm)/SR
        s = sum(np.sin(ph*h)/h for h in range(1, 14))
        return env(lp(s, 700)+.15*lp(noise(dur), 900)*3, dur*.3, dur*.4)
    for at, f, du in [(1.0, 75, 2.0), (5.2, 98, 1.5), (8.4, 62, 2.4)]:
        g = norm(groan(f, du), .14); i = int(at*SR); groans[i:i+len(g)] += g
    write('amb_zombie', loopfade(norm(wind, .35)+groans), 2)
    road = norm(lp(noise(d), 260), .3)*(.7+.3*np.sin(2*np.pi*t(d)/4.3))
    write('amb_border', loopfade(road+norm(wind, .12)+sine(58, d)*.03), 2)
    beeps = np.zeros(int(SR*d))
    for k in range(int(d/1.2)):
        b = env(sine(880, .09), .004, .02)*.06; i = int(k*1.2*SR); beeps[i:i+len(b)] += b
    write('amb_quarantine', loopfade(norm(lp(noise(d), 300), .14)+beeps), 2)
    music('music_prison', [[36, 43, 48, 51], [36, 43, 47, 50], [34, 41, 46, 49], [36, 43, 48, 51]], 4.4, 'tense')
    music('music_evac', [[41, 48, 53, 56], [43, 50, 55, 58], [44, 51, 56, 60], [43, 50, 55, 59]], 3.0, 'pulse')
    music('music_night', [[33, 40, 45, 48], [34, 41, 46, 49], [33, 40, 45, 48], [31, 38, 43, 46]], 6.0, 'pad')
    music('music_supply', [[48, 55, 60, 64], [53, 60, 65, 69], [50, 57, 62, 65], [55, 62, 67, 71]], 3.4, 'menu')
    def bed(name, x): write(name, loopfade(x), 2)
    clank = np.zeros(int(SR*d))
    for at, f in [(1.3, 310), (4.9, 220), (8.1, 410), (10.6, 260)]:
        c = decay(sine(f, 1.0)+.6*sine(f*2.76, 1.0)+.3*sine(f*5.4, 1.0), 6)*.09; i = int(at*SR); clank[i:i+len(c)] += c
    bed('amb_prison', norm(lp(noise(d), 200), .2)+clank+sine(100, d)*.012)
    bed('amb_flood', norm(lp(hp(noise(d), 300), 2400)*(.7+.3*np.sin(2*np.pi*t(d)/3.1)), .25)+norm(lp(noise(d), 200), .2))
    crack = np.zeros(int(SR*d))
    for k in range(220):
        c = decay(hp(noise(.03), 1500), 160)*rng.uniform(.05, .3); i = rng.integers(0, len(crack)-len(c)); crack[i:i+len(c)] += c
    bed('amb_fire', norm(lp(noise(d), 420)*(.7+.3*np.sin(2*np.pi*t(d)/2.6)), .28)+crack)
    wail = np.sin(2*np.pi*np.cumsum(520+200*np.sin(2*np.pi*t(d)/6.5))/SR)
    bed('amb_disaster', norm(lp(noise(d), 120), .3)+wail*.035*(.5+.5*np.sin(2*np.pi*t(d)/13.0)))
    chirp = np.zeros(int(SR*d))
    for k in range(int(d/.9)):
        for j in range(4):
            c = env(sine(4200+rng.uniform(-80, 80), .035), .005, .015)*.035; i = int((k*.9+j*.055+.1)*SR)
            if i+len(c) < len(chirp): chirp[i:i+len(c)] += c
    bed('amb_night', norm(lp(noise(d), 350)*(.6+.4*np.sin(2*np.pi*t(d)/7.0)), .2)+chirp)
    fork = np.zeros(int(SR*d))
    for at in (2.0, 2.5, 3.0, 9.0, 9.5):
        c = env(sine(1150, .22), .005, .03)*.05; i = int(at*SR); fork[i:i+len(c)] += c
    bed('amb_warehouse', norm(lp(noise(d), 240), .2)+fork+sine(75, d)*.02)
    sw = np.sin(2*np.pi*np.cumsum(650+350*np.sin(2*np.pi*1.2*t(1.8)))/SR)
    write('siren', norm(env(sw, .05, .4), .5))
    write('zombie_groan', norm(groan(82, 1.7), .8))
    write('zombie_snarl', norm(groan(130, .8)+lp(hp(noise(.8), 500), 2500)*env(np.ones(int(SR*.8)), .05, .4)*.6, .85))
    write('click', norm(decay(sine(1500, .06), 80)+decay(noise(.06), 200)*.3, .6))
    write('paper', norm(env(hp(noise(.35), 2500)*np.abs(lp(noise(.35), 30))*8, .02, .15), .5))
    write('stamp', norm(decay(lp(noise(.35), 700), 18)*4+decay(sine(90, .35), 14), .9))
    write('scan', norm(env(np.sin(2*np.pi*np.cumsum(600+1400*t(.7)/.7)/SR), .02, .1)+env(sine(2200, .7), .3, .2)*.15, .45))
    write('beep', norm(env(sine(1760, .18), .005, .03), .5))
    write('good', norm(np.concatenate([env(sine(f, .14), .005, .08) for f in (523, 659, 784, 1047)]), .55))
    write('bad', norm(np.concatenate([env(np.sign(sine(f, .2))*.6, .005, .08) for f in (196, 147)]), .45))
    al = np.sin(2*np.pi*np.cumsum(700+250*np.sign(np.sin(2*np.pi*2*t(2.0))))/SR)
    write('alarm', norm(env(lp(al+.3*np.sign(al), 3000), .02, .2), .6))
    step = decay(lp(noise(.16), 900), 30)
    write('step', norm(step, .55))
    write('cough', norm(np.concatenate([env(lp(hp(noise(.18), 200), 1800), .01, .12), np.zeros(int(SR*.08)), env(lp(hp(noise(.24), 160), 1500), .01, .18)]), .75))
    def voice(f, name):
        parts = []
        for k in range(7):
            du = rng.uniform(.07, .14); ff = f*rng.uniform(.85, 1.2); tt = t(du)
            s = sum(np.sin(2*np.pi*ff*h*tt)/h for h in range(1, 12))
            s = lp(s, rng.uniform(500, 1400))
            parts += [env(s, .015, .04), np.zeros(int(SR*rng.uniform(.01, .05)))]
        write(name, norm(np.concatenate(parts), .35))
    voice(115, 'voice_m'); voice(215, 'voice_f')
    eng = sum(np.sin(2*np.pi*42*h*t(2.6)*(1+.02*np.sin(t(2.6)*3)))/h for h in range(1, 9))
    write('engine', norm(env(lp(eng, 420)+lp(noise(2.6), 200)*2, .5, 1.0), .6))
    write('gate', norm(env(lp(noise(1.6), 500)*3+np.sign(sine(47, 1.6))*.3+sine(61, 1.6), .1, .5), .6))
    write('levelup', norm(np.concatenate([env(sine(f, .12)+.4*sine(f*2, .12), .005, .06) for f in (392, 523, 659, 784, 659, 1047)]), .5))

os.makedirs(T, exist_ok=True); os.makedirs(A, exist_ok=True)
for f in (concrete, asphalt, wood, metal, rust, plaster, brick, fabric, tiles, ground, bite, icon, audio): f()
print('assets ok')
