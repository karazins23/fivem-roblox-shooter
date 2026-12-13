"""
Procedural city buildings. Footprints are about 40 x 40 studs (the game scales each one to
fit its lot). Every side gets windows, because buildings are seen from more than one street.
Front = +Y. Shop names are made up.
"""

import math
import random

import bpy

import lib

FLOOR = 12.0  # upper floor height (a character is about 5.5 studs tall)
GROUND = 15.0  # shop floor height


def _join(objs):
    """Join a list of objects into the first one (used for cutters)."""
    if len(objs) > 1:
        with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs):
            bpy.ops.object.join()
    return objs[0]


def _sides(w, d):
    """For each side: (centre x, centre y, rotation z in degrees, side length)."""
    return [
        (0, d / 2, 0, w),  # front (+Y)
        (w / 2, 0, -90, d),  # right (+X)
        (0, -d / 2, 180, w),  # back
        (-w / 2, 0, 90, d),  # left
    ]


def _place(local_x, local_y, side):
    """Point on a side: local_x along the wall, local_y outwards from the wall."""
    cx, cy, rz, _ = side
    a = math.radians(rz)
    return (cx + local_x * math.cos(a) - local_y * math.sin(a), cy + local_x * math.sin(a) + local_y * math.cos(a))


def window_grid(w, d, z0, floors, floor_h, cols, win_w, win_h, sides=(0, 1, 2, 3), recess=0.6, frame="DarkMetal", sill="Concrete", cross=True):
    """Recessed windows on every floor. Returns the cutter (apply it to the facade)."""
    cutters = []
    for si in sides:
        side = _sides(w, d)[si]
        length = side[3]
        n = cols if si in (0, 2) else max(2, round(cols * d / w))
        step = length / n
        for f in range(floors):
            zc = z0 + f * floor_h + floor_h * 0.5
            for c in range(n):
                lx = -length / 2 + step * (c + 0.5)
                x, y = _place(lx, 0, side)
                rz = side[2]
                cutters.append(lib.box("cut", "Trim", (win_w, recess * 2, win_h), (x, y, zc), (0, 0, rz)))
                gx, gy = _place(lx, -recess + 0.05, side)
                lib.box("Windows", "Window", (win_w, 0.1, win_h), (gx, gy, zc), (0, 0, rz))
                sx_, sy_ = _place(lx, 0.15, side)
                lib.box("Trim", sill, (win_w + 0.8, 0.7, 0.35), (sx_, sy_, zc - win_h / 2 - 0.15), (0, 0, rz))
                if cross:
                    fx, fy = _place(lx, -recess + 0.15, side)
                    lib.box("Frames", frame, (0.2, 0.15, win_h), (fx, fy, zc), (0, 0, rz))
                    lib.box("Frames", frame, (win_w, 0.15, 0.2), (fx, fy, zc + win_h * 0.18), (0, 0, rz))
    return _join(cutters)


def shop_fronts(w, d, names, colours, sides=(0, 1), seed=1):
    """Glass shop fronts on the ground floor with awnings and neon signs."""
    rng = random.Random(seed)
    cutters = []
    k = 0
    for si in sides:
        side = _sides(w, d)[si]
        length = side[3]
        n = 2 if length > 30 else 1
        step = length / n
        rz = side[2]
        for c in range(n):
            lx = -length / 2 + step * (c + 0.5)
            shop_w = step - 4
            name = names[k % len(names)]
            colour = colours[k % len(colours)]
            k += 1
            x, y = _place(lx, 0, side)
            cutters.append(lib.box("cut", "Trim", (shop_w, 2.0, 10.5), (x, y, 5.75), (0, 0, rz)))
            gx, gy = _place(lx, -0.9, side)
            lib.box("Shopfront", "Window", (shop_w, 0.12, 10.5), (gx, gy, 5.75), (0, 0, rz))
            # window frame, door and kick plate
            for fx_ in (-shop_w / 2 + 0.2, shop_w / 2 - 0.2, -shop_w / 6, shop_w / 6):
                px, py = _place(lx + fx_, -0.8, side)
                lib.box("Frames", "DarkMetal", (0.35, 0.3, 10.5), (px, py, 5.75), (0, 0, rz))
            px, py = _place(lx, -0.8, side)
            lib.box("Frames", "DarkMetal", (shop_w, 0.3, 0.35), (px, py, 8.2), (0, 0, rz))
            lib.box("Frames", "DarkMetal", (shop_w, 0.35, 1.2), (px, py, 1.1), (0, 0, rz))
            dx, dy = _place(lx + rng.choice((-1, 1)) * shop_w / 3, -0.7, side)
            lib.box("Frames", "DarkMetal", (4.0, 0.25, 8.0), (dx, dy, 4.5), (0, 0, rz), bevel=0.05)
            # awning: sloped fabric with a valance
            ax, ay = _place(lx, 2.2, side)
            lib.box("Awning", "Fabric", (shop_w, 4.6, 0.25), (ax, ay, 11.6), (-18, 0, rz), hex_color=colour)
            vx, vy = _place(lx, 4.4, side)
            lib.box("Awning", "Fabric", (shop_w, 0.15, 1.0), (vx, vy, 11.1), (0, 0, rz), hex_color=colour)
            # sign board with neon letters
            sx_, sy_ = _place(lx, 0.25, side)
            lib.box("Signs", "Trim", (shop_w * 0.8, 0.4, 2.2), (sx_, sy_, 13.4), (0, 0, rz), bevel=0.1)
            tx, ty = _place(lx, 0.5, side)
            size = min(1.7, shop_w * 0.8 / max(len(name), 4) * 1.6)
            lib.text("Signs", "Neon", name, size, (tx, ty, 13.4), (90, 0, rz + 180), depth=0.2, hex_color=colour)
    return _join(cutters)


