"""
Guns held in the player's hand. Both are original designs (no real-world model copied).

The barrel points to +Y (the front), up is +Z, and the right side is +X.
Two invisible marker parts tell the game how to hold the gun:
  Grip_Marker    where the palm of the right hand goes
  Muzzle_Marker  the end of the barrel (bullets, tracers and the muzzle flash start here)
The game scales the model so its length matches gunSize in src/shared/Weapons.luau.
"""

import math

import lib

POLYMER = "222326"  # black polymer furniture
TAN = "7A6A50"  # tan polymer magazine
TAN_DARK = "5A4E3B"


def side(piece, mat, outline, width, hex_color=None, bevel=0.0, segments=2, x=0.0):
    """A shape drawn from the side: outline is (y, z) points, `width` thick along X."""
    obj = lib.prism(piece, mat, outline, x - width / 2, x + width / 2, hex_color=hex_color)
    if bevel:
        lib.bevel(obj, bevel, segments=segments, angle=30)
    return obj


def rail(piece, y0, y1, z, width, pitch=0.06, tooth=0.03, base=0.02, height=0.022):
    """A toothed accessory rail on top of z, from y0 to y1."""
    pts = [(y0, z), (y1, z), (y1, z + base)]
    y = y1
    while y - pitch >= y0 - 1e-6:
        pts += [(y, z + base + height), (y - tooth, z + base + height), (y - tooth, z + base), (y - pitch, z + base)]
        y -= pitch
    pts[-1] = (y0, z + base)
    return side(piece, "DarkMetal", pts, width)


def grip_panels(outline, width, inset, hex_color=None, mat="Rubber"):
    """Thin textured panels on both sides of a grip."""
    inner = lib.offset_polygon(outline, inset)
    for sx in (-1, 1):
        x0 = sx * width / 2
        lib.prism("Grip", mat, inner, min(x0, x0 + sx * 0.006), max(x0, x0 + sx * 0.006), hex_color=hex_color)


