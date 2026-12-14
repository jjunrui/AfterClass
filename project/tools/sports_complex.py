"""Three-level gym, expanded stadium, and two outdoor basketball courts."""

from math import cos, pi, sin

from build_campus import Scene, bench, color, direction_sign, pavement, round_track, straight_goal, window
from campus_architecture import STOREY, guard, post, region, slab, slope, switchback

from site_layout import (
    BASKETBALL_COURTS, GYM_LOCAL, OUTDOOR_APRON_LENGTH, OUTDOOR_BADMINTON,
    TRACK, TRACK_SCALE, VOLLEYBALL,
)
STAIRS = ((28.87, -11.25, 0), (28.87, 28.32, pi))


def polyline(scene, name, points, y, parent, paint="court_line", width=0.059):
    scene.chain(name, [(x, y, z) for x, z in points], width, 0.005, paint, parent)


def marking_box(scene, name, x0, x1, z0, z1, y, parent, paint="court_line"):
    polyline(scene, name, [(x0, z0), (x1, z0), (x1, z1), (x0, z1), (x0, z0)],
             y, parent, paint)


def arc(scene, name, x, z, radius, start, end, y, parent, paint="court_line"):
    points = [(x + radius * cos(start + (end - start) * i / 32),
               z + radius * sin(start + (end - start) * i / 32)) for i in range(33)]
    polyline(scene, name, points, y, parent, paint)


def basketball_hoop(scene, x, z, yaw, parent):
    hoop = scene.group("Basket", parent, (x, 0, z), yaw)
    # The padded support sits behind the playable baseline.
    scene.box("Anchor", (0, 0.095, 0), (0.95, 0.19, 0.87), "concrete", hoop, solid=True)
    scene.box("PaddedPost", (0, 0.88, 0), (0.27, 1.70, 0.26), "gym_padding", hoop, solid=True)
    scene.box("SteelPost", (0, 2.27, 0), (0.139, 1.23, 0.139), "steel", hoop, solid=True)
    scene.box("Cantilever", (0, 2.96, 0.61), (0.132, 0.109, 1.31), "steel", hoop)
    scene.box("CantileverBrace", (0, 2.70, 0.55), (0.073, 0.083, 1.19), "steel",
              hoop, rot=(-0.40, 0, 0))
    for x in (-0.87, 0.87):
        scene.box("BackboardEdge", (x, 3.38, 1.19), (0.04, 1.04, 0.071), "white", hoop)
    for y in (2.88, 3.88):
        scene.box("BackboardEdge", (0, y, 1.19), (1.74, 0.04, 0.071), "white", hoop)
    scene.box("BackboardGlazing", (0, 3.38, 1.19), (1.70, 0.97, 0.024),
              "window_glass", hoop, shadow=False)
    for x in (-0.290, 0.290):
        scene.box("Target", (x, 3.33, 1.209), (0.037, 0.44, 0.012),
                  "court_line", hoop, shadow=False)
    for y in (3.11, 3.55):
        scene.box("Target", (0, y, 1.210), (0.58, 0.033, 0.013),
                  "court_line", hoop, shadow=False)
    scene.box("RimMount", (0, 3.012, 1.30), (0.19, 0.19, 0.19),
              "steel", hoop)
    rim = scene.resource("TorusMesh", inner_radius="0.224", outer_radius="0.244",
                         rings="32", ring_segments="9", material=scene.material("muted_orange"))
    scene.mesh("Rim", (0, 3.047, 1.449), rim, hoop)
    for ring, radius in ((0, 0.229), (1, 0.173), (2, 0.153)):
        for i in range(10):
            a, b = (i + ring / 2) * pi / 5, (i + 1 + ring / 2) * pi / 5
            yy = 3.02 - ring * 0.151
            scene.line("NetWeave", (cos(a) * radius, yy, 1.449 + sin(a) * radius),
                       (cos(b) * radius, yy, 1.449 + sin(b) * radius),
                       0.010, 0.010, "grey_white", hoop)
    for i in range(10):
        a = i * pi / 5
        scene.box("NetCord", (0.191 * cos(a), 2.866, 1.449 + 0.191 * sin(a)),
                  (0.010, 0.304, 0.010), "grey_white", hoop, shadow=False)


