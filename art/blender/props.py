"""Street props: a street light, a concrete road barrier and two kinds of tree."""

import math
import random

from mathutils import Vector

import lib


def street_light():
    """About 19 studs tall. The arm reaches towards +Y (the game turns it to face the road)."""
    lib.cylinder("Base", "Concrete", 0.9, 1.0, (0, 0, 0.5), verts=16, radius2=0.75)
    lib.cylinder("Pole", "DarkMetal", 0.42, 1.2, (0, 0, 1.6), verts=16)
    lib.cylinder("Pole", "DarkMetal", 0.32, 15.5, (0, 0, 9.9), verts=16, radius2=0.22)
    # curved arm: short segments along a quarter circle
    r = 2.5
    top = 17.6
    pts = [Vector((0, r - r * math.cos(a), top + r * math.sin(a) - r * 0.0)) for a in [i * math.pi / 2 / 8 for i in range(9)]]
    pts = [Vector((0, 0, top - 0.6))] + pts
    pts += [pts[-1] + Vector((0, 2.6, -0.25))]
    for a, b in zip(pts, pts[1:]):
        mid = (a + b) / 2
        d = b - a
        tilt = math.degrees(math.atan2(d.y, d.z))
        lib.cylinder("Pole", "DarkMetal", 0.2, d.length + 0.12, tuple(mid), (-tilt, 0, 0), verts=12)
    end = pts[-1]
    head = end + Vector((0, 0.9, -0.15))
    lib.box("Lamp", "DarkMetal", (1.3, 2.6, 0.45), tuple(head), bevel=0.15)
    lib.box("Lamp", "Light", (1.0, 2.1, 0.1), tuple(head + Vector((0, 0, -0.24))))
    # small details: door on the pole and a sign holder
    lib.box("Pole", "Metal", (0.12, 0.4, 1.0), (0.38, 0, 2.6))
    lib.marker("Front", (0, 4.0, 0.5))  # the arm side


def barrier():
    """Concrete road barrier, 10 studs long (along X), with red and white stripes."""
    outline = [(-1.05, 0), (1.05, 0), (1.05, 0.3), (0.6, 0.9), (0.32, 2.9), (-0.32, 2.9), (-0.6, 0.9), (-1.05, 0.3)]
    outline = [(y, z) for y, z in outline]
    body = lib.prism("Barrier", "Concrete", outline, -5.0, 5.0)
    lib.bevel(body, 0.06, segments=2, angle=30)
    for x in (-3.0, 3.0):  # forklift slots
        lib.boolean(body, lib.box("cut", "Trim", (1.2, 3, 0.5), (x, 0, 0.1)))
    # stripes on both faces of the upper part
    for i in range(8):
        x = -4.375 + i * 1.25
        colour = "D22323" if i % 2 == 0 else "F0F0EB"
        for side in (-1, 1):
            lib.box("Stripes", "Plaster", (1.25, 0.06, 0.6), (x, side * 0.39, 2.3), (side * 8, 0, 0), hex_color=colour)


