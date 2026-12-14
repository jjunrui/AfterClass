"""Everyday fixtures built at player scale and aligned to walls or floors."""

from math import atan2, cos, hypot, pi, sin

from build_campus import vector


def wall_clock(scene, parent, pos, yaw=0):
    clock = scene.scripted_node("WallClock", "game/interaction/campus_wall_clock.gd", parent,
                                position=vector(pos), rotation=vector((0, yaw, 0)))
    scene.cylinder("Case", (0, 0, 0.034), 0.209, 0.065, "bronze_frame", clock,
                   sides=32, rot=(pi / 2, 0, 0))
    scene.cylinder("Dial", (0, 0, 0.076), 0.188, 0.022, "porcelain", clock,
                   sides=32, rot=(pi / 2, 0, 0))
    scene.box_batch("HourMarks", [(sin(angle) * 0.158, cos(angle) * 0.158, 0.091)
                                  for angle in (i * pi / 6 for i in range(12))],
                    (0.01, 0.01, 0.006), "ink", clock, shadow=False)
    for name, length, z, thickness in (("HourHand", 0.109, 0.102, 0.016),
                                         ("MinuteHand", 0.153, 0.109, 0.011)):
        hand = scene.group(name, clock, (0, 0, z))
        scene.box("Pointer", (0, length / 2 - 0.008, 0), (thickness, length, 0.007), "ink", hand,
                  shadow=False)
    scene.cylinder("Hub", (0, 0, 0.117), 0.015, 0.012, "ink", clock, rot=(pi / 2, 0, 0),
                   shadow=False)


def notice_case(scene, parent, pos, yaw, title, topics):
    case = scene.group("NoticeCase", parent, pos, yaw)
    scene.box("WoodFrame", (0, 0, 0.05), (1.67, 1.06, 0.12), "wood_dark", case)
    scene.box("Backing", (0, 0, 0.114), (1.54, 0.95, 0.019), "wood_light", case)
    scene.box("Header", (0, 0.332, 0.128), (1.50, 0.232, 0.015), "board", case)
    scene.text("NoticeTitle", title, (0, 0.332, 0.142), 0.125, "paper", case, lit=True)
    for i, topic in enumerate(topics):
        x = (i - 1) * 0.49
        center_y = -0.104 - (i % 2) * 0.048
        scene.box("PinnedSheet", (x, center_y, 0.134), (0.399, 0.51, 0.011),
                  ("paper", "grey_white", "paper")[i], case)
        scene.box("PaperHeading", (x, center_y + 0.135, 0.142), (0.337, 0.077, 0.006),
                  ("desk_blue", "teal", "clay")[i], case)
        scene.text("NoticeTopic", topic, (x, center_y + 0.135, 0.149), 0.062, "paper", case, lit=True)
        scene.box_batch("PaperLines", [(x - 0.025, center_y + 0.041 - row * 0.047, 0.143)
                                       for row in range(5)], (0.25, 0.011, 0.004), "skirting", case,
                        shadow=False)
        scene.sphere("Pin", (x, center_y + 0.221, 0.146), (0.022, 0.022, 0.015), "amber", case,
                     shadow=False)
    scene.box("DisplayGlass", (0, -0.02, 0.163), (1.55, 0.874, 0.010), "window_glass", case,
              shadow=False)


def fire_cabinet(scene, parent, pos, yaw=0):
    cabinet = scene.group("FireCabinet", parent, pos, yaw)
    scene.box("CabinetBack", (0, 0, 0.036), (0.49, 0.63, 0.071), "red", cabinet)
    for side in (-1, 1):
        scene.box("CabinetSide", (side * 0.217, 0, 0.141), (0.055, 0.61, 0.20), "red", cabinet)
        scene.box("CabinetCap", (0, side * 0.283, 0.146), (0.48, 0.057, 0.21), "red", cabinet)
    for x in (-0.103, 0.104):
        bottle = scene.group("Extinguisher", cabinet, (x, -0.082, 0.156))
        scene.cylinder("Bottle", (0, 0, 0), 0.071, 0.318, "book_burgundy", bottle, top=0.062)
        scene.cylinder("Valve", (0, 0.173, 0), 0.038, 0.044, "silver", bottle)
        scene.box("Grip", (0, 0.208, 0), (0.103, 0.019, 0.040), "ink", bottle)
        scene.box("InspectionLabel", (0, 0.012, 0.065), (0.058, 0.075, 0.013), "paper", bottle)
    scene.box("ViewingGlass", (0, -0.026, 0.242), (0.398, 0.49, 0.013), "window_glass", cabinet,
              shadow=False)
    scene.box("CabinetPlaque", (0, 0.254, 0.25), (0.41, 0.105, 0.012), "red", cabinet)
    scene.text("ExtinguisherPlaque", "灭火器", (0, 0.253, 0.263), 0.069, "white", cabinet, lit=True)
    scene.shape("CabinetBody", (0, 0, 0.121), (0.49, 0.63, 0.242), cabinet)


