"""Build the connected campus, classrooms, and circulation as editable Godot scenes."""

from json import dumps
from math import atan2, cos, floor, hypot, pi, sin, sqrt
from random import Random

from build_campus import (
    Scene, bench, campus, color, pavement, vector, window,
)
from campus_fixtures import (
    cutlery_station, notice_case, rain_downpipe, study_lamp, tray_return, wall_clock, water_station,
)

STOREY = 3.55
ROOM_ACCENTS = ("teal", "brick_light", "blue", "green", "clay", "teal")
ROOM_FURNITURE = {
    "class": "今天也有新发现",
    "computer": "信息技术",
    "office": "教室办公室",
    "music": "合唱练习",
    "art": "颜色与光",
    "science": "观察 · 记录 · 分享",
    "reading": "请把书放回原处",
    "clinic": "校医室",
    "meeting": "教研记录",
    "stage": "校园讲堂",
    "club": "社团活动",
}


def region(scene, title, x, y, z, width, height, depth):
    scene.scripted_node("Place", "game/world/place_zone.gd", position=vector((x, y, z)),
                        size=vector((width, height, depth)), title=dumps(title, ensure_ascii=False))


def slab(scene, name, x0, x1, z0, z1, y, paint, parent=".", solid=True):
    top = y + 0.028 if y == 0 else y
    scene.box(name, ((x0 + x1) / 2, top - 0.12, (z0 + z1) / 2),
              (x1 - x0, 0.24, z1 - z0), paint, parent, solid=solid and y != 0,
              occludes=y != 0 and min(x1 - x0, z1 - z0) >= 2.0)


def post(scene, name, x, y, z, width, height, paint, parent=".", solid=True):
    scene.box(name, (x, y + height / 2, z), (width, height, width), paint,
              parent, solid=solid)


def guard(scene, name, start, end, y, paint, parent=".", solid=True):
    x0, z0 = start
    x1, z1 = end
    length = hypot(x1 - x0, z1 - z0)
    if length < 0.04:
        return
    run = scene.group(name, parent, ((x0 + x1) / 2, y, (z0 + z1) / 2),
                      atan2(x1 - x0, z1 - z0))
    scene.box("Handrail", (0, 1.09, 0), (0.11, 0.09, length), paint, run)
    scene.box("BottomRail", (0, 0.24, 0), (0.07, 0.055, length), paint, run)
    steps = max(1, round(length / 0.36))
    bars = [(0, 0.63, length * (i / steps - 0.5)) for i in range(1, steps)]
    if bars:
        scene.box_batch("Pickets", bars, (0.041, 0.91, 0.042), paint, run, shadow=False)
    if solid:
        scene.shape("Guard", (0, 0.56, 0), (0.14, 1.13, length), run)


def slope(scene, name, x, z0, z1, y0, y1, width, paint, parent=".", steps=0):
    run = z1 - z0
    rise = y1 - y0
    angle = -atan2(rise, abs(run)) * (1 if run > 0 else -1)
    thick = 0.20
    length = hypot(run, rise)
    mid = (x, (y0 + y1) / 2 - cos(angle) * thick / 2,
           (z0 + z1) / 2 - sin(angle) * thick / 2)
    if not steps:
        scene.box(name, mid, (width, thick, length), paint, parent,
                  solid=True, rot=(angle, 0, 0))
        return
    scene.shape(name, mid, (width, thick, length), parent, (angle, 0, 0))
    for i in range(steps):
        high = y0 + rise * (i + 0.5) / steps
        center = z0 + (i + 0.5) * run / steps
        scene.box("Tread", (x, high - 0.09, center), (width, 0.18, abs(run) / steps),
                  paint, parent)
        scene.box("Nosing", (x, high + 0.007, center - run / steps * 0.37),
                  (width - 0.045, 0.018, 0.055), "tile_edge", parent, shadow=False)


def switchback(scene, name, x, z, levels, yaw=0, accent="teal", ground_side=0, parent="."):
    parent = scene.group(name, parent, pos=(x, 0, z), yaw=yaw)
    for level in range(levels):
        base = STOREY * level
        slab(scene, "EntryLanding", -2.74, 2.74, 0.0, 1.58, base, "tile_cool", parent)
        if level < levels - 1:
            half = base + STOREY / 2
            slab(scene, "TurnLanding", -2.74, 2.74, 6.90, 8.76, half, "tile_cool", parent)
            slope(scene, "UpFlight", -1.36, 1.58, 6.90, base, half, 2.52, "concrete", parent, 10)
            slope(scene, "ReturnFlight", 1.36, 6.90, 1.58, half, base + STOREY, 2.52,
                  "concrete", parent, 10)
            # The inner guard fills the stairwell gap without blocking either landing.
            scene.box("NewelDivider", (0, base + 1.97, 4.20), (0.16, 3.89, 5.18),
                      accent, parent, solid=True)
            scene.box("DividerCap", (0, base + 3.96, 4.20), (0.23, 0.10, 5.23),
                      "wood_light", parent)
        else:
            guard(scene, "TopRail", (-2.63, 1.57), (0.03, 1.57), base, accent, parent)
        for side in (-1, 1):
            if level == 0 and side == ground_side:
                scene.box("SideWall", (side * 2.75, STOREY / 2, 5.10),
                          (0.22, STOREY - 0.025, 6.98), "ochre_brick", parent, solid=True)
                scene.box("ExitLintel", (side * 2.75, 2.91, 0.79),
                          (0.25, 1.25, 1.59), "cream_stone", parent, solid=True)
                scene.text("Exit", "楼梯入口", (side * 2.901, 2.68, 0.79),
                           0.208, "ink", parent, side * pi / 2)
            else:
                scene.box("SideWall", (side * 2.75, base + STOREY / 2, 4.29),
                          (0.22, STOREY - 0.025, 8.59), "ochre_brick", parent, solid=True)
        # The rear wall uses a true window; its glass retains a collider.
        back = 8.73
        scene.box("RearSill", (0, base + 0.49, back), (5.7, 0.98, 0.23), "ochre_brick", parent, solid=True)
        scene.box("RearHead", (0, base + 2.971, back), (5.7, 1.16, 0.23),
                  "ochre_brick", parent, solid=True)
        for side in (-1, 1):
            scene.box("RearPier", (side * 2.14, base + 1.695, back), (1.40, 1.44, 0.23),
                      "ochre_brick", parent, solid=True)
        window(scene, parent, 0, base, back, 2.88)
        scene.box("TowerStringcourse", (0, base + STOREY - 0.12, back), (5.77, 0.13, 0.36),
                  "cream_stone", parent)
    scene.box("TowerRoof", (0, levels * STOREY + 0.06, 4.39),
              (5.91, 0.29, 8.98), "roof", parent, solid=True)


def board(scene, parent, text, z, height=1.74):
    scene.box("BoardFrame", (0, height, z), (4.34, 1.12, 0.10), "wood_dark", parent)
    scene.box("WritingSurface", (0, height, z + 0.066), (4.17, 0.99, 0.026), "board", parent)
    scene.text("Heading", text, (0, height + 0.035, z + 0.087), 0.25, "chalk", parent, lit=True)
    scene.box("ChalkLedge", (0, height - 0.55, z + 0.086), (4.40, 0.056, 0.15),
              "wood_light", parent)


def shelves(scene, parent, x, z, yaw, paint="wood"):
    shelf = scene.group("Bookcase", parent, (x, 0, z), yaw)
    scene.box("Back", (0, 0.94, -0.20), (1.84, 1.88, 0.10), "wood_dark", shelf)
    for side in (-1, 1):
        scene.box("End", (side * 0.93, 0.94, 0), (0.076, 1.88, 0.52), paint, shelf)
    for i in range(5):
        scene.box("Shelf", (0, 0.12 + 0.43 * i, 0), (1.81, 0.055, 0.48), paint, shelf)
    for tint in range(4):
        positions = [(-0.787 + 0.173 * j, 0.32 + 0.43 * i, 0.065)
                     for i in range(4) for j in range(10) if (j + 3 * i) % 4 == tint]
        scene.box_batch("BookSpines", positions, (0.135, 0.267, 0.22),
                        ("red", "teal", "amber", "white")[tint], shelf, shadow=False, detail_distance=26)
    scene.shape("Case", (0, 0.94, 0), (1.93, 1.88, 0.50), shelf)