def tree(seed=3, tall=False):
    """A street tree: trunk, a few branches and clumps of leaves."""
    rng = random.Random(seed)
    height = 15.0 if tall else 11.0
    # trunk in a few tapering pieces with a slight lean
    base = Vector((0, 0, 0))
    lean = Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 1)).normalized()
    radius = 0.9 if tall else 1.1
    lib.cylinder("Trunk", "Bark", radius * 1.6, 0.8, (0, 0, 0.4), verts=12, radius2=radius)  # root flare
    pieces = 5
    p = base.copy()
    for i in range(pieces):
        q = p + lean * (height / pieces)
        r0 = radius * (1 - 0.13 * i)
        mid = (p + q) / 2
        lib.cylinder(
            "Trunk", "Bark", r0, height / pieces + 0.2, tuple(mid),
            (-math.degrees(math.atan2(lean.y, lean.z)), math.degrees(math.atan2(lean.x, lean.z)), 0),
            verts=12, radius2=r0 * 0.87,
        )
        p = q
    crown = p
    # branches out from the upper trunk
    tips = []
    for i in range(6 if tall else 5):
        a = i / (6 if tall else 5) * 2 * math.pi + rng.uniform(-0.3, 0.3)
        start = base + lean * height * rng.uniform(0.55, 0.85)
        out = Vector((math.cos(a), math.sin(a), rng.uniform(0.7, 1.2))).normalized()
        length = rng.uniform(4.0, 6.0) if not tall else rng.uniform(3.5, 5.0)
        end = start + out * length
        mid = (start + end) / 2
        d = end - start
        rx = -math.degrees(math.atan2(d.y, math.hypot(d.x, d.z) if d.z >= 0 else -math.hypot(d.x, d.z)))
        ry = math.degrees(math.atan2(d.x, d.z))
        lib.cylinder("Trunk", "Bark", 0.35, d.length, tuple(mid), (rx, ry, 0), verts=8, radius2=0.18)
        tips.append(end)
    # leaf clumps: on every branch tip plus a few filling the middle
    shades = ["3E6B22", "4F7D2A", "345C1E"] if not tall else ["5A8A30", "4A7A28", "3B6622"]
    centres = tips + [crown + Vector((rng.uniform(-1.5, 1.5), rng.uniform(-1.5, 1.5), rng.uniform(1, 3))) for _ in range(4)]
    for i, c in enumerate(centres):
        size = rng.uniform(3.2, 4.4) if not tall else rng.uniform(2.6, 3.6)
        squash = (1, 1, 0.8 if not tall else 1.1)
        lib.sphere(
            "Leaves", "Leaves", size, tuple(c), scale=squash, subdiv=3, jitter=0.35, seed=seed * 31 + i,
            hex_color=shades[i % len(shades)],
        )


# --------------------------------------------------------------------------------------
# Cover and street clutter (hopout spots need things to hide behind)
# --------------------------------------------------------------------------------------
def crate(size=5.0):
    """Wooden crate, `size` studs on every side: a plank frame, planks and metal corners."""
    s, h, beam = size, size / 2, 0.45
    frame_hex, plank_hex = "7A5532", "A87B4C"
    for x in (-1, 1):
        for y in (-1, 1):
            lib.box("Frame", "Wood", (beam, beam, s), (x * (h - beam / 2), y * (h - beam / 2), h), hex_color=frame_hex)
    for z in (beam / 2, s - beam / 2):
        for y in (-1, 1):
            lib.box("Frame", "Wood", (s - 2 * beam, beam, beam), (0, y * (h - beam / 2), z), hex_color=frame_hex)
        for x in (-1, 1):
            lib.box("Frame", "Wood", (beam, s - 2 * beam, beam), (x * (h - beam / 2), 0, z), hex_color=frame_hex)
    inner, gap, n = s - 2 * beam, 0.07, 4
    plank = (inner - gap * (n - 1)) / n
    for i in range(n):
        off = -inner / 2 + plank / 2 + i * (plank + gap)
        for sgn in (-1, 1):
            lib.box("Planks", "Wood", (0.2, inner, plank), (sgn * (h - 0.15), 0, h + off), hex_color=plank_hex)
            lib.box("Planks", "Wood", (inner, 0.2, plank), (0, sgn * (h - 0.15), h + off), hex_color=plank_hex)
        for z in (0.15, s - 0.15):
            lib.box("Planks", "Wood", (inner, plank, 0.2), (0, off, z), hex_color=plank_hex)
    for y in (-1, 1):  # diagonal braces on two faces
        lib.box("Frame", "Wood", (inner * 1.36, 0.16, beam * 0.8), (0, y * (h - 0.02), h), (0, 45 * y, 0), hex_color=frame_hex)
    for sx in (-1, 1):  # metal corner plates
        for sy in (-1, 1):
            for z in (0.45, s - 0.45):
                lib.box("Corners", "Metal", (0.05, 0.9, 0.9), (sx * (h + 0.02), sy * (h - 0.45), z))
                lib.box("Corners", "Metal", (0.9, 0.05, 0.9), (sx * (h - 0.45), sy * (h + 0.02), z))
    lib.text("Stencil", "Plastic", "CARGO 07", s * 0.09, (h - 0.035, 0, h + 0.6), rot=(90, 0, 90), depth=0.02, hex_color="2A2622")
    lib.text("Stencil", "Plastic", "THIS SIDE UP", s * 0.055, (h - 0.035, 0, h - 0.3), rot=(90, 0, 90), depth=0.02, hex_color="2A2622")


