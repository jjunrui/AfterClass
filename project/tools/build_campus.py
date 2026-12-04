"""Regenerate the original campus scenes using only Python's standard library."""

from contextlib import contextmanager
from itertools import count
from json import dumps
from math import atan2, cos, hypot, pi, sin
from pathlib import Path
from random import Random
from struct import pack
from zlib import compress, crc32
from site_layout import EAST, GATE_X, GYM_POSITION, NORTH, NORTHEAST_GATE_Z, SOUTH, WEST

PROJECT = Path(__file__).resolve().parents[1]
SCENES = PROJECT / "scenes"
ASSETS = PROJECT / "assets"
PALETTE = {
    "concrete": "8d8b82", "paving": "a8a397", "paver_dark": "85877e", "courtyard_paving": "a8a397",
    "tile_edge": "a39d90", "road": "424645", "road_line": "ada799",
    "curb": "b8b2a5", "grass": "667253", "grass_dark": "566349",
    "hedge": "56644d", "trunk": "60574b", "branch": "736857",
    "leaf_dark": "515e45", "leaf": "60714e", "leaf_light": "747f56",
    "leaf_gold": "918562", "wall": "c5bdae", "wall_light": "d4d0c6",
    "skirting": "88938a", "teal": "50716c", "blue": "536870", "green": "505f56",
    "ink": "293434", "white": "edece4", "paper": "e9e5d9", "steel": "4d5657",
    "clay": "865d51", "brick": "d2b58e", "brick_light": "edd7ae",
    "ochre_brick": "fff8e9", "cream_stone": "e9ddc4", "bronze_frame": "3b392f",
    "roof": "504740", "roof_light": "685649", "shadow": "665f57",
    "glass": "93a5a3", "glass_dark": "617a7f", "window_glass": "a6b6b6",
    "wood": "a18264", "wood_light": "b59a79", "wood_dark": "715a47", "desk_leg": "546763",
    "tile": "aba391", "tile_warm": "a89f8c", "tile_cool": "9eaaa4",
    "board": "35534f", "chalk": "deded3", "red": "9c4e46",
    "amber": "be9c62", "court": "916e5d", "court_alt": "a47f6b",
    "court_green": "647e6c", "court_line": "e6e0cf", "blue_paint": "4b6f7c",
    "lamp": "f0ebda", "switch_glow": "e8a66b", "silver": "a1a5a4", "soil": "7d6851",
    "grey_white": "c5c4b8", "cloud": "c9c7bc", "haze": "819290", "haze_light": "9da69e",
    "track": "975848", "field": "6a7852", "field_dark": "61704d",
    "garden_gravel": "a49783", "foliage": "53664b", "foliage_light": "72815b",
    "kitchen_tile": "abb6a4", "key_white": "e2dfcf", "key_black": "343736",
    "instrument": "775946", "lab_surface": "626c65",
    "roof_metal": "646d6d", "oxide_steel": "4d5a5c", "gym_padding": "485b6c",
    "gym_wood": "c0a385", "wood_seam": "9f8268", "seat_shell": "505e66",
    "badminton_mat": "587467", "court_apron": "747c76", "court_blue": "516a76",
    "court_net": "737e77", "muted_orange": "af664c",
    "blackboard": "263d35", "desk_blue": "426678", "book_burgundy": "9c4a43",
    "rice": "fbf1dc", "egg": "e8b33e", "tomato": "bc4834", "braised": "8b4a31",
    "greens": "547744", "greens_light": "8ca654", "pastry": "bc8048",
    "tray": "c4c4bb", "porcelain": "eeeade", "ceramic_blue": "527b8f",
    "specimen_amber": "d2aa65", "lab_white": "d9e1d9", "lab_blue": "447286",
    "curtain": "627c8b", "linen": "b4ae97", "fabric_tie": "857763",
}
MINERAL = {"concrete", "paving", "paver_dark", "courtyard_paving", "road", "curb", "wall", "wall_light",
           "cream_stone", "skirting", "roof", "tile", "tile_warm", "tile_cool",
           "track", "court", "court_apron", "court_blue", "badminton_mat", "garden_gravel"}
WOOD = {"wood", "wood_light", "wood_dark", "gym_wood"}
VEGETATION = {"grass", "grass_dark", "field", "field_dark", "soil"}
MASONRY = {"ochre_brick", "brick", "brick_light"}
PAVERS = {"paving", "paver_dark", "courtyard_paving", "court_apron"}
GLAZED = {"tile", "tile_warm", "tile_cool", "porcelain", "kitchen_tile"}
PAINTED_METAL = {"desk_leg", "bronze_frame", "steel", "seat_shell"}
DISTRICT_MASONRY = {
    "Library": "b77765",
    "Dormitory": "e8d9c3",
    "DiningHall": "a9b29b",
    "Gymnasium": "b2bdc2",
    "ScienceGarden": "c88c75",
}



def number(value):
    return f"{value:.5f}".rstrip("0").rstrip(".") if value else "0"