def floor_bands(w, d, zs, mat="Concrete", depth=0.5, height=0.6, hex_color=None):
    for z in zs:
        lib.box("Trim", mat, (w + depth * 2, d + depth * 2, height), (0, 0, z), hex_color=hex_color)


def roof_stuff(w, d, top, rng, tank=False):
    # parapet: a ring of low walls with a cap
    t = 1.0
    for x, y, sx, sy in ((0, d / 2 - t / 2, w, t), (0, -d / 2 + t / 2, w, t), (w / 2 - t / 2, 0, t, d), (-w / 2 + t / 2, 0, t, d)):
        lib.box("Trim", "Concrete", (sx + 0.6, sy + 0.6, 0.5), (x, y, top + 2.75))
    for _ in range(rng.randint(2, 4)):  # AC units
        x, y = rng.uniform(-w / 3, w / 3), rng.uniform(-d / 3, d / 3)
        lib.box("Roof", "Metal", (4, 3, 2.4), (x, y, top + 1.2), bevel=0.15)
        lib.cylinder("Roof", "DarkMetal", 1.0, 0.3, (x, y, top + 2.45), verts=16)
    lib.box("Roof", "Concrete", (7, 6, 6), (w / 4, -d / 4, top + 3), bevel=0.1)  # stair hut
    lib.box("Frames", "DarkMetal", (3.5, 0.2, 5), (w / 4, -d / 4 + 3.0, top + 2.6))
    if tank:
        x, y = -w / 4, d / 5
        for lx in (-1.6, 1.6):
            for ly in (-1.6, 1.6):
                lib.box("Roof", "DarkMetal", (0.3, 0.3, 4), (x + lx, y + ly, top + 2))
        lib.cylinder("Roof", "Wood", 2.8, 5, (x, y, top + 6.5), verts=24)
        lib.cylinder("Roof", "DarkMetal", 3.0, 1.2, (x, y, top + 9.4), verts=24, radius2=0.2)


def facade_block(w, d, h, mat, hex_color=None):
    shell = lib.box("Facade", mat, (w, d, h), (0, 0, h / 2), hex_color=hex_color)
    return shell


