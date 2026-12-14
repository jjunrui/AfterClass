"""Shared coordinates for the school, sports district and castle."""

from math import pi, sqrt

WEST, EAST, NORTH, SOUTH = -99, 105, -159, 136
GATE_X = -75.0
NORTHEAST_GATE_Z = -141.0

TRACK_SCALE = sqrt(1.5)
TRACK = (71.5, 5.5, 23.2 * TRACK_SCALE, 14.35 * TRACK_SCALE)
GYM_POSITION = (43.0, 0.0, 73.0)
GYM_LOCAL = (-1.65, 32.1, -16.0, 35.6)
GYM = tuple(value + GYM_POSITION[0 if index < 2 else 2] for index, value in enumerate(GYM_LOCAL))
BASKETBALL_COURTS = ((89.1, 75), (89.1, 110.5))
OUTDOOR_APRON_LENGTH = 32.6
VOLLEYBALL = (52.5, 122.0)
OUTDOOR_BADMINTON = (69.0, 122.0)

PARK_NAME = "星湾乐园"
PARK_X, PARK_SOUTH = 117.0, -175.0
PARK_HALF_WIDTH, PARK_DEPTH = 59.0, 100.0
PARK_PLOT = (PARK_X - PARK_HALF_WIDTH + 0.6, PARK_X + PARK_HALF_WIDTH - 0.6,
               PARK_SOUTH - PARK_DEPTH + 0.6, PARK_SOUTH)

PARK_ROAD = (-103.0, 190.0, -170.8, -163.2)
CROSSING = (PARK_X - 3.7, PARK_X + 3.7, PARK_ROAD[2], PARK_ROAD[3])
GATE_WALK = (EAST - 8, PARK_X + 3.7, NORTHEAST_GATE_Z - 3.4, NORTHEAST_GATE_Z + 3.4)
CORNER_WALK = (PARK_X - 3.7, PARK_X + 3.7, PARK_ROAD[3], NORTHEAST_GATE_Z + 3.4)
PARK_PLAZA = (PARK_X - 16, PARK_X + 16, PARK_SOUTH, PARK_ROAD[2])

NORTHEAST_LAND = (37.0, 192.0, -287.0, -128.0)

TRAVEL_POINTS = (
    ("南校门", GATE_X, SOUTH - 3.0, 0),
    ("东北门", EAST - 7.0, NORTHEAST_GATE_Z, -pi/2),
    ("学生宿舍", -47.3, -124.8, 0),
    ("教学楼内院", -8.0, -44.5, 0),
    ("图书馆", -60.2, -86.5, 0),
    ("学生食堂", 15.4, -90.1, 0),
    ("操场", 36.5, 35.0, -pi/2),
    ("体育馆", 77.7, 90.65, pi/2),
    (f"{PARK_NAME}南门", PARK_X, PARK_SOUTH + 2.25, 0),
    ("科学园", 79.17, -134.55, 0),
    ("潮汐湾", -75, 149.6, pi),
    ("星湾商城", -17, -181, 0),
    ("海岸超市", -72, -181, 0),
    ("山麓公园", -41, -252, 0),
    ("海上运动港", 33, 156, pi),
    ("西街夜市", -161, 44, 0),
    ("东湾会展中心", 167, 44, 0),
    ("落日栈桥", -57, 184.4, pi),
)
