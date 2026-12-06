# Generates the tileable 3D noise volumes used by the Descendant cloud shader.
# Original code (Worley / Perlin noise, standard techniques). Output: raw RGBA8 / RGB8 volumes (x fastest, then y, then z).
import numpy as np, sys
rng = np.random.default_rng(20260101)

def worley(N, cells, seed):
    """Tileable 3D Worley noise on an N^3 grid with `cells` feature points per axis. Returns F1 distance in [0,~1]."""
    r = np.random.default_rng(seed)
    pts = r.random((cells, cells, cells, 3)).astype(np.float32)
    out = np.empty((N, N, N), np.float32)
    ax = (np.arange(N, dtype=np.float32) + 0.5) * cells / N
    X, Y = np.meshgrid(ax, ax, indexing='xy')          # shape (y, x)
    ci_x = np.floor(X).astype(np.int32); ci_y = np.floor(Y).astype(np.int32)
    fx = X - ci_x; fy = Y - ci_y
    for z in range(N):
        cz = (z + 0.5) * cells / N
        ci_z = int(np.floor(cz)); fz = cz - ci_z
        best = np.full((N, N), 9.0, np.float32)
        for dz in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    px = (ci_x + dx) % cells; py = (ci_y + dy) % cells; pz = (ci_z + dz) % cells
                    p = pts[px, py, pz]                  # (y, x, 3)
                    ddx = dx + p[..., 0] - fx
                    ddy = dy + p[..., 1] - fy
                    ddz = dz + p[..., 2] - fz
                    d = ddx * ddx + ddy * ddy + ddz * ddz
                    best = np.minimum(best, d)
        out[z] = np.sqrt(best)
    return out

def perlin(N, cells, seed):
    """Tileable 3D gradient (Perlin) noise, values roughly in [0,1]."""
    r = np.random.default_rng(seed)
    g = r.normal(size=(cells, cells, cells, 3)).astype(np.float32)
    g /= np.linalg.norm(g, axis=-1, keepdims=True) + 1e-9
    ax = (np.arange(N, dtype=np.float32) + 0.5) * cells / N
    X, Y = np.meshgrid(ax, ax, indexing='xy')
    ix = np.floor(X).astype(np.int32); iy = np.floor(Y).astype(np.int32)
    fx = X - ix; fy = Y - iy
    fade = lambda t: t * t * t * (t * (t * 6 - 15) + 10)
    out = np.empty((N, N, N), np.float32)
    for z in range(N):
        cz = (z + 0.5) * cells / N
        iz = int(np.floor(cz)); fz = cz - iz
        u, v, w = fade(fx), fade(fy), fade(np.float32(fz))
        def corner(dx, dy, dz):
            gv = g[(ix + dx) % cells, (iy + dy) % cells, (iz + dz) % cells]
            return gv[..., 0] * (fx - dx) + gv[..., 1] * (fy - dy) + gv[..., 2] * (fz - dz)
        x00 = corner(0,0,0) + u * (corner(1,0,0) - corner(0,0,0))
        x10 = corner(0,1,0) + u * (corner(1,1,0) - corner(0,1,0))
        x01 = corner(0,0,1) + u * (corner(1,0,1) - corner(0,0,1))
        x11 = corner(0,1,1) + u * (corner(1,1,1) - corner(0,1,1))
        y0 = x00 + v * (x10 - x00); y1 = x01 + v * (x11 - x01)
        out[z] = y0 + w * (y1 - y0)
    return out * 0.5 + 0.5

def stretch(a):
    lo, hi = np.percentile(a, 0.5), np.percentile(a, 99.5)
    return np.clip((a - lo) / (hi - lo + 1e-9), 0, 1)

def inv_worley(N, cells, seed):
    return stretch(1.0 - worley(N, cells, seed))      # bright in the cell centers (puffy)

# ---- shape volume: 128^3 RGBA8 ----
N = 128
pf = stretch(0.6 * perlin(N, 4, 1) + 0.3 * perlin(N, 8, 2) + 0.1 * perlin(N, 16, 3))
w4 = inv_worley(N, 4, 11)
r_ch = w4 + pf * (1.0 - w4)                           # "Perlin-Worley": billows with Perlin variation
g_ch = inv_worley(N, 4, 21)
b_ch = inv_worley(N, 8, 22)
a_ch = inv_worley(N, 16, 23)
shape = np.stack([r_ch, g_ch, b_ch, a_ch], axis=-1)   # (z, y, x, 4)
shape8 = np.round(np.clip(shape, 0, 1) * 255).astype(np.uint8)
shape8.tofile('CloudShape_128.bin')
print('shape', shape8.shape, shape8.reshape(-1,4).mean(0).round(1))

# ---- detail volume: 32^3 RGB8 ----
M = 32
d = np.stack([inv_worley(M, 2, 31), inv_worley(M, 4, 32), inv_worley(M, 8, 33)], axis=-1)
d8 = np.round(np.clip(d, 0, 1) * 255).astype(np.uint8)
d8.tofile('CloudDetail_32.bin')
print('detail', d8.shape, d8.reshape(-1,3).mean(0).round(1))

# preview slices
from PIL import Image
sl = np.concatenate([shape8[64,:,:,0], shape8[64,:,:,1], shape8[64,:,:,2], shape8[64,:,:,3]], axis=1)
Image.fromarray(sl).save('noise_preview.png')
