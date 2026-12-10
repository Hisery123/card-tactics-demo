"""Generates the UI glyph icon set as SVG (white on transparent, 128x128).

    python3 tools/ui/generate_icons.py

Icons are single-colour so the UI can tint them with `modulate`. Add a new
entry to ICONS, rerun, then `godot --headless --import`.
"""

import math
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "ui", "icons")
W = 'fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round"'
F = 'fill="#fff"'


def poly(points, extra=F):
    return '<polygon points="%s" %s/>' % (" ".join("%.1f,%.1f" % p for p in points), extra)


def line(x1, y1, x2, y2, width=8):
    return '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" %s stroke-width="%s"/>' % (x1, y1, x2, y2, W, width)


def star4(cx, cy, r, inner=0.32):
    pts = []
    for i in range(8):
        a = math.pi / 4 * i - math.pi / 2
        rr = r if i % 2 == 0 else r * inner
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return poly(pts)


def arrow_up(length=70, head=16, width=7):
    """Arrow from (0,0) pointing to (0,-length)."""
    return (line(0, 0, 0, -length + head * 0.6, width)
            + poly([(0, -length - 4), (-head * 0.62, -length + head), (head * 0.62, -length + head)]))


def sword():
    blade = poly([(0, -52), (8, -40), (8, 18), (-8, 18), (-8, -40)])
    guard = '<rect x="-24" y="18" width="48" height="9" rx="4" %s/>' % F
    grip = '<rect x="-5" y="27" width="10" height="20" rx="3" %s/>' % F
    pommel = '<circle cx="0" cy="52" r="7" %s/>' % F
    return '<g transform="translate(64 64) rotate(45)">%s%s%s%s</g>' % (blade, guard, grip, pommel)


def move():
    out = ['<path d="M24 104 Q40 56 84 40" %s stroke-width="9" stroke-dasharray="2 19"/>' % W]
    out.append('<g transform="translate(84 40) rotate(62)">%s</g>' % poly([(0, -30), (-22, 8), (0, -2), (22, 8)]))
    out.append('<circle cx="24" cy="104" r="9" %s/>' % F)
    return "".join(out)


def arcane_shot():
    out = [star4(84, 44, 34)]
    for dx, dy, length, width in ((0, 0, 44, 8), (-16, 10, 30, 6), (12, 16, 28, 6)):
        x, y = 56 + dx, 72 + dy
        out.append(line(x, y, x - length * 0.707, y + length * 0.707, width))
    return "".join(out)


def volley():
    out = []
    for angle in (-44, -22, 0, 22, 44):
        out.append('<g transform="translate(64 112) rotate(%d)">%s</g>' % (angle, arrow_up(86 if angle == 0 else 80, 15, 6)))
    return "".join(out)


def flash():
    bolt = poly([(74, 8), (30, 70), (58, 70), (46, 120), (98, 50), (68, 50)])
    return bolt + star4(26, 30, 13) + star4(104, 98, 11)


def cocoon():
    out = []
    for i in range(8):
        a = math.pi / 4 * i + math.pi / 8
        out.append(line(64, 64, 64 + 54 * math.cos(a), 64 + 54 * math.sin(a), 4))
    for r in (18, 34, 50):
        pts = []
        for i in range(8):
            a = math.pi / 4 * i + math.pi / 8
            pts.append((64 + r * math.cos(a), 64 + r * math.sin(a)))
        out.append(poly(pts, W + ' stroke-width="4"'))
    out.append('<circle cx="64" cy="64" r="7" %s/>' % F)
    return "".join(out)


def coin():
    return ('<circle cx="64" cy="64" r="46" %s stroke-width="9"/>' % W
            + poly([(64, 36), (84, 64), (64, 92), (44, 64)]))


def ore():
    return (poly([(64, 12), (86, 44), (78, 108), (50, 108), (42, 44)])
            + poly([(26, 58), (38, 70), (40, 108), (14, 108), (12, 76)])
            + poly([(100, 50), (116, 72), (112, 108), (90, 108), (88, 66)]))


def supply():
    return ('<path d="M44 36 Q64 46 84 36 L78 22 Q64 28 50 22 Z" %s/>' % F
            + '<path d="M44 44 Q10 84 34 110 Q64 122 94 110 Q118 84 84 44 Q64 52 44 44 Z" %s/>' % F)


def slow():
    return (poly([(30, 16), (98, 16), (64, 60)]) + poly([(64, 68), (98, 112), (30, 112)], W + ' stroke-width="8"')
            + line(24, 14, 104, 14, 9) + line(24, 114, 104, 114, 9))


def bound():
    return ('<rect x="28" y="58" width="72" height="56" rx="8" %s/>' % F
            + '<path d="M42 58 V42 a22 22 0 0 1 44 0 V58" %s stroke-width="10"/>' % W)


def bow():
    return ('<path d="M40 14 Q104 64 40 114" %s stroke-width="9"/>' % W + line(40, 14, 40, 114, 4)
            + '<g transform="translate(22 64) rotate(90)">%s</g>' % arrow_up(84, 16, 6))


def skill():
    return star4(64, 64, 52, 0.36) + '<circle cx="64" cy="64" r="58" %s stroke-width="4"/>' % W


def shield():
    return '<path d="M64 12 L108 28 V62 Q108 98 64 118 Q20 98 20 62 V28 Z" %s/>' % F


def mouse_right():
    return ('<rect x="34" y="14" width="60" height="100" rx="30" %s stroke-width="7"/>' % W
            + '<path d="M64 14 a30 30 0 0 1 30 30 V56 H64 Z" %s/>' % F + line(64, 14, 64, 56, 6))


def heart():
    return '<path d="M64 112 L18 62 a26 26 0 0 1 46 -30 a26 26 0 0 1 46 30 Z" %s/>' % F


def unknown():
    return ('<path d="M44 46 a20 20 0 1 1 30 18 q-10 6 -10 18" %s stroke-width="11"/>' % W
            + '<circle cx="64" cy="104" r="7" %s/>' % F)


def hourglass_wait():
    return ('<circle cx="64" cy="64" r="48" %s stroke-width="8"/>' % W + line(64, 64, 64, 34, 8) + line(64, 64, 86, 72, 8))


ICONS = {
    "card_move": move, "card_attack": sword, "card_arcane_shot": arcane_shot, "card_volley": volley,
    "card_flash": flash, "card_cocoon": cocoon, "card_skill": skill, "card_shield": shield,
    "res_gold": coin, "res_ore": ore, "res_supply": supply,
    "status_slow": slow, "status_bound": bound,
    "unit_melee": sword, "unit_ranged": bow, "unit_controller": cocoon,
    "ui_mouse_right": mouse_right, "ui_heart": heart, "ui_unknown": unknown, "ui_wait": hourglass_wait,
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, builder in ICONS.items():
        with open(os.path.join(OUT, name + ".svg"), "w") as handle:
            handle.write('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">%s</svg>\n' % builder())
    print("wrote %d icons to %s" % (len(ICONS), os.path.normpath(OUT)))