def _corrugated_wall(start, end, out, valley, inner, pitch=0.9):
    """Closed outline of a corrugated wall running from `start` to `end` along one axis.
    Returns (along, across) points: ridges at `out`, valleys at `valley`, flat back at `inner`."""
    pts = []
    n = max(1, round((end - start) / pitch))
    p = (end - start) / n
    for k in range(n):
        a = start + k * p
        pts += [(a, out), (a + 0.35 * p, out), (a + 0.5 * p, valley), (a + 0.85 * p, valley)]
    pts += [(end, out), (end, inner), (start, inner)]
    return pts


def container():
    """Shipping container, 8 wide (X), 20 long (Y), 8.5 tall, doors at the +Y end.
    The walls are ..._Paint, so the game gives every container its own colour."""
    W, L, H = 8.0, 20.0, 8.5
    hw, hl, post, rail_h = W / 2, L / 2, 0.5, 0.55
    for x in (-1, 1):
        for y in (-1, 1):
            lib.box("Frame", "Paint", (post, post, H), (x * (hw - post / 2), y * (hl - post / 2), H / 2))
    for z in (rail_h / 2, H - rail_h / 2):
        for x in (-1, 1):
            lib.box("Frame", "Paint", (0.4, L - 2 * post, rail_h), (x * (hw - 0.2), 0, z))
        for y in (-1, 1):
            lib.box("Frame", "Paint", (W - 2 * post, 0.4, rail_h), (0, y * (hl - 0.2), z))
    # corrugated long walls (+X and -X) and the closed end (-Y)
    for sx in (-1, 1):
        wall = _corrugated_wall(-hl + post, hl - post, hw - 0.12, hw - 0.34, hw - 0.5)
        lib.prism("Walls", "Paint", [(sx * c, a) for a, c in wall], rail_h, H - rail_h, axis="Z")
    wall = _corrugated_wall(-hw + post, hw - post, -hl + 0.12, -hl + 0.34, -hl + 0.5)
    lib.prism("Walls", "Paint", [(a, c) for a, c in wall], rail_h, H - rail_h, axis="Z")
    lib.box("Walls", "Paint", (W - 0.3, L - 0.3, 0.16), (0, 0, H - 0.12))  # roof
    lib.box("Frame", "DarkMetal", (W - 0.6, L - 0.6, 0.35), (0, 0, 0.3))  # floor
    for y in (-3.0, 3.0):  # forklift pockets
        for sx in (-1, 1):
            lib.box("Frame", "DarkMetal", (0.05, 1.6, 0.36), (sx * (hw + 0.005), y, rail_h / 2))
    # doors: two leaves with raised bands, four locking bars with handles, hinges
    leaf = (W - 2 * post) / 2
    for sx in (-1, 1):
        cx = sx * leaf / 2
        lib.box("Doors", "Paint", (leaf - 0.04, 0.25, H - 2 * rail_h), (cx, hl - 0.25, H / 2))
        for z in (1.6, 3.2, 4.8, 6.4):
            lib.box("Doors", "Paint", (leaf - 0.3, 0.12, 0.45), (cx, hl - 0.07, z), bevel=0.04)
        for bx in (cx - sx * 0.75, cx + sx * 0.9):
            lib.cylinder("Locks", "Metal", 0.075, H - 1.0, (bx, hl + 0.08, H / 2), verts=10)
            for z in (0.75, H - 0.75):
                lib.box("Locks", "DarkMetal", (0.28, 0.22, 0.32), (bx, hl + 0.05, z))
            lib.box("Locks", "Metal", (0.1, 0.12, 1.2), (bx + 0.2, hl + 0.16, 3.3), (0, 70 * sx, 0))
        for z in (1.3, 3.2, 5.3, 7.2):
            lib.box("Locks", "DarkMetal", (0.3, 0.2, 0.4), (sx * (hw - post - 0.1), hl + 0.02, z))
    # corner castings
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (0.25, H - 0.25):
                lib.box("Frame", "DarkMetal", (0.62, 0.62, 0.5), (x * (hw - 0.29), y * (hl - 0.29), z))
    for sx in (-1, 1):
        rz = 90 if sx > 0 else -90
        lib.text("Logo", "Plastic", "NORTHLINE", 1.25, (sx * (hw - 0.08), 0, 6.2), rot=(90, 0, rz), depth=0.04, hex_color="EDEDE6")
        lib.text("Logo", "Plastic", "NLU 204871 3", 0.42, (sx * (hw - 0.08), sx * 6.8, 1.6), rot=(90, 0, rz), depth=0.04, hex_color="EDEDE6")


