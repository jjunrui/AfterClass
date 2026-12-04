"""Model the meals served at the campus dining hall."""

from math import cos, sin
from random import Random


def dishes(scene, parent, name, x, y, z, size, seed):
    colors = {
        "rice": ("rice", "porcelain"),
        "tomato_egg": ("tomato", "egg"),
        "braised_potato": ("braised", "amber"),
        "greens": ("greens", "greens_light"),
        "pastry": ("pastry", "amber"),
        "noodles": ("rice", "braised", "greens_light"),
    }[name]
    rng = Random(seed)
    # Low individual pieces keep vegetables, eggs, meat and bread distinct in the pans.
    if name in {"rice", "noodles"}:
        scene.sphere("Rice" if name == "rice" else "NoodleNest", (x, y + size * 0.07, z),
                     (size * 0.42, size * 0.23, size * 0.31), colors[0], parent)
    for i in range(12 if size > 0.42 else 7):
        phase = i * 2.4
        radius = (0.12 + 0.28 * rng.random()) * size
        px, pz = x + cos(phase) * radius, z + sin(phase) * radius * 0.79
        height = y + (0.10 if name in {"rice", "noodles"} else 0.052) * size
        tint = colors[i % len(colors)]
        length = size * rng.uniform(.12, 0.22)
        if name in {"rice", "tomato_egg", "pastry"}:
            scene.sphere("FoodPiece", (px, height, pz), (length, size * 0.106, length * 0.84),
                         tint, parent, shadow=False)
        else:
            scene.box("FoodPiece", (px, height, pz), (length, size * 0.10, length * 0.73),
                      tint, parent, rot=(0, phase, 0), shadow=False)


def steam_counter(scene, room, level, z):
    menu = (
        ("rice", "tomato_egg", "braised_potato", "greens", "rice"),
        ("pastry", "pastry", "rice", "pastry", "pastry"),
        ("noodles", "greens", "braised_potato", "tomato_egg", "noodles"),
    )[level]
    for i, item in enumerate(menu):
        x = -7.36 + i * 1.33
        scene.box("ServingPan", (x, 1.096, z), (1.03, 0.086, 0.62), "tray", room)
        for offset in (-0.292, 0.292):
            scene.box("PanLip", (x, 1.15, z + offset), (1.06, 0.042, 0.046), "silver", room)
        for offset in (-0.49, 0.49):
            scene.box("PanLip", (x + offset, 1.15, z), (0.046, 0.042, 0.57), "silver", room)
        for portion in (-1, 1):
            dishes(scene, room, item, x + portion * 0.19, 1.14, z, 0.47, i * 221 + portion)
        label = {
            "rice": "米饭", "tomato_egg": "番茄炒蛋", "braised_potato": "土豆炖肉",
            "greens": "时蔬", "pastry": "烤点心", "noodles": "汤面",
        }[item]
        scene.box("DishTag", (x, 1.171, z + 0.305), (0.42, 0.122, 0.038), "teal", room)
        scene.text("DishName", label, (x, 1.173, z + 0.327), 0.075, "paper", room, lit=True)
    scene.box("SneezeGuardRails", (-4.72, 1.54, z - 0.28), (7.52, 0.071, 0.091), "bronze_frame", room)
    scene.box("CounterGlass", (-4.72, 1.34, z - 0.28), (7.46, 0.35, 0.022), "window_glass", room,
              shadow=False)
    for x in (-8.37, -4.69, -0.98):
        scene.box("GuardPost", (x, 1.314, z - 0.28), (0.062, 0.49, 0.068), "silver", room)


def place_setting(scene, room, level, x, z, seed):
    if level == 0:
        scene.box("MealTray", (x, 0.824, z), (0.48, 0.036, 0.346), "tray", room)
        for dx, dz, name in ((-0.11, 0.0, "rice"), (0.125, -0.067, "tomato_egg"),
                             (0.125, 0.076, "greens" if seed % 2 else "braised_potato")):
            scene.box("TrayCompartment", (x + dx, 0.846, z + dz), (0.19, 0.019, 0.131),
                      "porcelain", room, shadow=False)
            dishes(scene, room, name, x + dx, 0.858, z + dz, 0.158, seed + int(dx * 100))
    else:
        scene.cylinder("Dish", (x, 0.847, z), 0.173, 0.075, "porcelain", room, top=0.199, sides=18)
        dishes(scene, room, "pastry" if level == 1 else "noodles", x, 0.884, z, 0.29, seed)
    scene.cylinder("Cup", (x + 0.34, 0.887, z - 0.085), 0.049, 0.163,
                   "paper" if level == 1 else "ceramic_blue", room, top=0.062, sides=10)
    scene.cylinder("CupTop", (x + 0.34, 0.966, z - 0.085), 0.054, 0.012,
                   "rice" if level == 1 else "glass_dark", room)
    if level != 1:
        scene.box_batch("Chopsticks", [(x + 0.279, 0.817, z + dz) for dz in (0.105, 0.132)],
                        (0.247, 0.011, 0.011), "wood_dark", room, shadow=False)
