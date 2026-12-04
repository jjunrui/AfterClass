"""Generate the castle and its outline on the campus map."""
from json import dump
from collections import defaultdict
from itertools import product
from math import atan2, cos, floor, hypot, pi, sin
from pathlib import Path
from site_layout import CASTLE_DEPTH, CASTLE_HALF_WIDTH, CASTLE_NAME, CASTLE_SOUTH, CASTLE_X

# Local +Z runs away from the main gate, toward geographic north.
ORIGIN = (CASTLE_X, 0.0, CASTLE_SOUTH)
BOUNDS = (-CASTLE_HALF_WIDTH, 0.0, CASTLE_HALF_WIDTH, CASTLE_DEPTH)
LEVELS = {"B2": -7.30, "B1": -3.65, "1F": 0.0, "2F": 6.4,
          "3F": 12.8, "4F": 19.2, "屋顶": 25.6}
CRYPT_STAIR = (-15.0, 63.3, -1.2, 67.1)
STONE, TRIM, FLOOR = "333741", "55545b", "494952"
BLACK, IRON, RED = "22252c", "282b34", "62343e"
WOOD, BRASS, WATER = "493735", "ad8156", "253d51"
LAMP, BLUE, PAPER = "efab6d", "96c4df", "ebe2d4"
MESH_CELL = 12
SURFACE_EPSILON = 0.0001


def pieces(rect, cuts):
    tiles = [rect]
    for x0, z0, x1, z1 in cuts:
        after = []
        for a, b, c, d in tiles:
            i, j, k, l = max(a, x0), max(b, z0), min(c, x1), min(d, z1)
            if i >= k or j >= l:
                after.append((a, b, c, d))
                continue
            after.extend(part for part in ((a, b, i, d), (k, b, c, d), (i, b, k, j), (i, l, k, d))
                         if part[0] < part[2] and part[1] < part[3])
        tiles = after
    return tiles


def bake_box_surfaces(nodes):
    """Clip interior and coincident faces, then group visible faces by material and position."""
    boxes, cells = {}, defaultdict(set)
    for index, node in enumerate(nodes):
        if node["t"] != "box" or node["em"]:
            continue
        pitch, yaw, roll = node["r"]
        quarter_turn = round(yaw / (pi / 2))
        if abs(pitch) > 1e-6 or abs(roll) > 1e-6 or abs(yaw - quarter_turn * pi / 2) > 1e-6:
            continue
        x, y, z = node["s"]
        if quarter_turn % 2:
            x, z = z, x
        bounds = tuple((round(p-d/2, 5), round(p+d/2, 5)) for p, d in zip(node["p"], (x, y, z)))
        occupied = tuple(product(*(range(floor((lo-SURFACE_EPSILON) / MESH_CELL),
                                        floor((hi+SURFACE_EPSILON) / MESH_CELL)+1)
                                   for lo, hi in bounds)))
        boxes[index] = (bounds, occupied)
        for cell in occupied:
            cells[cell].add(index)
        node["baked"] = True
    groups = defaultdict(list)
    for index, (bounds, occupied) in boxes.items():
        node = nodes[index]
        chunk = tuple(floor(p / MESH_CELL) for p in node["p"])
        group = groups[chunk, node["c"], min(node["s"]) >= 0.15]
        nearby = set().union(*(cells[cell] for cell in occupied))
        nearby.remove(index)
        for axis, (start, end) in enumerate(bounds):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            rect = (bounds[u][0], bounds[v][0], bounds[u][1], bounds[v][1])
            for side, plane in ((-1, start), (1, end)):
                cuts = []
                for other_index in sorted(nearby):
                    other, _ = boxes[other_index]
                    lo, hi = other[axis]
                    if plane < lo-SURFACE_EPSILON or plane > hi+SURFACE_EPSILON:
                        continue
                    outer = hi if side > 0 else lo
                    advance = side * (outer - plane)
                    if advance > SURFACE_EPSILON or abs(advance) <= SURFACE_EPSILON and other_index < index:
                        cuts.append((other[u][0], other[v][0], other[u][1], other[v][1]))
                for a, b, c, d in pieces(rect, cuts):
                    if min(c-a, d-b) > SURFACE_EPSILON:
                        group.append((axis, side, plane, a, b, c, d))
    return [{"c": color, "shadow": shadow, "faces": faces}
            for (_, color, shadow), faces in groups.items() if faces]