def dumpster():
    """Big street waste bin, 6.6 long (X), about 4 deep (Y), 4.2 tall, green with black lids.
    Front (the sloped side) is +Y."""
    green, dark = "2E5E3E", "234A30"
    body = [(-1.75, 0.55), (1.25, 0.55), (1.85, 3.75), (-1.75, 3.75)]
    lib.prism("Body", "Paint", body, -3.2, 3.2, hex_color=green)
    lib.box("Body", "Paint", (6.7, 3.95, 0.22), (0, 0.05, 3.82), bevel=0.06, hex_color=dark)  # top rim
    slope = math.degrees(math.atan2(0.6, 3.2))
    for x in (-2.2, 0.0, 2.2):  # ribs on the sloped front
        lib.box("Body", "Paint", (0.3, 0.2, 3.2), (x, 1.62, 2.15), (-slope, 0, 0), hex_color=dark)
    for x in (-2.2, 0.0, 2.2):
        lib.box("Body", "Paint", (0.3, 0.16, 3.1), (x, -1.8, 2.15), hex_color=dark)
    for sx in (-1, 1):  # lifting sleeves on the ends
        lib.box("Body", "DarkMetal", (0.5, 1.3, 0.75), (sx * 3.4, -0.2, 2.7), bevel=0.05)
        lib.text("Body", "Plastic", "CITY WASTE", 0.42, (sx * 3.215, 0.0, 1.7), rot=(90, 0, 90 * sx), depth=0.02, hex_color="E8E8E0")
    # lids: one shut, one propped open a little
    lib.box("Lids", "Plastic", (3.2, 3.9, 0.16), (-1.62, 0.05, 4.0), bevel=0.05, hex_color="1C1D1F")
    lid = lib.box("Lids", "Plastic", (3.2, 3.9, 0.16), (1.62, 0.05, 4.0), bevel=0.05, hex_color="1C1D1F")
    lib.deform(lid, lambda v: _hinge(v, -1.9, 4.0, 14))
    for x in (-1.62, 1.62):
        lib.box("Lids", "Plastic", (1.0, 0.1, 0.1), (x, 2.05, 3.95), hex_color="1C1D1F")  # handles
    # base and castors
    lib.box("Base", "DarkMetal", (6.2, 3.0, 0.25), (0, -0.25, 0.55))
    for x in (-2.6, 2.6):
        for y in (-1.3, 0.8):
            lib.box("Base", "DarkMetal", (0.35, 0.5, 0.3), (x, y, 0.38))
            lib.cylinder("Base", "Rubber", 0.24, 0.22, (x, y, 0.24), (0, 90, 0), verts=14)


def _hinge(v, hinge_y, hinge_z, degrees):
    """Rotate a point about an axis along X through (hinge_y, hinge_z) (lifts a lid)."""
    a = math.radians(degrees)
    y, z = v.y - hinge_y, v.z - hinge_z
    return type(v)((v.x, hinge_y + y * math.cos(a) - z * math.sin(a), hinge_z + y * math.sin(a) + z * math.cos(a)))