def basketball_court(scene, x, z, parent=".", indoor=False):
    court = scene.group("BasketballCourt", parent, (x, 0.0, z))
    base = 0.036 if indoor else 0.041
    if indoor:
        pavement(scene, "CourtTimber", 0, 0, 17.7, 32.15, "gym_wood", court, top=base)
        # Staggered maple board lines with a separate, higher paint layer.
        scene.box_batch("MapleSeams", [(i * 0.215, base + 0.002, 0) for i in range(-40, 41)],
                        (0.008, 0.003, 31.95), "wood_seam", court, shadow=False)
    else:
        pavement(scene, "CourtApron", 0, 0, 18.1, OUTDOOR_APRON_LENGTH, "court_apron", court, top=base)
        pavement(scene, "AcrylicPlayingSurface", 0, 0, 15.05, 28.05, "court_blue", court,
                 top=base + 0.009)
        base += 0.009
    y = base + 0.018
    marking_box(scene, "Boundary", -7.50, 7.50, -14.0, 14.0, y, court)
    polyline(scene, "HalfwayLine", [(-7.5, 0), (7.5, 0)], y + 0.007, court)
    arc(scene, "CentreCircle", 0, 0, 1.80, 0, 2 * pi, y + 0.004, court)
    for end in (-1, 1):
        z_back = end * 14
        z_free = end * (14 - 5.80)
        marking_box(scene, "PaintedLane", -2.45, 2.45, min(z_back, z_free),
                    max(z_back, z_free), y + 0.003, court)
        arc(scene, "FreeThrow", 0, z_free, 1.80, 0, 2 * pi, y + 0.009, court)
        # Arc opens toward midfield with marked lines alongside the baseline.
        rim_z = end * (14 - 1.575)
        theta = 0.030
        direction = -1 if end > 0 else 1
        arc(scene, "ThreePointArc", 0, rim_z, 6.52, direction * theta,
            direction * (pi - theta), y + 0.007, court)
        for side in (-1, 1):
            polyline(scene, "CornerThree", [(side * 6.518, z_back),
                     (side * 6.518, rim_z - end * 0.196)], y + 0.008, court)
        basketball_hoop(scene, 0, end * 15.04, pi if end > 0 else 0, court)


def badminton(scene, x, z, parent):
    court = scene.group("BadmintonCourt", parent, (x, 0.0, z))
    pavement(scene, "VinylSportsMat", 0, 0, 7.20, 14.58, "badminton_mat", court, top=0.033)
    y = 0.048
    marking_box(scene, "DoublesBoundary", -3.05, 3.05, -6.70, 6.70, y, court)
    for side in (-1, 1):
        polyline(scene, "SinglesSideline", [(side * 2.59, -6.70), (side * 2.59, 6.70)],
                 y + 0.003, court)
        for length in (1.98, 5.94):
            polyline(scene, "ServiceLine", [(-3.05, side * length), (3.05, side * length)],
                     y + 0.006, court)
        polyline(scene, "CentreServiceLine", [(0, side * 1.98), (0, side * 6.70)],
                 y + 0.008, court)
        scene.box("NetBase", (side * 3.27, 0.12, 0), (0.31, 0.24, 0.38), "steel",
                  court, solid=True)
        post(scene, "NetPost", side * 3.27, 0.21, 0, 0.052, 1.34, "silver", court)
    scene.box_batch("MeshVertical", [(0.10 * i, 1.14, 0) for i in range(-32, 33)],
                    (0.007, 0.75, 0.012), "court_net", court, shadow=False)
    scene.box_batch("MeshHorizontal", [(0, 0.80 + 0.092 * i, -0.009) for i in range(8)],
                    (6.50, 0.007, 0.011), "court_net", court, shadow=False)
    scene.box("NetTape", (0, 1.532, 0), (6.55, 0.047, 0.021), "paper", court)
    # Full net volume is solid down to the mat, so a rider cannot pass through it.
    scene.shape("NetVolume", (0, 0.79, 0), (6.54, 1.58, 0.049), court)


def ping_pong(scene, x, z, parent):
    table = scene.group("TableTennis", parent, (x, 0.0, z))
    scene.box("CompetitionTop", (0, 0.762, 0), (1.525, 0.061, 2.74), "court_blue", table,
              solid=True)
    scene.box("Apron", (0, 0.707, 0), (1.44, 0.103, 2.65), "steel", table)
    for side in (-1, 1):
        scene.box("FrameFeet", (side * 0.48, 0.35, 0), (0.105, 0.68, 1.55), "steel",
                  table, solid=True)
    marking_box(scene, "EdgePaint", -0.724, 0.724, -1.316, 1.316, 0.799, table)
    polyline(scene, "CentrePaint", [(0, -1.316), (0, 1.316)], 0.801, table)
    scene.box("NetTop", (0, 0.954, 0), (1.73, 0.035, 0.026), "white", table)
    scene.box_batch("NetTwine", [(i * 0.044, 0.863, 0) for i in range(-19, 20)],
                    (0.005, 0.177, 0.015), "court_net", table, shadow=False)