def table(scene, parent, x, z, width=1.44, depth=0.68, paint="wood_light"):
    scene.box("Top", (x, 0.77, z), (width, 0.069, depth), paint, parent)
    feet = [(x + sx * (width / 2 - 0.12), 0.36, z + sz * (depth / 2 - 0.1))
            for sx in (-1, 1) for sz in (-1, 1)]
    scene.box_batch("Legs", feet, (0.075, 0.73, 0.076), "desk_leg", parent)
    scene.shape("Table", (x, 0.4, z), (width, 0.8, depth), parent)


def classroom_board(scene, parent, z, style):
    scene.box("BlackboardFrame", (0, 1.99, z), (6.52, 1.46, 0.095), "wood_dark", parent)
    scene.box("Blackboard", (0, 1.99, z + 0.058), (6.37, 1.32, 0.024), "blackboard", parent)
    scene.box("ChalkRail", (0, 1.31, z + 0.11), (6.57, 0.046, 0.18), "silver", parent)
    scene.box("BoardEraser", (1.91, 1.36, z + 0.13), (0.23, 0.054, 0.079), "wood_light", parent)
    scene.box_batch("Chalk", [(-2.1, 1.343, z + 0.11), (-1.93, 1.343, z + 0.14)],
                    (0.12, 0.014, 0.013), "chalk", parent, shadow=False)
    topic, lesson, example = (
        ("数学 · 一次函数", "y = kx + b", "当 k > 0，y 随 x 增大而增大"),
        ("物理 · 光的反射", "入射角 = 反射角", "法线与反射面垂直"),
        ("语文 · 春", "朱自清", "朗读课文，标出描写春景的词句"),
        ("地理 · 等高线", "同一条等高线上的海拔相同", "线越密，坡度越陡"),
    )[style % 4]
    for x, y, text, size in ((-1.72, 2.42, topic, 0.23), (-1.72, 2.03, lesson, 0.19),
                             (-1.55, 1.67, example, 0.12)):
        scene.text("ChalkWriting", text, (x, y, z + 0.075), size, "chalk", parent, lit=True)
    if style % 4 == 0:
        scene.box("AxisX", (1.80, 1.99, z + 0.076), (1.76, 0.014, 0.008), "chalk", parent)
        scene.box("AxisY", (1.80, 1.99, z + 0.076), (0.014, 0.91, 0.008), "chalk", parent)
        scene.box("FunctionLine", (1.80, 2.01, z + 0.077), (1.31, 0.016, 0.009),
                  "chalk", parent, rot=(0, 0, 0.49))
    scene.box("ClassSchedule", (2.77, 2.06, z + 0.077), (0.47, 0.72, 0.012), "paper", parent)
    scene.text("ScheduleTitle", "值日表", (2.77, 2.28, z + 0.086), 0.093, "ink", parent, lit=True)
    scene.box_batch("ScheduleLines", [(2.77, 2.17 - i * 0.092, z + 0.086) for i in range(5)],
                    (0.35, 0.008, 0.004), "lab_blue", parent, shadow=False)
    wall_clock(scene, parent, (0, 2.999, z - 0.043))


def classroom_desks(scene, parent, width, depth, computer=False, style=0):
    xs = (-2.62, -1.63, 1.63, 2.62) if computer else (-3.00, -2.13, -0.435, 0.435, 2.13, 3.00)
    desk_width = 0.95 if computer else 0.84
    # Keep the rear doorway clear across the full span of the last chairs.
    first, last = -depth / 2 + 3.13, depth / 2 - 2.56
    rows = max(4, min(6, 1 + floor((last - first) / 1.51)))
    zs = [first + (last - first) * row / (rows - 1) for row in range(rows)]
    seats = [(x, z) for z in zs for x in xs]
    scene.box_batch("DeskTops", [(x, 0.72, z) for x, z in seats], (desk_width, 0.067, 0.58),
                    "paver_dark" if computer else "wood_light", parent)
    scene.box_batch("CubbyFront", [(x, 0.56, z - 0.24) for x, z in seats],
                    (desk_width - 0.12, 0.20, 0.058), "wood", parent)
    scene.box_batch("BookCubby", [(x, 0.46, z - 0.009) for x, z in seats],
                    (desk_width - 0.09, 0.052, 0.42), "wood", parent)
    scene.box_batch("Legs", [(x + sx * (desk_width / 2 - 0.10), 0.34, z + sz * 0.20)
                             for x, z in seats for sx in (-1, 1) for sz in (-1, 1)],
                    (0.061, 0.69, 0.057), "desk_leg", parent)
    scene.box_batch("Seats", [(x, 0.40, z + 0.63) for x, z in seats],
                    (0.40, 0.075, 0.38), "wood", parent)
    scene.box_batch("SeatBacks", [(x, 0.67, z + 0.81) for x, z in seats],
                    (0.43, 0.205, 0.043), "desk_blue", parent)
    scene.box_batch("ChairBackSupports", [(x + side * 0.145, 0.55, z + 0.806)
                                         for x, z in seats for side in (-1, 1)],
                    (0.047, 0.345, 0.048), "desk_leg", parent)
    scene.box_batch("ChairFeet", [(x + sx * 0.149, 0.195, z + 0.63 + sz * 0.142)
                                 for x, z in seats for sx in (-1, 1) for sz in (-1, 1)],
                    (0.047, 0.39, 0.046), "desk_leg", parent)
    for x, z in seats:
        scene.shape("DeskChair", (x, 0.40, z + 0.27), (desk_width, 0.81, 1.12), parent)
    if computer:
        scene.box_batch("Monitors", [(x, 1.036, z - 0.10) for x, z in seats],
                        (0.44, 0.31, 0.13), "steel", parent)
        scene.box_batch("MonitorGlass", [(x, 1.041, z - 0.028) for x, z in seats],
                        (0.38, 0.24, 0.017), "glass_dark", parent, shadow=False)
        scene.box_batch("Keyboards", [(x, 0.764, z + 0.17) for x, z in seats],
                        (0.40, 0.034, 0.123), "key_black", parent, shadow=False)
    else:
        opened = [(x - 0.16, z + 0.025) for i, (x, z) in enumerate(seats) if (i + style) % 4 == 0]
        closed = [(x + 0.15, z - 0.065) for i, (x, z) in enumerate(seats) if (i + style) % 5 != 1]
        scene.box_batch("OpenBookCovers", [(x, 0.758, z) for x, z in opened],
                        (0.36, 0.010, 0.242), "desk_blue", parent, shadow=False)
        pages = [(x + side * .084, 0.770, z) for x, z in opened for side in (-1, 1)]
        scene.box_batch("OpenPages", pages, (0.157, 0.018, 0.224), "paper", parent, shadow=False)
        scene.box_batch("PrintedLines", [(x, 0.780, z + row * 0.025)
                                          for x, _, z in pages for row in range(-3, 4)],
                        (0.111, 0.002, 0.004), "desk_blue", parent, shadow=False, detail_distance=18)
        scene.box_batch("BookPageEdges", [(x, 0.768, z) for x, z in closed],
                        (0.186, 0.027, 0.233), "paper", parent, shadow=False)
        for index, tint in enumerate(("book_burgundy", "teal", "desk_blue", "amber")):
            group = [(x, z) for i, (x, z) in enumerate(closed) if (i + style) % 4 == index]
            scene.box_batch("TextbookCovers", [(x, 0.786, z) for x, z in group],
                            (0.201, 0.011, 0.244), tint, parent, shadow=False)
        scene.box_batch("BookCoverLabels", [(x, 0.792, z - 0.033) for x, z in closed],
                        (0.118, 0.002, 0.044), "paper", parent, shadow=False, detail_distance=18)
        scene.box_batch("Pencils", [(x + 0.22, 0.760, z + 0.18) for x, z in opened],
                        (0.013, 0.012, 0.161), "egg", parent, shadow=False, detail_distance=17)
        bags = [(x, z) for i, (x, z) in enumerate(seats) if (i + 2 * style) % 5 == 2]
        scene.box_batch("SchoolBags", [(x, 0.225, z + .63) for x, z in bags],
                        (0.25, 0.32, 0.18), ROOM_ACCENTS[style % 6], parent, shadow=False)