# -------------------------------------------------------------------------------------------
def storefronts():
    """Three storeys of brick over a row of shops."""
    rng = random.Random(4)
    w, d = 44.0, 40.0
    floors = 2
    top = GROUND + floors * FLOOR
    shell = facade_block(w, d, top + 2.5, "Brick", "8E4B3A")
    lib.boolean(shell, window_grid(w, d, GROUND, floors, FLOOR, 6, 3.6, 6.5))
    lib.boolean(
        shell,
        shop_fronts(w, d, ["NOODLE HOUSE", "24/7 MART", "PHONE FIX", "BARBER"], ["C8283C", "1E8CDC", "28B45A", "F0A01E"]),
    )
    floor_bands(w, d, [GROUND - 0.3] + [GROUND + FLOOR * i for i in range(1, floors)], hex_color=None)
    floor_bands(w, d, [top + 2.2], depth=0.8, height=1.0)  # cornice
    # pilasters at the corners
    for x in (-w / 2, w / 2):
        for y in (-d / 2, d / 2):
            lib.box("Trim", "Concrete", (1.6, 1.6, top + 2.5), (x, y, (top + 2.5) / 2))
    # back side: a fire escape and a plain service door
    for f in range(floors):
        z = GROUND + f * FLOOR - 0.2
        lib.box("FireEscape", "DarkMetal", (14, 3.5, 0.25), (-8, -d / 2 - 1.75, z))
        lib.box("FireEscape", "DarkMetal", (14, 0.15, 3.2), (-8, -d / 2 - 3.45, z + 1.6))
        for x in (-15, -1):
            lib.box("FireEscape", "DarkMetal", (0.15, 3.5, 3.2), (x, -d / 2 - 1.75, z + 1.6))
        lib.box("FireEscape", "DarkMetal", (1.6, 0.2, FLOOR * 1.05), (-3, -d / 2 - 2.5, z - FLOOR / 2 + 0.5), (20, 0, 0))
    lib.box("Frames", "DarkMetal", (4, 0.4, 8), (8, -d / 2, 4))
    roof_stuff(w, d, top, rng, tank=True)


def corner_shop():
    """Two storeys, painted plaster, wraparound shop on the corner."""
    rng = random.Random(9)
    w, d = 40.0, 36.0
    floors = 1
    top = GROUND + floors * FLOOR
    shell = facade_block(w, d, top + 2.5, "Plaster", "D9C7A8")
    lib.boolean(shell, window_grid(w, d, GROUND, floors, FLOOR, 5, 4.0, 6.0, sill="Concrete"))
    lib.boolean(
        shell,
        shop_fronts(w, d, ["PIZZA", "LAUNDRY", "TACOS", "PAWN"], ["E6461E", "3C82DC", "F0C81E", "B43CC8"], sides=(0, 1, 3), seed=5),
    )
    floor_bands(w, d, [GROUND - 0.3], mat="Plaster", hex_color="BFAE90")
    floor_bands(w, d, [top + 2.2], depth=0.7, height=0.9, mat="Plaster", hex_color="BFAE90")
    # a rooftop billboard
    lib.box("Roof", "DarkMetal", (0.4, 0.4, 6), (-6, 0, top + 3))
    lib.box("Roof", "DarkMetal", (0.4, 0.4, 6), (6, 0, top + 3))
    lib.box("Billboard", "Plaster", (18, 0.6, 7), (0, 0.4, top + 8.5), hex_color="F2F2EE")
    lib.text("Billboard", "Neon", "DRIVE SAFE", 2.2, (0, 0.8, top + 8.5), (90, 0, 180), depth=0.2, hex_color="E62828")
    roof_stuff(w, d, top, rng)


def apartments():
    """Six storeys of flats with balconies on the front and back."""
    rng = random.Random(2)
    w, d = 42.0, 38.0
    floors = 6
    base = 4.0  # raised ground floor
    top = base + floors * FLOOR
    shell = facade_block(w, d, top + 2.5, "Concrete", "A7A39A")
    lib.boolean(shell, window_grid(w, d, base, floors, FLOOR, 5, 4.5, 6.5, sides=(1, 3), sill="Concrete"))
    # front and back: balconies with sliding doors
    cutters = []
    for si in (0, 2):
        side = _sides(w, d)[si]
        rz = side[2]
        for f in range(floors):
            z = base + f * FLOOR
            for c in range(4):
                lx = -w / 2 + w / 4 * (c + 0.5)
                x, y = _place(lx, 0, side)
                cutters.append(lib.box("cut", "Trim", (6.5, 1.2, 8.5), (x, y, z + 4.75), (0, 0, rz)))
                gx, gy = _place(lx, -0.5, side)
                lib.box("Windows", "Window", (6.5, 0.1, 8.5), (gx, gy, z + 4.75), (0, 0, rz))
                fx, fy = _place(lx, -0.4, side)
                lib.box("Frames", "DarkMetal", (0.2, 0.15, 8.5), (fx, fy, z + 4.75), (0, 0, rz))
                if f > 0:
                    bx, by = _place(lx, 1.6, side)
                    lib.box("Balconies", "Concrete", (8.5, 3.2, 0.5), (bx, by, z + 0.25), (0, 0, rz))
                    rx, ry = _place(lx, 3.1, side)
                    lib.box("Railings", "Metal", (8.5, 0.12, 0.15), (rx, ry, z + 3.4), (0, 0, rz))
                    lib.box("Railings", "Glass", (8.3, 0.06, 2.6), (rx, ry, z + 1.95), (0, 0, rz))
                    for end in (-4.2, 4.2):
                        ex, ey = _place(lx + end, 1.6, side)
                        lib.box("Railings", "Metal", (0.12, 3.2, 0.15), (ex, ey, z + 3.4), (0, 0, rz))
    lib.boolean(shell, _join(cutters))
    floor_bands(w, d, [base + FLOOR * i for i in range(1, floors)], depth=0.25, height=0.5, mat="Concrete", hex_color="8C877E")
    # entrance with a canopy and steps
    lib.box("Trim", "Concrete", (w + 1, d + 1, base), (0, 0, base / 2), hex_color="6E6A64")
    lib.box("Entrance", "Window", (8, 0.3, 8), (0, d / 2 + 0.5, base + 4))
    lib.box("Frames", "DarkMetal", (8.6, 0.5, 0.5), (0, d / 2 + 0.6, base + 8.1))
    lib.box("Entrance", "Concrete", (12, 6, 0.8), (0, d / 2 + 3, base + 9))
    for i in range(4):
        lib.box("Entrance", "Concrete", (10, 1.2, base - i), (0, d / 2 + 1.1 + 1.2 * i, (base - i) / 2))
    lib.text("Signs", "Neon", "PARKVIEW", 1.0, (0, d / 2 + 6.05, base + 9), (90, 0, 180), depth=0.15, hex_color="F0F0DC")
    floor_bands(w, d, [top + 2.2], depth=0.6, height=0.8)
    roof_stuff(w, d, top, rng, tank=True)