def gym_facade(scene, name, position, yaw, span, entry=None):
    panel = scene.group(name, pos=position, yaw=yaw)
    lo, hi = -span / 2, span / 2
    for level in range(3):
        base = level * STOREY
        top = base + STOREY if level < 2 else 13.18
        actual_entry = entry if level == 0 else None
        areas = [(lo, hi)] if actual_entry is None else [(lo, entry - 2.58), (entry + 2.58, hi)]
        if actual_entry is not None:
            scene.box("MainPortalLintel", (entry, (2.62 + top) / 2, 0),
                      (5.16, top - 2.62, 0.27), "cream_stone", panel, solid=True)
            for side in (-1, 1):
                post(scene, "PortalJamb", entry + side * 2.71, 0, 0.051, 0.24, 2.79,
                     "cream_stone", panel)
        for a, b in areas:
            width = b - a
            mid = (a + b) / 2
            scene.box("CladdingBase", (mid, base + 0.50, 0), (width, 1.0, 0.28),
                      "ochre_brick", panel, solid=True, occludes=True)
            scene.box("CladdingHeader", (mid, (base + 2.38 + top) / 2, 0),
                      (width, top - base - 2.38, 0.28), "ochre_brick", panel, solid=True, occludes=True)
            count = max(1, round(width / 3.8))
            pitch = width / count
            for i in range(count):
                px = a + (i + 0.5) * pitch
                window(scene, panel, px, base + 0.022, 0, pitch - 0.33)
                for edge in (-1, 1):
                    scene.box("GlazedWallMullion", (px + edge * (pitch / 2 - 0.085),
                              base + 1.692, 0), (0.17, 1.42, 0.19), "bronze_frame", panel, solid=True)
        if level > 0:
            scene.box("StoreyFlashing", (0, base + 0.067, 0.168), (span - 0.12, 0.12, 0.072),
                      "cream_stone", panel)
    return panel