class Layout:
    def __init__(self):
        self.nodes = []
        self.overview = {"buildings": [], "courts": [], "labels": []}

    def add(self, kind, name, point, **fields):
        self.nodes.append({"t": kind, "n": name, "p": [round(v, 5) for v in point], **fields})

    def box(self, name, point, size, color=STONE, solid=False, rotation=(0, 0, 0), occludes=False):
        self.add("box", name, point, s=size, c=color, solid=solid, r=rotation,
                 em=color in (LAMP, BLUE), occludes=occludes)

    def column(self, name, x, z, y, height, radius, color=STONE, cap=None):
        self.add("cyl", name, (x, y + height / 2, z), h=height, rad=radius,
                 top=radius if cap is None else cap, sides=10, c=color)

    def label(self, text, point, height=0.55, yaw=0):
        self.add("label", "Sign", point, text=text, size=66, pixel=height / 66,
                 c=PAPER, r=(0, yaw, 0))

    def _lantern(self, point, cold, reach, energy):
        x, y, z = point
        self.box("Lantern", point, (0.23, 0.45, 0.23), BLUE if cold else LAMP)
        self.box("LanternCap", (x, y + 0.26, z), (0.37, 0.085, 0.37), IRON)
        self.box("LanternBase", (x, y - 0.24, z), (0.32, 0.068, 0.32), IRON)
        for dx, dz in product((-0.135, 0.135), repeat=2):
            self.box("LanternFrame", (x+dx, y, z+dz), (0.035, 0.48, 0.035), IRON)
        self.add("light", "LanternLight", point, rgb=(0.48, 0.70, 1.0) if cold else (1.0, 0.64, 0.38),
                 reach=reach, e=energy)

    def sconce(self, wall, facing, cold=False, reach=11.5, energy=2.4):
        x, y, z = wall
        dx, dz = facing
        self.box("SconcePlate", (x+dx*0.019, y+0.13, z+dz*0.019),
                 (0.085 if dx else 0.29, 0.54, 0.085 if dz else 0.29), IRON)
        self.box("SconceArm", (x+dx*0.21, y+0.253, z+dz*0.21),
                 (0.39 if dx else 0.078, 0.072, 0.39 if dz else 0.078), IRON)
        self._lantern((x+dx*0.38, y, z+dz*0.38), cold, reach, energy)

    def pendant(self, point, ceiling, cold=False, reach=11.5, energy=2.4):
        x, y, z = point
        self.box("PendantPlate", (x, ceiling, z), (0.25, 0.083, 0.25), IRON)
        self.box("PendantRod", (x, (ceiling + y + 0.25)/2, z),
                 (0.064, ceiling - y - 0.25, 0.064), IRON)
        self._lantern(point, cold, reach, energy)

    def lamp_post(self, base, lift, cold=False, reach=11.5, energy=2.4, solid=False):
        x, y, z = base
        self.box("LampPostFoot", (x, y+0.033, z), (0.235, 0.073, 0.235), IRON)
        height = lift - 0.21
        self.box("LampPost", (x, y+height/2, z), (0.11, height, 0.11), IRON, solid)
        self._lantern((x, y+lift, z), cold, reach, energy)

    def slab(self, name, rect, top, color=FLOOR, thickness=0.32, solid=True):
        x0, z0, x1, z1 = rect
        self.box(name, ((x0 + x1) / 2, top - thickness / 2, (z0 + z1) / 2),
                 (x1 - x0, thickness, z1 - z0), color, solid, occludes=solid)

    def floor(self, level, rect, cuts=(), color=FLOOR):
        for tile in pieces(rect, cuts):
            self.slab("Floor" + level, tile, LEVELS[level], color)

    def room(self, level, title, rect, ceiling=3.2, elevation=None):
        x0, z0, x1, z1 = rect
        mid = ((x0 + x1) / 2, (z0 + z1) / 2)
        y = LEVELS[level] if elevation is None else elevation
        self.add("zone", "Place", (mid[0], y + ceiling / 2, mid[1]),
                 title=f"{CASTLE_NAME} · {level} · {title}", s=(x1 - x0, ceiling, z1 - z0))

    def wall(self, axis, fixed, start, end, bottom, height, openings=(), thickness=0.7, color=STONE):
        """Openings are (center, width, bottom above floor, height)."""
        rect = (start, 0, end, height)
        cuts = [(c - w / 2, y, c + w / 2, y + h) for c, w, y, h in openings]
        for a, b, c, d in pieces(rect, cuts):
            along, y = (a + c) / 2, bottom + (b + d) / 2
            point = (along, y, fixed) if axis == "x" else (fixed, y, along)
            size = (c - a, d - b, thickness) if axis == "x" else (thickness, d - b, c - a)
            self.box("Wall", point, size, color, True, occludes=True)

    def ramp(self, start, end, width=3.6, sides=True):
        x, y, z = start
        dx, dy, dz = (b - a for a, b in zip(start, end))
        run = hypot(dx, dz)
        angle, yaw = atan2(dy, run), atan2(dx, dz)
        length = hypot(run, dy)
        normal = (-sin(angle) * dx / run, cos(angle), -sin(angle) * dz / run)
        center = tuple((a + b) / 2 - 0.16 * n for a, b, n in zip(start, end, normal))
        rotation = (-angle, yaw, 0)
        self.add("body", "RampCollision", center, s=(width, 0.32, length + 0.10), r=rotation)
        count = round(dy / 0.20)
        for index in range(count):
            along = (index + 0.5) / count
            point = (x + dx * along, y + dy * along - 0.12, z + dz * along)
            self.box("StoneTread", point, (width, 0.24, run / count + 0.02),
                     TRIM if index % 4 == 0 else FLOOR, rotation=(0, yaw, 0))
        if sides:
            for sign in (-1, 1):
                shift = sign * (width / 2 - 0.075)
                rail = ((x + end[0]) / 2 + cos(yaw) * shift,
                        (y + end[1]) / 2 + 0.47, (z + end[2]) / 2 - sin(yaw) * shift)
                self.box("StoneBalustrade", rail, (0.15, 0.95, length - 0.08),
                         TRIM, solid=True, rotation=rotation)

    def rail(self, x0, z0, x1, z1, top):
        self.box("Guard", ((x0+x1)/2, top + 0.61, (z0+z1)/2),
                 (0.25, 1.22, hypot(x1-x0, z1-z0)), IRON, True,
                 (0, atan2(x1-x0, z1-z0), 0))

    def arch(self, x, z, spring, width, rise, depth, color=TRIM):
        count = 15
        for index in range(count):
            a, b = index * pi / count, (index + 1) * pi / count
            x0, y0 = x + cos(a) * width / 2, spring + sin(a) * rise
            x1, y1 = x + cos(b) * width / 2, spring + sin(b) * rise
            self.box("ArchStone", ((x0+x1)/2, (y0+y1)/2, z),
                     (hypot(x1-x0, y1-y0) + 0.12, 0.62, depth), color,
                     rotation=(0, 0, atan2(y1-y0, x1-x0)))

    def crest(self, x, z, base, width, depth):
        for sign in (-1, 1):
            for along in range(-int(width/2) + 1, int(width/2), 3):
                self.box("Merlon", (x + along, base + 0.46, z + sign*depth/2),
                         (1.28, 0.92, 0.62), TRIM)
            for along in range(-int(depth/2) + 1, int(depth/2), 3):
                self.box("Merlon", (x + sign*width/2, base + 0.46, z + along),
                         (0.62, 0.92, 1.28), TRIM)

    def write(self):
        path = Path(__file__).resolve().parents[1] / "data" / "citadel.json"
        batches = bake_box_surfaces(self.nodes)
        with path.open("w", encoding="utf-8", newline="\n") as file:
            dump({"pos": ORIGIN, "yaw": pi, "bounds": BOUNDS, "overview": self.overview,
                  "nodes": self.nodes, "batches": batches}, file, ensure_ascii=False, separators=(",", ":"))
        print(f"{path.name}: {len(self.nodes)} objects, {len(batches)} surface batches")