def rifle():
    """A compact carbine with a red-dot sight, about 3 studs long."""
    # ---- upper receiver with an ejection port on the right
    upper = side("Gun", "DarkMetal", [(-0.46, 0.10), (0.42, 0.10), (0.42, 0.235), (-0.40, 0.235), (-0.46, 0.20)], 0.13, bevel=0.012)
    lib.boolean(upper, lib.box("cut", "Trim", (0.04, 0.21, 0.07), (0.07, 0.07, 0.165)))
    lib.box("Gun", "Metal", (0.012, 0.14, 0.045), (0.052, 0.07, 0.165))  # bolt seen through the port
    lib.box("Gun", "DarkMetal", (0.008, 0.2, 0.05), (0.08, 0.07, 0.115), (0, -40, 0))  # dust cover, open
    lib.box("Gun", "DarkMetal", (0.035, 0.05, 0.06), (0.08, -0.07, 0.175), bevel=0.01)  # brass deflector
    lib.cylinder("Gun", "DarkMetal", 0.026, 0.09, (0.07, -0.29, 0.175), (90, 0, 0), verts=12)  # forward assist
    lib.box("Gun", "DarkMetal", (0.18, 0.035, 0.03), (0, -0.475, 0.215), bevel=0.008)  # charging handle
    lib.box("Gun", "DarkMetal", (0.04, 0.06, 0.028), (0, -0.445, 0.215))

    # ---- lower receiver with the magazine well
    lower_outline = [
        (-0.46, 0.10), (-0.46, 0.03), (-0.40, -0.06), (0.04, -0.06), (0.05, -0.17),
        (0.34, -0.17), (0.35, -0.06), (0.39, 0.04), (0.39, 0.10),
    ]
    lower = side("Gun", "DarkMetal", lower_outline, 0.12, bevel=0.012)
    lib.boolean(lower, lib.box("cut", "Trim", (0.094, 0.2, 0.16), (0, 0.19, -0.2)))
    for x in (-0.061, 0.061):  # takedown pins
        for y in (-0.40, 0.31):
            lib.cylinder("Gun", "Metal", 0.016, 0.012, (x, y, 0.05), (0, 90, 0), verts=10)
    lib.cylinder("Gun", "Metal", 0.022, 0.015, (0.062, 0.02, -0.02), (0, 90, 0), verts=12)  # mag release
    lib.box("Gun", "Metal", (0.012, 0.09, 0.022), (-0.064, -0.23, 0.035), (-20, 0, 0))  # safety lever
    lib.box("Gun", "DarkMetal", (0.012, 0.05, 0.07), (-0.064, 0.0, 0.04))  # bolt catch

    # ---- trigger guard and trigger
    lib.box("Gun", "DarkMetal", (0.055, 0.22, 0.025), (0, -0.05, -0.185), bevel=0.008)
    lib.box("Gun", "DarkMetal", (0.055, 0.025, 0.13), (0, 0.05, -0.125), bevel=0.008)
    side("Gun", "Metal", [(-0.02, -0.06), (0.005, -0.06), (-0.008, -0.1), (-0.032, -0.142), (-0.046, -0.136), (-0.028, -0.1)], 0.02)

    # ---- pistol grip (with rubber side panels)
    grip = [
        (-0.13, -0.05), (-0.155, -0.2), (-0.19, -0.34), (-0.21, -0.445), (-0.335, -0.47),
        (-0.345, -0.44), (-0.33, -0.3), (-0.315, -0.16), (-0.335, -0.09), (-0.31, -0.05),
    ]
    side("Grip", "Plastic", grip, 0.11, POLYMER, bevel=0.028)
    grip_panels([(-0.17, -0.12), (-0.2, -0.3), (-0.22, -0.41), (-0.31, -0.42), (-0.305, -0.25), (-0.295, -0.12)], 0.105, 0.0)
    lib.marker("Grip", (0, -0.235, -0.17))

    # ---- buffer tube and stock
    lib.cylinder("Gun", "DarkMetal", 0.055, 0.32, (0, -0.62, 0.13), (90, 0, 0), verts=16)
    lib.cylinder("Gun", "DarkMetal", 0.072, 0.025, (0, -0.47, 0.13), (90, 0, 0), verts=16)  # end plate
    stock_outline = [
        (-1.25, -0.13), (-1.25, 0.27), (-1.16, 0.30), (-0.70, 0.25), (-0.62, 0.21),
        (-0.62, 0.05), (-0.80, 0.02), (-1.05, -0.05), (-1.16, -0.13),
    ]
    stock = side("Stock", "Plastic", stock_outline, 0.12, POLYMER)
    lib.boolean(stock, lib.prism("cut", "Trim", [(-1.14, -0.05), (-0.99, -0.01), (-0.99, 0.17), (-1.14, 0.21)], -0.2, 0.2))
    lib.bevel(stock, 0.022, segments=2, angle=30)
    lib.box("Stock", "Rubber", (0.125, 0.04, 0.45), (0, -1.27, 0.07), bevel=0.015)  # butt pad
    lib.box("Stock", "DarkMetal", (0.03, 0.13, 0.025), (0, -0.82, 0.005), (-12, 0, 0))  # adjust lever
    lib.cylinder("Stock", "Metal", 0.025, 0.13, (0, -0.72, 0.2), (0, 90, 0), verts=12)  # sling point

    # ---- hollow handguard with slots (you can see the barrel through them)
    w, top, bottom, c = 0.095, 0.235, 0.035, 0.04
    octagon = [(-w + c, bottom), (w - c, bottom), (w, bottom + c), (w, top - c), (w - c, top), (-w + c, top), (-w, top - c), (-w, bottom + c)]
    guard = lib.prism("Gun", "DarkMetal", octagon, 0.40, 1.28, axis="Y")
    lib.boolean(guard, lib.prism("cut", "Trim", lib.offset_polygon(octagon, 0.014), 0.38, 1.3, axis="Y"))
    cutters = []
    for y in (0.53, 0.72, 0.91, 1.10):
        for sx in (-1, 1):
            cutters.append(lib.box("cut", "Trim", (0.06, 0.13, 0.036), (sx * w, y, 0.135)))
        cutters.append(lib.box("cut", "Trim", (0.036, 0.13, 0.06), (0, y, bottom)))
    for cutter in cutters:
        lib.boolean(guard, cutter)
    lib.box("Gun", "DarkMetal", (0.05, 0.07, 0.07), (0, 1.2, 0.0), bevel=0.012)  # hand stop
    rail("Gun", -0.44, 1.27, 0.235, 0.085)

    # ---- barrel, folded front sight and muzzle brake
    lib.cylinder("Gun", "DarkMetal", 0.034, 0.36, (0, 1.44, 0.135), (90, 0, 0), verts=14)
    lib.cylinder("Gun", "DarkMetal", 0.046, 0.08, (0, 1.06, 0.135), (90, 0, 0), verts=14)  # gas block
    lib.box("Gun", "DarkMetal", (0.07, 0.07, 0.035), (0, 1.2, 0.295), bevel=0.008)
    brake = lib.cylinder("Muzzle", "DarkMetal", 0.055, 0.15, (0, 1.685, 0.135), (90, 0, 0), verts=16)
    for y in (1.645, 1.685, 1.725):
        lib.boolean(brake, lib.box("cut", "Trim", (0.14, 0.02, 0.05), (0, y, 0.19)))
    lib.cylinder("Muzzle", "Trim", 0.022, 0.01, (0, 1.761, 0.135), (90, 0, 0), verts=12)  # bore
    lib.marker("Muzzle", (0, 1.77, 0.135))

    # ---- red-dot sight
    lib.box("Optic", "DarkMetal", (0.09, 0.2, 0.05), (0, 0.11, 0.305), bevel=0.01)
    lib.cylinder("Optic", "DarkMetal", 0.025, 0.035, (0.06, 0.11, 0.3), (0, 90, 0), verts=12)  # mount knob
    lib.cylinder("Optic", "DarkMetal", 0.075, 0.2, (0, 0.12, 0.4), (90, 0, 0), verts=24)
    lib.cylinder("Optic", "DarkMetal", 0.084, 0.035, (0, 0.205, 0.4), (90, 0, 0), verts=24)  # sun hood
    lib.cylinder("Optic", "DarkMetal", 0.03, 0.045, (0, 0.12, 0.49), verts=12)  # turrets
    lib.cylinder("Optic", "DarkMetal", 0.03, 0.045, (0.09, 0.12, 0.4), (0, 90, 0), verts=12)
    for y in (0.016, 0.224):
        lib.cylinder("Optic", "Glass", 0.064, 0.008, (0, y, 0.4), (90, 0, 0), verts=24, hex_color="3F7F72")

    # ---- curved magazine (tan) with a base plate
    front = [(0.285 + 0.12 * t * t, -0.05 - 0.55 * t) for t in [i / 6 for i in range(7)]]
    back = [(0.105 + 0.12 * t * t, -0.05 - 0.56 * t) for t in [i / 6 for i in range(7)]]
    mag = side("Mag", "Plastic", front + back[::-1], 0.085, TAN, bevel=0.012)
    for i in range(1, 4):  # grip ribs near the bottom
        t = 0.55 + i * 0.1
        y = 0.105 + 0.12 * t * t + 0.09
        z = -0.05 - 0.555 * t
        for sx in (-1, 1):
            tilt = math.degrees(math.atan(0.24 * t / 0.555))  # square to the curve
            lib.box("Mag", "Plastic", (0.01, 0.15, 0.018), (sx * 0.043, y, z), (tilt, 0, 0), hex_color=TAN_DARK)
    lib.box("Mag", "Plastic", (0.1, 0.21, 0.035), (0, 0.33, -0.62), (4, 0, 0), bevel=0.01, hex_color=TAN_DARK)
    return mag


