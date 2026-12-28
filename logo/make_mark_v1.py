#!/usr/bin/env python3
"""Generate the 道 (michi / the way) logo mark as a flat vector SVG.

Brush strokes are modeled as a cubic bezier centerline plus a quadratic
width profile, converted to smooth filled paths with round caps.
"""
import math

SIZE = 1024
# Content is drawn on a 512 logical canvas, then scaled to SIZE.
SCALE = SIZE / 512.0

INK = "#1A1A2E"
CREAM = "#F6F4EF"

# ---------------------------------------------------------------------------
# stroke model
# ---------------------------------------------------------------------------

def cubic(p, t):
    a, b, c, d = p
    mt = 1.0 - t
    x = mt**3 * a[0] + 3 * mt**2 * t * b[0] + 3 * mt * t**2 * c[0] + t**3 * d[0]
    y = mt**3 * a[1] + 3 * mt**2 * t * b[1] + 3 * mt * t**2 * c[1] + t**3 * d[1]
    return (x, y)

def cubic_der(p, t):
    a, b, c, d = p
    mt = 1.0 - t
    x = 3 * mt**2 * (b[0] - a[0]) + 6 * mt * t * (c[0] - b[0]) + 3 * t**2 * (d[0] - c[0])
    y = 3 * mt**2 * (b[1] - a[1]) + 6 * mt * t * (c[1] - b[1]) + 3 * t**2 * (d[1] - c[1])
    return (x, y)

def width_at(w0, w1, wm, t):
    return (1 - t) ** 2 * w0 + 2 * (1 - t) * t * wm + t**2 * w1

def stroke_path(cp, w0, w1, wm=None, steps=200, cap_steps=28):
    """Build a filled path for a stroke with round caps."""
    if wm is None:
        wm = (w0 + w1) / 2.0
    pts = []
    for i in range(steps + 1):
        t = i / steps
        pts.append((cubic(cp, t), cubic_der(cp, t), width_at(w0, w1, wm, t)))

    left, right = [], []
    for (b, d, w) in pts:
        dl = math.hypot(d[0], d[1])
        nx, ny = -d[1] / dl, d[0] / dl
        r = w / 2.0
        left.append((b[0] + nx * r, b[1] + ny * r))
        right.append((b[0] - nx * r, b[1] - ny * r))

    def cap_arc(center, radius, start_ang, end_ang):
        arc = []
        for i in range(cap_steps + 1):
            a = start_ang + (end_ang - start_ang) * i / cap_steps
            arc.append((center[0] + radius * math.cos(a), center[1] + radius * math.sin(a)))
        return arc

    d0 = pts[0][1]; d1 = pts[-1][1]
    a0 = math.atan2(d0[1], d0[0])
    a1 = math.atan2(d1[1], d1[0])
    r0 = pts[0][2] / 2.0
    r1 = pts[-1][2] / 2.0

    path = [f"M {left[0][0]:.2f} {left[0][1]:.2f}"]
    for p in left[1:]:
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    for p in cap_arc(pts[-1][0], r1, a1 - math.pi / 2, a1 + math.pi / 2):
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    for p in reversed(right):
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    for p in cap_arc(pts[0][0], r0, a0 + math.pi / 2, a0 + 3 * math.pi / 2):
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    path.append("Z")
    return " ".join(path)

# ---------------------------------------------------------------------------
# the character: 道 (michi)
# coordinates on a 512 logical canvas, content shifted to optical center
# ---------------------------------------------------------------------------

STROKES = [
    # --- 辶 walking radical ---
    ("zuo_dot",    [(150, 86),  (160, 98),  (166, 104), (174, 112)],  11, 20),   # dot
    ("fold",       [(217, 154), (178, 158), (138, 164), (104, 222)],  15, 2, 10),  # hook
    ("sweep",      [(87, 428),  (170, 412), (255, 404), (310, 388)],  10, 6, 24),  # 平捺
    # --- 首 head ---
    ("dot_l",      [(288, 90),  (294, 101), (299, 110), (306, 120)],  12, 21),
    ("dot_r",      [(362, 98),  (355, 106), (350, 113), (344, 124)],  12, 21),
    ("ichi",       [(268, 142), (345, 142), (392, 142), (418, 142)],  21, 16),
    ("vert_l",     [(280, 176), (280, 242), (280, 275), (280, 308)],  16, 16),
    ("inner_1",    [(284, 214), (335, 214), (360, 214), (386, 214)],  12, 12),
    ("inner_2",    [(284, 262), (335, 262), (360, 262), (386, 262)],  12, 12),
    ("vert_r",     [(390, 176), (390, 242), (390, 275), (390, 308)],  17, 17),
    ("soko",       [(270, 328), (335, 328), (367, 328), (400, 328)],  18, 15),
]

def scale_coords(strokes):
    out = []
    for s in strokes:
        cp = [((x + 4) * SCALE, (y - 4) * SCALE) for (x, y) in s[1]]
        out.append((s[0], cp, tuple(w * SCALE for w in s[2:])))
    return out

def build_svg(background_hex, ink_hex, with_bg=True, radius=0.225):
    scaled = scale_coords(STROKES)
    paths = "".join(
        f'<path fill="{ink_hex}" d="{stroke_path(cp, *w)}"/>'
        for (_, cp, w) in scaled
    )
    if with_bg:
        r = SIZE * radius
        bg = (f'<rect width="{SIZE}" height="{SIZE}" rx="{r:.1f}" fill="{background_hex}"/>')
    else:
        bg = ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" '
        f'viewBox="0 0 {SIZE} {SIZE}">{bg}{paths}</svg>'
    )

if __name__ == "__main__":
    with open("habit_mark_icon.svg", "w") as f:
        f.write(build_svg(CREAM, INK))
    with open("habit_mark_transparent.svg", "w") as f:
        f.write(build_svg(None, INK, with_bg=False))
    with open("habit_mark_icon_dark.svg", "w") as f:
        f.write(build_svg(INK, CREAM))
    print("wrote 3 svg files")