def enceinte(s):
    for x in (-59, 59):
        s.box("RetainingRock", (x * 1.014, -5.9, 50), (2.4, 12, 102), BLACK)
    s.box("RearButtressRock", (0, -6.2, 100), (120, 12, 2.5), BLACK)
    s.slab("Foundation", (-60, -1, 60, 101), -8.31, BLACK, 5)
    s.wall("x", 0, -59, 59, 0, 10, [(0, 10, 0, 7)], 1.3)
    s.wall("x", 100, -59, 59, 0, 9, thickness=1.3)
    for x in (-59, 59):
        s.wall("z", x, 0, 100, 0, 9, thickness=1.3)
    s.crest(0, 50, 9.1, 117.6, 99.6)
    s.arch(0, -0.77, 4.75, 11.5, 2.75, 0.42)
    s.box("GateNamePlaque", (0, 8.52, -0.70), (6.3, 1.69, 0.18), IRON)
    s.label(CASTLE_NAME, (0, 8.54, -0.801), 1.05, pi)
    for x in (-8.5, 8.5, -53, 53):
        s.box("GateTower", (x, 7.1, 3.2), (5.4, 14.2, 9), BLACK, True)
        s.column("GateSpire", x, 3.1, 14.0, 6.7, 3.35, BLACK, 0.05)
        s.box("Banner", (x, 8, -1.38), (1.5, 4.5, 0.09), RED)
        for offset in (-2.45, 2.45):
            s.box("GatePilaster", (x+offset, 5.8, -1.47), (0.62, 11.6, 0.75), TRIM)
        for y in (2.8, 12.1, 13.77):
            s.box("GateCornice", (x, y, -1.41), (5.6, 0.29, 0.63), TRIM)
    for x in (-44, -32, -20, 20, 32, 44):
        s.box("CurtainButtress", (x, 3.55, -0.99), (1.85, 7.1, 1.5), STONE)
        s.box("ButtressCap", (x, 7.28, -1.12), (2.1, 0.38, 1.8), TRIM)
        s.box("ArrowSlit", (x+4.2, 6.8, -0.68), (0.24, 1.85, 0.12), BLACK)
    for z in (16, 33, 50, 67, 84):
        for x in (-59.9, 59.9):
            s.box("FlankButtress", (x, 3.95, z), (1.75, 7.9, 1.7), STONE)
            s.box("ButtressCap", (x, 8.1, z), (1.98, 0.40, 1.94), TRIM)
    for x in (-5.28, 5.28):
        s.sconce((x, 3.5, -0.65), (0, -1))


def gatehouse(s):
    # The two ground paths branch around the central arch and meet again inside.
    s.wall("x", 10.7, -59, 59, 0, 5.65,
           [(-19, 4.2, 0, 3.3), (0, 3.65, 0, 2.78), (24, 3.8, 0, 3.3)], 0.84, STONE)
    s.wall("z", -9, 10.7, 16, 0, 4.0, [(14.1, 3.0, 0, 2.75)])
    s.wall("z", 13, 10.7, 16, 0, 4.0, [(14.15, 3.0, 0, 2.75)])
    s.wall("z", -15.0, 0, 7.2, 0, 3.8, [(4.0, 2.6, 0, 2.65)])
    s.wall("z", 16.0, 0, 7.25, 0, 4.5)
    s.wall("x", 4.0, 16, 35, 0, 3.9, [(26.0, 3.0, 0, 2.7)])
    s.wall("z", 35, 0, 7.8, 0, 4.45, [(5.4, 3.5, 0, 3.8)])
    for x in (-19, 24, 0):
        s.sconce((x-2.53, 2.45, 10.28), (0, -1), cold=x > 0, reach=6)
        s.sconce((x+2.53, 2.45, 11.12), (0, 1), cold=x > 0, reach=6)
    s.room("1F", "东卫道", (-41, 6.8, -10, 16))
    s.room("1F", "西役道", (14, 6.8, 42, 16))
    s.room("1F", "内门门厅", (-9, 10.95, 13, 16))

    wall_walk = 4.2
    s.ramp((-40, 0, 5.4), (-23, wall_walk, 5.4), 2.9)
    s.ramp((42, 0, 5.4), (25, wall_walk, 5.4), 2.9)
    for a, b in ((-23, -19), (21, 25)):
        s.slab("GateStairLanding", (a, 3.9, b, 10.05), wall_walk, TRIM)
        s.rail(a, 3.9, b, 3.9, wall_walk)
    for a, b in ((-19, -2.2), (0, 21)):
        s.slab("BrokenGateWalk", (a, 7.83, b, 10.05), wall_walk, TRIM)
        s.rail(a, 7.83, b, 7.83, wall_walk)
        s.rail(a, 10.05, b, 10.05, wall_walk)
        for x in range(int(a) + 2, int(b), 4):
            s.box("WallWalkCorbel", (x, 3.2, 9.74), (0.59, 1.75, 1.2), TRIM)
    for x in (-2.65, 0.45):
        s.box("BrokenEdge", (x, wall_walk + 0.015, 8.94), (0.55, 0.035, 1.65), BRASS)
        s.lamp_post((x, wall_walk+1.22, 7.83), 0.34, reach=6.5, energy=1.65)
    s.room("1F", "门楼断桥", (-23, 7.8, 25, 10.1), ceiling=6.0, elevation=wall_walk)