def restroom(scene, parent, width, depth, male):
    left = -width / 2
    row = (-3.37, -1.99, -0.61) if male else (-3.37, -1.99, -0.61, 0.77)
    for i, z in enumerate(row):
        x = left + 0.59
        scene.box("CubiclePartition", (left + 0.72, 1.02, z - 0.69),
                  (1.53, 1.99, 0.052), "teal", parent, solid=True)
        scene.box("OpenStallDoor", (left + 1.28, 1.01, z + 0.53),
                  (0.056, 1.96, 0.54), "blue", parent,
                  solid=True, rot=(0, -0.37, 0))
        scene.box("Cistern", (left + 0.27, 0.80, z), (0.31, 0.56, 0.54),
                  "white", parent, solid=True)
        scene.cylinder("BowlBase", (x, 0.22, z), 0.23, 0.44, "white",
                       parent, top=0.26)
        scene.cylinder("SeatRim", (x, 0.448, z), 0.270, 0.029, "white", parent)
        scene.shape("Bowl", (x, 0.23, z), (0.53, 0.46, 0.53), parent)
        if i == len(row) - 1:
            scene.box("CubicleEnd", (left + 0.72, 1.02, z + 0.69),
                      (1.53, 1.99, 0.052), "teal", parent, solid=True)
    right = width / 2
    if male:
        for z in (-3.02, -1.98, -0.94):
            scene.box("UrinalBack", (right - 0.265, 0.82, z), (0.165, 0.56, 0.45),
                      "white", parent)
            scene.sphere("UrinalBowl", (right - 0.36, 0.67, z),
                         (0.22, 0.235, 0.225), "paper", parent)
            scene.box("FlushValve", (right - 0.28, 1.141, z),
                      (0.09, 0.13, 0.075), "silver", parent)
            scene.shape("Urinal", (right - 0.37, 0.66, z), (0.43, 0.48, 0.46), parent)
            scene.box("UrinalDivider", (right - 0.43, 1.11, z + 0.45),
                      (0.53, 0.85, 0.046), "skirting", parent)
    for z in (1.38, 2.44):
        scene.box("WashBasin", (right - 0.48, 0.81, z), (0.66, 0.19, 0.83),
                  "white", parent, solid=True)
        scene.box("Mirror", (right - 0.23, 1.49, z), (0.055, 0.78, 0.71), "glass", parent)
        scene.box("Tap", (right - 0.39, 0.99, z), (0.073, 0.20, 0.078), "silver", parent)


def sleeping_room(scene, parent, width, depth):
    for side in (-1, 1):
        x = side * (width / 2 - 0.84)
        for row, z in enumerate((-2.34, 0.58)):
            bunk = scene.group("BunkBed", parent, (x, 0, z))
            for level, height in enumerate((0.49, 1.69)):
                cover = ("desk_blue", "clay", "teal", "amber")[(row * 2 + level + (side > 0)) % 4]
                scene.box("MetalDeck", (0, height, 0), (1.12, 0.095, 2.15), "oxide_steel", bunk)
                scene.box("Mattress", (0, height + 0.108, 0), (1.06, 0.118, 2.03), "porcelain", bunk)
                scene.box("FittedQuilt", (0, height + 0.185, 0.29), (1.035, 0.062, 1.43), cover, bunk)
                scene.box("FoldedEdge", (0, height + 0.222, -0.38), (1.03, 0.038, 0.13), "paper", bunk)
                scene.sphere("Pillow", (0, height + 0.213, -0.75), (0.37, 0.078, 0.20), "white", bunk)
                scene.box_batch("QuiltSeams", [(0, height + 0.218, t * 0.18) for t in range(0, 6)],
                                (0.97, 0.004, 0.012), cover, bunk, shadow=False)
            for dx in (-0.53, 0.53):
                for dz in (-1.04, 1.04):
                    post(scene, "BunkPost", dx, 0, dz, 0.074, 2.13, "oxide_steel", bunk, solid=False)
            for z_end in (-1.04, 1.04):
                scene.box("FootboardRail", (0, 2.01, z_end), (1.11, 0.072, 0.068), "oxide_steel", bunk)
            scene.box("WallRail", (side * 0.53, 2.04, 0), (0.065, 0.072, 2.13), "oxide_steel", bunk)
            scene.box("AisleRail", (-side * 0.53, 2.04, -0.35), (0.065, 0.072, 1.36), "oxide_steel", bunk)
            ladder_x = -side * 0.62
            for rung_end in (0.38, 0.83):
                post(scene, "LadderStile", ladder_x, 0, rung_end, 0.06, 2.01, "oxide_steel", bunk, solid=False)
            scene.box_batch("LadderTreads", [(ladder_x, 0.28 + i * 0.29, 0.605) for i in range(6)],
                            (0.15, 0.05, 0.47), "silver", bunk)
            scene.shape("BedFrame", (0, 1.07, 0), (1.19, 2.14, 2.17), bunk)
            scene.shape("Ladder", (ladder_x, 1.02, 0.605), (0.17, 2.04, 0.50), bunk)
            scene.box("UnderbedCase", (side * 0.17, 0.18, -0.45), (0.64, 0.32, 0.65),
                      cover, bunk)
        locker_z = 2.86
        scene.box("LockerCase", (x, 0.98, locker_z), (0.68, 1.96, 1.84), "skirting", parent, solid=True)
        for row in range(2):
            for column in range(2):
                z = locker_z + (column - 0.5) * 0.88
                y = 0.54 + row * 0.90
                scene.box("LockerDoor", (x - side * 0.351, y, z), (0.043, 0.84, 0.81), "grey_white", parent)
                scene.box("LockerPull", (x - side * 0.385, y - 0.08, z + 0.28),
                          (0.045, 0.18, 0.046), "bronze_frame", parent)
                scene.box_batch("VentSlots", [(x - side * 0.377, y + 0.26 - i * 0.05, z) for i in range(3)],
                                (0.012, 0.021, 0.32), "shadow", parent, shadow=False)
    desk_z = -depth / 2 + 0.64
    table(scene, parent, 0.0, desk_z, 2.22, 0.74)
    for x in (-0.65, 0.65):
        scene.box("StudyStool", (x, 0.22, desk_z + 0.78), (0.42, 0.44, 0.43), "desk_blue", parent, solid=True)
        scene.box("StudyBooks", (x, 0.85, desk_z - 0.09), (0.31, 0.091, 0.23), "book_burgundy", parent)
        study_lamp(scene, parent, (x + 0.29, 0.806, desk_z - 0.17), yaw=(0.46 if x > 0 else -0.26))


