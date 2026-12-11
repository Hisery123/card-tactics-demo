"""Generates the stylised, seamlessly tiling terrain texture sets.

    <blender-venv>/bin/python tools/art/generate_terrain_textures.py
    (any Python with numpy + Pillow works; no Blender needed)

Each set writes <name>_basecolor.png, <name>_normal.png (OpenGL / Y+) and
<name>_roughness.png into art/environments/terrain_textures/. All noise is
periodic, so every texture tiles in both directions. Deterministic (seeded).
"""

import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "environments", "terrain_textures"))


def smooth(t):
    return t * t * (3.0 - 2.0 * t)


def value_noise(rng, cells, size=SIZE):
    """Periodic value noise with `cells` lattice cells across the texture."""
    grid = rng.random((cells, cells))
    coords = np.arange(size) * cells / size
    i0 = np.floor(coords).astype(int) % cells
    i1 = (i0 + 1) % cells
    f = smooth(coords - np.floor(coords))
    top = grid[np.ix_(i0, i0)] * (1 - f)[None, :] + grid[np.ix_(i0, i1)] * f[None, :]
    bottom = grid[np.ix_(i1, i0)] * (1 - f)[None, :] + grid[np.ix_(i1, i1)] * f[None, :]
    return top * (1 - f)[:, None] + bottom * f[:, None]


def fbm(rng, cells, octaves=5, gain=0.5):
    total = np.zeros((SIZE, SIZE))
    amplitude, norm = 1.0, 0.0
    for octave in range(octaves):
        total += amplitude * value_noise(rng, cells * 2 ** octave)
        norm += amplitude
        amplitude *= gain
    return total / norm


