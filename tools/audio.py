"""Synthesise every sound in the game. Loops carry a smpl chunk so Godot imports them as seamless loops. usage: audio.py"""
import os, struct, numpy as np
from concurrent.futures import ProcessPoolExecutor
R = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); O = R + '/assets/audio/'; SR = 44100
def save(name, x, loop=False, peak=0.89):
    x = np.asarray(x, float); x = x / (np.abs(x).max() + 1e-9) * peak; d = (x * 32767).astype('<i2').tobytes(); fmt = struct.pack('<HHIIHH', 1, 1, SR, SR * 2, 2, 16)
    ch = b'fmt ' + struct.pack('<I', 16) + fmt + b'data' + struct.pack('<I', len(d)) + d
    if loop: ch += b'smpl' + struct.pack('<I', 60) + struct.pack('<9I', 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0) + struct.pack('<6I', 0, 0, 0, len(x) - 1, 0, 0)
    open(O + name + '.wav', 'wb').write(b'RIFF' + struct.pack('<I', 4 + len(ch)) + b'WAVE' + ch)
def circ(x, h):                                   # filter a loop circularly so that its ends always meet
    n = len(x); H = np.fft.rfft(h, n) if len(h) <= n else np.fft.rfft(np.add.reduceat(h, np.arange(0, len(h), n))[:n], n); return np.fft.irfft(np.fft.rfft(x) * H, n)
def shape(x, f):                                  # multiply the spectrum of a loop by gain(f)
    X = np.fft.rfft(x); return np.fft.irfft(X * f(np.fft.rfftfreq(len(x), 1 / SR)), len(x))
def bp(f0, q): return lambda f: 1 / np.sqrt(1 + (q * (f / f0 - f0 / np.maximum(f, 1e-3))) ** 2)
def lp(fc, o=2): return lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * o))
def hp(fc, o=2): return lambda f: 1 / np.sqrt(1 + (fc / np.maximum(f, 1e-3)) ** (2 * o))
def noise(n, seed): return np.random.default_rng(seed).standard_normal(n)
RPMS = [950, 1800, 2800, 4000, 5300, 6600, 7900, 9100]
def engine(a):
    rpm, load = a; cyc = 120.0 / rpm; nc = max(4, int(round(1.6 / cyc))); n = int(round(nc * cyc * SR)); rng = np.random.default_rng(int(rpm) + (7 if load else 0)); t = np.arange(n) / SR; x = np.zeros(n); inl = np.zeros(n)
    gain = 1 + 0.05 * rng.standard_normal(8); bank = np.array([0, 1, 0, 1, 0, 1, 0, 1])   # flat-plane crank: the banks fire in turn, so each side is an even four
    for c in range(nc):
        for i in range(8):
            t0 = (c + i / 8 + 0.0035 * rng.standard_normal() * (1.0 if load else 2.2)) * cyc; u = np.mod(t - t0, nc * cyc); amp = gain[i] * (1 + (0.05 if load else 0.28) * rng.standard_normal()) * (1.0 + 0.22 * (bank[i] - 0.5))
            w = u < cyc * 0.75; uu = u[w]; rise = 0.00022 if load else 0.0006; dec = (0.0042 if load else 0.0030) * (3000 / rpm) ** 0.35
            x[w] += amp * (np.exp(-uu / dec) - np.exp(-uu / rise)) * (1 if bank[i] else 0.86); inl[w] += amp * np.exp(-uu / (dec * 1.6)) * np.sin(2 * np.pi * (155 + 0.018 * rpm) * uu)
    x -= x.mean(); X = x + 0.10 * (0.35 + load) * shape(noise(n, 3 + int(rpm)), bp(1500, 0.6)) * (0.35 + np.clip(x / (x.std() + 1e-9), 0, 3) * 0.5) * x.std()
    pipe = np.zeros(int(SR * 0.09)); pipe[0] = 1                                   # exhaust: primaries, collector and tail pipe echoes
    for d, g in ((0.0021, -0.42), (0.0049, 0.33), (0.0083, -0.30), (0.0121, 0.20), (0.0187, -0.15), (0.031, 0.08)): pipe[int(d * SR)] += g
    y = circ(X, pipe); y = shape(y, lambda f: (0.75 * bp(95, 0.8)(f) + 0.95 * bp(230, 0.9)(f) + 0.75 * bp(480, 1.0)(f) + (0.90 if load else 0.32) * bp(1250, 0.9)(f) + (0.70 if load else 0.14) * bp(2900, 0.8)(f)) * lp(9000 if load else 3200, 2)(f) * hp(38)(f))
    y = y / y.std(); d = 1.5 if load else 0.9; y = np.tanh(y * d) / d
    inl = shape(inl, lambda f: bp(330 + rpm * 0.02, 1.2)(f)); inl /= inl.std(); mech = shape(noise(n, 5), bp(4200, 1.4)) * (1 + 0.6 * np.sin(2 * np.pi * t * nc * 4 / (nc * cyc))); mech /= mech.std()
    whine = sum(np.sin(2 * np.pi * np.round(k * nc) / (nc * cyc) * t) / (1 + j) for j, k in enumerate((21, 42)))
    y = y + (0.34 if load else 0.10) * inl + 0.035 * mech + 0.02 * whine
    if not load and 2200 < rpm < 8500:             # overrun crackle
        for _ in range(int(5 * nc * cyc)):
            p = rng.integers(0, n); L = int(SR * 0.03); b = noise(L, int(rng.integers(1e6))) * np.exp(-np.arange(L) / (SR * 0.004)); idx = (p + np.arange(L)) % n; y[idx] += 0.75 * rng.random() * np.convolve(b, np.ones(5) / 5, 'same') * 2
    save('eng_%s_%d' % ('on' if load else 'off', rpm), y, True, 0.8); return n