def office_tower():
    """Ten storeys of glass and concrete."""
    rng = random.Random(7)
    w, d = 40.0, 40.0
    floors = 10
    lobby = 16.0
    top = lobby + floors * FLOOR
    lib.box("Facade", "Concrete", (w - 2, d - 2, top + 2.5), (0, 0, (top + 2.5) / 2), hex_color="BEBCB6")
    # curtain wall: a glass band per floor between concrete spandrels, mullions every 4 studs
    for f in range(floors):
        z = lobby + f * FLOOR
        lib.box("Glass", "Window", (w - 1.6, d - 1.6, FLOOR - 2.4), (0, 0, z + 1.2 + (FLOOR - 2.4) / 2))
        lib.box("Trim", "Concrete", (w + 0.4, d + 0.4, 2.4), (0, 0, z + 1.2), hex_color="D8D6D0")
    lib.box("Trim", "Concrete", (w + 0.4, d + 0.4, 2.4), (0, 0, top + 1.2), hex_color="D8D6D0")
    for si in range(4):
        side = _sides(w, d)[si]
        length = side[3]
        for i in range(11):
            lx = -length / 2 + 2 + (length - 4) * i / 10
            x, y = _place(lx, 0.1, side)
            lib.box("Frames", "DarkMetal", (0.35, 0.5, floors * FLOOR), (x, y, lobby + floors * FLOOR / 2), (0, 0, side[2]))
    # lobby: tall glass with columns and a canopy
    lib.box("Glass", "Window", (w - 6, d - 6, lobby), (0, 0, lobby / 2))
    for si in range(4):
        side = _sides(w, d)[si]
        for i in range(5):
            lx = -side[3] / 2 + 1 + (side[3] - 2) * i / 4
            x, y = _place(lx, -0.5, side)
            lib.box("Trim", "Concrete", (2, 2, lobby), (x, y, lobby / 2), (0, 0, side[2]), hex_color="D8D6D0")
    lib.box("Entrance", "DarkMetal", (16, 6, 0.6), (0, d / 2 + 1, lobby - 3), bevel=0.1)
    lib.box("Frames", "DarkMetal", (6, 0.4, 9), (0, d / 2 - 2.8, 4.5))
    lib.text("Signs", "Neon", "MERIDIAN", 1.6, (0, d / 2 + 4.05, lobby - 3), (90, 0, 180), depth=0.15, hex_color="DCEBFF")
    # roof: plant room and an antenna
    lib.box("Roof", "Concrete", (16, 14, 7), (0, 0, top + 3.5), hex_color="9C9A94")
    lib.box("Roof", "Metal", (14, 0.3, 4), (0, -7.2, top + 5))
    lib.cylinder("Roof", "DarkMetal", 0.3, 16, (5, 3, top + 15), verts=8)
    lib.sphere("Roof", "TailLight", 0.5, (5, 3, top + 23.2), subdiv=1)
    roof_stuff(w - 4, d - 4, top, rng)