def water_station(scene, parent, pos, yaw=0):
    unit = scene.group("WaterStation", parent, pos, yaw)
    scene.box("Housing", (0, 0.504, 0.216), (0.80, 1.008, 0.43), "steel", unit, solid=True)
    scene.box("Plinth", (0, 0.066, 0.217), (0.75, 0.13, 0.42), "oxide_steel", unit)
    scene.box("AccessDoor", (0, 0.39, 0.439), (0.715, 0.61, 0.03), "silver", unit)
    scene.box("Splashback", (0, 1.21, 0.072), (0.795, 0.43, 0.139), "lab_white", unit)
    scene.box("Basin", (0, 0.976, 0.443), (0.69, 0.10, 0.115), "tray", unit)
    scene.box("DripTray", (0, 1.02, 0.289), (0.68, 0.03, 0.32), "tray", unit)
    scene.box_batch("DrainGrate", [(x * 0.065, 1.034, 0.316) for x in range(-4, 5)],
                    (0.022, 0.011, 0.274), "ink", unit, shadow=False)
    for x in (-0.232, 0.232):
        pipe(scene, "TapRiser", (x, 1.039, 0.185), (x, 1.221, 0.185), 0.031, "steel", unit)
        pipe(scene, "Spout", (x, 1.221, 0.185), (x, 1.221, 0.318), 0.034, "steel", unit)
        pipe(scene, "Nozzle", (x, 1.221, 0.318), (x, 1.162, 0.318), 0.032, "silver", unit)
        scene.box("PushButton", (x + 0.075, 1.127, 0.153), (0.063, 0.058, 0.026), "ceramic_blue", unit)
    scene.box("WaterPlaque", (0, 1.33, 0.146), (0.51, 0.122, 0.012), "desk_blue", unit)
    scene.text("WaterName", "饮水处", (0, 1.33, 0.157), 0.080, "paper", unit, lit=True)


def tray_return(scene, parent, pos, yaw=0):
    station = scene.group("TrayReturn", parent, pos, yaw)
    scene.box("Cabinet", (0, 0.48, 0), (2.20, 0.96, 0.61), "skirting", station, solid=True)
    scene.box("CounterRim", (0, 1.01, 0), (2.30, 0.085, 0.69), "silver", station)
    for x, tint, title in ((-0.55, "teal", "餐盘回收"), (0.55, "clay", "厨余投放")):
        scene.box("ServicePanel", (x, 0.44, 0.313), (0.99, 0.62, 0.028), tint, station)
        scene.box("ServiceHandle", (x, 0.618, 0.343), (0.20, 0.043, 0.046), "silver", station)
        scene.box("ServiceLabel", (x, 0.799, 0.318), (0.578, 0.171, 0.02), "board", station)
        scene.text("ReturnLabel", title, (x, 0.798, 0.334), 0.105, "paper", station, lit=True)
    scene.box("ScrapeOpening", (0.55, 1.054, 0.036), (0.58, 0.02, 0.383), "ink", station)
    scene.box_batch("NestedTrays", [(-0.53, 1.062 + index * 0.025, 0.028) for index in range(6)],
                    (0.604, 0.021, 0.423), "tray", station)
    scene.box_batch("StackedTrayEdges", [(-0.53, 1.067 + index * 0.025, 0.245) for index in range(6)],
                    (0.60, 0.009, 0.015), "silver", station, shadow=False)
    scene.box("TrayBackRail", (-0.53, 1.184, -0.25), (0.74, 0.27, 0.09), "teal", station)