def undercroft(s):
    b1, b2 = LEVELS["B1"], LEVELS["B2"]
    s.floor("B1", (-43, 25, 44, 72), ((-22, 47.8, -18, 63), (26, 50, 30, 64.2)), STONE)
    pool = (-14, 52, 18, 62)
    s.floor("B2", (-31, 44, 40, 71), (pool,), BLACK)
    for axis, fixed, a, b in (("x", 25, -43, 44), ("x", 72, -43, 44),
                              ("z", -43, 25, 72), ("z", 44, 25, 72)):
        s.wall(axis, fixed, a, b, b1, 3.45)
    for axis, fixed, a, b in (("x", 44, -31, 40), ("x", 71, -31, 40),
                              ("z", -31, 44, 71), ("z", 40, 44, 71)):
        s.wall(axis, fixed, a, b, b2, 3.55)
    s.wall("z", -16, 25, 72, b1, 3.43, [(33, 4.4, 0, 2.8), (63, 4.8, 0, 2.8)])
    s.wall("z", 15, 25, 72, b1, 3.43, [(34, 4.4, 0, 2.8), (58, 4.4, 0, 2.8)])
    s.wall("z", -29, 25, 53, b1, 3.43, [(33, 3.15, 0, 2.75), (43, 3.15, 0, 2.75)])
    s.wall("x", 48, -43, -22.6, b1, 3.43, [(-37, 3.2, 0, 2.74)])
    s.wall("z", -27, 53, 72, b1, 3.43, [(59, 3.5, 0, 2.78), (67, 3.2, 0, 2.72)])
    s.wall("x", 48, -16, 15, b1, 3.43, [(-10.1, 3.4, 0, 2.78), (9, 3.0, 0, 2.78)])
    s.wall("z", 3, 41, 72, b1, 3.43, [(54, 3.1, 0, 2.7), (65.6, 3.4, 0, 2.7)])
    s.wall("z", 26, 25, 48, b1, 3.43, [(34, 3.4, 0, 2.8)])
    s.wall("z", 34, 55, 72, b1, 3.43, [(57.6, 3.0, 0, 2.8)])
    s.ramp((-20, b2, 62), (-20, b1, 48), 3.6)
    s.ramp((28, b2, 51), (28, b1, 64), 3.6)
    s.ramp((-6, b1, 42), (-6, 0, 31), 3.6)
    s.ramp((-30, b1, 57), (-30, 0, 46), 3.6)
    s.ramp((36, b1, 52), (36, 0, 40), 3.6)
    s.room("B1", "地下回廊", (-16, 26, 15, 72))
    s.room("B1", "旧书库", (-43, 26, -16, 72))
    s.room("B1", "档案地库", (15, 26, 44, 72))
    s.room("B1", "封存库", (-43, 48, -27, 72))
    s.room("B1", "地基暗道", (-16, 48, 3, 72))
    s.room("B2", "蓄水厅", (-31, 44, 40, 71))
    s.slab("CisternBed", pool, b2 - 0.75, BLACK)
    s.slab("CisternWater", pool, b2 - 0.30, WATER, 0.05, False)
    for crossing in ((-10.0, 52, -6.5, 56.8), (-10, 56.0, -1.6, 58.9),
                     (-4.9, 58.0, -1.6, 62.0), (8.0, 52, 11.5, 55.9),
                     (8.0, 58.0, 11.5, 62)):
        s.slab("CisternCauseway", crossing, b2, TRIM, 0.79)
    s.ramp((-12, b2-0.75, 57.6), (-12, b2, 52), 2.7, False)
    s.ramp((15.5, b2-0.75, 56.8), (15.5, b2, 62), 2.7, False)
    for x in (-8.2, 9.75):
        s.pendant((x, b2+2.65, 55.9), b1-0.32, True, 6.4, 1.5)
    for center in (-20.0, 22.3):
        east_end = center + (3.9 if center > 0 else 6)
        s.wall("x", 63, center - 6, east_end, b2, 3.43, [(center, 3.4, 0, 2.7)])
        s.wall("x", 49, center - 5.3, center + 5.3, b2, 3.43, [(center + 1.8, 2.8, 0, 2.7)])
    for x in (-28, -10, 7, 22, 36):
        s.pendant((x, b2+2.26, 65), b1-0.32, True, 10.5, 2.1)
    for x in (-37, -24, -11, 6, 21, 39):
        for z in (31, 54, 68):
            s.pendant((x, b1+2.44, z), -0.32, x > 15, 10.0)
    for x in (-14, 17):
        s.column("CisternPier", x, 57.5, b2, 3.4, 0.63, TRIM)
    for z in (47.5, 53.7, 60):
        s.box("CisternCeilingRib", (0, b2+3.4, z), (61.8, 0.2, 0.45), TRIM)


