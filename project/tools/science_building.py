"""The science garden's connected teaching and exhibition rooms."""

from math import atan2, cos, hypot, pi, sqrt

from build_campus import color, pavement, vector, window
from campus_architecture import STOREY, board, region, slab, switchback, table


LEVELS = (
    ("植物观察室", "叶片、根系与种子的观察记录", "teal"),
    ("理化实验室", "光路与玻璃器皿", "lab_blue"),
    ("创客与天文室", "月面观测和模型制作", "clay"),
)


def build_science_workshop(scene):
    building = scene.group("ScienceWorkshop", pos=(30.3, 0, -37.4))
    switchback(scene, "ScienceStairs", 5.41, 3.35, 3, pi, "lab_blue", parent=building)
    for level, (title, subtitle, accent) in enumerate(LEVELS):
        y = level * STOREY
        room = scene.group("ScienceStorey", building, (0, y, 0))
        # The vestibule connects each room to the front of the switchback landing.
        slab(scene, "LabFloor", -6.86, 2.66, -5.50, 5.55, y,
             ("tile_cool", "lab_white", "wood_light")[level], building)
        slab(scene, "StairVestibule", 2.66, 8.17, 3.34, 5.55, y, "tile_warm", building)
        scene.box("WestWall", (-6.75, 1.66, 0), (0.23, 3.32, 10.94), "ochre_brick", room, solid=True)
        scene.box("LabPartition", (2.55, 1.66, -1.10), (0.18, 3.32, 8.84), "wall_light", room, solid=True)
        scene.box("WestDado", (-6.618, 0.465, 0), (0.043, 0.87, 10.65), accent, room)
        scene.box("LabDado", (2.443, 0.465, -1.10), (0.044, 0.87, 8.84), accent, room)
        scene.box("LabCeiling", (-2.08, 3.294, 0), (9.46, 0.026, 10.83), "wall_light", room)
        scene.box("LinkHeader", (2.55, 2.83, 4.44), (0.18, 0.98, 2.25), accent, room, solid=True)
        scene.box("VestibuleSide", (8.14, 1.66, 4.44), (0.22, 3.32, 2.24), "ochre_brick", room, solid=True)
        glazed_wall(scene, room, 5.43, -6.86, 8.17, entrances=((-2.13, 2.35),) if level == 0 else ())
        glazed_wall(scene, room, -5.42, -6.86, 2.79)
        scene.box("FloorBand", (0.655, 3.39, 5.49), (15.22, 0.22, 0.35), "cream_stone", room)
        scene.box("GuidePanel", (4.86, 1.67, 5.285), (2.24, 0.70, 0.055), accent, room)
        scene.text("FloorGuide", f"{level + 1}F  {title}", (4.86, 1.80, 5.245),
                   0.18, "paper", room, pi)
        scene.text("FloorGuideDetail", subtitle, (4.86, 1.57, 5.245), 0.095, "paper", room, pi)
        for x in (-4.6, 0.45):
            for z in (-2.8, 2.55):
                scene.box("CeilingFixture", (x, 3.247, z), (1.45, 0.075, 0.20), "lamp", room, shadow=False)
                scene.add("LabLight", "SpotLight3D", room, position=vector((x, 3.125, z)),
                          rotation=vector((-pi / 2, 0, 0)), light_color=color("fff1dc"),
                          light_energy="1.88", spot_range="6.7", spot_angle="64.0",
                          shadow_enabled=str(z < 0).lower(),
                          distance_fade_enabled="true", distance_fade_begin="32.0", distance_fade_length="9.0")
        region(scene, f"{level + 1}F · {title}", 28.2, y + 1.51, -37.4, 9.51, 3.31, 10.89)
        region(scene, f"{level + 1}F · 科学园楼梯", 35.71, y + 1.51, -37.2, 5.52, 3.31, 11.0)
        (botany_lab, physical_lab, astronomy_studio)[level](scene, room)
    slab(scene, "LabRoof", -7.01, 2.69, -5.66, 5.65, STOREY * 3, "roof", building)
    slab(scene, "VestibuleRoof", 2.69, 8.31, 3.34, 5.65, STOREY * 3, "roof", building)
    scene.box("EntranceCanopy", (-2.13, 2.73, 5.98), (3.99, 0.16, 1.33), "cream_stone", building)
    scene.box("BuildingPlaque", (-2.13, 3.12, 5.59), (3.50, 0.44, 0.085), "teal", building)
    scene.text("BuildingName", "科学实践楼", (-2.13, 3.13, 5.644), 0.25, "paper", building)
    pavement(scene, "ScienceEntrance", -2.13, 6.25, 3.72, 1.75, "tile_cool", building, top=0.069)


