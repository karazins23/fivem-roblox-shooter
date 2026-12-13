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
