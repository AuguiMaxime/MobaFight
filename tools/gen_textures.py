"""Génère les textures d'interface (bois, braises) et de particules du jeu.
Usage : python tools/gen_textures.py  (nécessite numpy et pillow)
Tout est procédural : aucun asset externe, libre d'utilisation."""
import numpy as np
from PIL import Image, ImageFilter
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets")
rng = np.random.default_rng(7)


def value_noise(h, w, cells_y, cells_x, seed=0):
    r = np.random.default_rng(seed)
    g = r.random((cells_y + 1, cells_x + 1))
    ys = np.linspace(0, cells_y, h, endpoint=False)
    xs = np.linspace(0, cells_x, w, endpoint=False)
    y0 = ys.astype(int); x0 = xs.astype(int)
    fy = ys - y0; fx = xs - x0
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def fbm(h, w, cy, cx, octaves=4, seed=0):
    out = np.zeros((h, w)); amp = 1.0; tot = 0
    for o in range(octaves):
        out += amp * value_noise(h, w, cy * 2 ** o, cx * 2 ** o, seed + o)
        tot += amp; amp *= 0.5
    return out / tot


def lerp_col(c1, c2, t):
    c1 = np.array(c1, float); c2 = np.array(c2, float)
    return c1 + (c2 - c1) * t[..., None]


def wood(h, w, dark, light, plank=64, seed=1):
    n = fbm(h, w, 6, 2, 4, seed)
    y = np.arange(h)[:, None] + n * 18
    grain = 0.5 + 0.5 * np.sin(y * 0.55 + fbm(h, w, 3, 8, 3, seed + 9) * 6)
    t = np.clip(0.35 * grain + 0.65 * fbm(h, w, 12, 3, 4, seed + 3), 0, 1)
    col = lerp_col(dark, light, t)
    # Joints des planches
    for py in range(plank, h, plank):
        col[max(py - 2, 0):py + 1] *= 0.45
        col[py + 1:py + 3] *= 1.12
    return col


def rounded_mask(h, w, r):
    yy, xx = np.mgrid[0:h, 0:w]
    m = np.ones((h, w))
    for cy, cx in [(r, r), (r, w - 1 - r), (h - 1 - r, r), (h - 1 - r, w - 1 - r)]:
        reg = ((yy < r) if cy == r else (yy > h - 1 - r)) & ((xx < r) if cx == r else (xx > w - 1 - r))
        d = np.sqrt((yy - cy) ** 2 + (xx - cx) ** 2)
        m[reg] = np.clip(r - d[reg] + 0.5, 0, 1)
    return m


def edge_dist(h, w):
    yy, xx = np.mgrid[0:h, 0:w]
    return np.minimum(np.minimum(yy, h - 1 - yy), np.minimum(xx, w - 1 - xx)).astype(float)


def save(arr_rgb, alpha, name):
    rgba = np.dstack([np.clip(arr_rgb, 0, 255), np.clip(alpha * 255, 0, 255)]).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(ROOT, name))