def cutlery_station(scene, parent, pos):
    station = scene.group("CutleryStation", parent, pos)
    scene.box("Cabinet", (0, 0.48, 0), (0.97, 0.96, 0.62), "wood", station, solid=True)
    scene.box("Worktop", (0, 0.981, 0), (1.02, 0.062, 0.66), "tray", station)
    scene.box("LabelPlate", (0, 0.79, 0.322), (0.58, 0.132, 0.027), "teal", station)
    scene.text("CutleryLabel", "餐具自取", (0, 0.79, 0.339), 0.085, "paper", station, lit=True)
    for x in (-0.26, 0.03):
        scene.box("CutleryBox", (x, 1.066, 0.003), (0.254, 0.108, 0.457), "silver", station)
        scene.box_batch("Chopsticks", [(x + (i - 4) * 0.021, 1.14, 0.008) for i in range(9)],
                        (0.013, 0.012, 0.377), "wood_light", station, shadow=False)
    scene.box("NapkinBox", (0.31, 1.102, -0.014), (0.235, 0.163, 0.318), "bronze_frame", station)
    scene.box("Napkins", (0.31, 1.190, -0.015), (0.164, 0.025, 0.205), "paper", station)


def recycling_pair(scene, parent, pos, yaw=0):
    housing = scene.group("RecyclingPoint", parent, pos, yaw)
    scene.box("SharedPlinth", (0, 0.059, 0), (1.23, 0.117, 0.60), "oxide_steel", housing)
    scene.box("BinHousing", (0, 0.50, 0), (1.21, 1.0, 0.59), "steel", housing, solid=True)
    for x, tint, title in ((-0.307, "desk_blue", "可回收"), (0.307, "skirting", "其他垃圾")):
        scene.box("BinDoor", (x, 0.460, 0.304), (0.57, 0.737, 0.039), tint, housing)
        scene.box("DepositSlot", (x, 0.867, 0.303), (0.418, 0.154, 0.032), "ink", housing)
        scene.box("SlotLip", (x, 0.944, 0.337), (0.475, 0.030, 0.090), "silver", housing)
        scene.text("BinLabel", title, (x, 0.650, 0.329), 0.113, "paper", housing, lit=True)
        scene.box("DoorHandle", (x + 0.18, 0.423, 0.333), (0.061, 0.077, 0.030), "silver", housing)
    scene.box("WeatherCap", (0, 1.029, 0.015), (1.28, 0.058, 0.65), "bronze_frame", housing)


def laundry_station(scene, parent, pos, yaw=0):
    service = scene.group("LaundryStation", parent, pos, yaw)
    for i, x in enumerate((-0.99, -0.27)):
        washer = scene.group("Washer", service, (x, 0, 0))
        scene.box("ApplianceBody", (0, 0.473, 0), (0.66, 0.946, 0.61), "lab_white", washer, solid=True)
        scene.box("Panel", (0, 0.84, 0.315), (0.61, 0.143, 0.027), "grey_white", washer)
        scene.cylinder("ProgrammeDial", (-0.163, 0.847, 0.343), 0.054, 0.041, "steel", washer,
                       rot=(pi / 2, 0, 0), sides=16)
        scene.box("Display", (0.106, 0.852, 0.333), (0.16, 0.058, 0.009), "ink", washer)
        scene.cylinder("DoorTrim", (0, 0.482, 0.321), 0.218, 0.087, "silver", washer,
                       sides=28, rot=(pi / 2, 0, 0))
        scene.cylinder("DoorWindow", (0, 0.482, 0.372), 0.175, 0.025, "glass_dark", washer,
                       sides=28, rot=(pi / 2, 0, 0))
        scene.box("DoorGrip", (0.17, 0.482, 0.392), (0.057, 0.116, 0.043), "ink", washer)
        scene.box("Detergent", (-0.17, 1.051, -0.142), (0.118, 0.208, 0.103),
                  "ceramic_blue" if i else "muted_orange", washer)
    scene.box("SinkBase", (0.632, 0.44, 0), (0.95, 0.88, 0.59), "skirting", service, solid=True)
    scene.box("SinkRim", (0.632, 0.906, 0), (0.99, 0.063, 0.64), "porcelain", service)
    scene.box("SinkWell", (0.632, 0.94, 0.02), (0.72, 0.016, 0.40), "glass", service)
    pipe(scene, "SinkTap", (0.632, 0.94, -0.236), (0.632, 1.187, -0.236), 0.031, "silver", service)
    pipe(scene, "SinkSpout", (0.632, 1.187, -0.236), (0.632, 1.16, -0.04), 0.029, "silver", service)
    scene.box("LaundryBoard", (-0.217, 1.37, -0.276), (2.27, 0.28, 0.063), "desk_blue", service)
    for x in (-1.18, 0.76):
        scene.box("BacksplashPost", (x, 0.708, -0.296), (0.074, 1.416, 0.061), "oxide_steel", service)
    scene.text("LaundryName", "洗衣台", (-0.21, 1.37, -0.239), 0.157, "paper", service, lit=True)