def ground_floor(s):
    cuts = ((-8, 30.9, -4, 43), (-32, 45.9, -28, 58), (34, 39.9, 38, 53))
    s.floor("1F", (-58.4, 0.0, 58.4, 99.4), (*cuts, CRYPT_STAIR))
    for a, b, c, d in cuts:
        s.rail(a, b, a, d, 0)
        s.rail(c, b, c, d, 0)
        s.rail(a, d, c, d, 0)
    s.wall("x", 16, -53, 53, 0, 6.3, [(-37, 5, 0, 3.8), (0, 9, 0, 6.0), (37, 5, 0, 3.8)])
    s.wall("x", 54, -53, 53, 0, 6.28, [(-38, 6, 0, 4.3), (0, 12, 0, 5), (35, 6, 0, 4.3)])
    for x in (-53, 53):
        s.wall("z", x, 16, 54, 0, 6.34, [(32, 3.1, 0, 3.35)])
    for x in (-15, 15):
        s.wall("z", x, 16, 54, 0, 6.4, [(24, 6, 0, 4.7), (46.5, 5.2, 0, 4.4)])
    s.wall("z", -41, 16, 54, 0, 5.45, [(z, 3.6, 0, 3.35) for z in (20.5, 42.7, 49.5)])
    s.wall("x", 34, -41, -15, 0, 4.8, [(x, 3.4, 0, 3.0) for x in (-34.8, -20.5)])
    s.wall("x", 46, -53, -41, 0, 4.7, [(-49, 3.5, 0, 3.15)])
    s.wall("z", 28, 16, 54, 0, 5.3, [(z, 3.7, 0, 3.25) for z in (25.7, 44.3, 51)])
    s.wall("z", 42, 16, 54, 0, 4.9, [(z, 3.5, 0, 3.25) for z in (20.8, 36.6, 46.7)])
    s.wall("x", 34, 15, 42, 0, 5.2, [(x, 3.55, 0, 3.2) for x in (20.6, 36.8)])
    s.room("1F", "讲坛与后堂", (-41, 34, -15, 54))
    s.room("1F", "东卫休息室", (-53, 46, -41, 54))
    s.room("1F", "灯册阅览室", (15, 16, 28, 34))
    s.room("1F", "封存索引室", (28, 34, 42, 54))
    s.room("1F", "南门与前院", (-58, 0, 58, 16))
    s.room("1F", "主庭大厅", (-15, 16, 15, 54))
    s.room("1F", "旧讲堂", (-53, 16, -15, 54))
    s.room("1F", "档案馆", (15, 16, 53, 54))
    s.room("1F", "内庭", (-53, 54, 53, 76))
    s.room("1F", "北后庭", (-17, 76, 17, 96))
    for x in (-11.4, 11.4):
        for z in (20, 29, 40, 51):
            s.column("NavePillar", x, z, 0, 11.9, 0.92, STONE)
            s.box("PillarPlinth", (x, 0.43, z), (2.15, 0.86, 2.15), TRIM)
            inward = 1 if x < 0 else -1
            s.sconce((x+inward*0.84, 3.4, z), (inward, 0), reach=12, energy=3.2)
    for z in (21, 49, 53):
        s.arch(0, z, 7.4, 23, 4.4, 0.75)
    s.slab("CentreRunner", (-2.6, 17.2, 2.6, 51.7), 0.014, RED, 0.04, False)
    for z in (25, 31, 37):
        for x in (-38, -29):
            s.box("Pew", (x, 0.52, z), (5.2, 1.04, 0.75), WOOD, True)
    for z in (21.5, 28.5, 33.5, 49):
        for x in (24, 30.5, 40.5):
            s.box("ArchiveShelf", (x, 1.25, z), (0.90, 2.5, 2.4), WOOD, True)
            for row in (0.4, 0.91, 1.42, 1.93):
                s.box("ShelfBand", (x, row, z), (1.06, 0.12, 2.5), BRASS)
    for x, inward, intervals in ((-53, 1, (20, 36, 50)), (-41, 1, (25, 36, 52.2)),
                                 (-15, -1, (20, 36, 50)), (28, -1, (19, 36, 47)),
                                 (42, -1, (23, 31, 50)), (53, -1, (20, 36, 50))):
        for z in intervals:
            s.sconce((x+inward*0.35, 3.15, z), (inward, 0), cold=x > 0 and z > 23)
    for x in (-42, -25, -7, 7, 25, 42):
        s.column("CourtBrazierBase", x, 70.12, 0, 1.3, 0.46, IRON, 0.37)
        s.lamp_post((x, 1.3, 70.12), 0.27, reach=9.2)
    s.ramp((-47, 0, 24), (-47, 6.4, 41))
    s.ramp((46, 0, 42), (46, 6.4, 24))


def wards(s):
    # The lower ward stays on grade while stairs lead to the galleries on either side.
    s.wall("x", 61, -54, 54, 0, 4.85,
           [(-50.5, 5.1, 0, 4.2), (-27, 4.3, 0, 3.1), (10, 4.1, 0, 3.3), (43, 5, 0, 3.6)])
    s.wall("x", 69, -54, 54, 0, 4.75,
           [(-50.5, 4.8, 0, 4.55), (-10, 4.8, 0, 3.4), (29, 5.2, 0, 3.65)])
    for x, z in ((-27, 61), (10, 61), (-10, 69), (29, 69)):
        s.arch(x, z, 1.65, 5.3, 1.85, 0.8)
        s.sconce((x+3.0, 2.45, z-0.35), (0, -1), cold=x > 20, reach=8.1)
    s.wall("z", -25, 62.8, 69, 0, 3.5, [(66, 2.75, 0, 2.65)], 0.64)
    s.wall("z", 17, 61, 69, 0, 3.9, [(65, 3.05, 0, 2.8)], 0.66)
    s.wall("z", 38, 69, 76, 0, 3.65, [(72.5, 3.2, 0, 2.9)], 0.62)
    s.slab("SmithyRoof", (17, 61, 30, 69), 4.05, BLACK)
    s.slab("WatchPostRoof", (-42, 61.1, -25, 69), 3.86, BLACK)
    s.box("WatchPostBench", (-28.4, 0.53, 64.3), (1.1, 1.06, 3.5), WOOD, True)
    s.box("Forge", (25.5, 0.60, 63.2), (2.7, 1.2, 2.0), IRON, True)
    s.lamp_post((25.5, 1.2, 63.2), 0.40, reach=7.5, energy=2.8)
    s.room("1F", "炉间", (17, 61, 30, 69))
    s.room("1F", "卫兵值房", (-42, 61, -25, 69))
    s.room("1F", "曲折内庭", (-25, 55, 17, 75))
    crypt_stair(s)

    west_y = 2.6
    s.ramp((-50.5, 0, 56), (-50.5, west_y, 71), 3.25)
    s.slab("UpperWard", (-54, 71, -33, 86), west_y, TRIM, 2.6)
    s.rail(-54, 71, -52.15, 71, west_y)
    s.rail(-48.85, 71, -33, 71, west_y)
    s.rail(-54, 71, -54, 86, west_y)
    s.rail(-54, 86, -33, 86, west_y)
    s.rail(-33, 71, -33, 79.0, west_y)
    s.rail(-33, 83.1, -33, 86, west_y)
    s.ramp((-41, west_y, 79.5), (-41, 6.4, 66.05))
    s.wall("z", -47.0, 73.5, 83.5, west_y, 2.5, [(77.4, 3.1, 0, 2.4)])
    s.room("1F", "东卫台", (-54, 71, -33, 86), elevation=west_y)
    s.sconce((-47.35, west_y+2.02, 81.5), (-1, 0), reach=9.0)
    s.lamp_post((-43.45, LEVELS["2F"], 65.5), 1.30, reach=7.2)


