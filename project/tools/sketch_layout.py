"""Campus dimensions and room counts transcribed from the second plan sketch."""

from dataclasses import dataclass
from json import dumps
from math import pi
from random import Random

from build_campus import (
    ASSETS, EAST, GATE_X, NORTH, SOUTH, WEST, Scene, bench, boundary, cabin, gate,
    color, direction_sign, pavement, science_garden, tree, vector, window,
)
from campus_architecture import (
    ROOM_ACCENTS, STOREY, bicycle, campus, dining_hall, guard,
    library, post, region, room, slab, switchback, underground,
)
from campus_fixtures import (
    bicycle_rail, channel_drain, fire_cabinet, laundry_station, notice_case, rain_downpipe,
    recycling_pair, tree_planter, water_station,
)
from site_layout import (
    BASKETBALL_COURTS, PARK_NAME, PARK_PLAZA, PARK_PLOT, PARK_ROAD, PARK_SOUTH,
    PARK_X, CORNER_WALK, CROSSING, GATE_WALK, GYM, NORTHEAST_GATE_Z, NORTHEAST_LAND,
    OUTDOOR_APRON_LENGTH, OUTDOOR_BADMINTON, TRACK, TRAVEL_POINTS, VOLLEYBALL,
)

HALL = 1.85
ROOM_DEPTH = 9.2
WC_W = 8.4
SOUTH_WEST = (-33.0, -34.0)
NORTH_EAST = (15.0, -65.0)


@dataclass(frozen=True)
class Wing:
    key: str
    code: str
    title: str
    left: float
    right: float
    z: float
    room_side: int
    staircase_x: float
    wc_side: int
    ground_use: tuple


# Each horizontal segment has exactly three room bays plus its own restroom.
WINGS = (
    Wing("North", "D", "D栋", -33, 15, -65, -1, -27.8, -1, ("class", "reading", None)),
    Wing("South", "C", "C栋", -33, 15, -34, 1, 9.4, 1, (None, None, "class")),
    Wing("West", "B", "B栋", -84, -33, -34, -1, -78.5, -1, ("class", None, "class")),
    Wing("Lower", "A", "A栋", -84, -33, -5, 1, -78.5, -1, (None, None, None)),
    Wing("East", "E", "E栋", 15, 58, -65, 1, 52.2, 1, ("class", "computer", None)),
    Wing("Upper", "F", "F栋", 58, 95, -91, -1, 89.4, 1, (None, "music", "science")),
)
CORRIDORS = (
    ("环形西长廊", -33, -65, -34),
    ("环形东长廊", 15, -65, -34),
    ("西南长廊", -33, -34, -5),
    ("东北长廊", 58, -91, -65),
)
LIFTS = (
    ("西南电梯", -38.91, -30.38, pi / 2),
    ("东北电梯", 19.5, -69.3, 0.0),
)


def rect(x0, x1, z0, z1):
    return [x0, z0, x1 - x0, z1 - z0]


def wing_bounds(wing):
    if wing.wc_side < 0:
        return wing.left - WC_W, wing.right
    return wing.left, wing.right + WC_W


def room_bounds(wing, left, right):
    z = wing.z + wing.room_side * HALL
    far = z + wing.room_side * ROOM_DEPTH
    return rect(left, right, min(z, far), max(z, far))


def wing_room(scene, wing, slot, left, right, floor, kind, title):
    y = floor * STOREY
    z = wing.z + wing.room_side * (HALL + ROOM_DEPTH / 2)
    box = room_bounds(wing, left, right)
    slab(scene, "RoomFloor", left, right, box[1], box[1] + box[3], y, "tile_warm")
    if kind:
        room(scene, f"{wing.key}_F{floor + 1}_{slot}", title, (left + right) / 2, y, z,
             right - left, ROOM_DEPTH, 0 if wing.room_side < 0 else pi, kind, floor + slot)
    elif floor == 0:
        pavement(scene, "OpenGround", (left + right) / 2, z, right - left - 0.04,
                 ROOM_DEPTH - 0.13, "tile_cool", top=0.048)
        # Mark the edges while leaving the whole bay available for future use.
        for x in (left + 0.36, right - 0.36):
            post(scene, "OpenBayPier", x, 0, z + wing.room_side * 3.6, 0.34, 3.3, "wall_light")


def bay_program(wing, floor, i):
    room_number = f"{wing.code}{floor + 1}{i + 1:02}"
    if floor == 0:
        kind = wing.ground_use[i]
        if kind == "reading":
            return kind, "内院阅览室"
        if not kind:
            return None, "预留空地"
        return kind, room_number
    if (wing.key == "South" and i == 0) or (wing.key == "North" and i == 2):
        return "office", "教室办公室"
    return "class", room_number


def bay_limits(wing, index):
    pitch = (wing.right - wing.left) / 3
    left, right = wing.left + pitch * index, wing.left + pitch * (index + 1)
    if index == 0 and wing.key in ("South", "East"):
        left += HALL + 0.09
    if index == 2 and wing.key == "West":
        right -= HALL + 0.09
    return left, right


