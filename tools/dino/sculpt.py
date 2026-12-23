import base64
import json
import sys
from pathlib import Path

import fast_simplification
import numpy as np
from scipy.spatial import cKDTree
from skimage import measure

SKIN, TOOTH, CLAW, MOUTH, QUILL = 0, 201, 202, 203, 204
rng = np.random.default_rng(7)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def cone(p, a, b, ra, rb, squash=1.0):
    a, b = np.array(a, float), np.array(b, float)
    q = p.copy()
    ab = b - a
    t = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
    d = q - (a + t[..., None] * ab)
    d[..., 0] /= squash
    return (np.linalg.norm(d, axis=-1) - (ra + (rb - ra) * t)) * min(1, squash)


def ellipsoid(p, c, r):
    r = np.array(r, float)
    q = (p - np.array(c, float)) / r
    n = np.linalg.norm(q, axis=-1)
    m = np.linalg.norm(q / r, axis=-1) + 1e-9
    return n * (n - 1) / m


def chain(p, points, k=0.25, squash=1.0):
    d = None
    for (a, ra), (b, rb) in zip(points, points[1:]):
        c = cone(p, a, b, ra, rb, squash)
        d = c if d is None else smin(d, c, k)
    return d


def both(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    return q


def body(p):
    q = both(p)
    d = chain(
        p,
        [
            ((0, 4.0, -0.9), 0.72),
            ((0, 4.05, 0.1), 0.98),
            ((0, 4.0, 1.2), 1.0),
            ((0, 4.3, 2.2), 0.86),
            ((0, 5.0, 2.95), 0.6),
            ((0, 5.75, 3.3), 0.46),
            ((0, 6.35, 3.75), 0.42),
        ],
        0.45,
        0.86,
    )
    d = smin(d, ellipsoid(q, (0.55, 4.0, 2.0), (0.4, 0.62, 0.7)), 0.3)
    d = smin(d, ellipsoid(q, (0.5, 4.2, 0.0), (0.5, 0.75, 0.85)), 0.3)
    d = smin(d, cone(p, (0, 4.9, -0.6), (0, 5.05, 1.8), 0.12, 0.16), 0.35)
    ribs = 0.022 * np.sin(p[..., 2] * 8.5 + p[..., 1] * 1.5)
    side = np.clip(1 - np.abs(p[..., 1] - 3.9) / 0.8, 0, 1) * np.clip(1 - np.abs(p[..., 2] - 1.0) / 1.1, 0, 1)
    return d + ribs * side


def mouth_line(f):
    return -0.13 + 0.06 * np.sin(f * 2.6 + 0.4) - 0.10 * np.clip((0.9 - f) / 0.7, 0, 1)


def head(p):
    q = both(p)
    f = p[..., 2]
    d = ellipsoid(p, (0, 0.24, 0.45), (0.5, 0.5, 0.8))
    snout = chain(
        p, [((0, 0.16, 0.6), 0.44), ((0, 0.1, 1.5), 0.36), ((0, 0.03, 2.3), 0.27), ((0, 0.0, 2.62), 0.2)], 0.25, 0.8
    )
    d = smin(d, snout, 0.22)
    d = smin(d, cone(p, (0, 0.44, 1.2), (0, 0.25, 2.45), 0.07, 0.1), 0.16)
    d = smin(d, ellipsoid(q, (0.36, -0.02, 0.38), (0.2, 0.32, 0.42)), 0.16)
    d = smin(d, cone(p, (0, 0.0, 0.1), (0, -0.12, -0.35), 0.42, 0.4), 0.25)
    d = smax(d, -(np.linalg.norm(q - np.array([0.56, 0.3, 0.92]), axis=-1) - 0.3), 0.06)
    d = smin(d, cone(q, (0.4, 0.62, 0.22), (0.47, 0.6, 0.85), 0.1, 0.12), 0.09)
    d = smin(d, cone(q, (0.47, 0.6, 0.85), (0.27, 0.36, 1.45), 0.12, 0.06), 0.09)
    d = smin(d, cone(q, (0.46, 0.06, 0.6), (0.36, 0.06, 1.35), 0.05, 0.05), 0.09)
    d = smax(d, -(ellipsoid(q, (0.2, 0.16, 2.42), (0.07, 0.05, 0.1))), 0.05)
    d = smin(d, cone(q, (0.31, -0.07, 0.8), (0.12, -0.06, 2.6), 0.055, 0.05), 0.07)
    cut = mouth_line(f) - p[..., 1]
    back = f - 0.35
    return smax(d, np.minimum(cut, back), 0.04)


def jaw(p):
    q = both(p)
    d = chain(p, [((0, -0.16, 0.2), 0.34), ((0, -0.18, 1.2), 0.3), ((0, -0.14, 2.45), 0.17)], 0.2, 0.86)
    d = smin(d, ellipsoid(q, (0.3, -0.2, 0.35), (0.16, 0.26, 0.4)), 0.12)
    top = p[..., 1] - (mouth_line(p[..., 2]) - 0.015)
    gum = ellipsoid(p, (0, -0.02, 1.3), (0.2, 0.16, 1.15))
    return smax(smax(d, top, 0.03), -gum, 0.04)


def tail_a(p):
    return chain(p, [((0, 4.05, -0.4), 0.74), ((0, 4.0, -1.8), 0.52), ((0, 4.08, -3.3), 0.33)], 0.3, 0.82)


def tail_b(p):
    return chain(p, [((0, 4.08, -3.2), 0.33), ((0, 4.25, -5.0), 0.17), ((0, 4.7, -6.9), 0.035)], 0.2, 0.86)


def thigh(p):
    d = chain(p, [((0.68, 3.95, 0.0), 0.62), ((0.8, 3.1, 0.5), 0.5), ((0.82, 2.35, 0.85), 0.29)], 0.3, 0.72)
    return smin(d, ellipsoid(p, (0.8, 3.3, 0.05), (0.32, 0.65, 0.42)), 0.25)


def shin(p):
    d = chain(p, [((0.82, 2.4, 0.82), 0.27), ((0.82, 1.95, 0.35), 0.27), ((0.82, 1.2, -0.42), 0.14)], 0.2, 0.85)
    return smin(d, ellipsoid(p, (0.82, 1.95, 0.22), (0.2, 0.42, 0.26)), 0.15)


def foot(p):
    d = cone(p, (0.82, 1.2, -0.42), (0.82, 0.24, 0.05), 0.15, 0.17)
    for x, f in ((0.52, 0.72), (0.84, 0.92), (1.14, 0.68)):
        d = smin(d, chain(p, [((0.82, 0.22, 0.05), 0.15), ((x, 0.2, f * 0.6), 0.12), ((x, 0.12, f), 0.1)], 0.08), 0.08)
    d = smin(d, cone(p, (0.72, 0.4, 0.0), (0.56, 0.55, 0.28), 0.1, 0.09), 0.08)
    return smax(d, 0.02 - p[..., 1], 0.03)


def arm(p):
    d = chain(p, [((0.72, 3.95, 2.35), 0.27), ((0.95, 3.2, 2.0), 0.18), ((0.92, 2.95, 2.75), 0.12)], 0.15)
    for x, y in ((0.74, 2.78), (0.92, 2.68), (1.08, 2.8)):
        d = smin(d, cone(p, (0.92, 2.95, 2.75), (x, y, 3.15), 0.08, 0.05), 0.06)
    return d


def spike(base, tip, width, thick, bend, kind, sides=4, rings=3):
    base, tip, bend = (np.array(v, float) for v in (base, tip, bend))
    axis = tip - base
    axis /= np.linalg.norm(axis)
    up = np.array([1.0, 0, 0]) if abs(axis[0]) < 0.8 else np.array([0, 1.0, 0])
    u = np.cross(axis, up)
    u /= np.linalg.norm(u)
    w = np.cross(axis, u)
    vertices, faces, shades = [], [], []
    for i in range(rings):
        s = i / rings
        c = base + (tip - base) * s + bend * np.sin(s * np.pi / 2) * s
        r = 1 - s**1.4
        for j in range(sides):
            a = 2 * np.pi * j / sides
            vertices.append(c + u * np.cos(a) * width * r + w * np.sin(a) * thick * r)
            shades.append(0.55 + 0.45 * s)
    vertices.append(tip + bend)
    shades.append(1.15)
    for i in range(rings - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            faces += [(a, b, a + sides), (b, b + sides, a + sides)]
    last = (rings - 1) * sides
    for j in range(sides):
        faces.append((last + j, last + (j + 1) % sides, rings * sides))
    v, f = np.array(vertices), np.array(faces)
    centre = v.mean(0)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (n * (v[f].mean(1) - centre)).sum() < 0:
        f = f[:, ::-1]
    return v, f, np.full(len(v), kind), np.array(shades)


def quills(points, count, size, spread):
    out = []
    pts = np.array(points, float)
    seg = np.linspace(0, len(pts) - 1, count)
    for i, s in enumerate(seg):
        a = int(min(s, len(pts) - 2))
        c = pts[a] + (pts[a + 1] - pts[a]) * (s - a)
        direction = np.array(spread[a]) + (np.array(spread[a + 1]) - np.array(spread[a])) * (s - a)
        for x in (-1, 0, 1):
            length = size * (0.75 + 0.35 * np.sin(i * 1.7) ** 2) * (1 if x == 0 else 0.72)
            b = c + np.array([x * 0.17, -abs(x) * 0.06, 0.08 * x * (-1) ** i])
            t = b + direction * length + np.array([x * 0.3 * length, 0, 0])
            out.append(spike(b, t, 0.09, 0.05, (0, 0.1 * length, 0), QUILL))
    return out


def head_extras():
    out = []
    for f in np.linspace(0.85, 2.55, 11):
        half = np.interp(f, [0.8, 1.5, 2.3, 2.62], [0.33, 0.27, 0.2, 0.11])
        size = 0.13 + 0.05 * np.sin(f * 9) ** 2
        for s in (-1, 1):
            y = mouth_line(f) + 0.05
            out.append(spike((s * half, y, f), (s * half * 0.96, y - size - 0.05, f - 0.03), 0.045, 0.035, (0, 0, -0.02), TOOTH, 4, 2))
    out += quills(
        [(0, 0.72, 0.75), (0, 0.68, 0.2), (0, 0.4, -0.2)], 5, 0.75, [(0, 0.55, -0.9), (0, 0.4, -1), (0, 0.15, -1)]
    )
    return out


def jaw_extras():
    out = []
    for f in np.linspace(0.95, 2.45, 9):
        half = np.interp(f, [0.8, 1.5, 2.3, 2.6], [0.24, 0.21, 0.13, 0.07])
        for s in (-1, 1):
            y = mouth_line(f) - 0.05
            out.append(spike((s * half, y, f), (s * half * 0.95, y + 0.13, f), 0.035, 0.03, (0, 0, -0.02), TOOTH, 4, 2))
    return out


def body_extras():
    return quills(
        [(0, 6.6, 3.55), (0, 5.95, 2.95), (0, 5.45, 2.45), (0, 5.1, 1.6), (0, 5.0, 0.6), (0, 4.95, -0.4)],
        13,
        0.72,
        [(0, 0.5, -0.9), (0, 0.5, -0.9), (0, 0.6, -0.8), (0, 0.55, -0.7), (0, 0.4, -0.7), (0, 0.3, -0.7)],
    )


def tail_extras():
    return quills([(0, 4.72, -0.8), (0, 4.5, -1.9), (0, 4.35, -3.1)], 5, 0.5, [(0, 0.35, -0.8), (0, 0.3, -0.8), (0, 0.2, -0.8)])


def tail_tip_extras():
    out = []
    for i, f in enumerate(np.linspace(-5.2, -6.8, 6)):
        y = np.interp(-f, [5.0, 6.9], [4.25, 4.7])
        for s in (-1, 1):
            out.append(spike((0, y, f), (s * 0.55, y + 0.12, f - 0.75), 0.13, 0.03, (0, 0.06, 0), QUILL))
    return out


def foot_extras():
    out = []
    for x, f in ((0.52, 0.72), (0.84, 0.92), (1.14, 0.68)):
        out.append(spike((x, 0.13, f), (x, 0.03, f + 0.34), 0.08, 0.06, (0, 0.05, 0), CLAW))
    out.append(spike((0.57, 0.53, 0.24), (0.53, 0.55, 0.72), 0.11, 0.06, (0, 0.18, -0.02), CLAW))
    return out


def arm_extras():
    return [
        spike((x, y, 3.13), (x, y - 0.28, 3.36), 0.055, 0.04, (0, 0, 0.05), CLAW)
        for x, y in ((0.74, 2.78), (0.92, 2.68), (1.08, 2.8))
    ]


PARTS = {
    "Body": (body, (-1.4, 2.7, -1.9), (1.4, 7.0, 4.5), 0.085, 7600, 0.46, (0, 4.1, 0.0), body_extras),
    "Head": (head, (-0.8, -0.8, -0.9), (0.8, 1.0, 3.0), 0.036, 9000, 0.25, (0, 0, 0), head_extras),
    "Jaw": (jaw, (-0.6, -0.7, -0.3), (0.6, 0.2, 2.8), 0.036, 2600, 0.24, (0, -0.12, 0.3), jaw_extras),
    "TailBase": (tail_a, (-0.9, 3.1, -3.8), (0.9, 5.0, 0.5), 0.075, 2400, 0.4, (0, 4.05, -0.6), tail_extras),
    "TailTip": (tail_b, (-0.5, 3.6, -7.1), (0.5, 5.0, -2.7), 0.06, 1100, 0.32, (0, 4.08, -3.2), tail_tip_extras),
    "Thigh": (thigh, (0.0, 1.9, -0.9), (1.5, 4.7, 1.3), 0.07, 2000, 0.4, (0.68, 3.95, 0.0), list),
    "Shin": (shin, (0.4, 0.9, -0.7), (1.3, 2.8, 1.2), 0.055, 1000, 0.3, (0.82, 2.38, 0.84), list),
    "Foot": (foot, (0.2, -0.05, -0.7), (1.4, 1.5, 1.2), 0.05, 1000, 0.16, (0.82, 1.2, -0.42), foot_extras),
    "Arm": (arm, (0.3, 2.4, 1.6), (1.4, 4.4, 3.4), 0.055, 900, 0.18, (0.72, 3.95, 2.35), arm_extras),
}
HEAD_OFFSET = np.array([0, 6.45, 3.95])


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def paint(name, v, n, scale):
    f = v[:, 2]
    world = v + (HEAD_OFFSET if name in ("Head", "Jaw") else 0)
    if name == "Head":
        t = smoothstep(-0.02, 0.16, v[:, 1] + 0.05 * np.sin(f * 5))
    elif name == "Jaw":
        t = 0.12 * np.ones(len(v))
    elif name == "Body":
        lower = np.interp(f, [-1, 1.2, 2.2, 3.0, 3.4, 4.0], [3.5, 3.35, 3.8, 4.7, 5.6, 6.2])
        t = smoothstep(0.15, 0.6, v[:, 1] - lower)
    elif name.startswith("Tail"):
        t = smoothstep(-0.2, 0.15, v[:, 1] - np.interp(-f, [0.4, 1.8, 3.3, 5, 6.9], [4.0, 3.95, 4.05, 4.2, 4.6]))
    elif name == "Arm":
        t = 0.55 + 0.45 * smoothstep(2.9, 3.6, v[:, 1])
    else:
        t = 0.55 + 0.45 * smoothstep(0.3, 2.6, v[:, 1])
    t = t * 0.62
    if name == "Head":
        band = np.sin(f * 7.5 - np.abs(v[:, 1]) * 5 + 0.6)
        mask = smoothstep(0.08, 0.32, v[:, 1]) * (1 - smoothstep(1.9, 2.4, f))
        t += 0.38 * smoothstep(0.45, 0.75, band) * mask
        socket = np.linalg.norm(np.abs(v) * [1, 0, 0] + v * [0, 1, 1] - [0.45, 0.3, 0.92], axis=1)
        t += 0.4 * (1 - smoothstep(0.28, 0.42, socket))
    elif name != "Jaw":
        band = np.sin(world[:, 2] * 4.6 + world[:, 1] * 1.4 + 0.5 * np.sin(world[:, 1] * 3))
        t += 0.38 * smoothstep(0.35, 0.7, band) * smoothstep(0.3, 0.6, t)
    lo, hi = v.min(0) - 0.3, v.max(0) + 0.3
    count = int(np.clip(1.6 * 6 * np.prod(hi - lo) / scale**3 / 6, 200, 60000))
    seeds = rng.uniform(lo, hi, (count, 3))
    tree = cKDTree(v)
    distance, _ = tree.query(seeds)
    seeds = seeds[distance < scale * 0.55]
    d, index = cKDTree(seeds).query(v, k=2)
    edge = smoothstep(0.0, scale * 0.28, d[:, 1] - d[:, 0])
    tone = rng.uniform(0.84, 1.2, len(seeds))[index[:, 0]]
    shade = (0.45 + 0.62 * edge) * tone
    shade *= 0.86 + 0.16 * n[:, 1]
    relief = (edge - 0.5) * scale * 0.11
    kind = np.clip(t, 0, 1) * 200
    if name == "Jaw":
        inside = (np.abs(v[:, 0]) < np.interp(f, [0.3, 1.5, 2.5], [0.24, 0.19, 0.1])) & (n[:, 1] > 0.3)
        kind[inside] = MOUTH
        relief[inside] = 0
    if name == "Head":
        roof = (n[:, 1] < -0.75) & (v[:, 1] < mouth_line(f) + 0.06) & (f > 0.38)
        kind[roof] = MOUTH
        relief[roof] = 0
    return kind, shade, relief


def build(name):
    sdf, lo, hi, step, target, scale, pivot, extras = PARTS[name]
    axes = [np.arange(a, b, step) for a, b in zip(lo, hi)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    field = sdf(grid)
    v, f, _, _ = measure.marching_cubes(field, 0, spacing=(step,) * 3)
    v = v + np.array(lo)
    v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_reduction=max(0.0, 1 - target / len(f)))
    v = v.astype(float)
    eps = 0.02
    n = np.stack([sdf(v + e) - sdf(v - e) for e in np.eye(3) * eps], -1)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (face * n[f[:, 0]]).sum() < 0:
        f = f[:, ::-1]
    kind, shade, relief = paint(name, v, n, scale)
    v = v + n * relief[:, None]
    for ev, ef, ek, es in extras():
        f = np.vstack([f, ef + len(v)])
        v = np.vstack([v, ev])
        kind = np.concatenate([kind, ek])
        shade = np.concatenate([shade, es])
    v = v - np.array(pivot)
    v[:, 2] *= -1
    f = f[:, ::-1]
    return v, f, np.round(kind).astype(np.uint8), np.clip(shade * 160, 0, 255).astype(np.uint8)


def main(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    preview = {}
    for name in PARTS:
        v, f, kind, shade = build(name)
        lo, hi = v.min(0), v.max(0)
        packed = np.round((v - lo) / (hi - lo) * 65535).astype("<u2")
        raw = packed.tobytes() + np.stack([kind, shade], 1).tobytes() + f.astype("<u2").tobytes()
        pivot = np.array(PARTS[name][6], float)
        if name in ("Head", "Jaw"):
            pivot = pivot + HEAD_OFFSET
        pivot[2] *= -1
        fmt = lambda a: ", ".join(f"{x:.4f}" for x in a)
        text = (
            "--!strict\n\nreturn table.freeze({\n"
            f"\tVertices = {len(v)},\n\tTriangles = {len(f)},\n"
            f"\tMin = Vector3.new({fmt(lo)}),\n\tMax = Vector3.new({fmt(hi)}),\n\tPivot = Vector3.new({fmt(pivot)}),\n"
            f'\tData = "{base64.b64encode(raw).decode()}",\n}})\n'
        )
        (out / f"{name}.luau").write_text(text, newline="\n")
        preview[name] = dict(v=v.round(4).tolist(), f=f.tolist(), k=kind.tolist(), s=shade.tolist(), p=pivot.tolist())
        print(name, len(v), len(f), len(text) // 1024, "KB")
    if len(sys.argv) > 2:
        Path(sys.argv[2]).write_text(json.dumps(preview))


main(sys.argv[1])