def voronoi(rng, count, jitter=1.0):
    """Periodic Voronoi. Returns (F1, F2 - F1 edge distance, cell id) arrays."""
    side = int(round(count ** 0.5))
    points = []
    for gy in range(side):
        for gx in range(side):
            points.append(((gx + 0.5 + (rng.random() - 0.5) * jitter) / side, (gy + 0.5 + (rng.random() - 0.5) * jitter) / side))
    points = np.array(points)
    axis = (np.arange(SIZE) + 0.5) / SIZE
    px, py = np.meshgrid(axis, axis)
    f1 = np.full((SIZE, SIZE), 9.0)
    f2 = np.full((SIZE, SIZE), 9.0)
    ident = np.zeros((SIZE, SIZE), dtype=int)
    for index, (x, y) in enumerate(points):
        dx = np.abs(px - x)
        dx = np.minimum(dx, 1.0 - dx)
        dy = np.abs(py - y)
        dy = np.minimum(dy, 1.0 - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        ident = np.where(closer, index, ident)
        f1 = np.where(closer, d, f1)
    return f1 * side, (f2 - f1) * side, ident


def ramp(value, stops):
    """Maps a 0..1 array through colour stops [(t, (r, g, b)), ...]."""
    value = np.clip(value, 0.0, 1.0)
    out = np.zeros(value.shape + (3,))
    for (t0, c0), (t1, c1) in zip(stops[:-1], stops[1:]):
        mask = (value >= t0) & (value <= t1)
        k = ((value - t0) / max(t1 - t0, 1e-6))[..., None]
        out = np.where(mask[..., None], np.array(c0) * (1 - k) + np.array(c1) * k, out)
    return out


def hex_rgb(code):
    return tuple(int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def strokes(rng, count, length, width, value_range, angle=None, blur=0.6):
    """Seamless layer of short brush strokes, returned as a 0..1 height array."""
    image = Image.new("L", (SIZE * 3, SIZE * 3), 0)
    draw = ImageDraw.Draw(image)
    for _ in range(count):
        x, y = rng.random() * SIZE, rng.random() * SIZE
        a = (rng.random() * np.pi * 2) if angle is None else angle + (rng.random() - 0.5) * 0.9
        l = length * (0.5 + rng.random())
        shade = int(255 * (value_range[0] + rng.random() * (value_range[1] - value_range[0])))
        for ox in (0, SIZE, 2 * SIZE):
            for oy in (0, SIZE, 2 * SIZE):
                draw.line((x + ox, y + oy, x + ox + np.cos(a) * l, y + oy - np.sin(a) * l), fill=shade, width=width)
    image = image.crop((SIZE, SIZE, 2 * SIZE, 2 * SIZE)).filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(image) / 255.0


def save_set(name, color, height, roughness, normal_scale=2.0):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(color, 0, 1) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_basecolor.png"))
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * normal_scale * SIZE / 256.0
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * normal_scale * SIZE / 256.0
    normal = np.dstack((-dx, dy, np.ones_like(height)))
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray(((normal * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_normal.png"))
    Image.fromarray((np.clip(roughness, 0, 1) * 255).astype(np.uint8), "L").save(os.path.join(OUT, name + "_roughness.png"))
    print("wrote", name)


def grass(name, seed, dark, mid, light):
    rng = np.random.default_rng(seed)
    patches = fbm(rng, 3, 4)
    blades = np.maximum(strokes(rng, 5200, 26, 3, (0.35, 1.0), angle=np.pi / 2), strokes(rng, 2600, 16, 2, (0.5, 1.0), angle=np.pi / 2 + 0.5))
    tone = np.clip(0.18 + patches * 0.55 + blades * 0.42, 0, 1)
    color = ramp(tone, [(0.0, hex_rgb(dark)), (0.5, hex_rgb(mid)), (1.0, hex_rgb(light))])
    save_set(name, color, blades * 0.6 + patches * 0.4, 0.82 + 0.12 * (1 - blades), 1.2)


def dirt(name, seed, dark, mid, light):
    rng = np.random.default_rng(seed)
    base = fbm(rng, 4, 5)
    _, edge, ident = voronoi(rng, 900)
    pebble = np.clip(1.0 - edge * 3.0, 0, 1)
    pebble_mask = (rng.random(900)[ident] > 0.72) * np.clip(edge * 6.0, 0, 1)
    marks = strokes(rng, 500, 40, 3, (0.3, 0.8), blur=1.5)
    tone = np.clip(0.2 + base * 0.6 + pebble_mask * 0.22 - marks * 0.12, 0, 1)
    color = ramp(tone, [(0.0, hex_rgb(dark)), (0.5, hex_rgb(mid)), (1.0, hex_rgb(light))])
    save_set(name, color, base * 0.5 + pebble_mask * 0.6 - pebble * 0.05, 0.9 - pebble_mask * 0.15, 1.6)


def flagstones(name, seed, gap, stone_dark, stone_light, count=36, gap_width=0.09, tint_spread=0.16):
    rng = np.random.default_rng(seed)
    f1, edge, ident = voronoi(rng, count, jitter=0.85)
    body = np.clip((edge - gap_width) * 9.0, 0, 1)
    per_stone = rng.random(count)[ident]
    grain = fbm(rng, 10, 4)
    chips = strokes(rng, 260, 22, 2, (0.4, 0.9), blur=0.8)
    tone = np.clip(0.35 + (per_stone - 0.5) * tint_spread * 2 + grain * 0.4 - chips * 0.1 + np.clip(1 - f1 * 1.4, 0, 1) * 0.12, 0, 1)
    stone = ramp(tone, [(0.0, hex_rgb(stone_dark)), (1.0, hex_rgb(stone_light))])
    gap_color = np.array(hex_rgb(gap)) * (0.8 + grain[..., None] * 0.4)
    color = stone * body[..., None] + gap_color * (1 - body[..., None])
    save_set(name, color, body * (0.7 + grain * 0.3), 0.7 + (1 - body) * 0.25, 2.6)


def strata(name, seed, dark, mid, light):
    """Layered cliff rock that tiles; used on generated terrain edges."""
    rng = np.random.default_rng(seed)
    axis = (np.arange(SIZE) + 0.5) / SIZE
    px, py = np.meshgrid(axis, axis)
    warp = fbm(rng, 3, 4)
    bands = 0.5 + 0.5 * np.sin((py * 7.0 + warp * 1.6) * np.pi * 2)
    f1, edge, ident = voronoi(rng, 64, jitter=0.9)
    blocks = np.clip((edge - 0.05) * 8.0, 0, 1)
    grain = fbm(rng, 12, 4)
    tone = np.clip(0.2 + bands * 0.22 + rng.random(64)[ident] * 0.25 + grain * 0.3, 0, 1) * (0.45 + 0.55 * blocks)
    color = ramp(tone, [(0.0, hex_rgb(dark)), (0.5, hex_rgb(mid)), (1.0, hex_rgb(light))])
    save_set(name, color, blocks * 0.7 + bands * 0.2 + grain * 0.1, 0.85 - blocks * 0.1, 3.0)


if __name__ == "__main__":
    grass("forest_grass", 11, "2f5f24", "4f8f2e", "8fc24a")
    dirt("forest_dirt", 12, "5a3a22", "8a5c34", "b98a54")
    flagstones("forest_path", 13, "6b4a2a", "b89466", "e6cfa0")
    flagstones("forest_stone", 14, "3b3a40", "77767e", "b4b2b6", count=25, gap_width=0.07)
    strata("forest_cliff", 15, "3a2f33", "8a7566", "cdb893")
    dirt("cave_dirt", 21, "1d2230", "343d52", "56647c")
    flagstones("cave_stone", 22, "10141f", "2c3850", "5b7391", count=30, gap_width=0.08, tint_spread=0.1)
    flagstones("cave_planks_stone", 23, "0d1018", "3a4a66", "7088a8", count=64, gap_width=0.06)
    strata("cave_cliff", 24, "0e1220", "263247", "4c6282")
