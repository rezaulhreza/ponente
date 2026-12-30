"""Draw the smoke and dust sheet used by src/effects.gd."""
def puffs():
    """2x2 sheet of soft smoke puffs for tyre smoke and dust: assets/tex/puff.png"""
    import os, numpy as np
    from PIL import Image
    n = 256; out = np.zeros((512, 512, 4), np.uint8); rng = np.random.default_rng(4); y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1; r = np.hypot(x, y)
    for k in range(4):
        f = np.fft.fftfreq(n) * n; fx, fy = np.meshgrid(f, f); amp = 1 / np.maximum(np.hypot(fx, fy), 1.5) ** 1.75; h = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * amp).real; h = (h - h.min()) / np.ptp(h)
        a = np.clip((1 - r) * 1.7, 0, 1) ** 1.3 * np.clip(h * 2.1 - 0.45 + (1 - r) * 0.5, 0, 1); gx, gy = np.gradient(h); sh = np.clip(0.72 + 9 * (-gx), 0.35, 1.0); i, j = (k // 2) * n, (k % 2) * n
        out[i:i + n, j:j + n, :3] = (sh * 255)[..., None]; out[i:i + n, j:j + n, 3] = a * 255
    Image.fromarray(out).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'tex', 'puff.png'))
puffs()