def galleries(s):
    upper = LEVELS["2F"]
    west_holes = ((-49, 22, -45, 41), (-43, 22, -27, 39))
    east_holes = ((44, 24, 48, 44), (25, 30, 41, 45))
    for rect, holes in (((-53, 16, -15, 66), west_holes), ((15, 16, 53, 66), east_holes)):
        s.floor("2F", rect, holes)
    s.floor("2F", (-15, 31, 15, 36), color=TRIM)
    for z in (31, 36):
        s.rail(-15, z, 15, z, upper)
    for a, b, c, d in (west_holes[1], east_holes[1]):
        for x in (a, c):
            s.rail(x, b, x, d, upper)
        s.rail(a, d, c, d, upper)
        if a > 0:
            s.rail(a, b, 35.9, b, upper)
            s.rail(39.9, b, c, b, upper)
        else:
            s.rail(a, b, c, b, upper)
    for x, a, b, end in ((-49, 22, 41, 22), (48, 24, 44, 44)):
        inside_x = x + (4 if x < 0 else -4)
        s.rail(x, a, x, b, upper)
        s.rail(inside_x, a, inside_x, b, upper)
        s.rail(x, end, inside_x, end, upper)
    for x in (-15, 15):
        s.rail(x, 16, x, 31, upper)
        s.rail(x, 36, x, 54, upper)
    for a, b, stair in ((-53, -15, -35), (15, 53, 35)):
        s.wall("x", 16, a, b, upper, 6.35, [((a+b)/2, 10, 1.5, 2.7)])
        openings = [(stair, 5.2, 0, 6.0)]
        if stair < 0:
            openings.append((-41, 3.3, 0, 3.4))
        s.wall("x", 54, a, b, upper, 6.35, openings)
    for x in (-53, 53):
        s.wall("z", x, 16, 54, upper, 6.35, [(z, 2.1, 1.28, 3.7) for z in (22, 30, 39, 48)])
        s.rail(x, 54, x, 66, upper)
    for a, b in ((-53, -43.1), (-38.9, -30.65), (-26.45, -15), (15, 18.8), (24.2, 53)):
        s.rail(a, 66, b, 66, upper)
    ward_gallery(s, upper)
    for x in (-15, 15):
        for z in (20, 29, 39, 50):
            s.column("UpperArcadeColumn", x, z, upper, 5.95, 0.55, TRIM)
    for x in (-49, -31, -17, 17, 32, 49):
        for z in (19, 41, 52):
            s.pendant((x, upper+3.55, z), LEVELS["3F"]-0.32, x > 0, 12.8)
    s.room("2F", "讲堂楼座", (-53, 16, -15, 66))
    s.room("2F", "档案回廊", (15, 16, 53, 66))
    s.room("2F", "主庭空桥", (-15, 31, 15, 36))
    s.ramp((-35, upper, 49), (-35, 12.8, 64))
    s.ramp((35, upper, 49), (35, 12.8, 64))

    top = LEVELS["3F"]
    skywell = (-5.5, 38, 5.5, 47.5)
    for rect, holes in (((-53, 16, -15, 69), ((-37, 48, -33, 64),)),
                        ((15, 16, 53, 69), ((33, 48, 37, 64),)),
                        ((-15, 16, 15, 54), (skywell,))):
        s.floor("3F", rect, holes)
    for x in (-5.5, 5.5):
        s.rail(x, 38, x, 47.5, top)
    for z in (38, 47.5):
        s.rail(-5.5, z, 5.5, z, top)
    for a in (-37, 33):
        s.rail(a, 48, a, 64, top)
        s.rail(a+4, 48, a+4, 64, top)
        s.rail(a, 48, a+4, 48, top)
    for x in (-53, 53):
        s.rail(x, 16, x, 69, top)
    s.rail(-53, 16, 53, 16, top)
    for a, b in ((-53, -14), (-8, 8), (14, 53)):
        s.rail(a, 54 if a == -8 else 69, b, 54 if a == -8 else 69, top)
    for x in (-11, 11):
        s.floor("3F", (x-3, 54, x+3, 76))
        for edge in (-3, 3):
            openings = [(z, 2.1, 1.12, 1.9) for z in (58, 70)]
            if x * edge > 0:
                openings.append((63.5, 4.8, 0, 3.15))
                a, b = sorted((x+edge, x+4 * (1 if x > 0 else -1)))
                s.floor("3F", (a, 61.1, b, 65.9), color=TRIM)
                for z in (61.1, 65.9):
                    s.rail(a, z, b, z, top)
            else:
                openings.append((64, 2.1, 1.12, 1.9))
            s.wall("z", x+edge, 54, 76, top, 3.7, openings, 0.35)
        s.slab("LinkRoof", (x-3.32, 54, x+3.32, 76.2), top+4.0, BLACK)
        for z in (57, 64, 71):
            s.pendant((x, top+2.83, z), top+3.68, x > 0, 9)
    s.room("3F", "东上层平台", (-53, 16, -15, 69))
    s.room("3F", "西上层平台", (15, 16, 53, 69))
    s.room("3F", "主庭屋台", (-15, 16, 15, 54))
    s.room("3F", "东侧高廊", (-14, 54, -8, 76))
    s.room("3F", "西侧高廊", (8, 54, 14, 76))
    for x, title in ((-36, "礼拜堂"), (36, "观星室")):
        z0, z1 = 24, 42
        a, b = x - 10, x + 10
        for z in (z0, z1):
            s.wall("x", z, a, b, top, 5.1, [(x, 5, 0, 4.3)])
            s.arch(x, z, top+2.35, 5.25, 1.92, 0.82)
        for edge in (a, b):
            s.wall("z", edge, z0, z1, top, 5.1, [(z, 2.55, 1.1, 3.25) for z in (29, 37)])
        s.slab("PavilionRoof", (a-0.4, z0-0.4, b+0.4, z1+0.4), top+5.32, BLACK)
        s.crest(x, 33, top+5.32, 20.75, 18.75)
        for edge in (a, b):
            s.column("PavilionPinnacle", edge, 33, top+5.32, 3.4, 1.17, BLACK, 0.04)
            inward = 1 if edge == a else -1
            s.sconce((edge+inward*0.35, top+2.68, 33), (inward, 0), cold=x > 0, reach=10.9)
        s.box("PavilionTable", (x-5, top+0.65, 33), (2.3, 1.3, 2.3), TRIM, True)
        s.box("PavilionTable", (x+5, top+0.65, 33), (2.3, 1.3, 2.3), TRIM, True)
        s.room("3F", title, (a, z0, b, z1))