def study_lamp(scene, parent, pos, yaw=0):
    lamp = scene.group("StudyLamp", parent, pos, yaw)
    scene.cylinder("Base", (0, 0.030, 0), 0.105, 0.059, "desk_blue", lamp, top=0.099)
    pipe(scene, "LowerArm", (0, 0.053, 0), (0, 0.237, -0.065), 0.021, "steel", lamp)
    pipe(scene, "UpperArm", (0, 0.237, -0.065), (0, 0.335, 0.059), 0.020, "steel", lamp)
    scene.cylinder("Shade", (0, 0.318, 0.087), 0.132, 0.13, "desk_blue", lamp, top=0.057,
                   rot=(-0.37, 0, 0), sides=16)


def potting_station(scene, parent, pos, yaw=0):
    bench = scene.group("GardenWorkBench", parent, pos, yaw)
    scene.box("Worktop", (0, 0.88, 0), (2.53, 0.135, 0.75), "wood_light", bench)
    scene.box_batch("Posts", [(sx * 1.17, 0.413, sz * 0.294)
                              for sx in (-1, 1) for sz in (-1, 1)], (0.095, 0.826, 0.086), "wood_dark", bench)
    scene.box("PotShelf", (0, 0.267, 0), (2.38, 0.093, 0.57), "wood", bench)
    scene.shape("Workbench", (0, 0.47, 0), (2.53, 0.94, 0.75), bench)
    for x in (-0.95, -0.64, -0.33, 0.72, 0.98):
        scene.cylinder("EmptyPot", (x, 0.455, -0.011), 0.104, 0.275, "clay", bench, top=0.144,
                       sides=12)
        scene.cylinder("PotInterior", (x, 0.595, -0.011), 0.122, 0.013, "soil", bench, sides=12)
    for x, z, tint in ((-0.69, 0.045, "teal"), (0.63, -0.079, "clay")):
        can = scene.group("WateringCan", bench, (x, 0.948, z), yaw=(-0.24 if x < 0 else 0.52))
        scene.cylinder("Tank", (0, 0.147, 0), 0.155, 0.29, tint, can, sides=16, top=0.139)
        scene.cylinder("FillOpening", (0, 0.296, 0), 0.073, 0.015, "ink", can, sides=14)
        pipe(scene, "Spout", (0.12, 0.106, 0), (0.342, 0.265, 0), 0.029, tint, can)
        pipe(scene, "Rose", (0.342, 0.265, 0), (0.385, 0.294, 0), 0.054, "silver", can)
        grip = [(-0.125, 0.063, 0), (-0.237, 0.082, 0), (-0.259, 0.186, 0),
                (-0.212, 0.317, 0), (-0.112, 0.283, 0)]
        for start, end in zip(grip, grip[1:]):
            pipe(scene, "Handle", start, end, 0.018, tint, can)
    scene.box("TrowelBlade", (0.115, 0.955, 0.046), (0.105, 0.027, 0.17), "silver", bench,
              rot=(0, 0.42, 0))
    pipe(scene, "TrowelGrip", (0.153, 0.958, 0.122), (0.232, 0.969, 0.291), 0.024, "wood_dark", bench)