def pistol():
    """A polymer-frame pistol, about 1.2 studs long."""
    # ---- slide with serrations, an ejection port and sights
    slide = side("Slide", "DarkMetal", [(-0.48, 0.1), (0.62, 0.1), (0.62, 0.27), (0.585, 0.3), (-0.445, 0.3), (-0.48, 0.265)], 0.15, bevel=0.018)
    cutters = []
    for i in range(7):
        y = -0.43 + i * 0.03
        for sx in (-1, 1):
            cutters.append(lib.box("cut", "Trim", (0.016, 0.014, 0.13), (sx * 0.075, y, 0.2), (0, 0, 0)))
    for i in range(4):
        y = 0.4 + i * 0.03
        for sx in (-1, 1):
            cutters.append(lib.box("cut", "Trim", (0.016, 0.014, 0.1), (sx * 0.075, y, 0.21)))
    cutters.append(lib.box("cut", "Trim", (0.1, 0.22, 0.09), (0.045, 0.13, 0.3)))  # ejection port
    for cutter in cutters:
        lib.boolean(slide, cutter)
    lib.box("Slide", "Metal", (0.075, 0.2, 0.05), (0.0, 0.13, 0.255), bevel=0.01)  # barrel hood in the port
    lib.box("Slide", "DarkMetal", (0.13, 0.05, 0.045), (0, -0.42, 0.32), bevel=0.008)  # rear sight
    lib.box("Slide", "DarkMetal", (0.03, 0.04, 0.04), (0, 0.56, 0.32), bevel=0.006)  # front sight
    for x in (-0.035, 0.035):
        lib.box("Slide", "Plastic", (0.016, 0.006, 0.016), (x, -0.394, 0.325), hex_color="F0F0EA")
    lib.box("Slide", "Neon", (0.014, 0.006, 0.014), (0, 0.538, 0.325), hex_color="62FF7E")
    lib.text("Slide", "Metal", "KX-9", 0.06, (-0.0765, 0.14, 0.2), rot=(90, 0, -90), depth=0.004)

    # ---- frame: dust cover, rail, trigger guard, trigger and levers
    side("Frame", "Plastic", [(-0.46, 0.1), (0.6, 0.1), (0.6, 0.03), (0.22, 0.02), (-0.12, 0.02), (-0.46, 0.04)], 0.135, POLYMER, bevel=0.012)
    under_rail = lib.box("Frame", "Plastic", (0.1, 0.27, 0.035), (0, 0.435, 0.003), hex_color=POLYMER)
    for y in (0.36, 0.435, 0.51):
        lib.boolean(under_rail, lib.box("cut", "Trim", (0.12, 0.035, 0.03), (0, y, -0.015)))
    guard = side("Frame", "Plastic", [(-0.12, 0.03), (0.21, 0.03), (0.215, -0.15), (0.175, -0.19), (-0.1, -0.19), (-0.14, -0.1)], 0.1, POLYMER)
    lib.boolean(guard, lib.prism("cut", "Trim", [(-0.08, 0.0), (0.165, 0.0), (0.17, -0.13), (0.145, -0.155), (-0.07, -0.155), (-0.095, -0.08)], -0.2, 0.2))
    lib.bevel(guard, 0.012, segments=2, angle=30)
    side("Frame", "DarkMetal", [(0.02, 0.01), (0.05, 0.01), (0.035, -0.06), (0.02, -0.11), (0.0, -0.105), (0.015, -0.06)], 0.025)
    lib.box("Frame", "DarkMetal", (0.012, 0.15, 0.03), (-0.072, 0.05, 0.085), bevel=0.004)  # slide stop
    lib.box("Frame", "DarkMetal", (0.012, 0.04, 0.03), (-0.072, 0.2, 0.06), bevel=0.004)  # takedown lever

    # ---- grip with a beavertail, textured panels and the magazine base
    grip = [
        (-0.12, 0.03), (-0.15, -0.2), (-0.19, -0.45), (-0.37, -0.47), (-0.36, -0.3),
        (-0.37, -0.1), (-0.4, -0.02), (-0.5, 0.04), (-0.46, 0.08),
    ]
    side("Grip", "Plastic", grip, 0.135, POLYMER, bevel=0.024)
    grip_panels([(-0.17, -0.06), (-0.2, -0.38), (-0.34, -0.4), (-0.34, -0.12)], 0.13, 0.0, hex_color="2C2D30", mat="Plastic")
    lib.box("Grip", "Plastic", (0.14, 0.2, 0.04), (0, -0.28, -0.475), (-6, 0, 0), bevel=0.01, hex_color="18181A")
    lib.marker("Grip", (0, -0.27, -0.16))

    # ---- barrel crown
    lib.cylinder("Muzzle", "Metal", 0.036, 0.02, (0, 0.625, 0.215), (90, 0, 0), verts=16)
    lib.cylinder("Muzzle", "Trim", 0.022, 0.01, (0, 0.636, 0.215), (90, 0, 0), verts=12)
    lib.marker("Muzzle", (0, 0.645, 0.215))