def gymnasium():
    scene = Scene("Gymnasium")
    x0, x1, z0, z1 = GYM_LOCAL
    xmid, zmid = (x0 + x1) / 2, (z0 + z1) / 2
    slab(scene, "CompetitionSlab", x0, x1, z0, z1, 0, "gym_wood")
    side = gym_facade(scene, "EastFacade", (x1 - 0.14, 0, zmid), pi / 2, z1-z0,
                      entry=zmid - 17.6)
    gym_facade(scene, "WestFacade", (x0 + 0.14, 0, zmid), -pi / 2, z1-z0)
    gym_facade(scene, "NorthFacade", (xmid, 0, z0 + 0.14), pi, x1-x0)
    gym_facade(scene, "SouthFacade", (xmid, 0, z1 - 0.14), 0, x1-x0)
    scene.box("EntranceCanopy", (zmid - 17.6, 3.63, 1.05), (8.44, 0.21, 2.47),
              "cream_stone", side)
    scene.box("EntranceSign", (zmid - 17.6, 3.88, 2.08), (6.56, 0.69, 0.10),
              "board", side)
    scene.text("GymName", "实验学校体育馆", (zmid - 17.6, 3.89, 2.142), 0.39, "paper", side)
    pavement(scene, "EntryApron", 34.45, 17.65, 4.82, 10.20, "paving", top=0.077)

    basketball_court(scene, 10.46, 8.30, indoor=True)
    for z in (-15.55, 35.08):
        scene.box("ImpactWallPads", (10.35, 1.19, z), (8.45, 2.26, 0.20),
                  "gym_padding", solid=True)
    scene.box("Scoreboard", (11.12, 5.01, -15.63), (7.1, 1.62, 0.18), "ink", solid=True)
    scene.text("ScoreboardDigits", "主队   00 : 00   客队", (11.12, 5.02, -15.53),
               0.37, "paper")

    # 2F overlooks the two-storey main court, with circulation and a training wing.
    for a, b, c, d in (
        (x0, 2.2, z0, z1), (20.30, 25.95, z0, z1),
        (2.2, 20.30, z0, -10.1), (2.2, 20.30, 27.1, z1),
        (25.95, x1, -2.47, 19.55), (25.95, x1, z0, -11.25),
        (25.95, x1, 28.32, z1), (31.72, x1, -11.25, -2.47),
        (31.72, x1, 19.55, 28.32),
    ):
        slab(scene, "GalleryDeck", a, b, c, d, STOREY, "tile_cool")
    for a, b in (
        ((2.15, -10.1), (2.15, 27.1)), ((20.35, -10.1), (20.35, 27.1)),
        ((2.15, -10.05), (20.35, -10.05)), ((2.15, 27.06), (20.35, 27.06)),
    ):
        guard(scene, "SpectatorGuard", a, b, STOREY, "oxide_steel")
    gallery = scene.group("SpectatorSeats", pos=(0, STOREY, 0))
    for x, row_height in ((-0.74, 0.39), (0.22, 0.30)):
        positions = [(x, row_height, -7.20 + column * 0.67)
                     for column in range(49) if column % 12 != 11]
        scene.box_batch("SeatBase", positions, (0.48, 0.092, 0.47), "seat_shell", gallery)
        scene.box_batch("SeatBack", [(x - 0.211, y + 0.19, z) for x, y, z in positions],
                        (0.07, 0.46, 0.47), "seat_shell", gallery)
        for z in (1.3, 10.0, 18.6):
            scene.shape("SeatingRow", (x, 0.30, z), (0.52, 0.60, 7.5), gallery)

    service = scene.group("TrainingWing", pos=(0, STOREY, 0))
    for x, z in ((28.0, 5.25), (28.0, 11.05)):
        ping_pong(scene, x, z, service)
    for z in (-1.5, 16.81):
        bench(scene, 25.42, z, -pi / 2, service)
    region(scene, "2F · 看台与乒乓球训练区", xmid, STOREY + 1.52, zmid,
           x1 - x0, 3.07, z1 - z0)

    # 3F is a separate four-court badminton hall. The stairwells stay open.
    top = STOREY * 2
    for a, b, c, d in (
        (x0, 25.97, z0, z1), (31.75, x1, z0, z1), (25.97, 31.75, z0, -11.25),
        (25.97, 31.75, -2.47, 19.55), (25.97, 31.75, 28.32, z1),
    ):
        slab(scene, "BadmintonDeck", a, b, c, d, top, "gym_wood")
    hall = scene.group("UpperSportsHall", pos=(0, top, 0))
    for x in (5.7, 16.04):
        for z in (-2.85, 18.83):
            badminton(scene, x, z, hall)
            scene.add("HighBayLight", "OmniLight3D", hall, position=f"Vector3({x}, 4.95, {z})",
                      light_color=color("e7e8df"), light_energy="1.18", omni_range="11.4")
    for x, z, yaw in STAIRS:
        switchback(scene, "GymStairs", x, z, 3, yaw, "teal", ground_side=0)
    scene.box("MainHallCeiling", (11.24, 6.825, 8.50), (18.20, 0.065, 38.45),
              "wall_light", shadow=False)
    for z in (-8.65, -2.9, 2.85, 8.60, 14.35, 20.10, 25.85):
        scene.box("MainHallBeam", (11.24, 6.685, z), (18.20, 0.247, 0.29),
                  "oxide_steel")
        for x in (6.2, 16.25):
            scene.box("PendantTray", (x, 6.515, z), (2.68, 0.106, 0.32),
                      "oxide_steel")
            scene.box("PendantDiffuser", (x, 6.451, z), (2.47, 0.033, 0.25),
                      "lamp", shadow=False)
    # Metal trusses are raised above the playing volume and articulated with roof seams.
    scene.box("StandingSeamRoof", (xmid, 13.21, zmid), (x1-x0+0.52, 0.24, z1-z0+0.55),
              "roof_metal", solid=True, occludes=True)
    scene.box_batch("RoofSeams", [(x0 + 0.23 + i * 1.04, 13.358, zmid) for i in range(33)],
                    (0.055, 0.072, 51.84), "oxide_steel", shadow=False)
    for z in (-12.0, -3.4, 5.3, 14.0, 22.7, 31.4):
        scene.box("BoxTrussTop", (xmid, 12.54, z), (x1-x0-0.20, 0.17, 0.19), "oxide_steel")
        scene.box("BoxTrussBottom", (xmid, 11.95, z), (x1-x0-0.28, 0.115, 0.14), "oxide_steel")
        scene.box_batch("WebPosts", [(x0 + 0.28 + i * 2.04, 12.24, z) for i in range(17)],
                        (0.067, 0.61, 0.074), "oxide_steel")
        for x in (5.3, 14.6, 23.9):
            scene.box("StripLight", (x, 11.83, z), (2.38, 0.090, 0.18), "lamp", shadow=False)
    for x in (5.7, 15.1):
        for z in (-2.22, 8.3, 18.67):
            scene.add("CourtPendant", "OmniLight3D", position=f"Vector3({x}, 5.68, {z})",
                      light_color=color("e9ece5"), light_energy="1.02", omni_range="11.5")
    region(scene, "1F · 室内篮球主赛场", xmid, 1.5, zmid, x1-x0, 3.0, z1-z0)
    region(scene, "3F · 羽毛球训练馆", xmid, 2 * STOREY + 1.5, zmid, x1-x0, 3.11, z1-z0)
    scene.write("game/campus/gymnasium.tscn")