def bicycle_rail(scene, parent, offset):
    # Run alongside the frame so both the approach and riding direction stay open.
    rail = scene.group("BikeLockRail", parent, (offset + 0.48, 0, 0.31), pi / 2)
    for side in (-1, 1):
        x = side * 0.244
        scene.box("AnchorPlate", (x, 0.055, 0), (0.14, 0.025, 0.142), "oxide_steel", rail)
        pipe(scene, "Upright", (x, 0.065, 0), (x, 0.437, 0), 0.039, "silver", rail)
    pipe(scene, "LockBar", (-0.244, 0.437, 0), (0.244, 0.437, 0), 0.041, "silver", rail)
    scene.shape("LockRail", (0, 0.247, 0), (0.572, 0.49, 0.083), rail)


def tree_planter(scene, x, z):
    planter = scene.group("CourtyardPlanter", pos=(x, 0.025, z))
    scene.cylinder("StoneBase", (0, 0.117, 0), 1.07, 0.235, "concrete", planter, sides=20)
    scene.cylinder("Coping", (0, 0.239, 0), 1.10, 0.082, "cream_stone", planter, sides=20,
                   top=1.07)
    scene.cylinder("PlantingSoil", (0, 0.274, 0), 0.94, 0.026, "soil", planter, sides=20)
    collision = scene.add("PlanterCollision", "StaticBody3D", planter, position=vector((0, 0.14, 0)))
    scene.add("Shape", "CollisionShape3D", collision,
              shape=scene.resource("CylinderShape3D", radius="1.039", height="0.283"))
    blooms = [[], []]
    for index in range(14):
        angle = index * 2 * pi / 14 + 0.27
        shift = 0.73 + 0.07 * (index % 2)
        px, pz = cos(angle) * shift, sin(angle) * shift
        scene.sphere("Groundcover", (px, 0.364, pz), (0.23, 0.16, 0.21),
                     ("grass_dark", "foliage_light", "foliage")[index % 3], planter, shadow=False)
        for dx, dz in ((-0.06, 0.0), (0.03, 0.07), (0.06, -0.05)):
            blooms[index % 2].append((px + dx, 0.507, pz + dz))
    for points, paint in zip(blooms, ("f4bc56", "fff2cc")):
        scene.box_batch("Blossom", points, (0.075, 0.045, 0.076), paint, planter,
                        shadow=False, detail_distance=23)


def channel_drain(scene, x, y, z):
    channel = scene.group("CourtyardDrain", pos=(x, y, z))
    scene.box("ChannelFrame", (0, 0.009, 0), (2.42, 0.019, 0.238), "oxide_steel", channel, shadow=False)
    scene.box("ChannelBed", (0, 0.019, 0), (2.36, 0.003, 0.156), "ink", channel, shadow=False)
    scene.box_batch("GrateBars", [((i - 15) * 0.074, 0.023, 0) for i in range(31)],
                    (0.027, 0.008, 0.197), "silver", channel, shadow=False, detail_distance=25)


def rain_downpipe(scene, pos, height, yaw=0):
    run = scene.group("RainDownpipe", pos=pos, yaw=yaw)
    pipe(scene, "VerticalPipe", (0, 0.28, 0.103), (0, height - 0.21, 0.103),
         0.063, "roof_metal", run)
    pipe(scene, "RoofElbow", (0, height - 0.22, 0.103), (0, height - 0.026, 0.008),
         0.065, "roof_metal", run)
    pipe(scene, "PipeShoe", (0, 0.281, 0.104), (0, 0.127, 0.316), 0.065, "roof_metal", run)
    for y in range(1, int(height), 3):
        scene.box("WallStrapBase", (0, y, 0.018), (0.21, 0.095, 0.065), "oxide_steel", run)
        scene.cylinder("PipeStrap", (0, y, 0.103), 0.077, 0.055, "bronze_frame", run, sides=12)


def pipe(scene, name, start, end, radius, paint, parent):
    x, y, z = (b - a for a, b in zip(start, end))
    midpoint = tuple((a + b) / 2 for a, b in zip(start, end))
    run = hypot(x, z)
    scene.cylinder(name, midpoint, radius, hypot(run, y), paint, parent,
                   sides=10, rot=(atan2(run, y), atan2(x, z), 0))