def vector(values, kind="Vector3"):
    return kind + "(" + ", ".join(map(number, values)) + ")"


def color(value):
    rgb = PALETTE.get(value, value)
    return vector([int(rgb[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1], "Color")


class Scene:
    def __init__(self, name):
        self.name = name
        self.resources = {}
        self.nodes = []
        self.external = {}
        self.ids = count(1)
        self.names = set()
        self.interior_layer = 0
        self.add(name, "Node3D", None)

    @contextmanager
    def interior(self, light_layer):
        previous = self.interior_layer
        self.interior_layer = light_layer
        try:
            yield
        finally:
            self.interior_layer = previous

    def resource(self, kind, **properties):
        key = (kind, tuple(properties.items()))
        if key not in self.resources:
            self.resources[key] = f"R{len(self.resources) + 1}"
        return f'SubResource("{self.resources[key]}")'

    def material(self, paint):
        properties = {"albedo_color": color(paint), "roughness": "0.88",
                      "metallic_specular": "0.31", "texture_filter": "5"}
        if paint == "courtyard_paving" or (self.name in {"Grounds", "Athletics"} and paint in {
            "road", "paving", "paver_dark", "concrete", "track", "court", "court_apron", "court_blue",
        }):
            properties["metadata/weather_exposed"] = "true"
            properties["metadata/wet_roughness"] = (
                "0.54" if paint in {"track", "court", "court_blue"} else "0.37")
        category = "mineral" if paint in MINERAL else "wood" if paint in WOOD else (
            "ground" if paint in VEGETATION else None)
        if category:
            scale = {"mineral": (0.72, 0.72, 0.72), "wood": (1.58, 0.37, 0.14),
                     "ground": (0.27, 0.27, 0.27)}[category]
            texture = "paving.png" if paint in PAVERS else category + ".tres"
            properties.update(albedo_texture=self.external_resource("Texture2D", "assets/materials/" + texture),
                              uv1_scale=vector(scale), uv1_triplanar="true", uv1_world_triplanar="true",
                              uv1_triplanar_sharpness="6.0")
            if paint in PAVERS:
                self._relief(properties, "paving_normal.png", "0.46")
            elif paint in {"concrete", "wall", "wall_light", "cream_stone", "skirting", "road"}:
                self._relief(properties, "mineral_normal.tres", "0.26")
            elif paint in WOOD:
                self._relief(properties, "wood_normal.tres", "0.21")
        if paint in MASONRY:
            texture_name = "ochre_brick"
            if self.name in DISTRICT_MASONRY:
                texture_name = "district_brick"
                properties["albedo_color"] = color(DISTRICT_MASONRY[self.name])
            properties.update(
                albedo_texture=self.external_resource("Texture2D", f"assets/materials/{texture_name}.png"),
                texture_repeat="true", uv1_triplanar="true", uv1_world_triplanar="true",
                uv1_triplanar_sharpness="12.0",
            )
            self._relief(properties, "brick_normal.png", "0.58")
        if paint in GLAZED:
            properties.update(roughness="0.55", metallic_specular="0.39")
        if paint in PAINTED_METAL:
            properties.update(roughness="0.53", metallic="0.17", metallic_specular="0.35")
        if paint in {"curtain", "linen"}:
            properties.update(roughness="0.97", metallic_specular="0.12")
        if paint in {"lamp", "switch_glow"}:
            properties.update(emission_enabled="true", emission=color(paint),
                              emission_energy_multiplier="1.45")
        if paint in {"glass", "glass_dark"}:
            properties.update(roughness="0.39", metallic_specular="0.48")
        if paint in {"roof_metal", "oxide_steel", "silver"}:
            properties.update(roughness="0.56", metallic="0.37", metallic_specular="0.46")
        if paint == "window_glass":
            properties.update(albedo_color=color(paint)[:-2] + "0.136)", transparency="1",
                              roughness="0.24", metallic="0.05", metallic_specular="0.44")
        if self.interior_layer:
            properties["disable_ambient_light"] = "true"
            if paint not in {"lamp", "switch_glow"}:
                properties.update(emission_enabled="true", emission=color(paint),
                                  emission_energy_multiplier="0.005")
        return self.resource("StandardMaterial3D", **properties)

    def _relief(self, properties, texture, strength):
        properties.update(normal_enabled="true", normal_scale=strength,
                          normal_texture=self.external_resource("Texture2D", "assets/materials/" + texture))

    def add(self, name, kind, parent=".", **properties):
        if (parent, name) in self.names:
            name += f"_{next(self.ids)}"
        self.names.add((parent, name))
        self.nodes.append((name, kind, parent, properties))
        return name if parent in (None, ".") else f"{parent}/{name}"

    def group(self, name, parent=".", pos=(0, 0, 0), yaw=0):
        return self.add(name, "Node3D", parent, position=vector(pos), rotation=vector((0, yaw, 0)))

    def external_resource(self, kind, path):
        key = (kind, path)
        if key not in self.external:
            self.external[key] = f"S{len(self.external) + 1}"
        return f'ExtResource("{self.external[key]}")'

    def instance(self, name, path, parent=".", pos=None, yaw=0):
        properties = {"position": vector(pos)} if pos else {}
        if yaw:
            properties["rotation"] = vector((0, yaw, 0))
        instance = self.external_resource("PackedScene", "scenes/" + path)
        return self.add(name, instance, parent, **properties)

    def surface(self, name, file, paint, strips, parent="."):
        ASSETS.mkdir(exist_ok=True)
        lines = ["vn 0 1 0"]
        index = 1
        for left, right in strips:
            for a, b in zip(left, right):
                lines.extend("v " + " ".join(map(number, point)) for point in (a, b))
            for i in range(len(left) - 1):
                a = index + 2 * i
                # Wavefront faces are counterclockwise when viewed from above.
                lines.append(f"f {a}//1 {a + 1}//1 {a + 3}//1 {a + 2}//1")
            index += 2 * len(left)
        (ASSETS / file).write_text("\n".join(lines) + "\n", encoding="ascii")
        mesh = self.external_resource("Mesh", "assets/" + file)
        self.add(name, "MeshInstance3D", parent, mesh=mesh,
                 material_override=self.material(paint), cast_shadow="0")

    def shape(self, name, pos, size, parent=".", rot=(0, 0, 0)):
        body = self.add(name + "Collision", "StaticBody3D", parent,
                        position=vector(pos), rotation=vector(rot))
        self.add("Shape", "CollisionShape3D", body,
                 shape=self.resource("BoxShape3D", size=vector(size)))

    def mesh(self, name, pos, mesh, parent=".", rot=(0, 0, 0), scale=(1, 1, 1), shadow=True):
        return self.add(name, "MeshInstance3D", parent, position=vector(pos),
                        rotation=vector(rot), scale=vector(scale), mesh=mesh,
                        cast_shadow="1" if shadow else "0", **self._interior_layers())

    def box(self, name, pos, size, paint, parent=".", solid=False, rot=(0, 0, 0),
            shadow=True, occludes=False):
        mesh = self.resource("BoxMesh", material=self.material(paint), size=vector(size))
        visual = self.mesh(name, pos, mesh, parent, rot=rot, shadow=shadow)
        if occludes:
            # Inset the occluder so it never extends past the opaque geometry.
            inset = tuple(dimension - 0.04 for dimension in size)
            self.add("Occluder", "OccluderInstance3D", visual,
                     occluder=self.resource("BoxOccluder3D", size=vector(inset)))
        if solid:
            self.shape(name, pos, size, parent, rot)

    def box_batch(self, name, positions, size, paint, parent=".", shadow=True, detail_distance=0):
        mesh = self.resource("BoxMesh", material=self.material(paint), size=vector(size))
        transforms = []
        for x, y, z in positions:
            transforms.extend((1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z))
        batch = self.resource("MultiMesh", transform_format="1", mesh=mesh,
                              instance_count=str(len(positions)),
                              buffer="PackedFloat32Array(" + ", ".join(map(number, transforms)) + ")")
        detail = {}
        if detail_distance:
            detail.update(visibility_range_end=number(detail_distance), visibility_range_end_margin="3.0")
        self.add(name, "MultiMeshInstance3D", parent, multimesh=batch,
                 cast_shadow="1" if shadow else "0", **self._interior_layers(), **detail)

    def _interior_layers(self):
        # Interior meshes still receive sunlight and moonlight on the normal layer.
        return {"layers": str(1 | self.interior_layer)} if self.interior_layer else {}

    def scripted_node(self, name, script, parent=".", **properties):
        return self.add(name, "Node3D", parent, script=self.external_resource("Script", script),
                        **properties)

    def cylinder(self, name, pos, radius, height, paint, parent=".",
                 top=None, sides=10, rot=(0, 0, 0), shadow=True):
        mesh = self.resource("CylinderMesh", material=self.material(paint),
                             top_radius=number(radius if top is None else top),
                             bottom_radius=number(radius), height=number(height),
                             radial_segments=str(sides), rings="0")
        self.mesh(name, pos, mesh, parent, rot=rot, shadow=shadow)

    def sphere(self, name, pos, size, paint, parent=".", shadow=True):
        mesh = self.resource("SphereMesh", material=self.material(paint),
                             radius="1.0", height="2.0", radial_segments="10", rings="5")
        self.mesh(name, pos, mesh, parent, scale=size, shadow=shadow)

    def line(self, name, start, end, width, depth, paint, parent="."):
        dx, dz = end[0] - start[0], end[2] - start[2]
        middle = tuple((a + b) / 2 for a, b in zip(start, end))
        self.box(name, middle, (width, depth, hypot(dx, dz) + width * 0.35), paint,
                 parent, rot=(0, atan2(dx, dz), 0), shadow=False)

    def chain(self, name, points, width, depth, paint, parent="."):
        for start, end in zip(points, points[1:]):
            self.line(name, start, end, width, depth, paint, parent)

    def text(self, name, content, pos, height, paint, parent=".", yaw=0, lit=False):
        font = self.external_resource("SystemFont", "assets/materials/sign_font.tres")
        self.add(name, "Label3D", parent, position=vector(pos), rotation=vector((0, yaw, 0)),
                 text=dumps(content, ensure_ascii=False), font=font, font_size="80",
                 pixel_size=number(height / 80), outline_size="0", alpha_cut="2", texture_filter="5",
                 modulate=color(paint), shaded=str(lit).lower(), double_sided="false",
                 **self._interior_layers())

    def write(self, filename):
        steps = 1 + len(self.resources) + len(self.external)
        lines = [f"[gd_scene load_steps={steps} format=3]", ""]
        for (kind, path), identifier in self.external.items():
            lines += [f'[ext_resource type="{kind}" path="res://{path}" id="{identifier}"]', ""]
        for (kind, properties), identifier in self.resources.items():
            lines.append(f'[sub_resource type="{kind}" id="{identifier}"]')
            lines.extend(f"{key} = {value}" for key, value in properties)
            lines.append("")
        for name, kind, parent, properties in self.nodes:
            header = f'[node name="{name}"'
            header += f" instance={kind}" if kind.startswith("ExtResource") else f' type="{kind}"'
            if parent is not None:
                header += f' parent="{parent}"'
            lines.append(header + "]")
            lines.extend(f"{key} = {value}" for key, value in properties.items())
            lines.append("")
        (SCENES / filename).write_text("\n".join(lines), encoding="utf-8")


def campus():
    scene = Scene("Campus")
    sky_shader = scene.external_resource("Shader", "shaders/campus_sky.gdshader")
    sky_material = scene.resource("ShaderMaterial", shader=sky_shader)
    sky = scene.resource("Sky", sky_material=sky_material, process_mode="3", radiance_size="3")
    environment = scene.resource(
        "Environment", background_mode="2", sky=sky, ambient_light_source="2",
        ambient_light_color=color("ebe9e1"), ambient_light_energy="0.83",
        ambient_light_sky_contribution="0.10",
        reflected_light_source="2", tonemap_mode="4", tonemap_agx_white="7.0",
        tonemap_agx_contrast="0.98", tonemap_exposure="1.14",
        adjustment_enabled="true", adjustment_saturation="1.05",
        ssao_enabled="true", ssao_radius="1.15", ssao_intensity="0.85",
        fog_enabled="true", fog_density="0.0007", fog_sky_affect="0.0",
        fog_light_color=color("b4cbe0"),
    )
    scene.add("WorldEnvironment", "WorldEnvironment", environment=environment)
    scene.add("Sun", "DirectionalLight3D", rotation=vector((-0.79, -0.82, 0.0)),
              light_color=color("ede9de"), light_energy="0.92",
              shadow_enabled="true", shadow_bias="0.092", shadow_normal_bias="1.33",
              directional_shadow_max_distance="108", directional_shadow_fade_start="0.82",
              directional_shadow_split_1="0.10", directional_shadow_split_2="0.27",
              directional_shadow_split_3="0.58", directional_shadow_blend_splits="true",
              directional_shadow_mode="2", light_angular_distance="0.16")
    scene.add("Moon", "DirectionalLight3D", light_color=color("8ca5c9"), light_energy="0.0",
              shadow_enabled="true", directional_shadow_max_distance="104",
              directional_shadow_mode="2", shadow_normal_bias="1.1")
    scene.scripted_node("CampusWeather", "scripts/campus_weather.gd")
    scene.instance("Grounds", "grounds.tscn")
    scene.instance("AcademicRing", "academic_ring.tscn")
    scene.instance("DiningHall", "dining_hall.tscn", pos=(-39.5, 0.0, -84.0))
    scene.instance("Underground", "underground.tscn", pos=(-47, 0, 22))
    scene.instance("Athletics", "athletics.tscn")
    scene.instance("Gymnasium", "gymnasium.tscn", pos=GYM_POSITION)
    scene.instance("Library", "library.tscn", pos=(-120.0, 0.0, -48.0))
    scene.instance("Dormitory", "dormitory.tscn")
    scene.instance("ScienceGarden", "science_garden.tscn", pos=(51, 0, -104))
    scene.instance("BikeStations", "bike_stations.tscn")
    scene.instance("Walker", "walker.tscn", pos=(GATE_X, 0.10, SOUTH + 4.65))
    scene.instance("CampusHUD", "campus_hud.tscn")
    scene.add("CampusSession", "Node", script=scene.external_resource("Script", "scripts/campus_session.gd"))
    scene.write("campus.tscn")


def tree(scene, x, z, height, seed, parent, base=0.0):
    random = Random(seed)
    group = scene.group("PlaneTree", parent, (x, base, z))
    scene.cylinder("Trunk", (0, height * 0.26, 0), height * 0.056, height * 0.52,
                   "trunk", group, top=height * 0.030, sides=7)
    scene.shape("Trunk", (0, 0.99, 0), (height * 0.10, 2.0, height * 0.10), group)
    for index in range(6):
        angle = index * pi / 3 + random.uniform(-0.18, 0.18)
        dx, dz = sin(angle), cos(angle)
        scene.cylinder("Bough", (dx * height * 0.085, height * 0.55, dz * height * 0.085),
                       height * 0.022, height * 0.34, "branch", group, top=height * 0.010,
                       sides=6, rot=(0.6 * dz, 0, -0.6 * dx))
        scene.sphere("Crown", (dx * height * 0.23, height * random.uniform(0.65, 0.81),
                               dz * height * 0.23),
                     (height * 0.235, height * random.uniform(0.18, 0.22), height * 0.23),
                     random.choice(("leaf_dark", "leaf", "leaf_light", "leaf_gold")), group)
    scene.sphere("Canopy", (0.08, height * 0.88, -0.09),
                 (height * 0.255, height * 0.19, height * 0.25), "leaf_light", group)


def bench(scene, x, z, yaw, parent):
    group = scene.group("Bench", parent, (x, 0.0, z), yaw)
    for leg in (-0.69, 0.69):
        scene.box("Foot", (leg, 0.21, 0), (0.11, 0.42, 0.53), "concrete", group)
        scene.box("BackPost", (leg, 0.66, -0.24), (0.075, 0.5, 0.07), "steel", group)
    for index in range(4):
        scene.box("SeatSlat", (0, 0.43, -0.17 + index * 0.125),
                  (1.82, 0.06, 0.112), "wood", group)
    for y in (0.72, 0.85):
        scene.box("BackSlat", (0, y, -0.245), (1.82, 0.09, 0.05), "wood_light", group)
    scene.shape("Seat", (0, 0.24, 0), (1.82, 0.48, 0.48), group)


def gate(scene, name="SchoolGate", title="实验学校", pos=(GATE_X, 0, SOUTH), yaw=0):
    group = scene.group(name, pos=pos, yaw=yaw)
    for x in (-3.22, 3.22):
        scene.box("Column", (x, 1.64, 0), (0.81, 3.28, 0.94), "ochre_brick", group, solid=True)
        scene.box("StoneFoot", (x, 0.36, 0), (0.96, 0.72, 1.04), "cream_stone", group)
        for y in (0.8, 2.71):
            scene.box("Trim", (x, y, 0), (0.90, 0.12, 1.00), "cream_stone", group)
    scene.box("Lintel", (0, 3.22, 0), (7.34, 0.82, 0.92), "ochre_brick", group)
    scene.box("Cornice", (0, 3.71, 0), (7.62, 0.19, 1.12), "cream_stone", group)
    scene.box("CorniceCap", (0, 3.835, 0), (7.78, 0.08, 1.22), "roof", group)
    scene.box("NamePlaque", (0, 3.2, 0.477), (4.95, 0.60, 0.055), "bronze_frame", group)
    scene.text("SchoolName", title, (0, 3.22, 0.513), 0.42, "white", group)
    scene.text("ReverseName", title, (0, 3.22, -0.48), 0.34, "ink", group, pi)
    for x, angle in ((-2.78, -0.34), (2.78, pi + 0.34)):
        door = scene.group("OpenGateLeaf", group, (x, 0, -0.22), angle)
        for t in (0, 0.93, 1.85):
            scene.box("Frame", (0, 0.93, -t), (0.065, 1.77, 0.065), "green", door)
        for y in (0.13, 1.03, 1.78):
            scene.box("Rail", (0, y, -0.93), (0.065, 0.065, 1.9), "green", door)
        for bar in range(1, 12):
            scene.box("Bar", (0, 0.93, -bar * 0.155), (0.025, 1.67, 0.025), "steel", door)
        scene.shape("OpenLeaf", (0, 0.92, -0.93), (0.09, 1.82, 1.90), door)


def boundary(scene):
    parent = scene.group("Perimeter")
    for name, x1, z1, x2, z2 in (
        ("RoadWest", WEST, SOUTH, GATE_X - 3.65, SOUTH),
        ("RoadEast", GATE_X + 3.65, SOUTH, EAST, SOUTH),
        ("West", WEST, NORTH, WEST, SOUTH),
        ("EastNorth", EAST, NORTH, EAST, NORTHEAST_GATE_Z - 3.65),
        ("EastSouth", EAST, NORTHEAST_GATE_Z + 3.65, EAST, SOUTH),
        ("North", WEST, NORTH, EAST, NORTH),
    ):
        span = hypot(x2 - x1, z2 - z1)
        yaw = atan2(x2 - x1, z2 - z1)
        group = scene.group(name, parent, ((x1 + x2) / 2, 0, (z1 + z2) / 2), yaw)
        scene.box("Masonry", (0, 0.41, 0), (0.29, 0.82, span), "brick", group)
        scene.box("WallCap", (0, 0.83, 0), (0.39, 0.105, span), "wall_light", group)
        for height in (1.16, 1.62):
            scene.box("FenceRail", (0, height, 0), (0.045, 0.045, span), "green", group)
        n = int(span / 0.39)
        for first in range(1, n, 28):
            posts = [(0, 1.26, span * (index / n - 0.5))
                     for index in range(first, min(first + 28, n))]
            scene.box_batch("RailingSection", posts, (0.038, 0.90, 0.038), "green", group)
        n = max(1, round(span / 4.3))
        for index in range(n + 1):
            z = span * (index / n - 0.5)
            scene.box("Pier", (0, 0.90, z), (0.48, 1.8, 0.48), "brick_light", group)
            scene.box("PierCap", (0, 1.81, z), (0.58, 0.12, 0.58), "wall_light", group)
        scene.shape("Perimeter", (0, 0.92, 0), (0.50, 1.85, span), group)
    scene.shape("StreetLimit", ((WEST + EAST) / 2, 1.4, SOUTH + 5.8),
                (EAST - WEST, 2.8, 0.2), parent)
    for x, name in ((WEST, "StreetWestLimit"), (EAST, "StreetEastLimit")):
        scene.shape(name, (x, 1.2, SOUTH + 2.9), (0.25, 2.4, 5.8), parent)


def court(scene):
    group = scene.group("Playground", pos=(-15.8, 0, 5.0))
    scene.box("CourtSurface", (0, 0.027, 0), (14.3, 0.046, 18.2), "court", group)
    scene.box("BasketballSurface", (0, 0.052, 0), (10.02, 0.011, 15.58), "court_green", group)
    y = 0.064
    corners = [(-5, y, -7.78), (5, y, -7.78), (5, y, 7.78),
               (-5, y, 7.78), (-5, y, -7.78)]
    scene.chain("CourtBoundary", corners, 0.056, 0.004, "court_line", group)
    scene.line("HalfCourt", (-5, y, 0), (5, y, 0), 0.056, 0.004, "court_line", group)
    center = [[(r * cos(i * pi / 20), y + 0.009, r * sin(i * pi / 20))
               for i in range(41)] for r in (1.468, 1.412)]
    scene.surface("CenterCircle", "basketball_circle.obj", "court_line", [center], group)
    for side in (-1, 1):
        key = [(-1.62, y, side * 7.78), (-1.62, y, side * 4.95),
               (1.62, y, side * 4.95), (1.62, y, side * 7.78)]
        scene.chain("PaintedKey", key, 0.05, 0.004, "court_line", group)
        arc = [(1.62 * cos(i * pi / 20), y, side * (4.95 - 1.62 * sin(i * pi / 20)))
               for i in range(21)]
        scene.chain("FreeThrowArc", arc, 0.05, 0.004, "court_line", group)
        hoop = scene.group("Basket", group, (0, 0.05, side * 8.42), 0 if side < 0 else pi)
        scene.box("Plinth", (0, 0.13, 0), (0.75, 0.26, 0.64), "concrete", hoop, solid=True)
        scene.box("Post", (0, 1.59, 0), (0.12, 3.12, 0.12), "blue_paint", hoop)
        scene.box("Support", (0, 2.96, 0.42), (0.10, 0.12, 0.88), "blue_paint", hoop)
        scene.box("BackboardFrame", (0, 2.91, 0.85), (1.31, 0.81, 0.078), "blue_paint", hoop)
        scene.box("Backboard", (0, 2.91, 0.897), (1.18, 0.68, 0.022), "white", hoop)
        for x in (-0.23, 0.23):
            scene.box("Target", (x, 2.90, 0.913), (0.026, 0.305, 0.009), "roof", hoop)
        for j in (2.76, 3.05):
            scene.box("Target", (0, j, 0.913), (0.47, 0.026, 0.009), "roof", hoop)
        rim = scene.resource("TorusMesh", inner_radius="0.203", outer_radius="0.231",
                             rings="24", ring_segments="6", material=scene.material("roof"))
        scene.mesh("Rim", (0, 2.72, 1.167), rim, hoop)
        for i in range(8):
            a = i * pi / 4
            scene.box("NetCord", (0.185 * cos(a), 2.60, 1.167 + 0.185 * sin(a)),
                      (0.011, 0.24, 0.011), "white", hoop,
                      rot=(-0.26 * sin(a), 0, 0.26 * cos(a)))
    for x in (-6.64, -5.92, 5.92, 6.64):
        scene.line("RunningLane", (x, 0.056, -8.89), (x, 0.056, 8.89), 0.043, 0.004,
                   "court_line", group)
    for x in (-6.29, 6.29):
        scene.line("StartLine", (x - 0.34, 0.056, 6.65), (x + 0.34, 0.056, 6.65),
                   0.046, 0.004, "court_line", group)


def cabin(scene):
    group = scene.group("Gatehouse", pos=(GATE_X + 10.3, 0, SOUTH - 2.8))
    scene.box("Base", (0, 0.13, 0), (3.6, 0.26, 2.8), "concrete", group, solid=True)
    scene.box("Walls", (0, 1.29, 0), (3.30, 2.15, 2.58), "ochre_brick", group, solid=True)
    scene.box("Skirt", (0, 0.47, 0), (3.34, 0.5, 2.62), "cream_stone", group)
    scene.box("Eaves", (0, 2.4, 0), (3.85, 0.19, 3.14), "cream_stone", group)
    for side in (-1, 1):
        scene.box("SlopedRoof", (0, 2.67, side * 0.8), (3.92, 0.13, 1.78),
                  "roof", group, rot=(side * 0.29, 0, 0))
        for x in range(-8, 9):
            scene.box("TerracottaRib", (x * 0.22, 2.73, side * 0.8),
                      (0.046, 0.047, 1.79), "roof_light", group, rot=(side * 0.29, 0, 0))
    scene.box("RoofRidge", (0, 2.96, 0), (3.96, 0.11, 0.15), "roof_light", group)
    scene.box("Window", (-0.48, 1.48, -1.31), (1.6, 0.93, 0.07), "green", group)
    for x in (-0.85, -0.11):
        scene.box("Pane", (x, 1.48, -1.355), (0.66, 0.78, 0.027), "glass", group)
    scene.box("ServiceSill", (-0.48, 1.05, -1.43), (1.65, 0.09, 0.27), "wood", group)
    scene.box("Door", (1.02, 1.24, -1.31), (0.73, 1.96, 0.072), "teal", group)
    scene.sphere("Handle", (0.76, 1.17, -1.366), (0.044, 0.044, 0.044), "silver", group)
    scene.box("Sign", (-0.48, 2.12, -1.315), (1.36, 0.33, 0.06), "board", group)
    scene.text("GatehouseSign", "传达室", (-0.48, 2.14, -1.351),
               0.24, "paper", group, pi)


def window(scene, parent, x, y, z, width):
    for height in (0.96, 2.38):
        scene.box("FrameRail", (x, y + height, z), (width, 0.075, 0.16), "bronze_frame", parent)
    for dx in (-width / 2 + 0.039, 0.0, width / 2 - 0.039):
        scene.box("FrameVertical", (x + dx, y + 1.67, z), (0.078, 1.43, 0.16),
                  "bronze_frame", parent)
    scene.box("WindowTransom", (x, y + 1.89, z), (width, 0.045, 0.12),
              "bronze_frame", parent, shadow=False)
    for side in (-1, 1):
        scene.box("WindowPane", (x + side * width / 4, y + 1.67, z),
                  (width / 2 - 0.092, 1.330, 0.016), "window_glass", parent, shadow=False)
    scene.box("WindowSill", (x, y + 0.90, z), (width + 0.18, 0.10, 0.38),
              "cream_stone", parent)
    scene.box("WindowLintel", (x, y + 2.45, z), (width + 0.28, 0.14, 0.34),
              "cream_stone", parent)
    scene.shape("WindowGlass", (x, y + 1.67, z), (width, 1.43, 0.10), parent)


def pavement(scene, name, x, z, width, length, finish, parent=".", top=0.031):
    scene.box(name, (x, top - 0.014, z), (width, 0.028, length), finish,
              parent, shadow=False)


def direction_sign(scene, x, z, title, routes, yaw=0):
    sign = scene.group("Wayfinding", pos=(x, 0, z), yaw=yaw)
    for dx in (-0.68, 0.68):
        scene.box("Post", (dx, 0.98, 0), (0.076, 1.96, 0.077), "green", sign, solid=True)
    scene.box("Signboard", (0, 1.54, 0.035), (1.65, 0.71, 0.074), "teal", sign,
              solid=True)
    scene.text("Heading", title, (0, 1.72, 0.080), 0.20, "paper", sign)
    scene.text("Routes", routes, (0, 1.40, 0.081), 0.126, "paper", sign)


def round_track(radius, half_length, height):
    points = []
    for shift, first_angle in ((half_length, 0), (-half_length, pi)):
        for i in range(25):
            angle = first_angle + pi * i / 24
            points.append((radius * cos(angle), height, shift + radius * sin(angle)))
    return points + points[:1]


def straight_goal(scene, z, parent, back):
    goal = scene.group("Goal", parent, (0, 0, z), 0 if back else pi)
    for x in (-1.68, 1.68):
        scene.box("Upright", (x, 0.82, 0), (0.078, 1.64, 0.078), "white", goal,
                  solid=True)
        scene.box("RearPost", (x, 0.57, -0.83), (0.060, 1.14, 0.060), "silver", goal,
                  solid=True)
    scene.box("Crossbar", (0, 1.635, 0), (3.43, 0.065, 0.077), "white", goal)
    scene.box("RearBar", (0, 1.145, -0.83), (3.41, 0.053, 0.06), "silver", goal)
    for i in range(21):
        x = -1.64 + i * 0.164
        scene.box("NetThread", (x, 0.583, -0.837), (0.014, 1.12, 0.014), "grey_white",
                  goal, shadow=False)
    for i in range(5):
        scene.box("NetCrossThread", (0, 0.23 * (i + 1), -0.841), (3.33, 0.013, 0.012),
                  "silver", goal, shadow=False)
    scene.shape("Net", (0, 0.58, -0.83), (3.38, 1.16, 0.05), goal)


def science_garden():
    from campus_fixtures import potting_station
    from science_building import build_science_workshop

    scene = Scene("ScienceGarden")
    pavement(scene, "RearCrossing", 10.90, -20.35, 38.5, 2.75, "paving", top=0.043)
    pavement(scene, "GardenEntrance", 17.30, -23.81, 2.62, 5.45, "paver_dark", top=0.036)
    pavement(scene, "GardenGravel", 22.40, -36.95, 34.00, 20.8, "garden_gravel", top=0.025)
    pavement(scene, "GardenMainPath", 21.30, -30.25, 29.60, 2.36, "paving", top=0.044)
    direction_sign(scene, 16.17, -26.68, "科学园", "种植区　科学实践楼", 0.05)
    direction_sign(scene, 19.65, -18.30, "北区", "左转  运动区    直行  科学园", 0.0)
    plants = scene.group("ClassPlanters")
    rng = Random(392)
    for i, species in enumerate(("小白菜", "向日葵", "萝卜")):
        for z in (-34.98, -41.10):
            x = 7.64 + i * 4.77
            plot = scene.group("VegetableBed", plants, (x, 0, z))
            scene.box("Edging", (0, 0.205, 0), (2.35, 0.40, 4.22),
                      "brick_light", plot, solid=True)
            scene.box("PottingSoil", (0, 0.414, 0), (2.16, 0.025, 4.03), "soil", plot)
            scene.box("PlantMarkerPost", (0, 0.64, 1.95), (0.075, 0.52, 0.066), "wood", plot)
            scene.box("PlantMarker", (0, 0.87, 1.98), (0.80, 0.28, 0.065), "wood_dark", plot)
            scene.text("PlantName", species, (0, 0.88, 2.019), 0.153, "paper", plot)
            for bx in (-0.57, 0.57):
                for bz in (-1.37, -0.48, 0.41, 1.27):
                    h = rng.uniform(0.22, 0.44) + i * 0.10
                    scene.cylinder("PlantStem", (bx, 0.425 + h / 2, bz),
                                   0.039 if i == 1 else 0.025, h, "foliage", plot,
                                   top=0.017, sides=6, shadow=False)
                    for side in (-1, 1):
                        scene.sphere("Leaf", (bx + side * 0.10, 0.44 + h * 0.53, bz),
                                     (0.155, 0.081, 0.109),
                                     "foliage" if side == -1 else "foliage_light", plot)
                    if i == 1:
                        scene.sphere("Sunflower", (bx, 0.43 + h, bz),
                                     (0.125, 0.121, 0.060), "amber", plot)
                        scene.sphere("SunflowerCenter", (bx, 0.43 + h, bz + 0.057),
                                     (0.059, 0.059, 0.021), "wood_dark", plot)
    for x, z in ((20.6, -44.9), (39.8, -46.90), (6.03, -47.3)):
        tree(scene, x, z, 4.6, int(abs(x * z) * 26), ".")
    bench(scene, 19.40, -39.0, -pi / 2, ".")
    bench(scene, 18.96, -46.60, 0, ".")
    potting_station(scene, ".", (21.86, 0.026, -34.72))
    build_science_workshop(scene)
    scene.write("science_garden.tscn")


def build_brick_texture(filename, brick_color, mortar_color):
    """Write a seamless running bond with individually colored fired bricks."""
    size = 512
    columns, courses = 4, 12
    random = Random(1912)
    brick_tones = [[random.uniform(-13, 12) for _ in range(columns)] for _ in range(courses)]
    data = bytearray()
    for y in range(size):
        data.append(0)  # PNG row using the None filter.
        row = (y + 0.5) * courses / size
        course = int(row)
        bed_distance = min(row % 1.0, 1.0 - row % 1.0) / courses
        for x in range(size):
            across = (x + 0.5) * columns / size + (course % 2) * 0.5
            joint_distance = min(across % 1.0, 1.0 - across % 1.0) / columns
            edge = min(bed_distance, joint_distance)
            grain = random.uniform(-4.0, 4.0)
            if edge < 0.0038:
                rgb = mortar_color
            else:
                fired_tone = brick_tones[course][int(across) % columns]
                grain += fired_tone - 13.0 * max(0.0, 1.0 - (edge - 0.0038) / 0.004)
                rgb = brick_color
            data.extend(max(0, min(255, round(channel + grain))) for channel in rgb)

    def chunk(kind, payload):
        return pack(">I", len(payload)) + kind + payload + pack(">I", crc32(kind + payload))

    header = pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    image = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", compress(data))
    (ASSETS / "materials" / filename).write_bytes(image + chunk(b"IEND", b""))


if __name__ == "__main__":
    from campus_architecture import build_campus
    from build_surface_textures import build_surface_textures
    from build_weather_audio import build_weather_audio
    build_campus()
    build_brick_texture("ochre_brick.png", (220, 177, 105), (183, 165, 138))
    build_brick_texture("district_brick.png", (242, 242, 242), (202, 202, 202))
    build_surface_textures()
    build_weather_audio()