def crypt_stair(s):
    left, front, right, rear = CRYPT_STAIR
    z = (front + rear) / 2
    s.ramp((left + 1.35, LEVELS["B1"], z), (right, 0, z), 3.45)
    s.rail(left, front, right, front, 0)
    s.rail(left, rear, right, rear, 0)
    s.rail(left, front, left, rear, 0)
    s.wall("z", right + 0.30, front, rear, 0, 3.45, [(z, 3.48, 0, 2.75)], 0.45)
    s.sconce((-15.65, LEVELS["B1"]+2.10, 66.2), (1, 0), True, 6.8)
    s.sconce((right+0.525, 2.98, z), (1, 0), reach=7.0)


def ward_gallery(s, upper):
    # Offset the exits so the gallery adds a second route between the two wings
    # and a view down into the ward through the arcade.
    for deck in ((-15, 55.8, -6, 59.8), (-10, 59.8, -6, 61.8), (-10, 61.8, 15, 65.8)):
        s.floor("2F", deck, color=TRIM)
    for x, a, b in ((-15, 54, 55.8), (-15, 59.8, 66), (15, 54, 61.8), (15, 65.8, 66)):
        s.rail(x, a, x, b, upper)
    for a, b, c, d in ((-15, 55.8, -6, 55.8), (-6, 55.8, -6, 61.8),
                       (-6, 61.8, 15, 61.8), (-10, 65.8, 15, 65.8),
                       (-10, 59.8, -10, 65.8), (-15, 59.8, -10, 59.8)):
        s.rail(a, b, c, d, upper)
    for z in (61.8, 65.8):
        s.wall("x", z, -4, 8, upper, 3.6,
               [(x, 2.55, 1.08, 2.08) for x in (-2, 2, 6)], 0.38, STONE)
    s.slab("WardGalleryRoof", (-4.35, 61.45, 8.35, 66.15), upper+3.84, BLACK)
    for x, z in ((-12.4, 55.8), (-8.2, 65.8), (11.3, 61.8)):
        s.lamp_post((x, upper+1.22, z), 0.42, x > 0, 8.0)
    s.pendant((3.0, upper+2.38, 63.75), upper+3.52, True, 8.0)
    s.room("2F", "折廊", (-15, 55.8, -6, 59.8))
    s.room("2F", "内庭瞭望廊", (-10, 61.8, 15, 65.8))


def archive_mezzanine(s):
    middle, upper = 3.2, LEVELS["2F"]
    s.ramp((33.05, 0.0, 37.0), (33.05, middle, 44.25), 3.25)
    s.slab("ArchiveLanding", (31.18, 44.25, 40.15, 46.65), middle, TRIM)
    s.rail(31.18, 44.25, 31.18, 46.65, middle)
    s.rail(31.18, 46.65, 40.15, 46.65, middle)
    s.rail(40.15, 44.25, 40.15, 46.65, middle)
    s.rail(34.69, 44.25, 36.23, 44.25, middle)
    s.ramp((37.9, middle, 44.25), (37.9, upper, 33.45), 3.3)
    s.floor("2F", (35.9, 30.0, 39.9, 33.45), color=TRIM)
    s.rail(35.9, 30.0, 35.9, 33.45, upper)
    s.rail(39.9, 30.0, 39.9, 33.45, upper)
    s.room("1F", "档案折梯平台", (31.18, 44.25, 40.15, 46.65), 2.75, middle)
    s.pendant((34.8, 5.47, 45.85), 6.08, True, reach=8.8)