def furnish(scene, parent, width, depth, kind, style):
    back = -depth / 2 + 0.26
    if kind in ("toilet_m", "toilet_f"):
        restroom(scene, parent, width, depth, kind == "toilet_m")
        return
    if kind == "dorm":
        sleeping_room(scene, parent, width, depth)
        return
    if kind in ("class", "computer"):
        classroom_board(scene, parent, back, style)
    else:
        board(scene, parent, ROOM_FURNITURE[kind], back)
    if kind in ("class", "computer"):
        classroom_desks(scene, parent, width, depth, kind == "computer", style)
        teacher = back + 1.40
        table(scene, parent, 0.72, teacher, 1.85, 0.74)
        scene.box("TeacherDeskFront", (0.72, 0.51, teacher + 0.285), (1.67, 0.43, 0.074), "wood", parent)
        scene.box("LessonPlan", (0.29, 0.83, teacher), (0.33, 0.04, 0.245), "paper", parent)
        scene.box("AttendanceBook", (1.18, 0.833, teacher + 0.05), (0.28, 0.046, 0.22), "book_burgundy", parent)
        shelves(scene, parent, 0, depth / 2 - 0.61, pi)
    elif kind == "office":
        for side in (-1, 1):
            for z in (-1.84, 0.8):
                x = side * (width * 0.24)
                table(scene, parent, x, z, 1.53)
                scene.box("Folders", (x + side * 0.44, 0.9, z - 0.14), (0.30, 0.22, 0.22),
                          "amber", parent)
            shelves(scene, parent, side * (width / 2 - 0.73), -1.73, -side * pi / 2)
    elif kind == "music":
        scene.box("UprightPiano", (-2.62, 0.71, back + 1.26), (1.78, 1.42, 0.59),
                  "instrument", parent, solid=True)
        scene.box("KeyBed", (-2.62, 0.77, back + 1.66), (1.84, 0.15, 0.33),
                  "wood_dark", parent, solid=True)
        scene.box_batch("Ivories", [(-3.44 + 0.068 * i, 0.870, back + 1.68) for i in range(25)],
                        (0.061, 0.055, 0.24), "key_white", parent, shadow=False)
        scene.box_batch("BlackKeys", [(-3.40 + 0.068 * i, 0.913, back + 1.639)
                                      for i in range(24) if i % 7 in (0, 1, 3, 4, 5)],
                        (0.037, 0.053, 0.15), "key_black", parent, shadow=False)
        for x in (-2.76, -1.52, 1.52, 2.76):
            for z in (0.10, 1.78):
                scene.box("Stool", (x, 0.25, z), (0.47, 0.50, 0.44), "teal", parent, solid=True)
        for x, z in ((2.60, back + 1.33), (3.3, back + 2.02)):
            scene.cylinder("Drum", (x, 0.44, z), 0.35, 0.82, "brick_light", parent)
            scene.cylinder("DrumHead", (x, 0.88, z), 0.36, 0.063, "paper", parent)
            scene.shape("Drum", (x, 0.45, z), (0.60, 0.90, 0.60), parent)
    elif kind == "clinic":
        for side in (-1, 1):
            scene.box("ExaminationBed", (side * width * 0.25, 0.34, 0.1),
                      (1.04, 0.68, 2.06), "white", parent, solid=True)
            scene.box("FoldedBlanket", (side * width * 0.25, 0.71, 0.57),
                      (1.01, 0.073, 1.02), "glass", parent)
        table(scene, parent, 2.12, back + 1.10)
    elif kind == "reading":
        for side in (-1, 1):
            for z in (-2.05, 0.28, 2.51):
                shelves(scene, parent, side * (width / 2 - 0.72), z, -side * pi / 2)
        for x in (-1.5, 1.5):
            table(scene, parent, x, 0.66, 1.78, 1.31)
    elif kind == "stage":
        stage_width = width * 0.82
        scene.box("StageDeck", (0, 0.095, back + 0.86), (stage_width, 0.16, 2.11),
                  "instrument", parent)
        for z in (-0.70, 0.51, 1.74):
            for x in (-2.52, 2.52):
                scene.box("AuditoriumSeat", (x, 0.30, z), (2.35, 0.60, 0.51),
                          "clay", parent, solid=True)
    else:
        for side in (-1, 1):
            for z in (-1.35, 1.19):
                x = side * (width * 0.25)
                table(scene, parent, x, z, 1.98, 1.04)
                for step in range(3):
                    if kind == "science":
                        scene.cylinder("SampleJar", (x + (step - 1) * 0.38, 0.93, z),
                                       0.09, 0.24, "glass", parent, sides=8)
                    else:
                        scene.box("Portfolio", (x + (step - 1) * 0.49, 0.824, z),
                                  (0.28, 0.048, 0.29), ROOM_ACCENTS[(style + step) % 6], parent)
        shelves(scene, parent, width / 2 - 0.53, -2.91, -pi / 2)


def classroom_entrances(scene, parent, half_width, half_depth, lighting, light_layer):
    wall_z = half_depth - 0.10
    opening = 0.64
    door_x = half_width - 1.28
    wall_edges = (-half_width, -door_x - opening, -door_x + opening, door_x - opening,
                  door_x + opening, half_width)
    for left, right in zip(wall_edges[::2], wall_edges[1::2]):
        scene.box("CorridorWall", ((left + right) / 2, 1.665, wall_z),
                  (right - left, 3.33, 0.22), "brick_light", parent, solid=True, occludes=True)
    for side, name, title in ((-1, "Front", "前门"), (1, "Rear", "后门")):
        x = side * door_x
        for edge in (-1, 1):
            scene.box("DoorJamb", (x + edge * 0.608, 1.15, wall_z), (0.075, 2.30, 0.27),
                      "wood_dark", parent, solid=True)
        scene.box("DoorHead", (x, 2.815, wall_z), (opening * 2, 1.03, 0.22),
                  "cream_stone", parent, solid=True)
        door = scene.scripted_node(name + "Door", "game/interaction/classroom_door.gd", parent,
                                   position=vector((x, 1.29, wall_z - 0.047)),
                                   door_title=dumps(title, ensure_ascii=False), open_angle=str(-side * pi / 2))
        leaf = scene.add("Leaf", "AnimatableBody3D", door, position=vector((side * 0.555, 0, 0)),
                         sync_to_physics="false")
        center = -side * 0.555
        scene.box("DoorPanel", (center, -0.14, 0), (1.106, 2.22, 0.058), "wood", leaf)
        scene.box("Inset", (center, 0.18, 0.031), (0.77, 1.21, 0.012), "wood_light", leaf)
        scene.box("Handle", (-side * 0.94, -0.15, 0), (0.15, 0.05, 0.18), "bronze_frame", leaf)
        scene.add("DoorCollision", "CollisionShape3D", leaf, position=vector((center, -0.14, 0)),
                  shape=scene.resource("BoxShape3D", size=vector((1.106, 2.22, 0.064))))
        scene.add("DoorSpill", "SpotLight3D", door, position=vector((0, 0.52, 0.065)),
                  rotation=vector((-0.40, 0, 0)), light_color=color("c1cce4"), light_energy="0.0",
                  spot_range="4.1", spot_angle="43.0", spot_attenuation="1.55",
                  light_cull_mask=str(light_layer), visible="false")
        scene.add("HallSpill", "SpotLight3D", door, position=vector((0, 0.53, -0.15)),
                  rotation=vector((-0.70, pi, 0)), light_color=color("ffeed5"), light_energy="0.0",
                  spot_range="3.1", spot_angle="41.0", spot_attenuation="1.65", visible="false")
        switch = scene.scripted_node(name + "Switch", "game/interaction/classroom_light_switch.gd", lighting,
                                     position=vector((x - side * 0.85, 1.29, half_depth - 0.253)),
                                     rotation=vector((0, pi, 0)))
        scene.box("SwitchPlate", (0, 0, 0), (0.21, 0.28, 0.065), "bronze_frame", switch)
        scene.box("Locator", (0, -0.109, 0.036), (0.15, 0.025, 0.013),
                  "switch_glow", switch, shadow=False)
        scene.text("Indicator", "开", (0, 0.017, 0.038), 0.11, "paper", switch)
    gallery = scene.group("GalleryFixture", parent, (0, 2.99, half_depth + 0.03))
    scene.box("WallBracket", (0, 0, 0.032), (0.46, 0.15, 0.15), "bronze_frame", gallery)
    scene.box("LampGlow", (0, -0.052, 0.109), (0.42, 0.052, 0.12), "lamp", gallery, shadow=False)
    scene.add("NightLamp", "SpotLight3D", gallery, position=vector((0, -0.10, 0.13)),
              rotation=vector((-1.82, 0, 0)), light_color=color("ffddb1"), light_energy="0.75",
              spot_range="5.1", spot_angle="63.0", spot_attenuation="1.43",
              distance_fade_enabled="true", distance_fade_begin="24.0", distance_fade_length="8.0")


