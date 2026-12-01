# The antique brass (task 129) as a Cycles material, for scene.py and brass_check.py, as
# ROOM_FRAG's window metal has it: the game's brass tile (the export's brass_tile.ppm, from
# room_shell::brass_tile) box-projected by position, its rank sunk and lifted by the wear in the
# vertex colour's g (the material's fraction: 0.5 plus room_shell::WEAR_SPAN times it); the
# model and its levels in brass_model.py.
import os

import bpy
import numpy as np

from brass_model import (DEPOSIT, EDGE, EXPOSED, EXPOSED_POWER, METAL, MOTTLE, ROUGH, RUB, SINK, SPECKLE_DARK,
                         SPECKLE_ROUGH, TARNISH, TILE_M, WEAR_SPAN, level_at)


def tile_image(path):
    # The export's brass_tile.ppm as a Blender picture, linear data.
    name = os.path.basename(path)
    if name in bpy.data.images:
        return bpy.data.images[name]
    raw = open(path, "rb").read()
    head = raw.split(b"\n", 3)
    w, h = (int(x) for x in head[1].split())
    px = np.frombuffer(head[3], np.uint8)[:w * h * 3].reshape(h, w, 3).astype(np.float32) / 255.0
    img = bpy.data.images.new(name, w, h, alpha=False, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    rgba = np.ones((h, w, 4), np.float32)
    rgba[:, :, :3] = px[::-1]
    img.pixels.foreach_set(rgba.ravel())
    img.pack()
    return img

class Nodes:
    def __init__(self, nt):
        self.nt = nt

    def new(self, kind, **kw):
        n = self.nt.nodes.new(kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def link(self, a, b):
        self.nt.links.new(a, b)

    def math(self, op, a, b=None, clamp=False):
        n = self.new("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, x in enumerate((a, b)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                self.link(x, n.inputs[i])
        return n.outputs[0]

    def smooth(self, x, lo, hi):
        n = self.new("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.link(x, n.inputs["Value"])
        n.inputs["From Min"].default_value = lo
        n.inputs["From Max"].default_value = hi
        return n.outputs["Result"]

    def rgb(self, c):
        n = self.new("ShaderNodeRGB")
        n.outputs[0].default_value = (*c, 1.0)
        return n.outputs[0]

    def mix(self, blend, a, b):
        n = self.new("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        pin = {s.identifier: s for s in n.inputs}
        pin["Factor_Float"].default_value = 1.0
        self.link(a, pin["A_Color"])
        if isinstance(b, (int, float)):
            pin["B_Color"].default_value = (b, b, b, 1.0)
        else:
            self.link(b, pin["B_Color"])
        return {s.identifier: s for s in n.outputs}["Result_Color"]

    def scale(self, c, k):
        return self.mix("MULTIPLY", c, k)

    def add(self, a, b):
        return self.mix("ADD", a, b)

    def weighted(self, w, values):
        # sum of w[i] * values[i]: floats
        s = None
        for wi, v in zip(w, values):
            t = self.math("MULTIPLY", wi, v)
            s = t if s is None else self.math("ADD", s, t)
        return s

    def tile(self, path, coords, colour=False):
        if path.endswith(".ppm"):
            img = tile_image(path)
        else:
            img = bpy.data.images.load(path, check_existing=True)
            img.colorspace_settings.name = "sRGB" if colour else "Non-Color"
        n = self.new("ShaderNodeTexImage", projection="BOX", projection_blend=0.3, interpolation="Cubic")
        n.image = img
        self.link(coords, n.inputs["Vector"])
        return n


def coords(N):
    # Object space in metres (the room's object sits at the origin unscaled), a tile 64 mm.
    tc = N.new("ShaderNodeTexCoord")
    m = N.new("ShaderNodeVectorMath", operation="SCALE")
    N.link(tc.outputs["Object"], m.inputs[0])
    m.inputs["Scale"].default_value = 1.0 / TILE_M
    return tc, m.outputs["Vector"]


def micro_bump(N, tile_dir, uv, strength=0.5):
    h = N.tile(os.path.join(tile_dir, "brass_height.png"), uv)
    b = N.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = 0.000008   # 8 µm peak to valley over the height's range
    N.link(h.outputs["Color"], b.inputs["Height"])
    return b.outputs["Normal"]


def handle_relief(N, relief):
    # The doors' handle's relief (task 135; the export's handle_relief.ppm and scene.json's
    # handle_relief), as ROOM_FRAG reads it from the atlas: on the vertices whose uv is past the
    # offset (mm on the escutcheon), the slopes along the uv's u and v turn the normal (a tangent
    # normal map on the uv's tangents), and the height rubs the wear. Returns the normal and the
    # wear to add (0 off the handle).
    path, (uv0, half_x, span, slope, _height, rub) = relief
    uv = N.new("ShaderNodeUVMap")
    sep = N.new("ShaderNodeSeparateXYZ")
    N.link(uv.outputs["UV"], sep.inputs[0])
    on = N.math("GREATER_THAN", sep.outputs[0], 0.5 * uv0)
    u = N.math("DIVIDE", N.math("ADD", N.math("SUBTRACT", sep.outputs[0], uv0), half_x), 2.0 * half_x)
    v = N.math("DIVIDE", N.math("ADD", N.math("SUBTRACT", sep.outputs[1], uv0), 0.5 * span), span)
    at = N.new("ShaderNodeCombineXYZ")
    N.link(u, at.inputs[0])
    N.link(v, at.inputs[1])
    img = N.new("ShaderNodeTexImage", interpolation="Linear", extension="EXTEND")
    img.image = tile_image(path)
    N.link(at.outputs[0], img.inputs["Vector"])
    rgb = N.new("ShaderNodeSeparateColor")
    N.link(img.outputs["Color"], rgb.inputs[0])
    # The picture's bytes as written (Blender keeps a float picture as given, linear data).
    sx = N.math("MULTIPLY", N.math("SUBTRACT", N.math("MULTIPLY", rgb.outputs[0], 255.0 / 127.0), 128.0 / 127.0), slope)
    sy = N.math("MULTIPLY", N.math("SUBTRACT", N.math("MULTIPLY", rgb.outputs[1], 255.0 / 127.0), 128.0 / 127.0), slope)
    h = N.math("SUBTRACT", N.math("MULTIPLY", rgb.outputs[2], 255.0 / 127.0), 128.0 / 127.0)
    # The tangent normal (-sx, -sy, 1), normalised, encoded for the Normal Map node.
    inv = N.math("INVERSE_SQRT", N.math("ADD", N.math("ADD", N.math("MULTIPLY", sx, sx), N.math("MULTIPLY", sy, sy)), 1.0))
    enc = N.new("ShaderNodeCombineColor")
    for i, t in enumerate((N.math("MULTIPLY", sx, -1.0), N.math("MULTIPLY", sy, -1.0), 1.0)):
        c = N.math("MULTIPLY", t, inv) if not isinstance(t, float) else inv
        N.link(N.math("ADD", N.math("MULTIPLY", c, 0.5), 0.5), enc.inputs[i])
    nm = N.new("ShaderNodeNormalMap")
    N.link(enc.outputs[0], nm.inputs["Color"])
    N.link(on, nm.inputs["Strength"])
    return nm.outputs["Normal"], N.math("MULTIPLY", N.math("MULTIPLY", h, rub), on)


def principled(name):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    nt.nodes.clear()
    N = Nodes(nt)
    out = N.new("ShaderNodeOutputMaterial")
    b = N.new("ShaderNodeBsdfPrincipled")
    b.inputs["Specular IOR Level"].default_value = 0.5
    N.link(b.outputs[0], out.inputs["Surface"])
    return m, N, b


def clean_brass(name, micro_dir=None):
    # The control: bare C260 brass, with the concept's micro-finish if given.
    m, N, b = principled(name)
    _, uv = coords(N)
    b.inputs["Base Color"].default_value = (*EXPOSED, 1.0)
    b.inputs["Metallic"].default_value = 1.0
    b.inputs["Roughness"].default_value = ROUGH[0]
    if micro_dir:
        N.link(micro_bump(N, micro_dir, uv), b.inputs["Normal"])
    return m


def flat_metal(name, colour, rough, relief=None):
    # Task 127's metal: one colour (linear), no mottling; the handle's relief if given.
    m, N, b = principled(name)
    b.inputs["Base Color"].default_value = (*colour, 1.0)
    b.inputs["Metallic"].default_value = 1.0
    b.inputs["Roughness"].default_value = rough
    if relief:
        N.link(handle_relief(N, relief)[0], b.inputs["Normal"])
    return m


def antique_brass(name, level, tile_path, mottle=MOTTLE, rough_add=0.0, micro_dir=None, relief=None):
    # level 1 to 5, continuous; mottle how much of the colour's mottling shows; rough_add as
    # the tuner's; micro_dir a folder with brass_height.png for the concept's micro-finish
    # (the game has none: it is under its pixels); relief the doors' handle's (handle_relief).
    exposed_cover, deposit_cover, gain, tint, mean, far, surface = level_at(level)
    m, N, b = principled(name)
    relief_normal, relief_wear = handle_relief(N, relief) if relief else (None, None)
    tc, uv = coords(N)
    t = N.tile(tile_path, uv)
    sep = N.new("ShaderNodeSeparateColor")
    N.link(t.outputs["Color"], sep.inputs[0])
    rank, speckle = sep.outputs[0], sep.outputs[1]
    vc = N.new("ShaderNodeVertexColor", layer_name="Color")
    vsep = N.new("ShaderNodeSeparateColor")
    N.link(vc.outputs["Color"], vsep.inputs[0])
    # The OBJ importer decodes the vertex colour from sRGB: encoded again, the fraction as written
    # (0.07 to 0.45 decoded, above sRGB's linear toe).
    own = N.math("SUBTRACT", N.math("MULTIPLY", N.math("POWER", vsep.outputs[1], 1.0 / 2.4), 1.055), 0.055)
    wear = N.math("DIVIDE", N.math("SUBTRACT", own, 0.5), WEAR_SPAN)
    if relief_wear is not None:
        wear = N.math("ADD", wear, relief_wear)
    wear = N.math("MINIMUM", N.math("MAXIMUM", wear, -1.0), 1.0)
    rub = N.math("MAXIMUM", wear, 0.0)
    rank = N.math("ADD", N.math("SUBTRACT", rank, SINK), N.math("MULTIPLY", N.math("MULTIPLY", rub, rub), RUB), clamp=True)
    deposit = N.math("SUBTRACT", 1.0, N.smooth(rank, deposit_cover - EDGE, deposit_cover + EDGE))
    exposed = N.smooth(rank, 1.0 - exposed_cover - EDGE, 1.0 - exposed_cover + EDGE)
    tarnish = N.math("SUBTRACT", N.math("SUBTRACT", 1.0, deposit), exposed, clamp=True)
    k_exposed = gain ** EXPOSED_POWER
    c = N.add(N.add(N.scale(N.rgb([k_exposed * v for v in EXPOSED]), exposed),
                    N.scale(N.rgb([gain * v * w for v, w in zip(TARNISH, tint)]), tarnish)),
              N.scale(N.rgb([gain * v * w for v, w in zip(DEPOSIT, tint)]), deposit))
    # The pits: darker and rougher.
    c = N.scale(c, N.math("SUBTRACT", 1.0, N.math("MULTIPLY", speckle, SPECKLE_DARK)))
    # The mottling toward the level's mean: a mix of the mean (A) and the mottled colour (B).
    mix = N.new("ShaderNodeMix", data_type="RGBA", blend_type="MIX")
    pin = {s.identifier: s for s in mix.inputs}
    pin["Factor_Float"].default_value = mottle
    pin["A_Color"].default_value = (*mean, 1.0)
    N.link(c, pin["B_Color"])
    colour = {s.identifier: s for s in mix.outputs}["Result_Color"]
    if relief:
        # The handle's keyhole: its cavity (the vertices' occlusion under 0.1, decoded from sRGB
        # by the importer) black as the lock behind it, which the door's face cuts short here.
        lit = N.smooth(vsep.outputs[0], 0.004, 0.02)
        colour = N.scale(colour, lit)
        N.link(N.math("MULTIPLY", lit, 0.5), b.inputs["Specular IOR Level"])
    N.link(colour, b.inputs["Base Color"])
    N.link(N.weighted((exposed, tarnish, deposit), METAL), b.inputs["Metallic"])
    rough = N.math("ADD", N.weighted((exposed, tarnish, deposit), ROUGH), N.math("MULTIPLY", speckle, SPECKLE_ROUGH))
    rough = N.math("SUBTRACT", rough, N.math("MULTIPLY", rub, 0.05))
    rough = N.math("MINIMUM", N.math("MAXIMUM", N.math("ADD", rough, rough_add), 0.05), 1.0)
    N.link(rough, b.inputs["Roughness"])
    if micro_dir:
        N.link(micro_bump(N, micro_dir, uv), b.inputs["Normal"])
    elif relief_normal is not None:
        N.link(relief_normal, b.inputs["Normal"])
    return m
