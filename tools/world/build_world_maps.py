"""Authors the exploration maps (forest valley and abandoned mine).

    python3 tools/world/build_world_maps.py

Each map is described below with simple shapes (clearings, roads, cliffs) and
is written as data for the existing terrain pipeline:

    resources/world/maps/<map>_terrain.tres   TerrainMapData   (Terrain layer)
    resources/world/maps/<map>_props.tres     TerrainPropMapData (Decoration layer)

Gameplay objects stay hand-placed in the scenes; `MARKERS` prints their world
coordinates so scene positions can be kept in step with the layout.
Deterministic: rerunning produces identical files.

This is the fast authoring path for the demo. The production path is an
in-editor brush that edits the same two resources.
"""

import math
import os
import random

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "resources", "world", "maps")
CELL = 2.0

KIT = "res://resources/environment/kit/%s/%s.tres"
DEFINITIONS = {
    "bush_a": "res://resources/environment/forest/bushes/env_forest_bush_a.tres",
    "bush_b": "res://resources/environment/forest/bushes/env_forest_bush_b.tres",
    "rock_a": "res://resources/environment/forest/rocks/env_forest_rock_a.tres",
    "rock_b": "res://resources/environment/forest/rocks/env_forest_rock_b.tres",
}
for group, names in {
    "forest": "pine_a pine_b pine_sapling broadleaf_a broadleaf_b stump fallen_log flowers_purple flowers_blue mushrooms cliff_rock_a cliff_rock_b pebbles",
    "camp": "tent_a campfire crate barrel sack_pile lantern_post fence signpost log_bench banner_pole",
    "mine": "rail_straight mine_cart timber_support plank_walkway torch_stand crystal_cluster_a crystal_cluster_b stalagmites cave_rock_a cave_rock_b stone_pillar broken_pillar brazier",
}.items():
    for name in names.split():
        DEFINITIONS[name] = KIT % (group, name)