def glazed_wall(scene, room, z, left, right, entrances=()):
    span = right - left
    opening_count = 4 if span > 13 else 2
    opening_width = 2.52
    window_centers = [left + span * (i + 0.5) / opening_count for i in range(opening_count)]
    if entrances:
        window_centers = [center for center in window_centers
                          if all(abs(center - x) > (width + opening_width) / 2 + 0.25
                                 for x, width in entrances)]
    openings = sorted([(x, opening_width, False) for x in window_centers] +
                      [(x, width, True) for x, width in entrances])
    edge = left
    for x, width, is_entry in openings:
        start, end = x - width / 2, x + width / 2
        scene.box("FacadePier", ((edge + start) / 2, 1.66, z),
                  (start - edge, 3.32, 0.24), "ochre_brick", room, solid=True)
        if is_entry:
            scene.box("EntranceHead", (x, 2.84, z), (width, 0.96, 0.25), "cream_stone", room, solid=True)
        else:
            scene.box("WindowSill", (x, 0.455, z), (width, 0.91, 0.24), "ochre_brick", room, solid=True)
            scene.box("WindowHead", (x, 2.86, z), (width, 0.92, 0.24), "ochre_brick", room, solid=True)
            window(scene, room, x, 0, z, width)
        edge = end
    scene.box("FacadePier", ((edge + right) / 2, 1.66, z),
              (right - edge, 3.32, 0.24), "ochre_brick", room, solid=True)


def botany_lab(scene, room):
    for x in (-4.72, 0.24):
        for z in (-1.72, 1.61):
            table(scene, room, x, z, 2.25, 1.0, "lab_surface")
            scene.box("SeedTray", (x - 0.57, 0.865, z), (0.77, 0.12, 0.59), "soil", room)
            for column in range(4):
                for row in range(2):
                    px, pz = x - 0.85 + column * 0.18, z - 0.145 + row * 0.29
                    height = 0.11 + 0.04 * ((row + column) % 3)
                    scene.cylinder("SeedlingStem", (px, 0.92 + height / 2, pz),
                                   0.014, height, "foliage", room, sides=6, shadow=False)
                    scene.sphere("SeedlingLeaf", (px + 0.044, 0.92 + height, pz),
                                 (0.077, 0.036, 0.045), "greens_light", room)
            for i, tint in enumerate(("greens", "specimen_amber", "soil")):
                fx = x + 0.07 + i * 0.24
                scene.cylinder("Specimen", (fx, 0.914, z - 0.18), 0.07, 0.18, tint, room, top=0.065)
                scene.cylinder("SpecimenCap", (fx, 1.014, z - 0.18), 0.069, 0.032, "glass", room)
            scene.box("ObservationNotebook", (x + 0.57, 0.821, z + 0.24), (0.36, 0.031, 0.23), "paper", room)
    for i, x in enumerate((-5.35, -3.85, -0.39, 1.10)):
        scene.box("PlantingCabinet", (x, 0.50, -4.56), (1.29, 1.01, 0.67), "wood", room, solid=True)
        scene.cylinder("PlantPot", (x, 1.19, -4.50), 0.20, 0.36, "clay", room, top=0.27)
        scene.cylinder("PotSoil", (x, 1.37, -4.50), 0.242, 0.016, "soil", room)
        scene.cylinder("PlantStem", (x, 1.63, -4.50), 0.029, 0.53, "foliage", room, top=0.017, sides=7)
        for j, offset in enumerate((-0.21, 0.19, -0.12)):
            scene.sphere("PlantLeaf", (x + offset, 1.56 + j * 0.13, -4.50),
                         (0.23, 0.11, 0.16), "foliage_light" if (i + j) % 2 else "greens", room)
    scene.box("PropagationStandBack", (-6.58, 1.11, -0.08), (0.06, 2.18, 2.33), "wood_dark", room)
    for z in (-1.22, 1.07):
        scene.box("PropagationStandSide", (-6.26, 1.11, z), (0.68, 2.18, 0.08), "wood", room)
    for index, y in enumerate((0.31, 0.95, 1.59)):
        scene.box("PropagationShelf", (-6.25, y, -0.08), (0.69, 0.055, 2.35), "wood_light", room)
        for j, z in enumerate((-0.84, -0.34, 0.18, 0.70)):
            scene.cylinder("PropagationPot", (-6.19, y + 0.145, z), 0.12, 0.24,
                           "clay" if index % 2 == 0 else "grey_white", room, top=0.152)
            scene.sphere("PropagationLeaves", (-6.19, y + 0.30, z + 0.03),
                         (0.15, 0.13 + j * 0.022, 0.153), "greens_light" if j % 2 == 0 else "greens", room)
    scene.shape("PropagationStand", (-6.26, 1.11, -0.08), (0.68, 2.18, 2.35), room)