def east_bastion(s):
    ward = 2.6
    y2, y3, y4 = (LEVELS[name] for name in ("2F", "3F", "4F"))
    keep = (-33, 75.8, -18.8, 94.6)
    s.slab("BastionFooting", keep, ward, TRIM, 2.6)
    s.floor("2F", keep, ((-31, 79, -27, 90.65),))
    s.floor("3F", keep, ((-25, 77.6, -21, 92.25),))
    s.floor("4F", keep, ((-31, 79.9, -27, 92),))
    s.ramp((-29, ward, 80), (-29, y2, 90.65))
    s.ramp((-23, y2, 91.8), (-23, y3, 77.6))
    s.ramp((-29, y3, 80.5), (-29, y4, 92))
    for a, b, c, d, end, y in ((-31, 79.0, -27, 90.65, 79.0, y2),
                              (-25, 77.6, -21, 92.25, 92.25, y3),
                              (-31, 79.9, -27, 92.0, 79.9, y4)):
        s.rail(a, b, a, d, y)
        s.rail(c, b, c, d, y)
        s.rail(a, end, c, end, y)
    s.wall("x", 75.8, -33, -18.8, ward, 19.9,
           [(-28.6, 4.25, y2-ward, 3.45), (-25.0, 2.5, y4-ward+0.9, 1.75)])
    s.wall("x", 94.6, -33, -18.8, ward, 19.9,
           [(-27.6, 2.3, h-ward+1.05, 2.2) for h in (ward, y2, y3, y4)])
    s.wall("z", -33, 75.8, 94.6, ward, 19.9,
           [(81, 4.10, 0, 3.4), (84.2, 2.4, y3-ward+1.3, 2.25),
            (86.1, 2.7, y4-ward+0.95, 1.9)])
    s.wall("z", -18.8, 75.8, 94.6, ward, 19.9,
           [(83.2, 3.85, y3-ward, 3.5), (92.2, 3.45, y4-ward, 3.05)])
    s.slab("BastionRoof", (-33.3, 75.5, -18.45, 94.9), 22.85, BLACK)
    s.crest(-25.9, 85.2, 22.85, 14.8, 19.2)
    s.column("BastionPinnacle", -32.05, 92.75, 22.85, 5.1, 1.38, STONE, 0.05)
    s.floor("2F", (-30.65, 66.0, -26.45, 75.8), color=TRIM)
    for x in (-30.65, -26.45):
        s.rail(x, 66.0, x, 75.8, y2)
    for y, z0, z1, level in ((y3, 81.27, 85.13, "3F"), (y4, 90.48, 93.92, "4F")):
        s.floor(level, (-18.8, z0, -17, z1), color=TRIM)
        for z in (z0, z1):
            s.rail(-18.8, z, -17, z, y)
    for level, y, x, z, facing in (("1F", ward, -32.65, 84.1, (1, 0)),
                                  ("2F", y2, -19.15, 88.7, (-1, 0)),
                                  ("3F", y3, -32.65, 80.6, (1, 0)),
                                  ("4F", y4, -22.8, 94.25, (0, -1))):
        s.sconce((x, y+2.40, z), facing, level == "2F", reach=8.6)
        s.room(level, "裂岩塔", keep, 3.0, y)


def rear_terraces(s):
    y2, y3, y4 = (LEVELS[level] for level in ("2F", "3F", "4F"))
    s.floor("2F", (18.8, 66, 24.2, 90), color=TRIM)
    s.floor("2F", (16.8, 85.3, 18.8, 90), color=TRIM)
    s.floor("2F", (24.2, 76, 31.15, 79.4), color=TRIM)
    for x, a, b in ((18.8, 66, 85.3), (24.2, 66, 76), (24.2, 79.4, 90)):
        s.rail(x, a, x, b, y2)
    for a, b, z in ((16.8, 18.8, 85.3), (16.8, 24.2, 90),
                    (24.2, 31.15, 76), (24.2, 27.1, 79.4)):
        s.rail(a, z, b, z, y2)
    s.rail(31.15, 76, 31.15, 79.4, y2)
    s.ramp((29, 0, 96.2), (29, y2, 79.45))
    for z in (70, 82, 88.5):
        s.column("WallWalkPier", 21.45, z, 0, y2-0.3, 0.78, STONE)
        s.lamp_post((19.32, y2, z), 1.48, True, reach=8.2)
    s.room("2F", "西城墙回廊", (16.8, 66, 24.2, 90))

    s.floor("3F", (-17, 76, 13, 90.25), ((5.4, 86.55, 13, 90.05),), TRIM)
    s.ramp((16.8, y2, 88.28), (5.4, y3, 88.28), 3.3)
    s.ramp((-0.65, y3, 85.8), (-15.0, y4, 85.8), 3.3)
    for a, b, c, d in ((-17, 76, -14, 76), (-8, 76, 8, 76), (13, 76, 13, 86.55),
                       (5.4, 86.55, 13, 86.55), (13, 90.05, 5.4, 90.05), (13, 90.25, -17, 90.25),
                       (-17, 76, -17, 81.27), (-17, 85.13, -17, 90.25)):
        s.rail(a, b, c, d, y3)
    s.floor("4F", (-17, 83.7, -15.0, 89.0), color=TRIM)
    s.floor("4F", (-17, 89.0, -4.8, 95), color=TRIM)
    for a, b, c, d in ((-17, 83.7, -15, 83.7), (-15, 83.7, -15, 84.15),
                       (-15, 87.45, -15, 89), (-15, 89, -4.8, 89),
                       (-4.8, 89, -4.8, 95), (-4.8, 95, -17, 95),
                       (-17, 95, -17, 93.92), (-17, 90.48, -17, 83.7)):
        s.rail(a, b, c, d, y4)
    for x, z, y in ((-13.3, 79, y3), (10.0, 81, y3), (-9.3, 89.55, y3),
                    (-13.8, 94.25, y4), (-6.05, 93.7, y4)):
        s.column("TerracePier", x, z, 0, y-0.32, 0.57, STONE)
        s.lamp_post((x, y, z), 1.48, y == y3 and x > 0, reach=7.7, solid=True)
    s.room("3F", "后庭连廊", (-17, 76, 13, 90.25))
    s.room("4F", "悬台", (-17, 83.7, -4.8, 95))

def build():
    s = Layout()
    x0, z0, x1, z1 = BOUNDS
    s.add("zone", "Place", ((x0+x1)/2, 11, (z0+z1)/2), title=CASTLE_NAME,
          s=(x1-x0, 39, z1-z0))
    s.overview = {
        "buildings": [(-53, 16, -15, 54), (15, 16, 53, 54), (-15, 16, 15, 54),
                      (-33, 75.8, -18.8, 94.6), (-9.8, 0, 9.8, 10.7)],
        "courts": [(-54, 55, 54, 75), (-54, 72, -33, 86), (-17, 76, 13, 95)],
        "labels": [(CASTLE_NAME, 0, 42), ("后庭", 0, 87)],
    }
    enceinte(s)
    undercroft(s)
    ground_floor(s)
    gatehouse(s)
    wards(s)
    galleries(s)
    archive_mezzanine(s)
    east_bastion(s)
    rear_terraces(s)
    return s


if __name__ == "__main__":
    build().write()