def classroom_shell(scene, parent, w, d, y, window_centers, window_span):
    # Thin interior faces share the same wall positions as the outdoor brick shell.
    for side in (-1, 1):
        x = side * (w - 0.216)
        scene.box("SidePlaster", (x, 1.656, 0), (0.028, 3.31, d * 2 - 0.24), "wall_light", parent)
        scene.box("SideDado", (x - side * 0.022, 0.45, 0), (0.025, 0.83, d * 2 - 0.26), "skirting", parent)
    room_span = 2 * w - 0.42
    back = -d + 0.224
    scene.box("WindowDado", (0, 0.465, back), (room_span, 0.92, 0.029), "skirting", parent)
    scene.box("WindowUpperPlaster", (0, 2.855, back), (room_span, 0.912, 0.028), "wall_light", parent)
    edges = (-w + 0.20, window_centers[0] - window_span / 2, window_centers[0] + window_span / 2,
             window_centers[1] - window_span / 2, window_centers[1] + window_span / 2, w - 0.20)
    for left, right in zip(edges[::2], edges[1::2]):
        scene.box("WindowPierPlaster", ((left + right) / 2, 1.655, back),
                  (right - left, 1.48, 0.028), "wall_light", parent)
    front = d - 0.224
    door_x, opening = w - 1.28, 0.64
    edges = (-w + 0.20, -door_x - opening, -door_x + opening, door_x - opening,
             door_x + opening, w - 0.20)
    for left, right in zip(edges[::2], edges[1::2]):
        x, width = (left + right) / 2, right - left
        scene.box("GalleryWallPlaster", (x, 1.656, front), (width, 3.31, 0.027), "wall_light", parent)
        scene.box("GalleryDado", (x, 0.45, front - 0.019), (width, 0.83, 0.024), "skirting", parent)
    for x in (-door_x, door_x):
        scene.box("LintelPlaster", (x, 2.81, front), (opening * 2, 1.01, 0.027), "wall_light", parent)
    pavement(scene, "ClassroomTile", 0, 0, room_span, d * 2 - 0.43, "tile_warm", parent,
             top=0.054 if y == 0 else 0.016)
    scene.box("CeilingPlaster", (0, 3.29, 0), (room_span, 0.032, d * 2 - 0.43), "wall_light", parent)


def classroom_fixtures(scene, parent, width, depth, light_layer):
    for i, x in enumerate((-width * 0.27, width * 0.27)):
        for j, z in enumerate((-depth * 0.24, depth * 0.24)):
            scene.box("CeilingTube", (x, 3.244, z), (1.76, 0.076, 0.155), "lamp", parent,
                      shadow=False)
            scene.add("DeskLight", "SpotLight3D", parent, position=vector((x, 3.135, z)),
                      rotation=vector((-pi / 2, 0, 0)), light_color=color("fff3e1"), light_energy="2.65",
                      spot_range="7.5", spot_angle="67.0", spot_attenuation="1.24",
                      light_cull_mask=str(light_layer), shadow_enabled=str(i == j).lower(),
                      distance_fade_enabled="true", distance_fade_begin="30.0",
                      distance_fade_shadow="16.0", distance_fade_length="10.0")
        scene.add("CeilingBounce", "OmniLight3D", parent, position=vector((x, 2.48, 0)),
                  light_color=color("fff2e0"), light_energy="1.07", light_cull_mask=str(light_layer),
                  omni_range="7.7", omni_attenuation="1.10", light_specular="0.12",
                  distance_fade_enabled="true", distance_fade_begin="27.0", distance_fade_length="10.0")
    scene.add("BoardLight", "SpotLight3D", parent, position=vector((-width / 2 + 1.84, 2.97, 0)),
              rotation=vector((-0.43, pi / 2, 0)), light_color=color("fff2dc"), light_energy="1.58",
              spot_range="5.1", spot_angle="61.0", spot_attenuation="1.15",
              light_cull_mask=str(light_layer), distance_fade_enabled="true",
              distance_fade_begin="28.0", distance_fade_length="9.0")


def classroom_curtains(scene, parent, centers, span, back, style):
    hanging = scene.group("WindowCurtains", parent, (0, 0, back + 0.38))
    paint = "curtain" if style % 3 else "linen"
    for x in centers:
        scene.cylinder("CurtainRod", (x, 2.54, 0.005), 0.028, span + 0.32,
                       "bronze_frame", hanging, rot=(0, 0, pi / 2), sides=8)
        for side in (-1, 1):
            end = x + side * (span / 2 + 0.14)
            scene.box("RodSupport", (end, 2.54, -0.077), (0.088, 0.103, 0.198),
                      "bronze_frame", hanging)
    hems = [(x + side * (span / 2 - 0.045), 1.13, 0.01)
            for x in centers for side in (-1, 1)]
    folds = [(a + offset * 0.060, (b + 2.49) / 2, c + (offset % 2) * 0.052)
             for a, b, c in hems for offset in range(-3, 4)]
    scene.box_batch("CurtainFabric", folds, (0.077, 1.391, 0.067), paint, hanging,
                    shadow=False, detail_distance=32)
    scene.box_batch("Tiebacks", [(x, 1.54, z + 0.087) for x, _, z in hems],
                    (0.334, 0.057, 0.061), "fabric_tie", hanging, shadow=False, detail_distance=25)


