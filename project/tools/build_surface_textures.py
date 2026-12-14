"""Bake seamless campus paving and matching masonry normal maps."""

from math import cos, sin, sqrt, tau
from pathlib import Path
from random import Random
from struct import pack
from zlib import compress, crc32


MATERIALS = Path(__file__).resolve().parents[1] / "assets" / "materials"
SIZE = 256


def smooth_edge(low, high, value):
    t = max(0.0, min(1.0, (value - low) / (high - low)))
    return t * t * (3.0 - 2.0 * t)


def png(path, pixels):
    def chunk(kind, payload):
        return pack(">I", len(payload)) + kind + payload + pack(">I", crc32(kind + payload))

    scanlines = bytearray()
    pitch = SIZE * 3
    for row in range(0, len(pixels), pitch):
        scanlines.append(0)
        scanlines.extend(pixels[row:row + pitch])
    header = pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
                     chunk(b"IDAT", compress(scanlines)) + chunk(b"IEND", b""))


def normal_map(path, heights):
    pixels = bytearray()
    for row in range(SIZE):
        for column in range(SIZE):
            dx = (heights[row][(column + 1) % SIZE] - heights[row][(column - 1) % SIZE]) * SIZE * 0.5
            dy = (heights[(row + 1) % SIZE][column] - heights[(row - 1) % SIZE][column]) * SIZE * 0.5
            length = sqrt(dx * dx + dy * dy + 1)
            # Godot tangent-space textures use the OpenGL green-channel direction.
            pixels.extend(round(127.5 * (1 + normal / length)) for normal in (-dx, dy, 1))
    png(path, pixels)


def grain(x, y):
    return (sin(tau * (x * 19 + y * 31)) * 0.30 + cos(tau * (x * 39 - y * 22)) * 0.23 +
            cos(tau * (x * 53 + y * 46)) * 0.14 + sin(tau * (x * 83 - y * 75)) * 0.09)


def course(x, y, columns, rows):
    v = y * rows
    row = int(v)
    u = x * columns + (row % 2) * 0.5
    col = int(u)
    u -= col
    v -= row
    seam = min(min(u, 1 - u) / columns, min(v, 1 - v) / rows)
    return col % columns, row, seam


def build_surface_textures():
    # Each pattern repeats in both directions. Keep colour and relief registered.
    rng = Random(93)
    tiles, aggregate, turf = bytearray(), bytearray(), bytearray()
    tile_height, grit_height = [], []
    tile_tones = [rng.uniform(-7, 6) for _ in range(16)]
    for row in range(SIZE):
        tile_height.append([])
        grit_height.append([])
        v = (row + 0.5) / SIZE
        for col in range(SIZE):
            u = (col + 0.5) / SIZE
            x, y = u * 4, v * 4
            seam = min(x % 1, 1 - x % 1, y % 1, 1 - y % 1)
            face = smooth_edge(0.0, 0.028, seam)
            speck = rng.random()
            dust = grain(u, v)
            chip = -28 if speck < 0.032 else 9 if speck > 0.94 else 0
            tone = round(162 + face * (74 + tile_tones[int(x) + 4 * int(y)] + chip + 3 * dust))
            tiles.extend((tone, tone, tone))
            tile_height[row].append(face * 0.0012 + dust * 0.00006)
            pebble = 0.66 * speck + 0.34 * (0.5 + dust * 0.6)
            grit_height[row].append(pebble * 0.0016)
            aggregate.extend([round(174 + pebble * 79)] * 3)
            patch = sin(tau * (u + v)) * cos(tau * (u * 2 - v * 3))
            value = round(209 + 12 * patch + 13 * dust + rng.uniform(-18, 18))
            turf.extend((value, min(255, value + 4), value - 8))
    # Short overlapping blades wrap across the edges of the lawn texture.
    for _ in range(10000):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        dx, dy = rng.randint(-4, 4), rng.randint(-4, 4)
        shade = rng.randint(128, 232)
        for step in range(4):
            start = 3 * (((y + round(dy * step / 3)) % SIZE) * SIZE + (x + round(dx * step / 3)) % SIZE)
            tone = shade + step * 6
            turf[start:start+3] = bytes((tone, tone + 5, tone - 22))
    png(MATERIALS / "terrazzo.png", tiles)
    png(MATERIALS / "aggregate.png", aggregate)
    png(MATERIALS / "turf.png", turf)
    normal_map(MATERIALS / "terrazzo_normal.png", tile_height)
    normal_map(MATERIALS / "aggregate_normal.png", grit_height)
    masonry = []
    paving = []
    paving_color = bytearray()
    random = Random(274)
    tones = [[random.uniform(-12, 9) for _ in range(3)] for _ in range(4)]
    for row in range(SIZE):
        masonry.append([])
        paving.append([])
        v = (row + 0.5) / SIZE
        for col in range(SIZE):
            u = (col + 0.5) / SIZE
            dust = grain(u, v)
            _, _, seam = course(u, v, 4, 12)
            face = smooth_edge(0.0038, 0.011, seam)
            masonry[row].append(face * (0.0027 + dust * 0.00043))
            x, y, seam = course(u, v, 3, 4)
            face = smooth_edge(0.004, 0.0095, seam)
            paving[row].append(face * (0.0024 + dust * 0.00036))
            tint = round(177 + (58 + tones[y][x]) * face + 7 * dust)
            paving_color.extend((tint, tint, max(0, tint - 2)))
    png(MATERIALS / "paving.png", paving_color)
    normal_map(MATERIALS / "paving_normal.png", paving)
    normal_map(MATERIALS / "brick_normal.png", masonry)


if __name__ == "__main__":
    build_surface_textures()