def stair_location(wing):
    return wing.staircase_x, wing.z - HALL * wing.room_side, pi if wing.room_side > 0 else 0.0


def gallery_furnishings(scene, wing, floor, y, center):
    wall = wing.z + wing.room_side * (HALL - 0.019)
    yaw = pi if wing.room_side > 0 else 0.0
    office = ("教学公告", ("课程表", "值日安排", "活动通知"))
    first_floor = ("校园公告", ("楼层导览", "活动通知", "失物招领"))
    title, topics = first_floor if floor == 0 else office
    notice_case(scene, ".", (center, y + 1.71, wall), yaw, title, topics)
    fire_cabinet(scene, ".", (center - 1.49, y + 0.91, wall), yaw)
    if floor % 2 == 0:
        water_station(scene, ".", (center + 1.99, y, wall), yaw)


def sketch_school():
    scene = Scene("AcademicRing")
    for floor in range(6):
        y = floor * STOREY
        for wing in WINGS:
            a, b = wing_bounds(wing)
            # Adjacent rows share the exact end edge. Their hall floors do not overlap.
            slab(scene, "HallFloor", a, b, wing.z - HALL, wing.z + HALL, y, "tile_cool")
            if floor:
                for sign in (-1, 1):
                    z = wing.z + sign * (HALL - 0.05)
                    if sign != wing.room_side:
                        stair_x, _, _ = stair_location(wing)
                        gaps = [(stair_x - 2.85, stair_x + 2.85)]
                        for x, low, high in CORRIDORS_ONLY:
                            if low <= wing.z <= high and a - 0.05 <= x <= b + 0.05:
                                toward = (sign > 0 and high > wing.z) or (sign < 0 and low < wing.z)
                                if toward:
                                    gaps.append((x - HALL, x + HALL))
                        if wing.key == "East":
                            gaps.append((18.1, 20.9))
                        rail_segments(scene, a, b, z, y, gaps, "teal")
                for end in (a, b):
                    shared = any(other is not wing and other.z == wing.z and
                                 (abs(wing_bounds(other)[0] - end) < 0.01 or
                                  abs(wing_bounds(other)[1] - end) < 0.01) for other in WINGS)
                    if not shared and not any(abs(c[1] - end) < 0.02 for c in CORRIDORS):
                        guard(scene, "HallEnd", (end, wing.z - HALL), (end, wing.z + HALL), y, "teal")
            fixture_bays = []
            for i in range(3):
                kind, title = bay_program(wing, floor, i)
                left, right = bay_limits(wing, i)
                wing_room(scene, wing, i + 1, left, right, floor, kind, title)
                if kind in ("class", "computer", "music", "science"):
                    fixture_bays.append((left + right) / 2)
            if fixture_bays:
                gallery_furnishings(scene, wing, floor, y, fixture_bays[0])
            c, d = (a, wing.left) if wing.wc_side < 0 else (wing.right, b)
            mid = (c + d) / 2
            wing_room(scene, wing, 4, c, mid, floor, "toilet_m", "男卫生间")
            wing_room(scene, wing, 5, mid, d, floor, "toilet_f", "女卫生间")
            region(scene, f"{floor + 1}F · {wing.title}", (a + b) / 2, y + 1.46, wing.z,
                   b - a, 3.06, HALL * 2)
        for side, x, z in ((-1, 58, -91), (1, -33, -5)):
            a, b = sorted((x, x + side * HALL))
            slab(scene, "ElbowLanding", a, b, z - HALL, z + HALL, y, "tile_cool")
            if floor:
                outer = x + side * HALL
                edge = z + side * HALL
                guard(scene, "ElbowRail", (outer, z - HALL), (outer, z + HALL), y, "teal")
                guard(scene, "ElbowRail", (a, edge), (b, edge), y, "teal")
        for title, x, low, high in CORRIDORS:
            slab(scene, "LongCorridor", x - HALL, x + HALL, low + HALL, high - HALL,
                 y, "tile_cool")
            if floor:
                for side in (-1, 1):
                    gx = x + side * (HALL - 0.046)
                    sections = [(low + HALL, high - HALL)]
                    if x == -33 and low == -34 and side < 0:
                        sections = [(low + HALL, -31.82), (-28.95, high - HALL)]
                    for a, b in sections:
                        guard(scene, "LongCorridorRail", (gx, a), (gx, b), y, "teal")
            for z in (low + 5.4, (low + high) / 2, high - 5.4):
                for dx in (-1.68, 1.68):
                    post(scene, "CorridorColumn", x + dx, y, z, 0.26, STOREY - 0.18,
                         "wall_light")
            region(scene, f"{floor + 1}F · {title}", x, y + 1.46, (low + high) / 2,
                   HALL * 2, 3.08, high - low - HALL * 2)
    for wing in WINGS:
        a, b = wing_bounds(wing)
        slab(scene, "RoofedGallery", a, b, wing.z - HALL, wing.z + HALL, STOREY * 6,
             "cream_stone")
        z0 = wing.z + wing.room_side * HALL
        z1 = z0 + wing.room_side * ROOM_DEPTH
        slab(scene, "ClassroomRoof", a, b, min(z0, z1), max(z0, z1), STOREY * 6,
             "roof")
        scene.box("RoofParapet", ((a + b) / 2, STOREY * 6 + 0.31, z1),
                  (b - a, 0.60, 0.24), "ochre_brick")
        scene.box("ParapetCoping", ((a + b) / 2, STOREY * 6 + 0.64, z1),
                  (b - a, 0.095, 0.36), "cream_stone")
        x, z, yaw = stair_location(wing)
        switchback(scene, wing.key + "EndStairs", x, z, 6, yaw, "teal", ground_side=1)
        # Open portal from grade at the terminal landing and a direct approach from the grounds.
        approach = z + wing.room_side * 2.2
        pavement(scene, "EntranceApron", x, approach, 5.8, 4.4, "paving", top=0.064)
    for _, x, low, high in CORRIDORS:
        slab(scene, "LongCorridorCanopy", x - HALL, x + HALL, low + HALL, high - HALL,
             STOREY * 6, "skirting")
    for name, x, z, yaw in LIFTS:
        elevator(scene, name, x, z, yaw)
    for x, z in ((-24.8, -43), (7, -54.7), (-20.5, -54.5)):
        tree(scene, x, z, 5.8, int(abs(x * z)), ".")
        tree_planter(scene, x, z)
        bench(scene, x + 1.6, z + 1.3, pi / 4, ".")
    pavement(scene, "Courtyard", -9, -49.5, 30.2, 21.85, "courtyard_paving", top=0.055)
    for x in (-19.3, -9.1, 2.0):
        channel_drain(scene, x, 0.056, -39.15)
        channel_drain(scene, x + 0.6, 0.056, -59.76)
    rain_downpipe(scene, (-31.19, 0.025, -59.6), 6 * STOREY, pi / 2)
    rain_downpipe(scene, (13.19, 0.025, -39.4), 6 * STOREY, -pi / 2)
    region(scene, "环形教学楼 · 内院", -9.0, 1.23, -49.50, 43.85, 2.64, 26.7)
    scene.write("game/campus/academic_ring.tscn")