def room(scene, name, title, x, y, z, width, depth, yaw, kind, style):
    parent = scene.group(name, pos=(x, y, z), yaw=yaw)
    accent = ROOM_ACCENTS[style % len(ROOM_ACCENTS)]
    # The outer wall contains two glass bays. Interior partitions meet at shared edges.
    w, d = width / 2, depth / 2
    classroom = kind in {"class", "computer", "music", "science"}
    for side in (-1, 1):
        scene.box("Partition", (side * (w - 0.10), 1.665, 0), (0.20, 3.33, depth - 0.23),
                  "wall_light", parent, solid=True, occludes=True)
        if not classroom:
            scene.box("Dado", (side * (w - 0.23), 0.43, 0), (0.047, 0.81, depth - 0.40),
                      "skirting", parent)
    back = -d + 0.10
    scene.box("WindowSillWall", (0, 0.46, back), (width, 0.92, 0.22),
              "ochre_brick", parent, solid=True, occludes=True)
    scene.box("WindowHeader", (0, 2.85, back), (width, 0.95, 0.22),
              "ochre_brick", parent, solid=True, occludes=True)
    scene.box("FacadeStringcourse", (0, 3.24, back - 0.12), (width, 0.13, 0.18),
              "cream_stone", parent)
    window_span = min(width * 0.23, 2.85)
    centers = (-width * 0.30, width * 0.30)
    left = -w
    for center in centers:
        right = center - window_span / 2
        scene.box("RearPier", ((left + right) / 2, 1.655, back), (right - left, 1.48, 0.22),
                  "ochre_brick", parent, solid=True)
        window(scene, parent, center, 0, back, window_span)
        left = center + window_span / 2
    scene.box("RearPier", ((left + w) / 2, 1.655, back), (w - left, 1.48, 0.22),
              "ochre_brick", parent, solid=True)
    if classroom:
        channel = 2 + (floor(x / 8) + floor(z / 7) * 5 + round(y / STOREY) * 7) % 16
        light_layer = 1 << channel
        lighting = scene.scripted_node("Lighting", "game/interaction/classroom_lighting.gd", parent,
                                       unlit_material=scene.material("silver"))
        classroom_entrances(scene, parent, w, d, lighting, light_layer)
        fixtures = scene.group("Fixtures", lighting)
        ambient = scene.group("WindowLight", lighting)
        for center in centers:
            scene.add("WindowFill", "OmniLight3D", ambient, position=vector((center, 1.92, -d + 0.60)),
                      light_energy="0.20", light_color=color("cad6f0"), omni_range="8.3",
                      omni_attenuation="1.35", light_cull_mask=str(light_layer),
                      distance_fade_enabled="true", distance_fade_begin="32.0", distance_fade_length="10.0")
        scene.add("SkyBounce", "OmniLight3D", lighting, position=vector((0, 2.55, -0.92)),
                  light_energy="0.0", light_color=color("dae2eb"), omni_range="9.8", omni_attenuation="1.16",
                  light_cull_mask=str(light_layer), light_specular="0.12",
                  distance_fade_enabled="true", distance_fade_begin="27.0", distance_fade_length="10.0")
        with scene.interior(light_layer):
            classroom_shell(scene, parent, w, d, y, centers, window_span)
            classroom_fixtures(scene, fixtures, width, depth, light_layer)
            classroom_curtains(scene, parent, centers, window_span, -d, style)
            instruction_area = scene.group("InstructionArea", parent, yaw=pi / 2)
            furnish(scene, instruction_area, depth, width, kind, style)
    else:
        entrance = 1.02
        for side in (-1, 1):
            scene.box("CorridorWall", (side * (entrance + w) / 2, 1.665, d - 0.10),
                      (w - entrance, 3.33, 0.22), "brick_light", parent, solid=True, occludes=True)
            scene.box("DoorJamb", (side * (entrance - 0.04), 1.12, d - 0.11),
                      (0.103, 2.27, 0.32), "wood", parent, solid=True)
        scene.box("DoorHead", (0, 2.78, d - 0.10), (2.04, 1.10, 0.22),
                  "cream_stone", parent, solid=True)
    scene.box("LabelPlate", (0, 2.56, d + 0.034), (2.30, 0.38, 0.069), accent, parent)
    scene.text("RoomName", title, (0, 2.58, d + 0.077), 0.22, "paper", parent)
    if kind == "dorm":
        pavement(scene, "DormVinylFloor", 0, 0, width - 0.42, depth - 0.41, "tile_cool", parent,
                 top=0.053 if y == 0 else 0.021)
        scene.box("DormCeiling", (0, 3.29, 0), (width - 0.42, 0.032, depth - 0.41), "wall_light", parent)
    elif not classroom:
        for i in range(6):
            pavement(scene, "FloorStrip", (i - 2.5) * (width / 6), 0,
                     width / 6 - 0.018, depth - 0.42,
                     ("tile_warm", "tile_cool", "paving", "wood_light")[(i // 2 + style) % 4],
                     parent, top=0.053 if y == 0 else 0.021, outdoor=False)
    if not classroom:
        for dx in (-0.24 * width, 0.24 * width):
            scene.box("CeilingLight", (dx, 3.24, -0.5), (0.17, 0.079, 1.53), "lamp", parent,
                      shadow=False)
        scene.add("InteriorLight", "OmniLight3D", parent, position=vector((0, 2.66, -0.6)),
                  light_color=color("fff1d9"), light_energy="0.43", omni_range="6.3")
        furnish(scene, parent, width, depth, kind, style)
    x_size, z_size = (width, depth) if yaw == 0 else (depth, width)
    region(scene, f"{int(round(y / STOREY)) + 1}F · {title}", x, y + 1.4, z,
           x_size - 0.13, 3.25, z_size - 0.13)


def dining_hall():
    from dining_food import place_setting, steam_counter

    scene = Scene("DiningHall")
    center_x, center_z = 53.5, -20.0
    switchback(scene, "DiningStairs", 61.4, -19.1, 3, pi, "brick_light")
    for floor in range(3):
        y = floor * STOREY
        accent = ("skirting", "teal", "brick_light")[floor]
        if floor:
            slab(scene, "WestDiningFloor", 40.0, 47.8, -29, -10, y, "tile_warm")
            slab(scene, "EastDiningFloor", 56.7, 58.55, -29, -10, y, "tile_warm")
            slab(scene, "FrontAtriumEdge", 47.8, 56.7, -17.2, -10, y, "tile_warm")
            slab(scene, "NorthAtriumEdge", 47.8, 56.7, -29, -23.1, y, "tile_warm")
        else:
            slab(scene, "DiningFloor", 40.0, 58.55, -29, -10, y, "tile_warm")
        slab(scene, "SideGallery", 64.25, 67.0, -29, -10, y, "tile_warm")
        slab(scene, "StairLobbyFloor", 58.55, 64.25, -19.1, -10, y, "tile_cool")
        if floor:
            for a, b in (((47.82, -23.08), (47.82, -17.22)), ((56.68, -23.08), (56.68, -17.22)),
                         ((47.82, -23.08), (56.68, -23.08)), ((47.82, -17.22), (56.68, -17.22))):
                guard(scene, "AtriumHandrail", a, b, y, accent)
        for x in (47.66, 56.85):
            for z in (-23.42, -16.89):
                post(scene, "DiningAtriumPier", x, y, z, 0.28, STOREY - 0.20, "wall_light")
        for edge in (40.12, 66.88):
            ranges = [(-29.0, -10.0)]
            for a, b in ranges:
                scene.box("SideWall", (edge, y + 1.665, (a + b) / 2),
                          (0.24, 3.33, b - a), "ochre_brick", solid=True)
                scene.box("WallDado", (edge + (0.137 if edge < 41 else -0.137), y + 0.42, (a + b) / 2),
                          (0.032, 0.79, b - a - 0.025), accent)
        scene.box("KitchenBack", (center_x, y + 1.665, -28.86),
                  (26.95, 3.33, 0.23), "ochre_brick", solid=True)
        for x in (43.77, 48.92, 58.1, 63.8):
            scene.box("FrontPanels", (x, y + 0.48, -10.12), (4.38, 0.94, 0.24), "ochre_brick", solid=True)
            scene.box("FrontHeader", (x, y + 2.86, -10.12), (4.39, 0.94, 0.24), "ochre_brick",
                      solid=True)
            window(scene, ".", x, y, -10.12, 3.95)
        # Facade piers close the gaps between the window bays and form the entrance portal.
        for x, w in ((40.84, 1.75), (46.35, 0.81), (56.05, 0.29), (60.96, 1.34), (66.49, 1.01)):
            scene.box("FrontPier", (x, y + 1.665, -10.12), (w, 3.33, 0.24),
                      "ochre_brick", solid=True)
        if floor:
            scene.box("AtriumFrontSill", (53.75, y + 0.52, -10.12), (5.03, 1.03, 0.24),
                      "ochre_brick", solid=True)
            scene.box("AtriumFrontHead", (53.75, y + 2.85, -10.12), (5.03, 0.95, 0.24),
                      "ochre_brick", solid=True)
            window(scene, ".", 53.75, y, -10.12, 5.03)
        else:
            scene.box("FrontEntryHead", (53.75, 2.85, -10.12), (5.03, 0.95, 0.24),
                      "cream_stone", solid=True)
        scene.box("StoreyCornice", (center_x, y + STOREY - 0.14, -9.94),
                  (27.22, 0.24, 0.40), "cream_stone")
        room = scene.group("DiningLevel", pos=(center_x, y, center_z))
        # Every level has a different use and keeps the atrium paths clear.
        title, banner, tint = (
            ("学生食堂", "今日午餐　米饭 · 番茄炒蛋 · 土豆炖肉 · 时蔬", "kitchen_tile"),
            ("点心层", "点心窗口　豆浆 · 烤面包 · 点心", "wood"),
            ("观景餐厅", "面食窗口　汤面 · 时蔬 · 炖肉", "teal"),
        )[floor]
        scene.box("ServingCounter", (-4.58, 0.50, -7.69), (7.50, 1.0, 0.82), tint, room,
                  solid=True)
        scene.box("CounterTop", (-4.58, 1.035, -7.69), (7.65, 0.09, 0.92), "silver", room)
        scene.box("MenuBoard", (-4.41, 2.18, -8.666), (7.52, 0.68, 0.07), "board", room)
        scene.text("Menu", banner, (-4.41, 2.19, -8.619), 0.215, "paper", room)
        steam_counter(scene, room, floor, -7.67)
        cutlery_station(scene, room, (-9.08, 0, -7.69))
        tray_return(scene, room, (12.86, 0, 5.83), -pi / 2)
        water_station(scene, room, (13.20, 0, 3.43), -pi / 2)
        wall_clock(scene, room, (-0.28, 2.62, -8.743))
        seating = [(x, z) for x in (-11.59, -8.10) for z in (-4.45, -1.45, 1.51, 4.48, 7.56)]
        if floor == 0:
            seating.extend((x, z) for x in (-3.79, 2.54) for z in (-3.84, -0.69, 2.45, 5.45, 7.80))
        else:
            seating.extend((x, z) for x in (-4.19, -1.40, 1.48) for z in (-4.72, 5.19))
        for index, (x, z) in enumerate(seating):
            width = 1.69 if floor == 2 else 1.93
            table(scene, room, x, z, width, 0.88, "wood_light" if floor != 2 else "paving")
            for side in (-1, 1):
                bench_z = z + side * 0.73
                scene.box("DiningSeat", (x, 0.44, bench_z), (width - 0.15, 0.087, 0.33), tint, room)
                scene.box_batch("BenchFeet", [(x + dx * (width / 2 - 0.24), 0.21, bench_z)
                                               for dx in (-1, 1)],
                                (0.085, 0.42, 0.27), "desk_leg", room)
                scene.shape("DiningBench", (x, 0.24, bench_z), (width - 0.15, 0.48, 0.33), room)
            if index % 4 != 2:
                place_setting(scene, room, floor, x - 0.37, z - 0.085, index + floor * 41)
            if index % 3 == 0:
                place_setting(scene, room, floor, x + 0.44, z + 0.115, index + floor * 41 + 7)
        for x, z in ((-10.05, -4.3), (-10.05, 0.0), (-10.05, 5.1),
                     (-2.3, -6.71), (-1.2, 5.0), (8.3, 4.90), (11.89, -2.6)):
            scene.box("PendantBracket", (x, 3.18, z), (0.095, 0.29, 0.092), "bronze_frame", room)
            scene.box("Pendant", (x, 3.01, z), (0.91, 0.12, 0.33), "lamp", room, shadow=False)
            scene.add("Fill", "OmniLight3D", room, position=vector((x, 2.91, z)),
                      light_color=color("fff0dd"), light_energy="0.95", omni_range="6.2",
                      distance_fade_enabled="true", distance_fade_begin="36.0", distance_fade_length="9.0")
        region(scene, f"{floor + 1}F · {title}", center_x, y + 1.48, center_z, 27, 3.33, 19.01)
    slab(scene, "DiningRoof", 39.83, 67.19, -29.1, -9.81, 3 * STOREY, "roof")
    scene.box("MainEntranceCanopy", (53.75, 2.89, -9.32), (6.55, 0.18, 1.67), "cream_stone")
    scene.box("FrontPlaque", (53.75, 3.36, -9.90), (4.48, 0.58, 0.09), "bronze_frame")
    scene.text("HallName", "学生食堂", (53.75, 3.36, -9.84), 0.365, "paper")
    pavement(scene, "DiningCourt", 53.6, -6.2, 24.78, 7.12, "paving", top=0.043)
    scene.write("game/campus/dining_hall.tscn")


def underground():
    scene = Scene("Underground")
    floor = -4.20
    slab(scene, "GarageSlab", -28.5, 39.5, -16.0, 10.85, floor, "concrete")
    for z in (-15.87, 10.71):
        scene.box("GarageEnd", (1.49, -2.25, z), (60.0, 3.91, 0.28), "paver_dark", solid=True)
    scene.box("GarageWest", (-28.37, -2.26, -2.55), (0.25, 3.86, 26.60),
              "paver_dark", solid=True)
    for a, b in ((-16.0, -6.30), (-2.03, 10.8)):
        scene.box("GarageEast", (31.34, -2.26, (a + b) / 2), (0.30, 3.86, b - a),
                  "paver_dark", solid=True)
    slope(scene, "VehicleRamp", 35.5, 15.805, -2.02, 0, floor, 7.91, "road")
    for x in (31.55, 39.45):
        first = -6.3 if x > 35 else -1.97
        scene.box("RampSide", (x, -1.99, (first + 15.8) / 2), (0.20, 4.44, 15.8 - first),
                  "concrete", solid=True)
        guard(scene, "RampGuard", (x, -6.23), (x, 15.72), 0.0, "teal")
    scene.box("RampRear", (35.52, -1.902, -6.28), (8.13, 4.52, 0.25),
              "paver_dark", solid=True)
    pavement(scene, "RampEntry", 35.5, 16.27, 7.98, 0.93, "road", top=0.020)
    scene.box("GarageEntryPortal", (35.5, 2.72, 14.59), (8.36, 0.66, 0.29), "teal")
    scene.text("GarageName", "地下停车场 · B1", (35.5, 2.73, 14.755), 0.41, "paper")
    post(scene, "GaragePortalLeg", 31.58, 0, 14.59, 0.23, 2.48, "teal")
    post(scene, "GaragePortalLeg", 39.42, 0, 14.59, 0.23, 2.48, "teal")
    slope(scene, "PersonSteps", -20.25, 5.406, -6.07, 0.0, floor, 5.38,
          "concrete", steps=24)
    for x in (-22.98, -17.53):
        scene.box("StairRetainingWall", (x, -1.94, -0.98), (0.20, 4.31, 12.84),
                  "paver_dark", solid=True)
        guard(scene, "PedestrianRail", (x, -7.38), (x, 5.33), 0.0, "green")
    guard(scene, "PedestrianRail", (-22.96, -7.36), (-17.54, -7.36), 0, "green")
    scene.box("StairRoof", (-20.25, 2.44, 4.60), (5.64, 0.16, 3.85), "teal")
    for a, b, c, d in ((-28.49, -23.0, -16.0, 10.80),
                       (-17.50, 31.24, -16.0, 10.80),
                       (-23.0, -17.50, -16.0, -7.40),
                       (-23.0, -17.50, 5.40, 10.80)):
        scene.box("ConcreteCeiling", ((a + b) / 2, -0.81, (c + d) / 2),
                  (b - a, 0.16, d - c), "concrete", shadow=False)
    for x in (-25.0, -13.2, 0.0, 13.2, 25.0):
        for z in (-7.4, 2.9):
            post(scene, "GarageColumn", x, floor, z, 0.53, 3.48, "wall_light")
            scene.box("WarningBand", (x, floor + 0.45, z), (0.58, 0.42, 0.58),
                      "amber")
    for z in (-11.8, 2.3, 7.3):
        for x in (-23.0, -12.0, 0.0, 12.0, 24.0):
            scene.box("StripLight", (x, floor + 3.25, z), (2.27, 0.098, 0.19),
                      "lamp", shadow=False)
            scene.add("GarageLight", "OmniLight3D", position=vector((x, floor + 2.43, z)),
                      light_color=color("e6ecd6"), light_energy="0.75", omni_range="7.65")
    for z in (-12.4, 7.30):
        positions = [(x, floor + 0.017, z) for x in range(-26, 28, 4)]
        scene.box_batch("ParkingMarking", positions, (0.074, 0.012, 4.52), "road_line",
                        shadow=False)
    for x in range(-25, 31, 5):
        scene.box("LanePaint", (x, floor + 0.018, -3.30), (2.24, 0.013, 0.08),
                  "amber", shadow=False)
    for i, (x, z, hue) in enumerate(((-15.9, -12.6, "blue"), (3.9, -12.6, "red"),
                                    (20.0, -12.6, "silver"), (-11.95, 7.38, "green"),
                                    (8.03, 7.38, "teal"))):
        car = scene.group("ParkedCar", pos=(x, floor, z), yaw=pi if i % 2 else 0)
        scene.box("CarBody", (0, 0.48, 0), (1.80, 0.55, 3.93), hue, car, solid=True)
        scene.box("CarCabin", (0, 0.94, -0.145), (1.52, 0.49, 2.14), hue, car, solid=True)
        scene.box("Windshield", (0, 1.047, 0.935), (1.35, 0.31, 0.022), "glass_dark", car)
        for sx in (-1, 1):
            for sz in (-1, 1):
                scene.cylinder("Tyre", (sx * 0.83, 0.33, sz * 1.19), 0.33, 0.22, "ink",
                               car, sides=16, rot=(0, 0, pi / 2))
            scene.box("TailLamp", (sx * 0.66, 0.57, 1.973), (0.28, 0.15, 0.03), "red", car)
    region(scene, "B1 · 地下停车场", 1.5, -2.50, -2.60, 60.15, 3.29, 26.65)
    region(scene, "地下车库坡道", 35.5, -2.52, 4.72, 8.1, 5.16, 22.15)
    region(scene, "车库行人楼梯", -20.25, -2.51, -0.98, 5.38, 5.20, 12.85)
    scene.write("game/world/underground.tscn")


def library(scene):
    title = "学校图书馆"
    for floor in range(2):
        y = floor * STOREY
        if floor == 0:
            slab(scene, "LibraryFloor", 44, 61.1, -63.8, -41.1, y, "wood_light")
        else:
            for x0, x1, z0, z1 in ((44, 49.15, -63.8, -41.1), (57.55, 61.1, -63.8, -41.1),
                                   (49.15, 57.55, -63.8, -56.5), (49.15, 57.55, -47.2, -41.1)):
                slab(scene, "GalleryFloor", x0, x1, z0, z1, y, "wood_light")
            for a, b in (((49.20, -56.45), (49.20, -47.25)), ((57.50, -56.45), (57.50, -47.25)),
                         ((49.20, -56.45), (57.50, -56.45)), ((49.20, -47.25), (57.50, -47.25))):
                guard(scene, "LibraryAtriumRail", a, b, y, "green")
        slab(scene, "StairApproach", 61.10, 66.90, -48.2, -41.1, y, "tile_cool")
        slab(scene, "EastGallery", 66.90, 69.85, -63.8, -41.1, y, "wood_light")
        for a, b in ((-63.80, -41.10),):
            scene.box("WestWall", (44.125, y + 1.67, (a + b) / 2), (0.25, 3.34, b - a),
                      "ochre_brick", solid=True)
        scene.box("EastWall", (69.70, y + 1.67, -52.45), (0.25, 3.34, 22.72),
                  "ochre_brick", solid=True)
        scene.box("RearWall", (56.92, y + 1.67, -63.67), (25.63, 3.34, 0.22),
                  "ochre_brick", solid=True)
        for a, b in ([(44, 53.65), (58.18, 69.82)] if floor == 0 else [(44, 69.82)]):
            scene.box("FrontSill", ((a + b) / 2, y + 0.47, -41.23), (b - a, 0.94, 0.23),
                      "ochre_brick", solid=True)
            scene.box("FrontCrown", ((a + b) / 2, y + 2.86, -41.23), (b - a, 0.96, 0.23),
                      "ochre_brick", solid=True)
            n = int((b - a) // 2.8)
            for i in range(n):
                x = a + (i + 0.5) * (b - a) / n
                window(scene, ".", x, y, -41.23, (b - a) / n - 0.12)
        scene.box("LibraryStringcourse", (56.91, y + 3.32, -41.05), (26.05, 0.18, 0.40), "cream_stone")
        region(scene, f"{floor + 1}F · " + ("馆藏阅览" if floor == 0 else "图书馆 · 阅览回廊"),
               56.93, y + 1.5, -52.45, 25.8, 3.06, 22.7)
        foyer = scene.group("LibraryFurniture", pos=(0, y, 0))
        for x in (46.7, 60.3):
            for z in (-52.95, -57.9, -62.61):
                shelves(scene, foyer, x, z, pi / 2 if x < 50 else -pi / 2)
        for x in (51.13, 57.48):
            for z in (-44.0, -58.54):
                table(scene, foyer, x, z, 2.23, 1.04, "wood_light")
        for x in (47.0, 57.9, 65.5):
            scene.add("LibraryFill", "OmniLight3D", foyer, position=vector((x, 2.42, -44.5)),
                      light_color=color("fff3da"), light_energy="0.43", omni_range="9.9")
    services = scene.group("LibraryServices")
    table(scene, services, 57.11, -46.8, 2.26, 0.86)
    scene.box("ReturnSlots", (57.11, 1.07, -46.9), (2.09, 0.49, 0.41),
              "teal", services)
    scene.text("LibraryDeskName", "借还书处", (57.11, 1.15, -46.679), 0.20,
               "paper", services)
    notice_case(scene, services, (44.26, 1.61, -45.37), pi / 2,
                "图书馆服务", ("开放时间", "借阅须知", "新书到馆"))
    wall_clock(scene, services, (61.88, 2.35, -63.54))
    for x in (49.0, 53.8, 58.7):
        scene.box("AtriumPendant", (x, 6.29, -51.8), (0.30, 0.11, 2.4),
                  "lamp", shadow=False)
    switchback(scene, "LibraryStairs", 64.0, -48.2, 2, pi)
    slab(scene, "LibraryRoof", 43.84, 70.05, -63.9, -40.92, 2 * STOREY, "roof")
    scene.box("EntryColonnade", (55.9, 2.73, -40.59), (5.35, 0.24, 1.82), "cream_stone")
    for x in (53.43, 58.42):
        scene.box("EntryPilaster", (x, 1.32, -40.92), (0.36, 2.64, 0.30), "cream_stone")
        scene.box("PilasterCapital", (x, 2.58, -40.92), (0.54, 0.18, 0.41), "cream_stone")
    scene.box("LibraryPlaque", (55.9, 3.81, -41.067), (4.1, 0.51, 0.132), "bronze_frame")
    scene.text("Name", title, (55.9, 3.82, -40.993), 0.33, "paper")
    pavement(scene, "LibraryApproach", 52.3, -38.05, 28.2, 6.2, "paving", top=0.047)
    rain_downpipe(scene, (44.12, 0.047, -41.108), 2 * STOREY)


def bicycle():
    scene = Scene("SharedBike")
    wheel = scene.resource("TorusMesh", inner_radius="0.284", outer_radius="0.320",
                           rings="24", ring_segments="7", material=scene.material("ink"))
    for z in (-0.57, 0.57):
        scene.mesh("Wheel", (0, 0.324, z), wheel, rot=(0, 0, pi / 2))
        scene.cylinder("Hub", (0, 0.325, z), 0.045, 0.10, "silver", rot=(0, 0, pi / 2))
        for i in range(8):
            scene.box("Spoke", (0, 0.324, z), (0.014, 0.558, 0.009), "silver",
                      rot=(i * pi / 8, 0, 0), shadow=False)
    frame = ((0.32, 0.57), (0.74, 0.19), (0.71, -0.41), (0.34, -0.57),
             (0.71, -0.40), (0.32, -0.08), (0.74, 0.19))
    for (y0, z0), (y1, z1) in zip(frame, frame[1:]):
        scene.box("FrameTube", (0, (y0 + y1) / 2, (z0 + z1) / 2),
                  (0.054, hypot(y1 - y0, z1 - z0), 0.054), "amber",
                  rot=(atan2(z1 - z0, y1 - y0), 0, 0))
    scene.box("Seat", (0, 0.815, 0.20), (0.19, 0.071, 0.27), "ink")
    scene.box("HandlebarStem", (0, 0.844, -0.43), (0.061, 0.27, 0.074), "steel")
    scene.box("Handlebars", (0, 0.978, -0.41), (0.52, 0.045, 0.048), "ink")
    scene.box("BasketFloor", (0, 0.81, -0.677), (0.35, 0.045, 0.29), "teal")
    for x in (-0.16, 0.16):
        scene.box("BasketWall", (x, 0.905, -0.677), (0.035, 0.161, 0.295), "teal")
    scene.box("FrontBasketWall", (0, 0.907, -0.819), (0.314, 0.158, 0.030), "teal")
    scene.write("game/bikes/shared_bike.tscn")


def build_campus():
    from sketch_layout import build_sketch
    build_sketch()