def loops(_):
    n = SR * 3; t = np.arange(n) / SR
    base = np.zeros(n); r = np.random.default_rng(1)                              # tyre squeal: stick-slip tone with wandering pitch
    wob = shape(noise(n, 11), lp(7, 2)); wob /= wob.std(); ph = 2 * np.pi * np.cumsum(805 + 22 * wob) / SR; ph += (2 * np.pi * np.round(ph[-1] / 2 / np.pi) - ph[-1]) * np.linspace(0, 1, n)
    for k, g in ((1, 1), (2, .42), (3, .22), (4, .10), (1.5, .22)): base += g * np.sin((ph if k != 1.5 else ph * 1.5) + k)
    am = shape(noise(n, 12), lp(28, 1)); am = 1 + 0.35 * am / am.std(); rub = shape(noise(n, 13), lambda f: bp(900, 1.6)(f) + .5 * bp(2100, 1.2)(f)); save('squeal', base * am * 0.6 + rub / rub.std() * 0.75, True)
    x = shape(noise(n, 21), lambda f: (bp(130, .5)(f) + .5 * bp(620, .7)(f) + .12 * bp(2400, .8)(f)) * hp(45)(f)); save('road', x, True, 0.7)
    x = shape(noise(n, 22), lambda f: (bp(420, .35)(f) + .35 * bp(1500, .6)(f)) * hp(90)(f)); g = shape(noise(n, 23), lp(1.2, 1)); save('wind', x * (1 + .16 * g / g.std()), True, 0.7)
    x = np.zeros(n)                                                                # gravel: many small stone ticks on a rumble
    for _ in range(2600):
        p = r.integers(0, n); L = int(SR * r.uniform(.002, .012)); idx = (p + np.arange(L)) % n; x[idx] += r.exponential(.5) * np.sin(2 * np.pi * r.uniform(700, 4200) * np.arange(L) / SR) * np.exp(-np.arange(L) / (L / 4))
    lo = shape(noise(n, 24), bp(170, .6)); save('gravel', x / x.std() * .8 + lo / lo.std() * .8, True)
    x = shape(noise(n, 25), lambda f: bp(700, .8)(f) + .6 * bp(2900, 2.5)(f) + .5 * bp(4700, 4)(f)); g = shape(noise(n, 26), lp(35, 1)); save('scrape', x * (1 + .5 * g / g.std()), True)
    m = SR * 10; tt = np.arange(m) / SR; x = shape(noise(m, 31), lambda f: bp(260, .3)(f) * lp(2600, 1)(f)); sw = .55 + .45 * np.sin(2 * np.pi * tt / 5 - .9 + .5 * np.sin(2 * np.pi * tt / 10)); hiss = shape(noise(m, 32), bp(2300, .6)); save('sea', x / x.std() * sw + hiss / hiss.std() * .28 * sw ** 3, True, .6)
    x = np.zeros(m)                                                                # cicadas and a few distant birds
    for i in range(5): f0 = r.uniform(4300, 6100); rate = round(r.uniform(7, 11) * 10) / 10; e = np.clip(np.sin(2 * np.pi * rate * tt + r.uniform(0, 6)), 0, 1) ** 2; sl = .5 + .5 * np.sin(2 * np.pi * tt * r.integers(1, 4) / 10 + r.uniform(0, 6)); nb = shape(noise(m, 40 + i), bp(f0, 28)); x += nb / nb.std() * e * sl * r.uniform(.4, 1)
    for _ in range(9):
        p = r.integers(0, m); f1 = r.uniform(2300, 3600)
        for q in range(r.integers(2, 6)): L = int(SR * .09); u = np.arange(L) / SR; idx = (p + int(q * SR * .13) + np.arange(L)) % m; x[idx] += .9 * np.sin(2 * np.pi * (f1 * u + r.uniform(-4000, 6000) * u * u)) * np.sin(np.pi * u / u[-1]) ** 2
    save('hills', x, True, .5)