CORRIDORS_ONLY = tuple((x, low, high) for _, x, low, high in CORRIDORS)


def rail_segments(scene, left, right, z, y, gaps, paint):
    cursor = left
    for a, b in sorted(gaps):
        a, b = max(left, a), min(right, b)
        if b <= cursor or a >= right:
            continue
        guard(scene, "GalleryRail", (cursor, z), (max(cursor, a), z), y, paint)
        cursor = max(cursor, b)
    guard(scene, "GalleryRail", (cursor, z), (right, z), y, paint)


def elevator(scene, title, x, z, yaw):
    portal = scene.scripted_node("Elevator", "game/interaction/elevator.gd", position=vector((x, 0, z)),
                                rotation=vector((0, yaw, 0)), lift_name=dumps(title, ensure_ascii=False))
    top = 6 * STOREY
    for side in (-1, 1):
        scene.box("ShaftSide", (side * 1.74, top / 2, 0.015), (0.24, top, 3.82), "ochre_brick",
                  portal, solid=True)
    scene.box("ShaftRear", (0, top / 2, -1.83), (3.25, top, 0.24),
              "ochre_brick", portal, solid=True)
    scene.box("ShaftRoof", (0, top - 0.10, 0), (3.87, 0.33, 4.13),
              "wall_light", portal, solid=True)
    car = scene.group("Car", portal)
    scene.box("CabinDeck", (0, -0.124, 0), (3.19, 0.25, 3.57), "tile_cool", car)
    landings = scene.group("Landings", portal)
    scene.box("CabinCeiling", (0, 2.45, 0), (3.17, 0.14, 3.54), "tile_cool", car)
    scene.box("CabinLight", (0, 2.354, 0), (1.8, 0.064, 0.51), "lamp", car, shadow=False)
    scene.add("CabinFill", "OmniLight3D", car, position=vector((0, 2.04, 0.08)),
              light_color=color("fff1dd"), light_energy="0.63", omni_range="3.4")
    doors = scene.group("Doors", portal)
    for i in range(6):
        y = i * STOREY
        scene.shape(f"Support{i + 1}", (0, y - 0.124, 0), (3.19, 0.25, 3.58), landings)
        slab(scene, "Step", -1.43, 1.43, 1.79, 4.06 if yaw else 2.45, y,
             "tile_cool", portal)
        scene.box("EntryHead", (0, y + 2.85, 1.81), (3.25, 0.96, 0.25),
                  "wall_light", portal, solid=True)
        for side in (-1, 1):
            scene.box("PortalSide", (side * 1.41, y + 1.50, 1.81), (0.66, 3.0, 0.24),
                      "wall_light", portal, solid=True)
        door = scene.group(f"Door{i + 1}", doors, (0, y, 1.83))
        for side in (-1, 1):
            scene.box("Panel", (side * 0.536, 1.183, 0), (1.063, 2.36, 0.104), "silver", door)
        scene.shape("Door", (0, 1.18, 0), (2.15, 2.36, 0.153), door)
        panel = scene.group(f"Panel{i + 1}", portal, (0, y, 0))
        scene.box("CallSign", (0, 2.57, 1.971), (2.9, 0.35, 0.084), "board", panel)
        scene.text("Title", title + f" · {i + 1}F", (0, 2.58, 2.026), 0.203, "paper", panel)
        scene.text("Status", "1F", (1.37, 1.43, 1.962), 0.15, "ink", panel)