def sideline_fitness(scene):
    yard = scene.group("FitnessYard", pos=(-57.0, 0, -6.0))
    for z in (-28.62, -24.21, -19.8):
        pavement(scene, "RubberPatio", 96.45, z, 5.62, 4.29, "court_apron", yard, top=0.057)
    for x in (95.5, 97.39):
        for z in (-29.76, -27.61):
            post(scene, "ParallelBars", x, 0, z, 0.097, 1.09, "oxide_steel", yard)
        scene.box("Bar", (x, 1.083, -28.68), (0.062, 0.072, 2.23), "silver", yard, solid=True)
    for x in (95.07, 97.62):
        post(scene, "PullUpPost", x, 0, -24.25, 0.117, 2.45, "oxide_steel", yard)
    scene.box("PullUpRail", (96.35, 2.37, -24.25), (2.66, 0.069, 0.069), "silver", yard, solid=True)
    for x in (95.3, 97.53):
        post(scene, "BalanceStand", x, 0, -19.95, 0.133, 0.56, "oxide_steel", yard)
    scene.box("BalanceBeam", (96.42, 0.58, -19.95), (2.67, 0.128, 0.231), "wood_dark",
              yard, solid=True)
    region(scene, "操场 · 健身器材区", 39.45, 1.02, -30.2, 5.62, 2.12, 14.3)