def hits(_):
    def env(L, a, d): u = np.arange(L) / SR; return (1 - np.exp(-u / a)) * np.exp(-u / d)
    def modes(L, fs, d, s): u = np.arange(L) / SR; r = np.random.default_rng(s); return sum(r.uniform(.4, 1) * np.sin(2 * np.pi * f * u + r.uniform(0, 6)) * np.exp(-u / (d * (400 / f) ** .5)) for f in fs)
    for i in range(3):
        L = int(SR * .9); b = shape(noise(L, 50 + i), lp(420, 2)) * env(L, .001, .07); c = shape(noise(L, 60 + i), bp(1700, .7)) * env(L, .0006, .05); save('hit_steel_%d' % i, b / b.std() * .6 + c / c.std() * .22 + .75 * modes(L, [212 + 17 * i, 385, 611 + 31 * i, 940, 1480 + 60 * i, 2230], .22, i))
        b = shape(noise(L, 70 + i), lp(230 + 30 * i, 2)) * env(L, .0012, .085); c = shape(noise(L, 80 + i), bp(1100, .6)) * env(L, .0008, .06); g = shape(noise(L, 90 + i), bp(3200, .8)) * env(L, .03, .16); save('hit_stone_%d' % i, b / b.std() + c / c.std() * .4 + g / g.std() * .10)
        b = shape(noise(L, 95 + i), bp(1900, .5)) * env(L, .004, .11); t = shape(noise(L, 99 + i), lp(160, 2)) * env(L, .001, .07); save('hit_wood_%d' % i, t / t.std() * .9 + b / b.std() * .45)
    L = int(SR * .16); b = shape(noise(L, 101), bp(340, 1.2)) * env(L, .0006, .018); c = shape(noise(L, 102), bp(2100, 1.5)) * env(L, .0004, .009); save('shift', b / b.std() * .8 + c / c.std() * .4 + .5 * modes(L, [148, 410], .03, 5), False, .7)
    L = int(SR * .12); save('ui_move', modes(L, [620, 1240], .018, 1) * env(L, .001, .03), False, .28); L = int(SR * .3); save('ui_ok', modes(L, [440, 660, 1320], .06, 2) * env(L, .002, .09), False, .4)
    L = int(SR * 1.5); u = np.arange(L) / SR; save('lap', sum(np.where(u > d, np.sin(2 * np.pi * f * (u - d)) * np.exp(-(u - d) / .42) * (1 - np.exp(-(u - d) / .004)), 0) for f, d in ((523.25, 0), (783.99, .11), (1046.5, .22))), False, .45)
if __name__ == '__main__':
    os.makedirs(O, exist_ok=True)
    with ProcessPoolExecutor(6) as ex: a = [ex.submit(loops, 0), ex.submit(hits, 0)] + [ex.submit(engine, (r, l)) for r in RPMS for l in (0, 1)]; [q.result() for q in a]
    print(len(os.listdir(O)), 'files', sum(os.path.getsize(O + f) for f in os.listdir(O)) // 1024, 'KB')
