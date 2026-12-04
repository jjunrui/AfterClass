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