def grounds():
    scene = Scene("Grounds")
    # Garage cutouts use the same translated coordinates as the ramp and the stairway.
    cuts = [(-15.5, -7.5, 15.7, 37.8), (-70.0, -64.5, 14.6, 27.4)]
    land = [(-211, 217, NORTH - 26, SOUTH + 13), NORTHEAST_LAND, (-111, 38, -287, -180)]
    xs = sorted({x for a, b, _, _ in land + cuts for x in (a, b)})
    zs = sorted({z for _, _, a, b in land + cuts for z in (a, b)})
    for left, right in zip(xs, xs[1:]):
        for back, front in zip(zs, zs[1:]):
            x, z = (left + right) / 2, (back + front) / 2
            if any(a < x < b and c < z < d for a, b, c, d in land) and not any(
                    a < x < b and c < z < d for a, b, c, d in cuts):
                # Keep the lawn just below the finished floors at y = 0.
                scene.box("Ground", (x, -0.387, z), (right - left, 0.74, front - back),
                          "grass", solid=True)
    boundary(scene)
    gate(scene)
    gate(scene, "NortheastGate", "实验学校 · 东北门", (EAST, 0, NORTHEAST_GATE_Z), pi / 2)
    for side, x, yaw in (("西门", WEST, -pi/2), ("东门", EAST, pi/2)):
        gate(scene, "SideGate", "实验学校 · " + side, (x, 0, 48), yaw)
        region(scene, "校园" + side, x, 1, 48, 14, 3, 8)
        pavement(scene, "SideApproach", x, 48, 21, 6, "paving", top=0.069)
    cabin(scene)
    northeast_approach(scene)
    pavement(scene, "Street", 3, SOUTH + 3.63, 428, 5.50, "road", top=0.026)
    pavement(scene, "GateEntry", GATE_X, SOUTH - 2.22, 7.1, 6.4, "paving", top=0.044)
    scene.box_batch("Dash", [(x, 0.038, SOUTH + 4.05) for x in range(-207, 214, 4)
                     if all(abs(x - crossing) >= 3.5 for crossing in (-75, -39, 33, 87))],
                    (1.6, 0.01, 0.082), "road_line", shadow=False)
    for route in PATHS:
        _, x0, x1, z0, z1 = route
        # All campus footpaths are drawn in the UI from these same rectangles.
        pavement(scene, "Footpath", (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0,
                 "paving", top=0.035 + PATHS.index(route) * 0.0024)
    # Leave the cross paths, assembly point and lamp posts clear.
    for x in (-77.96, -72.04):
        for z in (67.0, 85.0, 103.0):
            scene.box("GraniteKerb", (x, 0.015, z), (0.31, 0.10, 17.92), "curb")
            scene.box("BorderInlay", (x, 0.068, z), (0.095, 0.012, 17.92), "bronze_frame", shadow=False)
    for x in (-80.7, -69.3):
        for z in (63, 80, 98, 114):
            tree(scene, x, z, 7.4 + (z % 3) * 0.4, int(abs(x*z)), ".")
            tree_planter(scene, x, z)
    rng = Random(118)
    for i, (x, z) in enumerate((
        (-89, 32), (-85, 10.5), (-90, -59), (-87, -79), (-91, -118), (-87, -154),
        (-17, 32), (-6, 44), (28, 40), (32, 45), (101.5, 43), (101.9, 11),
        (72, -48), (88, -59), (100, -72), (94, -111), (99, -148),
        (31, -149), (38, -126), (-27, -116), (-47, -121), (32, -85),
        (-17, -16), (35, -23), (25, -41), (-52, -18), (27, -76),
        (-84, 67), (-67, 72), (-52, 67), (-42, 48), (-31, 64), (-19, 49),
        (-8, 65), (8, 64), (23, 64), (-85, 91), (-64, 97), (-89, 111),
        (-60, 122), (-41, 118), (-23, 102), (-6, 119), (19, 121), (100.9, 106),
    )):
        tree(scene, x, z, rng.uniform(4.9, 7.4), i * 133 + 91, ".")
    for x, z, title, detail in (
        (-78.4, 33.3, "教学区", "西翼入口 · 内院 · 环形楼"),
        (-73.2, -24.0, "B栋入口", "端头楼梯 · 1–6层"),
        (-42.1, -83.8, "北区", "图书馆 · 宿舍 · 食堂"),
        (25.2, 0.2, "运动区", "室内体育馆 · 田径场"),
        (25.8, 56.5, "东南运动区", "操场 · 体育馆 · 室外球场"),
        (14.1, -86.6, "学生食堂", "三层餐厅"),
        (90.55, -77.0, "F栋入口", "端头楼梯 · 1–6层"),
        (44.1, -116.5, "东北门", f"沿横向步道 · {PARK_NAME}"),
    ):
        direction_sign(scene, x, z, title, detail)
        bench(scene, x + 2.65, z + 0.8, 0.0, ".")
    for x, z in ((-64.15, 129.3), (-76.1, -126.4), (19.4, -85.84), (101.13, 85.70)):
        recycling_pair(scene, ".", (x, 0.035, z))
    for x, z in (
        (-22.85, -55.7), (-25.5, -45.2), (8.8, -55.7),
        (-78.6, 38.8), (-70.9, 28.1), (-87.2, 0.8), (-71.3, -21.5),
        (-79.2, -66.2), (-47.1, -82.1), (-7.7, -90.1), (29.1, -88.2),
        (36.3, -56.7), (34.3, -28.0), (34.0, -4.5), (34.3, 24.5),
        (-66.1, -125.95), (3.2, -125.95), (87.2, -76.8),
        (-62.4, 15.8), (-17.8, 10.5), (-18.5, 40.5), (29.8, 40.5),
        (-80.5, SOUTH-3.3), (-68.9, SOUTH-5.0), (-78.8, 19.4), (-83.0, -13.55),
        (-78.0, -49.1), (-57.0, -64.0), (-32.3, -82.8), (-18.4, -84.2),
        (10.2, -88.8), (60.4, -76.3), (82.0, -52.0), (34.4, 38.1),
        (-68.4, -85.7), (-3.4, -116.2), (20.0, -113.8),
        (101.5, -126.1), (110.6, -145.1), (PARK_X+5.0, -153.0),
        (PARK_X-5.2, -160.9), (PARK_X+5.4, -172.4),
        (-79, 65), (-71.2, 83), (-79, 102), (-70.7, 119),
        (-60, 56.9), (-33, 52.2), (-7, 56.95), (16, 52.15),
        (35.8, 81.4), (38.8, 99.4), (78.7, 84), (79.4, 114), (101.4, 88.2),
    ):
        lamp = scene.group("StreetLamp", pos=(x, 0, z))
        post(scene, "LampPole", 0, 0, 0, 0.128, 3.70, "oxide_steel", lamp)
        scene.cylinder("LampBase", (0, 0.15, 0), 0.154, 0.30, "bronze_frame", lamp, top=0.115)
        scene.box("LanternGlass", (0, 3.80, 0), (0.29, 0.29, 0.29), "glass_dark", lamp)
        scene.box("LampGlow", (0, 3.80, 0), (0.30, 0.30, 0.30), "lamp", lamp, shadow=False)
        scene.box("LanternCap", (0, 3.97, 0), (0.42, 0.09, 0.42), "bronze_frame", lamp)
        scene.add("NightLamp", "SpotLight3D", lamp, position=vector((0, 3.56, 0)),
                  rotation=vector((-pi / 2, 0, 0)), light_color=color("ffdb9e"),
                  light_energy="3.35", spot_range="9.4", spot_angle="59.0",
                  shadow_enabled="true", distance_fade_enabled="true",
                  distance_fade_begin="36.0", distance_fade_shadow="18.0", distance_fade_length="10.0")
    plaza = scene.group("ArrivalPlaza", pos=(-71.2, 0, SOUTH - 11.7))
    pavement(scene, "AssemblyPlaza", 0, 0, 17.3, 13.6, "paving", plaza, top=0.056)
    scene.box("FlagBase", (0, 0.14, 0), (2.26, 0.28, 1.67), "concrete", plaza, solid=True)
    scene.cylinder("Pole", (0, 3.08, 0), 0.052, 5.65, "silver", plaza)
    scene.box("Flag", (0.67, 5.47, 0.02), (1.3, 0.70, 0.025), "red", plaza)
    scene.text("FlagName", "实验学校", (0.67, 5.47, 0.041), 0.28, "paper", plaza)
    region(scene, "南校门 · 升旗广场", -69, 0.9, SOUTH - 9.6, 36, 2.1, 21.3)
    region(scene, "南校门外", GATE_X, 1.6, SOUTH + 3, 16, 3.2, 6.0)
    points = scene.group("TravelPoints")
    for title, x, z, yaw in TRAVEL_POINTS:
        scene.add(title, "Marker3D", points, position=vector((x, 0.06, z)), rotation=vector((0, yaw, 0)))
    scene.add("RoundAssembly", "Marker3D", position=vector((-71.2, 0.10, SOUTH-7)))
    scene.add("RoundSouthExit", "Marker3D", position=vector((GATE_X, 0.10, SOUTH+2.5)))
    scene.write("game/world/grounds.tscn")


def northeast_approach(scene):
    parent = scene.group("NortheastApproach")
    for name, (x0, x1, z0, z1), surface, top in (
        ("ParkRoad", PARK_ROAD, "road", 0.027),
        ("GateWalk", GATE_WALK, "paving", 0.060),
        ("CornerWalk", CORNER_WALK, "paving", 0.061),
        ("ParkPlaza", PARK_PLAZA, "paver_dark", 0.062),
    ):
        pavement(scene, name, (x0+x1)/2, (z0+z1)/2, x1-x0, z1-z0, surface, parent, top=top)
    road_west, road_east, road_north, road_south = PARK_ROAD
    road_center = (road_north + road_south) / 2
    scene.box_batch("Crosswalk", [(PARK_X + offset, 0.038, road_center)
                                  for offset in (-3, -2, -1, 0, 1, 2, 3)],
                    (0.5, 0.012, road_south-road_north-0.64), "white", parent, shadow=False)
    scene.box_batch("CenterLine", [(x, 0.038, road_center) for x in range(int(road_west)+3, int(road_east), 5)
                                   if abs(x-PARK_X) > 6],
                    (2.15, 0.01, 0.10), "road_line", parent, shadow=False)
    for z in (road_north-0.18, road_south+0.18):
        for start, end in ((road_west+0.2,-46), (-37, PARK_X-3.85), (PARK_X+3.85, road_east-0.2)):
            scene.box("Kerb", ((start+end)/2, 0.069, z), (end-start, 0.12, 0.28), "curb", parent)
    direction_sign(scene, EAST - 7, NORTHEAST_GATE_Z + 4.1, "东北门", f"出门左转 · {PARK_NAME}", -pi/2)
    direction_sign(scene, PARK_X + 4.45, NORTHEAST_GATE_Z - 2.0,
                   PARK_NAME, "左转过斑马线", -pi/2)
    direction_sign(scene, PARK_X - 6.4, PARK_SOUTH + 2.6, PARK_NAME, "南门", 0)
    region(scene, "学校东北门", EAST, 1.6, NORTHEAST_GATE_Z, 16.7, 3.3, 8.9)
    outside_gate_walk = (EAST, *GATE_WALK[1:])
    for x0, x1, z0, z1 in (outside_gate_walk, CORNER_WALK):
        region(scene, "东北门外步道", (x0+x1)/2, 1.5, (z0+z1)/2, x1-x0, 3.2, z1-z0)
    region(scene, f"{PARK_NAME} · 南门广场", PARK_X, 1.6, PARK_SOUTH + 2.3, 32, 3.3, 5.0)
    region(scene, "东北门外 · 斑马线", PARK_X, 1.6, road_center, 8.2, 3.3, 11.0)
    for x, z, size, seed in ((PARK_X-67, -178.5, 6.3, 2202), (PARK_X-64, -210, 8.2, 2203),
                             (PARK_X+65, -188, 7.1, 2204), (PARK_X+67, -218, 8.4, 2205),
                             (PARK_X+45, -279.5, 7.3, 2206), (PARK_X-47, -281.0, 6.5, 2207)):
        tree(scene, x, z, size, seed, parent)


PATHS = (
    ("迎宾道", -77.8, -72.2, -41.0, SOUTH-2.0),
    ("南广场", -74.9, 44.0, 40.0, 44.8),
    ("西侧贯通道", -48.1, -42.8, -135.1, -9.0),
    ("食堂前庭", -45.2, 35.5, -93.8, -87.0),
    ("北侧生活区", -81.8, 41.2, -125.5, -120.1),
    ("东侧林荫道", 36.7, 42.4, -133.6, -43.0),
    ("运动区西道", 29.2, 34.2, -44.0, 55.9),
    ("运动区北接道", 29.2, 42.4, -45.5, -42.0),
    ("操场入口", 29.2, 46.5, 32.4, 37.6),
    ("南侧横向步道", -77.8, 100.8, 52.8, 56.6),
    ("体育馆东前庭", 75.3, 79.55, 55.9, 132.0),
    ("体育馆西步道", 30.0, 38.0, 55.9, 132.0),
    ("南球场步道", 30.0, 102.0, 129.1, 133.8),
    ("F栋前道", 39.4, 100.3, -83.3, -77.9),
    ("科学园南侧步道", 39.4, 100.7, -122.8, -118.0),
    ("东北门步道", 96.5, 101.1, NORTHEAST_GATE_Z - 1.9, -118.0),
    ("东北门前坪", 96.5, EAST, NORTHEAST_GATE_Z - 3.4, NORTHEAST_GATE_Z + 3.4),
    ("教学楼北侧", -45.2, 4.2, -80.7, -76.5),
    ("车库步梯外侧", -64.45, -60.9, 27.5, 37.0),
)


def dormitory():
    scene = Scene("Dormitory")
    for n, (a, b, accent) in enumerate(((-86, -41, "teal"), (-39, 14, "brick_light")), 1):
        hall_z, back_z = -132.2, -143.6
        stair_x, stair_z = b - 6.9, -130.45
        for floor in range(3):
            y = floor * STOREY
            slab(scene, "DormHall", a, b, -134.1, stair_z, y, "tile_cool")
            slab(scene, "DormFloor", a, b, back_z, -134.1, y, "wood_light")
            pitch = (b - a - WC_W) / 5
            for index in range(5):
                center = a + (index + 0.5) * pitch
                room(scene, f"Dorm{n}_{floor}_{index}", f"{floor + 1}0{index + 1}", center,
                     y, (back_z - 134.1) / 2, pitch, 9.5, 0, "dorm", n + index)
            for index, (title, kind) in enumerate((("男卫生间", "toilet_m"),
                                                    ("女卫生间", "toilet_f"))):
                center = b - WC_W + (index + 0.5) * WC_W / 2
                room(scene, f"Dorm{n}_{floor}_toilet{index}", title, center, y,
                     (back_z - 134.1) / 2, WC_W / 2, 9.5, 0, kind, n)
            for x in (a, b):
                post(scene, "TerminalPier", x, y, hall_z, 0.29, STOREY - 0.10, "wall_light")
                if floor:
                    guard(scene, "DormEnd", (x, -134.05), (x, stair_z), y, accent)
            for left, right in ((a + 0.08, stair_x - 2.86), (stair_x + 2.86, b - 0.08)):
                guard(scene, "DormRailing", (left, stair_z + 0.025), (right, stair_z + 0.025), y,
                      accent, solid=floor > 0)
            region(scene, f"{floor + 1}F · 学生宿舍{n}栋", (a + b) / 2, y + 1.5,
                   -136.1, b - a, 3.08, 16.0)
        slab(scene, "DormRoof", a - 0.10, b + 0.10, -143.75, stair_z + 0.15, STOREY * 3, "roof")
        switchback(scene, f"DormStairs{n}", stair_x, stair_z, 3, 0, accent, ground_side=1)
        mid = (a + b) / 2
        scene.box("DormSign", (mid, 2.73, -130.34), (4.78, 0.49, 0.10), "bronze_frame")
        scene.text("DormName", f"学生宿舍 · {n}栋", (mid, 2.74, -130.28), 0.27, "paper")
        pavement(scene, "DormForecourt", mid, -125.0, b - a, 7.58, "paving", top=0.064)
        laundry_station(scene, ".", (a + 4.24, 0.029, -130.88), pi)
        recycling_pair(scene, ".", (b - 7.3, 0.063, -124.32))
        for x in (a + 4.8, b - 4.75):
            bench(scene, x, -124.3, 0, ".")
    scene.write("game/campus/dormitory.tscn")


STATIONS = (
    ("校门", -70.9, 0, SOUTH-5.2, 0),
    ("升旗广场", -55.1, 0, SOUTH-7.2, 0),
    ("A栋", -81.9, 0, 9.45, 0),
    ("B栋", -80.3, 0, -19.28, 0),
    ("C栋", -22.5, 0, -20.4, 0),
    ("环形西长廊", -39.6, 0, -51, pi / 2),
    ("D栋", -28.1, 0, -79.3, 0),
    ("E栋", 52.7, 0, -53.2, 0),
    ("F栋", 82.6, 0, -79.5, 0),
    ("食堂", 8.2, 0, -88.4, 0),
    ("图书馆", -56.4, 0, -84.4, 0),
    ("宿舍一栋", -64.3, 0, -121.8, 0),
    ("宿舍二栋", -15.2, 0, -120.4, 0),
    ("体育馆", 77.4, 0, 102.8, pi / 2),
    ("操场", 35.0, 0, 43.0, pi / 2),
    ("科学园", 53.5, 0, -128.6, 0),
    ("地下车库", -23.3, -4.2, 20.82, pi),
)


def bikes():
    scene = Scene("BikeStations")
    for i, (title, x, y, z, yaw) in enumerate(STATIONS, 1):
        dock = scene.group(f"Dock{i}", pos=(x, y, z), yaw=yaw)
        pavement(scene, "ParkingPad", 0, 0, 7.0, 2.24, "teal", dock, top=0.045)
        post(scene, "ParkingPost", 3.60, 0, -0.83, 0.125, 1.41, "steel", dock)
        scene.box("ParkingSign", (3.60, 1.37, -0.85), (1.96, 0.50, 0.095), "board", dock)
        scene.text("Name", title, (3.60, 1.43, -0.794), 0.205, "paper", dock)
        scene.text("Use", "共享单车", (3.60, 1.23, -0.794), 0.15, "paper", dock)
        for index, offset in enumerate((-2.55, -0.85, 0.85, 2.55)):
            bicycle_rail(scene, dock, offset)
            bike = scene.scripted_node(f"ParkedBike{index}", "game/bikes/parked_bike.gd", dock,
                                       position=vector((offset, 0.049, 0.03)))
            scene.instance("Model", "game/bikes/shared_bike.tscn", bike)
            scene.shape("Bicycle", (0, 0.46, 0), (0.49, 0.92, 1.60), bike)
            scene.box("Slot", (offset, 0.055, 0.80), (0.76, 0.013, 0.065), "court_line",
                      dock, shadow=False)
    scene.write("game/bikes/bike_stations.tscn")


def map_geometry():
    gx0, gx1, gz0, gz1 = GYM
    tx, tz, radius, straight = TRACK
    court_half = OUTDOOR_APRON_LENGTH / 2
    overview = {
        "bounds": rect(WEST, EAST, NORTH, SOUTH),
        "paths": [rect(x0, x1, z0, z1) for _, x0, x1, z0, z1 in PATHS],
        "facilities": [
            ["宿舍", rect(-86, 14, -143.6, -126), "living"],
            ["图书馆", rect(-76, -50.15, -111.8, -89.10), "living"],
            ["食堂", rect(0.5, 27.5, -113, -94), "living"],
            ["体育馆", rect(gx0, gx1, gz0, gz1), "sport"],
            ["操场", rect(tx-radius, tx+radius, tz-radius-straight, tz+radius+straight), "track"],
            *[["篮球" + mark, rect(x-9.05, x+9.05, z-court_half, z+court_half), "court"]
              for (x, z), mark in zip(BASKETBALL_COURTS, ("①", "②"))],
            ["排球", rect(VOLLEYBALL[0]-11, VOLLEYBALL[0]+11,
                          VOLLEYBALL[1]-6.2, VOLLEYBALL[1]+6.2), "court"],
            ["羽毛球", rect(OUTDOOR_BADMINTON[0]-3.6, OUTDOOR_BADMINTON[0]+3.6,
                            OUTDOOR_BADMINTON[1]-7.29, OUTDOOR_BADMINTON[1]+7.29), "court"],
            ["科学园", rect(56.4, 90.4, -151.3, -130.6), "garden"],
            ["车库坡道", rect(-15.5, -7.5, 15.7, 37.8), "garage"],
        ],
        "gate": [GATE_X, SOUTH],
        "northeast_gate": [EAST, NORTHEAST_GATE_Z],
        "districts": [
            *[[title, rect(cx-40,cx+40,low,high), tint]
              for cx,names,tint in [(-161,("榕庭社区","西街夜市","海风公园"),"dfb587"),
                                    (167,("云港科创园","东湾会展中心","蓝港仓街"),"8ebac8")]
              for title,(low,high) in zip(names,[(-156,-66),(-55,39),(57,130)])],
            ["星湾乐园", rect(*PARK_PLOT), "e6a26a"],
            ["海岸超市", rect(-98,-49,-230,-187), "76bba6"],
            ["星湾商城", rect(-34,33,-234,-187), "729fc5"],
            ["山麓公园", rect(-101,35,-281,-242), "81aa73"],
            ["海上运动港", rect(30,90,160,188), "72b8ca"]],
        "roads": [rect(*PARK_ROAD),rect(-46,-37,-242,-170.8),rect(-103,56,-242,-235), rect(-211,217,SOUTH+.88,142.4),
                  rect(-117,-109,-171,137), rect(115,123,-141,137),
                  *[rect(a,b,z-4,z+4) for a,b in [(-207,-117),(123,213)] for z in (-60,48)],
                  rect(-207,-103,-170.8,-163.2)],
        "bay": [rect(WEST, EAST, 142.4, 160), rect(-78, -72, 160, 182),
                rect(-42, -36, 160, 182), rect(-78, -36, 182, 188), rect(30,36,160,182), rect(84,90,160,182), rect(30,90,182,188)],
        "outside_paths": [rect(*area) for area in (GATE_WALK, CORNER_WALK, PARK_PLAZA)],
        "plant_clearance": [rect(*PARK_PLOT)],
        "crossing": rect(*CROSSING),
        "view_bounds": rect(-219,225, NORTHEAST_LAND[2]-5, 202),
    }
    floors = []
    for floor in range(6):
        bays = []
        for wing in WINGS:
            for i in range(3):
                use, title = bay_program(wing, floor, i)
                a, b = bay_limits(wing, i)
                bays.append([title, room_bounds(wing, a, b), use or "open"])
            a, b = wing_bounds(wing)
            x0, x1 = (a, wing.left) if wing.wc_side < 0 else (wing.right, b)
            bays.append(["男女卫生间", room_bounds(wing, x0, x1), "toilet"])
        floors.append(bays)
    academic = {
        "bounds": rect(-92.5, 104, -105, 10),
        "halls": [rect(*wing_bounds(wing), wing.z - HALL, wing.z + HALL) for wing in WINGS] +
                 [rect(x - HALL, x + HALL, low + HALL, high - HALL) for _, x, low, high in CORRIDORS],
        "yard": rect(-31.15, 13.15, -63.15, -35.85),
        "stairs": [[x, z + (3.5 if not yaw else -3.5)] for x, z, yaw in map(stair_location, WINGS)],
        "lifts": [[x, z] for _, x, z, _ in LIFTS],
        "wings": [[w.title, (w.left + w.right) / 2, w.z] for w in WINGS],
        "floors": floors,
    }
    ASSETS.mkdir(exist_ok=True)
    (ASSETS / "campus_plan.json").write_text(dumps({"site": overview, "school": academic},
                                                   ensure_ascii=False, separators=(",", ":")),
                                            encoding="utf-8")


def build_sketch():
    campus()
    grounds()
    sketch_school()
    dining_hall()
    underground()
    from sports_complex import build_sports
    build_sports()
    reading = Scene("Library")
    library(reading)
    reading.write("game/campus/library.tscn")
    dormitory()
    science_garden()
    bicycle()
    bikes()
    map_geometry()
