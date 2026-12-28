#!/usr/bin/env python3
"""Generate the 道 (michi / the way) logo mark as a flat vector SVG.

Brush strokes are modeled as centerlines (cubic bezier or polyline with
rounded corners) plus width profiles, converted to smooth filled paths
with round caps. Proportions derived from Hiragino Sans / Hiragino Mincho
reference renders of 道.
"""
import math

SIZE = 1024
SCALE = SIZE / 512.0

INK = "#1A1A2E"
CREAM = "#F6F4EF"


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


# ---------------------------------------------------------------------------
# centerline samplers
# ---------------------------------------------------------------------------

def sample_cubic(cp, steps=240):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        pts.append((cubic(cp, t), cubic_der(cp, t)))
    return pts


def round_poly_corner(a, b, c, radius):
    """Arc point at corner b turning from ab to bc with given radius."""
    v1 = (a[0] - b[0], a[1] - b[1])
    v2 = (c[0] - b[0], c[1] - b[1])
    l1 = math.hypot(*v1)
    l2 = math.hypot(*v2)
    u1 = (v1[0] / l1, v1[1] / l1)
    u2 = (v2[0] / l2, v2[1] / l2)
    dot = max(-0.9999, min(0.9999, u1[0] * u2[0] + u1[1] * u2[1]))
    ang = math.acos(dot)
    if ang < 1e-4 or ang > math.pi - 1e-4:
        return []
    t = radius / math.tan(ang / 2)
    p1 = (b[0] + u1[0] * t, b[1] + u1[1] * t)
    p2 = (b[0] + u2[0] * t, b[1] + u2[1] * t)
    bis = ((u1[0] + u2[0]), (u1[1] + u2[1]))
    bl = math.hypot(*bis)
    bis = (bis[0] / bl, bis[1] / bl)
    center = (b[0] + bis[0] * radius / math.sin(ang / 2),
              b[1] + bis[1] * radius / math.sin(ang / 2))
    a1 = math.atan2(p1[1] - center[1], p1[0] - center[0])
    a2 = math.atan2(p2[1] - center[1], p2[0] - center[0])
    d = a2 - a1
    while d > math.pi:
        d -= 2 * math.pi
    while d < -math.pi:
        d += 2 * math.pi
    steps = max(6, int(24 * abs(d) / math.pi))
    pts = []
    for i in range(steps + 1):
        a = a1 + d * i / steps
        pts.append((center[0] + radius * math.cos(a), center[1] + radius * math.sin(a)))
    return pts


def sample_poly(points, corner_radii, steps_per=80):
    out = []
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        cr = corner_radii[i] if i < len(corner_radii) else 0
        if i == 0:
            p0 = a
        else:
            p0 = round_poly_corner(points[i - 1], a, b, cr)[-1]
        if i == len(points) - 2:
            p1 = b
        else:
            arc = round_poly_corner(a, b, points[i + 2], corner_radii[i + 1])
            p1 = arc[0]
        n = steps_per
        for k in range(n):
            t = k / n
            out.append((lerp(p0, p1, t), (p1[0] - p0[0], p1[1] - p0[1])))
        if i < len(points) - 2:
            arc = round_poly_corner(a, b, points[i + 2], corner_radii[i + 1])
            for p in arc:
                tang = (p[0] - out[-1][0][0], p[1] - out[-1][0][1])
                out.append((p, tang))
    last = points[-1]
    if out:
        out.append((last, (last[0] - out[-1][0][0], last[1] - out[-1][0][1])))
    else:
        out.append((last, (0, 0)))
    return out


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ---------------------------------------------------------------------------
# outline building
# ---------------------------------------------------------------------------

def stroke_path(centerline, widths, steps=240, cap_steps=24):
    """centerline: list of (point, tangent). widths: function or list."""
    if callable(widths):
        wfun = widths
    else:
        wfun = None
    n = len(centerline)
    left, right = [], []
    pts = []
    for i, (b, d) in enumerate(centerline):
        dl = math.hypot(d[0], d[1])
        if dl < 1e-9:
            if i > 0:
                d = centerline[i - 1][1]
                dl = math.hypot(d[0], d[1])
        nx, ny = -d[1] / dl, d[0] / dl
        w = wfun(i / (n - 1)) if wfun else widths[i]
        r = w / 2.0
        pts.append((b, r))
        left.append((b[0] + nx * r, b[1] + ny * r))
        right.append((b[0] - nx * r, b[1] - ny * r))

    def cap_arc(center, radius, a0, a1):
        arc = []
        for i in range(cap_steps + 1):
            a = a0 + (a1 - a0) * i / cap_steps
            arc.append((center[0] + radius * math.cos(a), center[1] + radius * math.sin(a)))
        return arc

    # tangent angles at both ends
    t0 = (centerline[1][0][0] - centerline[0][0][0], centerline[1][0][1] - centerline[0][0][1])
    t1 = (centerline[-1][0][0] - centerline[-2][0][0], centerline[-1][0][1] - centerline[-2][0][1])
    a0 = math.atan2(t0[1], t0[0])
    a1 = math.atan2(t1[1], t1[0])

    path = [f"M {left[0][0]:.2f} {left[0][1]:.2f}"]
    for p in left[1:]:
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    for p in cap_arc(pts[-1][0], pts[-1][1], a1 - math.pi / 2, a1 + math.pi / 2):
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    for p in reversed(right):
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    for p in cap_arc(pts[0][0], pts[0][1], a0 + math.pi / 2, a0 + 3 * math.pi / 2):
        path.append(f"L {p[0]:.2f} {p[1]:.2f}")
    path.append("Z")
    return " ".join(path)