class Map:
    def __init__(self, name, width, height, token, feature, seed):
        self.name, self.w, self.h = name, width, height
        self.token = [[token] * width for _ in range(height)]
        self.feature = [[feature] * width for _ in range(height)]   # F forest, o open, . bare, # wall
        self.height = [[0.0] * width for _ in range(height)]
        self.props = []
        self.rng = random.Random(seed)

    def inside(self, c, r):
        return 0 <= c < self.w and 0 <= r < self.h

    def world(self, c, r):
        return ((c - (self.w - 1) * 0.5) * CELL, (r - (self.h - 1) * 0.5) * CELL)

    def cells(self):
        for r in range(self.h):
            for c in range(self.w):
                yield c, r

    def ellipse(self, cx, cy, rx, ry, token=None, feature=None, height=None, wobble=0.0):
        for c, r in self.cells():
            angle = math.atan2(r - cy, c - cx)
            k = 1.0 + wobble * math.sin(angle * 3.0 + cx) + wobble * 0.6 * math.sin(angle * 5.0 + cy)
            if ((c - cx) / (rx * k)) ** 2 + ((r - cy) / (ry * k)) ** 2 <= 1.0:
                if token:
                    self.token[r][c] = token
                if feature:
                    self.feature[r][c] = feature
                if height is not None:
                    self.height[r][c] = height

    def road(self, points, token="P", half_width=0.9, clearance=3.2, feature="o"):
        for c, r in self.cells():
            best = 1e9
            for (x0, y0), (x1, y1) in zip(points[:-1], points[1:]):
                dx, dy = x1 - x0, y1 - y0
                t = max(0.0, min(1.0, ((c - x0) * dx + (r - y0) * dy) / max(dx * dx + dy * dy, 1e-6)))
                best = min(best, math.hypot(c - (x0 + dx * t), r - (y0 + dy * t)))
            if best <= half_width:
                self.token[r][c] = token
            if best <= clearance and self.feature[r][c] == "F":
                self.feature[r][c] = feature
            if best <= clearance:
                self.height[r][c] = 0.0
                if self.feature[r][c] == "#":
                    self.feature[r][c] = feature

    def wall(self, c, r, height, token):
        self.feature[r][c] = "#"
        self.height[r][c] = height
        self.token[r][c] = token

    def place(self, prop, c, r, dx=0.0, dz=0.0, yaw=0.0, scale=1.0, dy=0.0):
        self.props.append((prop, int(c), int(r), dx, dy, dz, yaw, scale))

    def place_at(self, prop, x, y, yaw=0.0, scale=1.0, dy=0.0):
        """Place at fractional cell coordinates."""
        c, r = int(round(x)), int(round(y))
        self.place(prop, c, r, (x - c) * CELL, (y - r) * CELL, yaw, scale, dy)

    def near_wall(self, c, r):
        return any(self.inside(c + dc, r + dr) and self.feature[r + dr][c + dc] == "#" for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    def write(self, allowed="GDPSV"):
        os.makedirs(OUT, exist_ok=True)
        rows = ", ".join('"%s"' % "".join(row) for row in self.token)
        heights = ", ".join('"%s"' % ",".join(("%.1f" % v) for v in row) for row in self.height)
        with open(os.path.join(OUT, self.name + "_terrain.tres"), "w") as handle:
            handle.write('[gd_resource type="Resource" script_class="TerrainMapData" load_steps=2 format=3]\n\n'
                         '[ext_resource type="Script" path="res://scripts/terrain/terrain_map_data.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\n'
                         'map_id = &"%s"\ncell_size = %.1f\nrows = PackedStringArray(%s)\nallowed_tokens = PackedStringArray(%s)\nheight_rows = PackedStringArray(%s)\nseed = 1\n'
                         % (self.name, CELL, rows, ", ".join('"%s"' % t for t in allowed), heights))
        used = sorted({p[0] for p in self.props})
        lines = ['[gd_resource type="Resource" script_class="TerrainPropMapData" load_steps=%d format=3]\n' % (len(used) + len(self.props) + 3),
                 '[ext_resource type="Script" path="res://scripts/terrain/terrain_prop_map_data.gd" id="map"]',
                 '[ext_resource type="Script" path="res://scripts/terrain/terrain_prop_placement.gd" id="placement"]']
        lines += ['[ext_resource type="Resource" path="%s" id="%s"]' % (DEFINITIONS[name], name) for name in used]
        lines.append("")
        for index, (prop, c, r, dx, dy, dz, yaw, scale) in enumerate(self.props):
            lines += ['[sub_resource type="Resource" id="p%d"]' % index, 'script = ExtResource("placement")', 'definition = ExtResource("%s")' % prop,
                      "cell = Vector2i(%d, %d)" % (c, r), "local_offset = Vector3(%.2f, %.2f, %.2f)" % (dx, dy, dz),
                      "yaw_degrees = %.1f" % yaw, "uniform_scale = %.2f" % scale, ""]
        lines += ["[resource]", 'script = ExtResource("map")', 'map_id = &"%s"' % self.name,
                  "placements = Array[Resource]([%s])" % ", ".join('SubResource("p%d")' % i for i in range(len(self.props))), ""]
        with open(os.path.join(OUT, self.name + "_props.tres"), "w") as handle:
            handle.write("\n".join(lines))
        print("%s: %dx%d cells, %d props" % (self.name, self.w, self.h, len(self.props)))


def scatter(m, rules, wall_props):
    """Seeded decoration scatter driven by each cell's feature code."""
    rng = m.rng
    for c, r in m.cells():
        feature = m.feature[r][c]
        if feature == "#":
            # Cliff tops: only cells away from the rim edge, so props do not overhang.
            interior = all(not m.inside(c + dc, r + dr) or m.feature[r + dr][c + dc] == "#" for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            for chance, options in rules.get("#" + m.token[r][c], []) if interior else []:
                if rng.random() < chance:
                    prop, low, high = rng.choice(options)
                    m.place(prop, c, r, rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(-180, 180), rng.uniform(low, high))
                    break
            continue
        if m.near_wall(c, r) and wall_props and rng.random() < wall_props[0]:
            prop, scale = rng.choice(wall_props[1])
            m.place(prop, c, r, rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(-180, 180), scale * rng.uniform(0.85, 1.2))
            continue
        if m.token[r][c] in "PS":
            continue
        for chance, options in rules.get(feature, []):
            if rng.random() < chance:
                prop, low, high = rng.choice(options)
                m.place(prop, c, r, rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), rng.uniform(-180, 180), rng.uniform(low, high))
                break


def blocks_view(m, c, r):
    """True when a tall prop at (c, r) would sit between the camera (south-east)
    and nearby walkable open ground or road."""
    for step in range(1, 5):
        cc, rr = c - step, r - step
        if m.inside(cc, rr) and (m.feature[rr][cc] == "." or m.token[rr][cc] == "P"):
            return True
    return False


def forest_valley():
    m = Map("forest_valley", 44, 64, "G", "F", 7)
    rng = m.rng
    # Valley rim: tall northern cliffs with the mine, lower rim elsewhere.
    for c, r in m.cells():
        edge = min(c, m.w - 1 - c, m.h - 1 - r)
        rim = 2.2 + 1.2 * math.sin(c * 0.55) * math.sin(r * 0.4)
        if edge < rim:
            m.wall(c, r, 3.2 if edge < rim - 1.2 else 2.0, "G")
        north = 9.0 + 1.6 * math.sin(c * 0.5) + 0.8 * math.sin(c * 1.3)
        if r < north:
            m.wall(c, r, 6.5 if r < north - 3.0 else 4.0, "D")
    # Clearings.
    m.ellipse(22, 55, 8.5, 5.0, token="D", feature=".", wobble=0.06)        # merchant camp
    m.ellipse(22, 55, 4.0, 2.6, token="S")                                   # camp plaza
    m.ellipse(22, 34, 9.5, 7.5, token="D", feature=".", wobble=0.07)        # forest battle clearing
    m.ellipse(7.5, 41, 3.6, 3.2, token="G", feature="o", wobble=0.08)       # treasure nook
    m.ellipse(36, 31, 4.6, 4.2, token="D", feature=".", wobble=0.08)        # ore quarry
    m.ellipse(36, 31, 2.2, 2.0, token="S")
    m.ellipse(22, 21.5, 7.0, 5.2, token="D", feature=".", wobble=0.06)        # gate skirmish clearing
    m.ellipse(22, 14, 7.5, 4.6, token="D", feature=".", height=0.0, wobble=0.05)   # mine yard
    m.ellipse(22, 12, 4.0, 3.2, token="S", height=0.0)
    # Roads.
    m.road([(22, 51), (22, 46), (18.5, 42), (19.5, 38), (21, 36)])
    m.road([(18.5, 42), (12, 41.5), (8, 41)], half_width=0.6, clearance=2.4)
    m.road([(22, 28), (22.5, 23), (22, 17)])
    m.road([(29, 33), (33, 31.5), (36, 31)], half_width=0.6, clearance=2.4)
    m.road([(22, 17), (22, 10)], token="S", half_width=1.4, clearance=2.0)
    for r in (8, 9):                                   # notch in the cliff for the mine portal
        for c in (20, 21, 22, 23, 24):
            m.feature[r][c], m.height[r][c], m.token[r][c] = ".", 0.0, "S"

    scatter(m, {
        "F": [(0.34, [("pine_a", 0.85, 1.25), ("pine_a", 0.85, 1.25), ("pine_b", 0.9, 1.3), ("broadleaf_a", 0.85, 1.15), ("broadleaf_b", 0.9, 1.25)]),
              (0.16, [("bush_a", 0.9, 1.5), ("bush_b", 1.0, 1.8), ("pine_sapling", 0.8, 1.2)]),
              (0.06, [("stump", 0.8, 1.1), ("fallen_log", 0.8, 1.1), ("mushrooms", 1.0, 1.8), ("cliff_rock_b", 0.5, 0.9)])],
        "o": [(0.10, [("bush_a", 0.8, 1.2), ("bush_b", 0.9, 1.5), ("pine_sapling", 0.7, 1.0)]),
              (0.10, [("flowers_purple", 0.9, 1.5), ("flowers_blue", 0.9, 1.5), ("flowers_purple", 0.9, 1.5)]),
              (0.05, [("pebbles", 0.9, 1.6), ("stump", 0.7, 1.0), ("mushrooms", 1.0, 1.6)])],
        ".": [(0.03, [("pebbles", 0.9, 1.5), ("flowers_blue", 0.8, 1.2)])],
        "#G": [(0.30, [("pine_a", 0.9, 1.3), ("pine_b", 0.9, 1.3), ("broadleaf_a", 0.9, 1.1)]), (0.2, [("bush_a", 1.0, 1.6), ("bush_b", 1.0, 1.8)])],
        "#D": [(0.10, [("cliff_rock_a", 0.8, 1.5), ("cliff_rock_b", 1.0, 1.8), ("rock_a", 0.6, 1.0)]), (0.08, [("pine_b", 0.8, 1.1), ("pine_sapling", 0.9, 1.4)])],
    }, (0.42, [("rock_a", 0.75), ("rock_a", 0.55), ("cliff_rock_a", 0.9), ("cliff_rock_b", 1.1), ("cliff_rock_a", 0.7)]))
    # Keep the battle clearing and the camp centre free of scattered props.
    m.props = [p for p in m.props if not (math.hypot((p[1] - 22) / 8.0, (p[2] - 34) / 6.0) < 1.0 and p[0] != "flowers_blue")]
    m.props = [p for p in m.props if not (math.hypot((p[1] - 22) / 6.5, (p[2] - 55) / 3.6) < 1.0)]
    m.props = [p for p in m.props if not (math.hypot((p[1] - 22) / 6.2, (p[2] - 21.5) / 4.4) < 1.0)]
    tall = ("pine_a", "pine_b", "broadleaf_a", "broadleaf_b")
    m.props = [p for p in m.props if not (p[0] in tall and m.feature[p[2]][p[1]] != "#" and blocks_view(m, p[1], p[2]))]

    # --- Merchant camp (hand placed).
    for x, y, yaw in ((16.4, 53.0, 25), (15.8, 56.6, 100)):
        m.place_at("tent_a", x, y, yaw)
    m.place_at("campfire", 22.0, 56.3)
    for x, y, yaw in ((20.3, 57.4, 60), (23.7, 57.5, -55), (22.0, 58.4, 0)):
        m.place_at("log_bench", x, y, yaw)
    for x, y, prop, yaw, s in ((26.6, 52.3, "crate", 12, 1.0), (27.1, 52.9, "crate", 40, 0.85), (26.7, 52.6, "crate", -8, 0.8), (27.6, 53.8, "barrel", 0, 1.0),
                               (27.9, 54.5, "barrel", 0, 0.9), (26.2, 53.6, "sack_pile", 30, 1.0), (17.6, 58.2, "barrel", 0, 1.0), (18.2, 58.6, "crate", 20, 1.0),
                               (19.0, 52.0, "banner_pole", 10, 1.0), (25.2, 51.6, "banner_pole", -15, 1.0), (22.9, 50.5, "signpost", 20, 1.0)):
        m.place_at(prop, x, y, yaw, s, 0.9 if (x, y) == (26.7, 52.6) else 0.0)
    for x, y, yaw in ((18.2, 51.3, 0), (26.0, 51.0, 180), (15.4, 54.9, 90), (28.6, 55.4, 90), (20.2, 59.3, 0), (24.4, 59.3, 180)):
        m.place_at("lantern_post", x, y, yaw)
    for i in range(5):                                 # fence arcs left and right of the gate
        m.place_at("fence", 16.8 + i * 0.95, 50.7 - abs(i - 4) * 0.12, 6)
        m.place_at("fence", 23.9 + i * 0.95, 50.3 + i * 0.12, -6)
    for x, y in ((14.2, 52.0), (13.9, 57.5), (29.8, 52.6)):
        m.place_at(rng.choice(["pine_a", "broadleaf_a", "pine_b"]), x, y, rng.uniform(0, 360), rng.uniform(0.9, 1.15))

    # --- Road dressing.
    for x, y, yaw in ((23.6, 47.0, 0), (17.0, 42.6, 90), (25.2, 27.4, 0), (17.6, 17.2, 180)):
        m.place_at("lantern_post", x, y, yaw)
    m.place_at("signpost", 17.4, 40.6, -40)
    m.place_at("signpost", 29.8, 31.6, 60)
    # --- Treasure nook: ring of rocks around the chest.
    for angle in range(20, 340, 42):
        a = math.radians(angle + 180)
        m.place_at(rng.choice(["rock_a", "cliff_rock_b", "cliff_rock_a"]), 6.6 + math.cos(a) * 3.4, 41 + math.sin(a) * 3.0, rng.uniform(0, 360), rng.uniform(0.5, 0.8))
    m.place_at("fallen_log", 9.6, 43.4, 30)
    m.place_at("flowers_purple", 8.2, 39.6, 0, 1.4)
    # --- Ore quarry.
    for x, y, prop, s in ((33.2, 28.0, "rock_a", 0.7), (39.4, 28.6, "cliff_rock_a", 1.0), (40.0, 32.6, "rock_a", 0.8), (37.6, 35.0, "cliff_rock_b", 1.2),
                          (33.4, 34.6, "cliff_rock_a", 0.8), (35.0, 27.2, "cliff_rock_b", 1.0)):
        m.place_at(prop, x, y, rng.uniform(0, 360), s)
    m.place_at("mine_cart", 34.6, 32.6, 70)
    m.place_at("crate", 37.9, 29.6, 15)
    m.place_at("torch_stand", 38.4, 33.2)
    # --- Mine yard.
    for i in range(5):
        m.place_at("rail_straight", 22.0, 10.2 + i, 0)
    m.place_at("mine_cart", 22.0, 14.6, 0)
    for x, y, prop, yaw, s in ((18.4, 11.2, "crate", 20, 1.0), (18.9, 11.9, "barrel", 0, 1.0), (25.8, 11.4, "sack_pile", 0, 1.0), (26.2, 12.4, "crate", -15, 0.9),
                               (17.0, 14.8, "torch_stand", 0, 1.0), (27.0, 14.6, "torch_stand", 0, 1.0), (19.6, 9.6, "torch_stand", 0, 1.0), (24.4, 9.6, "torch_stand", 0, 1.0),
                               (16.6, 12.2, "tent_a", 70, 0.9), (27.6, 16.6, "signpost", 200, 1.0), (15.6, 16.2, "rock_a", 40, 0.6), (28.6, 12.0, "cliff_rock_a", 0, 0.9)):
        m.place_at(prop, x, y, yaw, s)
    m.write()
    return m


def abandoned_mine():
    m = Map("abandoned_mine", 28, 44, "S", "#", 19)
    rng = m.rng
    for c, r in m.cells():
        m.height[r][c] = 4.6
    def room(cx, cy, rx, ry, token, wobble=0.07):
        m.ellipse(cx, cy, rx, ry, token=token, feature=".", height=0.0, wobble=wobble)
    room(14, 38, 4.6, 3.6, "D")            # entry chamber
    room(14, 26, 7.2, 6.0, "D")            # crystal cavern (battle)
    room(5.5, 24, 3.0, 2.8, "D")           # treasure alcove
    room(14, 9, 7.0, 5.2, "S", 0.02)       # old dungeon hall
    m.road([(14, 36), (13, 33), (14.5, 30)], token="P", half_width=0.8, clearance=1.9, feature=".")
    m.road([(8, 25), (10, 25.5)], token="D", half_width=0.8, clearance=1.6, feature=".")
    m.road([(14, 21), (15, 17), (14, 13)], token="P", half_width=0.8, clearance=1.9, feature=".")
    for c, r in m.cells():                                   # wall tops read as dark rock
        if m.feature[r][c] == "#":
            m.token[r][c] = "G"      # "G" is the unlit rock-mass layer in the cave material set
    scatter(m, {".": [(0.025, [("stalagmites", 0.5, 0.9), ("crystal_cluster_b", 0.8, 1.4), ("cave_rock_b", 0.4, 0.6)])]},
            (0.5, [("cave_rock_a", 0.75), ("cave_rock_b", 1.0), ("stalagmites", 1.1), ("cave_rock_a", 0.55), ("crystal_cluster_b", 1.3)]))
    m.props = [p for p in m.props if not (math.hypot((p[1] - 14) / 5.6, (p[2] - 26) / 4.6) < 1.0)]      # keep the battle floor clear
    m.props = [p for p in m.props if not (math.hypot((p[1] - 14) / 5.2, (p[2] - 9) / 3.6) < 1.0)]
    # Entry chamber and tunnel.
    for i in range(7):
        m.place_at("rail_straight", 13.9 + 0.12 * math.sin(i), 37.0 - i, 4)
    m.place_at("mine_cart", 15.6, 37.6, 30)
    for x, y, yaw in ((13.4, 33.6, 12), (14.6, 20.6, -10), (14.9, 16.4, 8)):
        m.place_at("timber_support", x, y, yaw)
    for x, y in ((11.2, 37.0), (16.9, 39.2), (12.0, 31.6), (16.2, 18.6)):
        m.place_at("torch_stand", x, y)
    m.place_at("crate", 11.6, 39.6, 20)
    m.place_at("barrel", 12.3, 40.2)
    m.place_at("plank_walkway", 14.0, 31.4, 5)
    # Crystal cavern: big clusters around the rim, floor left open for combat.
    for x, y, s in ((8.2, 23.2, 1.5), (19.9, 22.2, 1.7), (20.3, 29.4, 1.3), (8.6, 29.8, 1.2), (14.2, 20.4, 1.0), (10.6, 21.2, 0.8), (18.0, 30.9, 0.9)):
        m.place_at("crystal_cluster_a", x, y, rng.uniform(0, 360), s)
    for x, y in ((9.6, 27.8), (18.8, 24.4), (16.6, 31.0), (11.6, 22.0)):
        m.place_at("crystal_cluster_b", x, y, rng.uniform(0, 360), 1.4)
    # Treasure alcove.
    m.place_at("crystal_cluster_a", 3.9, 22.4, 40, 0.9)
    m.place_at("torch_stand", 7.0, 22.2)
    m.place_at("sack_pile", 6.6, 25.8, 0)
    # Dungeon hall: pillars and braziers frame the exit.
    for x in (9.6, 18.4):
        for y in (6.6, 11.4):
            m.place_at("stone_pillar", x, y)
    m.place_at("broken_pillar", 10.4, 13.0, 30)
    for x, y in ((11.6, 5.4), (16.4, 5.4), (9.2, 9.0), (18.8, 9.0)):
        m.place_at("brazier", x, y)
    m.place_at("crystal_cluster_b", 19.6, 12.6, 0, 1.5)
    m.write("GDPSV")
    return m


MARKERS = {
    "forest_valley": {"party_spawn": (22, 57.6), "shop": (22.0, 52.4), "waypoint_camp": (25.4, 56.4), "encounter_forest": (22, 34), "encounter_return": (20.5, 40.0),
                      "chest": (6.4, 41.0), "ore_a": (36.4, 30.2), "ore_b": (37.6, 32.2), "ore_c": (34.9, 29.8), "waypoint_mine": (25.6, 14.6),
                      "mine_entrance": (22.0, 9.0), "dungeon_return": (22.0, 11.6), "encounter_gate": (22, 20.5), "encounter_gate_return": (22.5, 25.5)},
    "abandoned_mine": {"entrance_spawn": (14, 39.6), "encounter": (14, 26), "encounter_return": (13.6, 32.6), "chest": (5.2, 23.8), "exit": (14, 4.6),
                       "ore_a": (17.6, 38.6), "ore_b": (20.2, 26.6)},
}

if __name__ == "__main__":
    for builder in (forest_valley, abandoned_mine):
        built = builder()
        for name, (x, y) in MARKERS[built.name].items():
            wx = (x - (built.w - 1) * 0.5) * CELL
            wz = (y - (built.h - 1) * 0.5) * CELL
            print("  %-22s Vector3(%.1f, 0, %.1f)" % (name, wx, wz))
        art = ["".join("#" if built.feature[r][c] == "#" else built.token[r][c] if built.feature[r][c] != "F" else "f" for c in range(built.w)) for r in range(built.h)]
        with open(os.path.join(OUT, built.name + "_layout.txt"), "w") as handle:
            handle.write("\n".join(art) + "\n")