def athletics():
    scene = Scene("Athletics")
    x, z, radius, straight = TRACK
    inner = 17.73 * TRACK_SCALE
    field = scene.group("Stadium", pos=(x, 0.0, z))
    outer = round_track(radius, straight, 0.051)
    scene.surface("RubberTrack", "oval_track.obj", "track",
                  [(outer, round_track(inner, straight, 0.051))], field)
    lanes = [(round_track(r + 0.029, straight, 0.066), round_track(r - 0.029, straight, 0.066))
             for r in (inner + (radius - inner) * i / 6 for i in range(7))]
    scene.surface("LanePaint", "oval_lanes.obj", "court_line", lanes, field)
    for i in range(8):
        pavement(scene, "PitchMowing", 0, (i - 3.5) * 6.15 * TRACK_SCALE,
                 28.41 * TRACK_SCALE, (6.15 - 0.019) * TRACK_SCALE,
                 "field" if i % 2 == 0 else "field_dark", field, top=0.031)
    y = 0.049
    half_width, half_length = 14 * TRACK_SCALE, 24 * TRACK_SCALE
    marking_box(scene, "Touchline", -half_width, half_width, -half_length, half_length, y, field)
    polyline(scene, "Halfway", [(-half_width, 0), (half_width, 0)], y + 0.007, field)
    circle = [[(r * cos(pi * i / 38), y + 0.005, r * sin(pi * i / 38))
               for i in range(77)] for r in (3.42 * TRACK_SCALE, 3.35 * TRACK_SCALE)]
    scene.surface("PitchCentreCircle", "football_circle.obj", "court_line", [circle], field)
    for end in (-1, 1):
        straight_goal(scene, end * half_length, field, back=end < 0)
        for depth, width in ((4.20, 7.0), (8.82, 13.0)):
            a, b = sorted((end * half_length, end * (half_length - depth * TRACK_SCALE)))
            width *= TRACK_SCALE
            marking_box(scene, "PenaltyBox", -width / 2, width / 2, a, b, y + 0.011, field)
    stands = scene.group("CoveredStands", pos=(39.1, 0, 6.4), yaw=pi / 2)
    for row in range(5):
        height = 0.22 + row * 0.30
        z_band = 1.82 - row * 0.81
        scene.box("BenchTier", (0, height / 2, z_band), (25.0, height, 0.799),
                  "concrete", stands, solid=True)
        for i in range(39):
            x_seat = -11.61 + i * 0.595
            if i % 13 in (0, 1):
                continue
            scene.box("MoldedSeat", (x_seat, height + 0.112, z_band), (0.429, 0.11, 0.414),
                      "seat_shell", stands)
        scene.shape("StadiumSeatRow", (0, height + 0.12, z_band), (25.0, 0.20, 0.42),
                    stands)
    for x_support in (-11.85, -4.12, 4.12, 11.85):
        post(scene, "CanopyPost", x_support, 0.0, -1.87, 0.19, 4.37, "oxide_steel", stands)
        scene.box("CantileverBeam", (x_support, 4.24, 0.08), (0.14, 0.20, 4.63),
                  "oxide_steel", stands, rot=(-0.063, 0, 0))
    scene.box("RainCanopy", (0, 4.43, 0), (25.8, 0.16, 5.10),
              "roof_metal", stands, solid=True, rot=(-0.063, 0, 0))
    sideline_fitness(scene)
    pavement(scene, "TrackAccess", 42.0, 34.9, 14.1, 5.5, "paving", top=0.065)
    region(scene, "田径场 · 六道环跑", x, 1.09, z, 2 * radius, 2.19, 2 * (radius + straight))
    for index, (x_court, z_center) in enumerate(BASKETBALL_COURTS, 1):
        basketball_court(scene, x_court, z_center)
        for z_court in (z_center - 16.42, z_center + 16.42):
            for i in range(11):
                post(scene, "BallStopPole", x_court - 8.75 + i * 1.75, 0, z_court, 0.055,
                     3.13, "oxide_steel")
            scene.box_batch("BallStopGrid", [(x_court - 8.65 + i * 0.15, 1.62, z_court)
                                           for i in range(116)],
                            (0.008, 2.86, 0.013), "court_net", shadow=False)
            scene.box_batch("CrossRails", [(x_court, 0.38 + i * 0.24, z_court)
                                          for i in range(12)],
                            (17.49, 0.008, 0.013), "court_net", shadow=False)
            scene.shape("BallStopVolume", (x_court, 1.55, z_court), (17.51, 3.1, 0.07))
        region(scene, f"室外篮球场 {index}", x_court, 1.1, z_center, 18.08, 2.2, OUTDOOR_APRON_LENGTH)
        bench(scene, x_court + 10.0, z_center + 3, -pi / 2, ".")
    outdoor_courts(scene)
    direction_sign(scene, 79.4, 55.5, "室外球场", "篮球 · 排球 · 羽毛球", pi)
    scene.write("game/campus/athletics.tscn")


def outdoor_courts(scene):
    x, z = VOLLEYBALL
    court = scene.group("Volleyball", pos=(x, 0, z), yaw=pi / 2)
    pavement(scene, "PlayingSurface", 0, 0, 12.4, 22, "court_blue", court, top=0.055)
    marking_box(scene, "VolleyballBoundary", -4.5, 4.5, -9, 9, 0.064, court)
    for offset in (-3.0, 0.0, 3.0):
        polyline(scene, "AttackLine", [(-4.5, offset), (4.5, offset)], 0.068, court)
    for side in (-1, 1):
        post(scene, "NetPost", side*4.85, 0, 0, 0.085, 2.58, "oxide_steel", court)
    scene.box_batch("NetCord", [(i * 0.123, 1.97, 0) for i in range(-39, 40)],
                    (0.009, 0.98, 0.012), "court_net", court, shadow=False)
    scene.box("NetTape", (0, 2.45, 0), (9.7, 0.065, 0.055), "white", court)
    scene.shape("VolleyballNet", (0, 1.96, 0), (9.70, 1.01, 0.06), court)
    region(scene, "室外排球场", x, 1.10, z, 22, 2.2, 12.4)
    x, z = OUTDOOR_BADMINTON
    badminton(scene, x, z, ".")
    region(scene, "室外羽毛球场", x, 1.10, z, 7.2, 2.2, 14.58)


def build_sports():
    gymnasium()
    athletics()