def physical_lab(scene, room):
    table(scene, room, -3.96, -0.72, 3.42, 1.48, "lab_white")
    for x, z in ((-5.10, -0.73), (-3.95, -0.66), (-2.79, -0.65)):
        scene.box("TubeRack", (x, 0.856, z), (0.67, 0.104, 0.28), "wood_dark", room)
        for i, tint in enumerate(("ceramic_blue", "specimen_amber", "greens_light", "lab_white")):
            scene.cylinder("ReagentTube", (x - 0.23 + i * 0.15, 1.021, z), 0.042, 0.245,
                           tint, room, top=0.039, sides=8)
        scene.cylinder("Beaker", (x + 0.21, 0.91, z + 0.40), 0.108, 0.20, "glass", room, top=0.124)
        scene.box("LabRecord", (x - 0.23, 0.820, z + 0.42), (0.29, 0.03, 0.25), "paper", room)
    table(scene, room, 0.55, -1.84, 2.55, 0.86, "lab_surface")
    scene.box("OpticsRail", (0.55, 0.84, -1.84), (2.30, 0.07, 0.16), "steel", room)
    for x in (-0.35, 0.55, 1.43):
        scene.box("OpticsFoot", (x, 0.90, -1.84), (0.29, 0.08, 0.33), "desk_leg", room)
        scene.cylinder("OpticsStand", (x, 1.10, -1.84), 0.039, 0.32, "silver", room)
    scene.cylinder("LensRim", (0.55, 1.30, -1.84), 0.18, 0.076, "blackboard", room,
                   rot=(0, 0, pi / 2), sides=24)
    scene.cylinder("OpticsLens", (0.60, 1.30, -1.84), 0.132, 0.034, "glass", room,
                   rot=(0, 0, pi / 2), sides=24)
    scene.box("OpticsScreen", (1.43, 1.30, -1.84), (0.046, 0.39, 0.37), "porcelain", room)
    table(scene, room, -3.70, 2.33, 3.16, 0.86, "lab_white")
    for x in (-4.69, -2.63):
        scene.box("SinkRim", (x, 0.834, 2.33), (0.65, 0.06, 0.49), "silver", room)
        scene.box("Basin", (x, 0.869, 2.34), (0.52, 0.018, 0.36), "glass_dark", room)
        scene.cylinder("Faucet", (x, 0.988, 2.08), 0.033, 0.256, "silver", room)
        scene.box("Spout", (x, 1.10, 2.18), (0.064, 0.054, 0.22), "silver", room)
    scene.box("EquipmentCupboard", (-6.15, 1.05, -3.78), (0.66, 2.10, 2.22),
              "lab_blue", room, solid=True)
    for dz in (-0.53, 0.53):
        scene.box("CupboardDoor", (-5.798, 1.1, -3.78 + dz), (0.05, 1.78, 0.99), "glass", room)
    scene.box("FumeHood", (-2.05, 1.10, -4.69), (1.63, 2.20, 0.99), "lab_blue", room, solid=True)
    scene.box("HoodWorktop", (-2.05, 0.96, -4.152), (1.52, 0.072, 0.15), "lab_white", room)
    scene.box("HoodGlazing", (-2.05, 1.55, -4.188), (1.42, 0.84, 0.026), "glass_dark", room)
    scene.box("HoodLabel", (-2.05, 2.05, -4.179), (1.41, 0.14, 0.029), "porcelain", room)
    scene.text("HoodName", "通风柜", (-2.05, 2.052, -4.160), 0.09, "ink", room, lit=True)
    for x in (-5.13, -2.79):
        microscope = scene.group("Microscope", room, (x, 0.806, -1.22), yaw=0.28)
        scene.box("MicroscopeFoot", (0, 0.032, 0), (0.31, 0.061, 0.35), "lab_blue", microscope)
        scene.box("MicroscopeStand", (0, 0.233, -0.12), (0.10, 0.39, 0.096), "lab_white", microscope)
        scene.box("SampleStage", (0, 0.18, 0.064), (0.206, 0.051, 0.205), "steel", microscope)
        scene.cylinder("Objective", (0, 0.278, 0.034), 0.037, 0.132, "silver", microscope)
        scene.cylinder("Eyepiece", (0, 0.392, 0.005), 0.049, 0.203, "ink", microscope,
                       rot=(-0.63, 0, 0))