def barrel():
    """Steel oil drum, 3 tall, with two rolling hoops. ..._Paint so the game can colour it."""
    profile = [
        (0.0, 0.1), (0.92, 0.1), (0.95, 0.0), (1.0, 0.0), (1.0, 0.15), (0.97, 0.2), (0.97, 0.95),
        (1.01, 1.0), (1.01, 1.06), (0.97, 1.11), (0.97, 1.89), (1.01, 1.94), (1.01, 2.0), (0.97, 2.05),
        (0.97, 2.8), (1.0, 2.85), (1.0, 3.0), (0.95, 3.0), (0.92, 2.9), (0.0, 2.9),
    ]
    lib.lathe("Drum", "Paint", profile, 28, (0, 0, 0))
    lib.cylinder("Caps", "Metal", 0.14, 0.08, (0.52, 0.0, 2.93), verts=12)
    lib.cylinder("Caps", "Metal", 0.09, 0.08, (-0.55, 0.15, 2.93), verts=10)
    lib.box("Label", "Plastic", (0.02, 0.9, 0.7), (0.975, 0, 1.5), hex_color="E8E4D8")
    lib.text("Label", "Plastic", "LUBE OIL", 0.17, (0.99, 0, 1.6), rot=(90, 0, 90), depth=0.01, hex_color="2A2A2A")
    lib.text("Label", "Plastic", "208 L", 0.15, (0.99, 0, 1.35), rot=(90, 0, 90), depth=0.01, hex_color="2A2A2A")


def bench():
    """Park bench, 6 long (X): wooden slats on cast-iron frames. You sit facing +Y."""
    wood = "8A5A32"
    for x in (-2.7, 2.7):
        lib.box("Frame", "DarkMetal", (0.22, 0.22, 1.65), (x, 0.85, 0.8), (-8, 0, 0), bevel=0.05)  # front leg
        lib.box("Frame", "DarkMetal", (0.22, 0.22, 3.4), (x, -0.78, 1.65), (14, 0, 0), bevel=0.05)  # back leg
        lib.box("Frame", "DarkMetal", (0.2, 1.9, 0.2), (x, 0.05, 1.5), bevel=0.05)  # seat rail
        lib.box("Frame", "DarkMetal", (0.2, 1.45, 0.16), (x, 0.2, 2.35), bevel=0.05)  # armrest
        lib.box("Frame", "DarkMetal", (0.18, 0.18, 0.85), (x, 0.82, 1.95), bevel=0.05)
        lib.sphere("Frame", "DarkMetal", 0.16, (x, 0.9, 2.38), subdiv=1)
    for i in range(5):
        lib.box("Slats", "Wood", (6.2, 0.3, 0.12), (0, -0.55 + i * 0.35, 1.67), bevel=0.04, hex_color=wood)
    lean = math.radians(14)
    for z in (2.2, 2.6, 3.0):
        y = -0.78 - math.tan(lean) * (z - 1.65) + 0.16
        lib.box("Slats", "Wood", (6.2, 0.12, 0.3), (0, y, z), (14, 0, 0), bevel=0.04, hex_color=wood)
    lib.marker("Front", (0, 1.3, 0.5))


def trash_bin():
    """Street litter bin, about 3.4 tall: green steel slats, a black bag inside, domed lid."""
    green = "2F4A3C"
    lib.cylinder("Bin", "DarkMetal", 1.06, 0.25, (0, 0, 0.125), verts=24)
    lib.cylinder("Bag", "Plastic", 0.86, 2.6, (0, 0, 1.5), verts=20, hex_color="18181A")
    for i in range(18):
        a = 2 * math.pi * i / 18
        lib.box("Bin", "Metal", (0.3, 0.08, 2.55), (math.cos(a) * 0.95, math.sin(a) * 0.95, 1.52), (0, 0, math.degrees(a) + 90), hex_color=green)
    for z in (0.35, 1.5, 2.7):
        lib.lathe("Bin", "Metal", [(0.9, z), (1.03, z), (1.03, z + 0.18), (0.9, z + 0.18), (0.9, z)], 28, (0, 0, 0), hex_color=green)
    lid = lib.lathe("Lid", "Metal", [(0.0, 3.55), (0.45, 3.5), (0.85, 3.3), (1.08, 3.0), (1.08, 2.88), (0.0, 2.88)], 28, (0, 0, 0), hex_color=green)
    lib.boolean(lid, lib.box("cut", "Trim", (1.2, 1.4, 0.36), (0, 1.0, 3.08)))  # opening at the front
    lib.box("Lid", "Plastic", (0.9, 0.06, 0.3), (0, 0.69, 3.35), (-30, 0, 0), hex_color="E8E4D8")