def framed_panel(h, w, name, dark, light, border=(200, 140, 60), glow=(255, 120, 30), radius=16, rivets=True, inner_dark=0.55):
    col = wood(h, w, dark, light, plank=h // 4 if h > 100 else 999)
    e = edge_dist(h, w)
    # Ombre intérieure
    shade = np.clip(e / 28.0, 0, 1) ** 0.6
    col *= (inner_dark + (1 - inner_dark) * shade)[..., None]
    # Cadre fer + liseré or/braise
    iron = e < 7
    col[iron] = np.array([34, 24, 18]) + 20 * fbm(h, w, 8, 8, 2, 5)[iron][..., None]
    band = (e >= 7) & (e < 10)
    t = (np.mgrid[0:h, 0:w][0] / h)
    bc = lerp_col(border, glow, t)
    col[band] = bc[band]
    hl = (e >= 10) & (e < 11)
    col[hl] = col[hl] * 0.5
    if rivets:
        yy, xx = np.mgrid[0:h, 0:w]
        for cy, cx in [(14, 14), (14, w - 15), (h - 15, 14), (h - 15, w - 15)]:
            d = np.sqrt((yy - cy) ** 2 + (xx - cx) ** 2)
            m = d < 5
            sh = np.clip(1 - d / 5, 0, 1)
            col[m] = (np.array([120, 80, 30]) + np.array([135, 120, 80]) * sh[m][..., None] ** 2)
    alpha = rounded_mask(h, w, radius)
    save(col, alpha, name)


def gauss(size, sigma):
    yy, xx = np.mgrid[0:size, 0:size]
    c = (size - 1) / 2
    d = np.sqrt((yy - c) ** 2 + (xx - c) ** 2) / (size / 2)
    return d, np.exp(-(d / sigma) ** 2)


def white(alpha, name):
    h, w = alpha.shape
    save(np.full((h, w, 3), 255.0), np.clip(alpha, 0, 1), name)


os.makedirs(os.path.join(ROOT, "ui"), exist_ok=True)
os.makedirs(os.path.join(ROOT, "vfx"), exist_ok=True)

# ---------------- Interface
framed_panel(256, 256, "ui/panel_wood.png", (34, 20, 12), (92, 56, 30))
framed_panel(96, 192, "ui/button_wood.png", (70, 42, 22), (128, 82, 44), radius=14, rivets=False, inner_dark=0.7)
framed_panel(96, 192, "ui/button_wood_hover.png", (92, 52, 24), (160, 98, 48), border=(255, 190, 90), glow=(255, 140, 40), radius=14, rivets=False, inner_dark=0.75)
framed_panel(96, 192, "ui/button_wood_pressed.png", (48, 28, 14), (90, 56, 30), border=(255, 150, 50), glow=(255, 90, 20), radius=14, rivets=False, inner_dark=0.5)
framed_panel(96, 192, "ui/button_fire.png", (120, 40, 10), (200, 90, 20), border=(255, 210, 120), glow=(255, 150, 40), radius=14, rivets=False, inner_dark=0.65)
# Bouton désactivé : gris
img = np.array(Image.open(os.path.join(ROOT, "ui/button_wood.png"))).astype(float)
g = img[..., :3].mean(axis=2, keepdims=True) * 0.6
Image.fromarray(np.dstack([np.repeat(g, 3, 2), img[..., 3:]]).astype(np.uint8), "RGBA").save(os.path.join(ROOT, "ui/button_disabled.png"))
# Encart sombre (listes, slots)
framed_panel(96, 96, "ui/slot_dark.png", (20, 13, 9), (44, 28, 16), border=(110, 74, 40), glow=(150, 80, 30), radius=10, rivets=False, inner_dark=0.6)

# ---------------- Particules (blanc + alpha, teintées en jeu)
d, gs = gauss(64, 0.5); white(gs, "vfx/soft.png")
d, g2 = gauss(64, 0.18); white(np.clip(g2 * 1.4 + gs * 0.35, 0, 1), "vfx/spark.png")
d, _ = gauss(128, 1)
white(np.exp(-((d - 0.82) / 0.07) ** 2), "vfx/ring.png")
# Flamme : blob bruité
n = fbm(64, 64, 4, 4, 3, 11)
d, gf = gauss(64, 0.62)
white(np.clip(gf * (0.5 + 0.8 * n) * 1.3 - 0.15, 0, 1), "vfx/flame.png")
# Fumée
n = fbm(64, 64, 3, 3, 4, 21)
d, gm = gauss(64, 0.75)
white(np.clip(gm * (0.3 + n) - 0.1, 0, 1) * 0.8, "vfx/smoke.png")
# Étoile / éclat
yy, xx = np.mgrid[0:64, 0:64] - 31.5
ax = np.exp(-(np.abs(xx) / 2.2) ** 2) * np.exp(-(np.abs(yy) / 26) ** 2)
ay = np.exp(-(np.abs(yy) / 2.2) ** 2) * np.exp(-(np.abs(xx) / 26) ** 2)
d, gc = gauss(64, 0.25)
white(np.clip(ax + ay + gc, 0, 1), "vfx/flare.png")
# Croissant de frappe (U = angle, V = rayon)
h, w = 64, 256
u = np.linspace(0, 1, w)[None, :]
v = np.linspace(0, 1, h)[:, None]
along = np.clip(np.sin(u * np.pi) ** 0.6, 0, 1) * (0.35 + 0.65 * u)
across = np.exp(-((v - 0.72) / 0.18) ** 2) + 0.5 * np.exp(-((v - 0.5) / 0.3) ** 2)
white(np.clip(along * across, 0, 1), "vfx/slash.png")
# Cercle magique
S = 256
yy, xx = np.mgrid[0:S, 0:S] - (S - 1) / 2
r = np.sqrt(xx ** 2 + yy ** 2) / (S / 2)
ang = np.arctan2(yy, xx)
a = np.exp(-((r - 0.95) / 0.02) ** 2) + np.exp(-((r - 0.78) / 0.015) ** 2) + 0.6 * np.exp(-((r - 0.45) / 0.015) ** 2)
ticks = (np.abs(np.sin(ang * 12)) > 0.93) & (r > 0.8) & (r < 0.93)
a += ticks * 0.9
star = np.zeros_like(r)
for k in range(6):
    t = ang - k * np.pi / 3
    star += np.exp(-((r * np.cos(t) - 0.0) ** 2) / 0.0004) * (r < 0.78) * (np.abs(r * np.sin(t)) < 0.78)
a += 0.5 * np.clip(star, 0, 1)
white(np.clip(a, 0, 1), "vfx/magic_circle.png")
# Onde de choc (anneau large dégradé)
d, _ = gauss(128, 1)
white(np.clip(np.exp(-((d - 0.75) / 0.18) ** 2) * (d < 1), 0, 1), "vfx/shockwave.png")
print("ok")