# ---------------------------------------------------------------------------
# the character: 道  (proportions derived from Hiragino reference)
# ---------------------------------------------------------------------------

def make_strokes():
    S = []

    def cubic_stroke(cp, w0, w1, wm):
        S.append(("cubic", cp, (w0, w1, wm)))

    def poly_stroke(points, corner_radii, widths):
        S.append(("poly", (points, corner_radii), widths))

    # --- 辶 walking radical ---
    cubic_stroke([(115, 62), (126, 75), (133, 86), (148, 104)], 21, 5, 16)        # dot 丶
    poly_stroke([(145, 222), (58, 232), (128, 268), (112, 456)], [0, 3, 12, 0], [21, 8, 15, 3])  # fold Z
    cubic_stroke([(205, 456), (345, 440), (415, 430), (435, 424)], 14, 8, 34)     # sweep 平捺

    # --- 首 head ---
    cubic_stroke([(218, 56), (229, 70), (242, 86), (266, 102)], 26, 6, 17)        # 丷 left 丶
    cubic_stroke([(342, 56), (333, 70), (322, 86), (304, 102)], 19, 6, 14)        # 丷 right ノ
    cubic_stroke([(205, 118), (320, 118), (370, 118), (435, 118)], 30, 24, 30)    # 一
    cubic_stroke([(210, 156), (210, 300), (210, 380), (210, 460)], 23, 23, 23)    # left vertical
    cubic_stroke([(430, 156), (430, 300), (430, 380), (430, 460)], 24, 24, 24)    # right vertical
    cubic_stroke([(206, 190), (320, 190), (370, 190), (434, 190)], 17, 17, 17)    # inner 1
    cubic_stroke([(206, 212), (320, 212), (370, 212), (434, 212)], 17, 17, 17)    # inner 2
    cubic_stroke([(205, 234), (320, 234), (370, 234), (435, 234)], 24, 20, 24)    # 目 bottom
    cubic_stroke([(205, 322), (320, 322), (370, 322), (435, 322)], 26, 22, 26)    # 首 bottom
    return S


def stroke_geometry(spec):
    """Sample (point, width) pairs for bbox/centering."""
    kind = spec[0]
    if kind == "cubic":
        _, cp, (w0, w1, wm) = spec
        cl = sample_cubic(cp)
        wfun = lambda t: width_at(w0, w1, wm, t)
        return cl, wfun
    else:
        _, (points, corner_radii), widths = spec
        cl = sample_poly(points, corner_radii)
        return cl, lambda t: lerp_w(widths, t, len(points))


def lerp_w(widths, t, npts):
    seg = t * (npts - 1)
    i = min(int(seg), npts - 2)
    f = seg - i
    return widths[i] + (widths[i + 1] - widths[i]) * f


def center_shift(strokes):
    minx = miny = 1e9
    maxx = maxy = -1e9
    for spec in strokes:
        cl, wfun = stroke_geometry(spec)
        for i, (p, _) in enumerate(cl):
            r = wfun(i / (len(cl) - 1)) / 2
            minx = min(minx, p[0] - r)
            maxx = max(maxx, p[0] + r)
            miny = min(miny, p[1] - r)
            maxy = max(maxy, p[1] + r)
    cx, cy = (minx + maxx) / 2, (miny + maxy) / 2
    return 256 - cx, 256 - cy


def translate_spec(spec, dx, dy):
    kind = spec[0]
    if kind == "cubic":
        _, cp, w = spec
        return (kind, [((x + dx) * SCALE, (y + dy) * SCALE) for (x, y) in cp], tuple(v * SCALE for v in w))
    _, (points, corner_radii), widths = spec
    return (kind, ([((x + dx) * SCALE, (y + dy) * SCALE) for (x, y) in points], tuple(r * SCALE for r in corner_radii)), tuple(v * SCALE for v in widths))


def build_svg(background_hex, ink_hex, with_bg=True, radius=0.225):
    raw = make_strokes()
    dx, dy = center_shift(raw)
    scaled = [translate_spec(s, dx, dy) for s in raw]
    paths = ""
    for spec in scaled:
        kind = spec[0]
        if kind == "cubic":
            _, cp, (w0, w1, wm) = spec
            cl = sample_cubic(cp)
            wfun = lambda t, a=w0, b=w1, c=wm: width_at(a, b, c, t)
        else:
            _, (points, corner_radii), widths = spec
            cl = sample_poly(points, corner_radii)
            wfun = lambda t, wl=widths, np=len(points): lerp_w(wl, t, np)
        paths += f'<path fill="{ink_hex}" d="{stroke_path(cl, wfun)}"/>'
    if with_bg:
        r = SIZE * radius
        bg = f'<rect width="{SIZE}" height="{SIZE}" rx="{r:.1f}" fill="{background_hex}"/>'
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