def cone():
    """Traffic cone, about 2.4 tall, with two reflective bands."""
    lib.box("Base", "Rubber", (1.7, 1.7, 0.16), (0, 0, 0.08), bevel=0.06)
    lib.lathe("Cone", "Plastic", [(0.0, 0.16), (0.62, 0.16), (0.6, 0.26), (0.15, 2.32), (0.12, 2.38), (0.0, 2.39)], 24, (0, 0, 0), hex_color="F26B1D")

    def radius(z):
        return 0.6 - 0.45 * (z - 0.26) / 2.06 + 0.012

    for z0, z1 in ((0.95, 1.3), (1.6, 1.85)):
        ring = [(radius(z0), z0), (radius(z1), z1), (radius(z1) - 0.03, z1), (radius(z0) - 0.03, z0), (radius(z0), z0)]
        lib.lathe("Bands", "Plastic", ring, 24, (0, 0, 0), hex_color="F2F2EC")


def hedge():
    """Trimmed box hedge, 18 long (X), 2.6 deep, 3 tall."""
    obj = lib.box("Hedge", "Leaves", (17.6, 2.3, 2.7), (0, 0, 1.45), bevel=0.7, segments=3, hex_color="3F6B2A")
    lib.lumpy(obj, voxel=0.33, amount=0.28, scale=1.3, seed=4)
    lib.box("Stems", "Bark", (16.5, 1.4, 0.4), (0, 0, 0.2))


def fountain():
    """Round park fountain, 16 wide: a stone basin with water and a two-tier middle."""
    stone, dark = "C2BCAE", "9C968A"
    lib.lathe("Basin", "Concrete", [(7.0, 0.0), (8.0, 0.0), (8.0, 1.3), (8.2, 1.35), (8.2, 1.68), (7.85, 1.75), (7.0, 1.75), (7.0, 0.0)], 56, (0, 0, 0), hex_color=stone)
    lib.cylinder("Floor", "Concrete", 7.05, 0.5, (0, 0, 0.25), verts=40, hex_color=dark)
    lib.cylinder("Water", "Water", 7.02, 0.08, (0, 0, 1.25), verts=48, hex_color="4C8FA0")
    lib.lathe("Middle", "Concrete", [(0.0, 0.0), (1.7, 0.0), (1.7, 0.45), (1.15, 0.7), (0.8, 1.3), (0.7, 3.05), (0.95, 3.3), (0.0, 3.3)], 32, (0, 0, 0), hex_color=stone)
    lib.lathe("Middle", "Concrete", [(0.6, 3.2), (2.2, 3.45), (2.95, 3.85), (3.0, 4.02), (2.72, 4.02), (2.1, 3.72), (0.0, 3.64), (0.0, 3.2)], 48, (0, 0, 0), hex_color=stone)
    lib.cylinder("Water", "Water", 2.75, 0.06, (0, 0, 3.92), verts=40, hex_color="4C8FA0")
    lib.lathe("Middle", "Concrete", [(0.0, 3.6), (0.45, 3.6), (0.35, 4.6), (0.9, 5.0), (1.0, 5.15), (0.8, 5.22), (0.3, 5.1), (0.25, 5.6), (0.36, 5.8), (0.0, 6.15)], 32, (0, 0, 0), hex_color=stone)