def astronomy_studio(scene, room):
    exhibit = scene.group("AstronomyExhibit", room, (-4.83, 0, -2.42), yaw=-0.51)
    for x, z in ((-0.56, 0.34), (0.56, 0.34), (0.0, -0.58)):
        angle = atan2(hypot(x, z), 1.17)
        scene.cylinder("TripodLeg", (x / 2, 0.655, z / 2), 0.047, hypot(hypot(x, z), 1.17),
                       "oxide_steel", exhibit, rot=(-angle, atan2(x, z), 0))
        scene.cylinder("TripodFoot", (x, 0.074, z), 0.079, 0.13, "desk_leg", exhibit)
    scene.cylinder("EquatorialMount", (0, 1.22, 0), 0.133, 0.26, "steel", exhibit)
    tube = scene.group("Telescope", exhibit, (0, 1.55, 0))
    rot = (0, 0, 1.08)
    scene.cylinder("OpticalTube", (0, 0, 0), 0.16, 1.31, "lab_white", tube, rot=rot, sides=20)
    scene.cylinder("Objective", (-0.61, 0.325, 0), 0.168, 0.12, "glass_dark", tube, rot=rot, sides=24)
    scene.cylinder("Eyepiece", (0.66, -0.35, 0), 0.055, 0.21, "bronze_frame", tube, rot=rot)
    scene.shape("TripodFootprint", (0, 0.66, 0), (1.30, 1.33, 1.15), exhibit)
    chart = scene.group("MoonChart", room, (0.14, 0, -4.98))
    board(scene, chart, "月相观测", 0.0, 2.07)
    for x in (-1.85, 1.85):
        scene.box("ChartStand", (x, 0.83, 0), (0.095, 1.66, 0.095), "wood_dark", chart)
        scene.box("ChartFoot", (x, 0.071, 0.04), (0.33, 0.14, 0.41), "wood_dark", chart)
    moon_row(scene, chart)
    for z in (-0.25, 2.64):
        table(scene, room, -1.20, z, 3.08, 1.05)
        scene.box("CuttingMat", (-1.60, 0.815, z), (0.91, 0.016, 0.63), "greens", room)
        scene.box("ModelBase", (-0.38, 0.846, z), (0.76, 0.08, 0.54), "steel", room)
        scene.sphere("PlanetModel", (-0.47, 1.09, z), (0.198, 0.22, 0.19), "ceramic_blue", room)
        scene.cylinder("ModelStand", (-0.47, 0.916, z), 0.042, 0.17, "silver", room)
        for x in (-2.34, -0.51):
            scene.box("StudioStool", (x, 0.24, z + 0.85), (0.54, 0.48, 0.51),
                      "clay", room, solid=True)
    wall_tools = scene.group("ToolRack", room, (2.42, 0, -0.36), yaw=-pi / 2)
    scene.box("Pegboard", (0, 1.61, 0), (2.05, 1.16, 0.061), "wood_dark", wall_tools)
    scene.box_batch("PegHoles", [(i * 0.16, 1.61 + j * 0.16, 0.033)
                                for i in range(-5, 6) for j in range(-3, 4)],
                    (0.023, 0.023, 0.006), "ink", wall_tools, shadow=False)
    for i, x in enumerate((-0.72, -0.28, 0.18, 0.58)):
        scene.box("ToolGrip", (x, 1.55, 0.081), (0.077, 0.32, 0.092), "amber", wall_tools,
                  rot=(0, 0, -0.24 + i * 0.11))
        scene.box("ToolHead", (x - 0.018, 1.76, 0.08), (0.24, 0.083, 0.072), "silver", wall_tools,
                  rot=(0, 0, -0.24 + i * 0.11))


def moon_row(scene, chart):
    radius = 0.142
    for index in range(8):
        x = (index - 3.5) * 0.46
        scene.cylinder("MoonDisk", (x, 1.76, 0.106), radius, 0.026, "ink", chart,
                       sides=24, rot=(pi / 2, 0, 0), shadow=False)
        phase = cos(index * pi / 4)
        direction = 1 if index < 4 else -1
        for row in range(-8, 9):
            h = row * 0.0158
            edge = sqrt(radius * radius - h * h)
            light_width = edge * (1 - phase)
            if light_width <= 0.002:
                continue
            center = direction * (edge - light_width / 2)
            scene.box("LitMoon", (x + center, 1.76 + h, 0.122),
                      (light_width, 0.0157, 0.006), "chalk", chart, shadow=False)
