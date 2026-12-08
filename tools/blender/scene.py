# The library room in Blender from tools/blender_export.goose's room.obj and scene.json,
# lit as the room's bake takes its light (the sun and the sky through the windows), and
# rendered with Cycles from one of the light tuner's named views. See README.md. By default it
# draws everything the tuner's --light physical draws by default (the season's air, the view
# out, the export's maple); leaving a part out is an opt-out for one comparison.
#
#   Blender -b --python-exit-code 1 --python tools/blender/scene.py -- [--scene build/blender]
#       [--view close] [--out build/blender/close] [--size 960x540] [--samples 512]
#       [--exposure 0] [--textures on|off] [--save-blend] [--wood ours|picks|SPEC.json|off (ours: needs the
#       export's maps, as the room's surfaces; off the maps unfinished)]
#       [--paper physical|look] [--paper-mask engraved|today] [--paper-ground R,G,B,ROUGH]
#       [--paper-gold R,G,B,ROUGH] [--paper-metallic K] [--paper-detail L,P,G,R] [--eye X,Y,Z --at X,Y,Z --fov DEG]
#       [--oak-pieces on|off (with --wood: the panelling's pieces' own tone, thresholds and grime kept after
#       the stain, as the app's ours; on)]
#       [--vertex-colour written|decoded (the panelling's occlusion and tone encoded back as the export wrote
#       them, or as the importer decodes them from sRGB, before 2026-11-27)]
#       [--lace described|sheet|off (room_light's one description of the lace from scene.json, the sheet
#       letting lace_lets through before task 124, or none, for what is behind it)]
#       [--lace-seen as-made|solid|front|back (solid: the camera sees the described lace's cloth whole, its
#       thread's own light, while the light through it stays as made; front or back: of that light only what the
#       thread sends back from the room's side, or on through from the window's)]
#       [--window-metal flat|LEVEL (the export's by default)] [--plan-eye X,Y,Z --plan-at X,Y,Z --fov DEG]   (the tuner's, in place of --view)
#       [--tree-through SHARE (the maple's leaves' light on through the blade, blender_export's --tree; 0.35)]
#       [--sky SEASON|FILE.json|off (the sun and the sky from the season's air, sky_model.py --season run into
#       the scene's sky-SEASON.json at the export's sun height, or sky_model.py's FILE; off the export's sun and
#       one sky colour; autumn)]
#       [--view-out pictures|emit|off (the park through the windows: the lawn, the tree line and the oak as things
#       lit by the sun and sky; emit their pictures as their own light, white 1, for the light on them:
#       outside_table.py's VIEW; pictures)]
#       [--sun-seen on (with --sky: the camera sees the sky model's sun disc; off)]
#       [--caustics on|off (the glazed case's panes' shadow caustics, MNEE, and Cycles' reflective and refractive
#       caustics; on)]
#       [--pano X,Y,H (an equirectangular panorama from that plan point, 2:1, in place of a view: the middle looks
#       along the plan's +y, u 0.75 along +x)]
#
# Writes OUT.png (AgX), OUT.exr (multilayer: the combined light and the diffuse passes),
# OUT-combined.npy (the combined light, float32, rows top down: app_camera.py takes it), and
# OUT-light.png: the diffuse light alone (direct + indirect, no albedo), the room's
# irradiance over pi seen from the view, through the same view transform.
import bpy
import json
import math
import os
import sys
import time

import numpy as np
from mathutils import Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def flags():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    f = {"scene": "build/blender", "view": "close", "out": None, "size": "960x540", "samples": "512",
         "exposure": "0", "textures": "on", "save-blend": None, "device": "gpu", "wood": "ours", "vertex-colour": "written", "oak-pieces": "on",
         "paper": "physical", "paper-mask": "engraved", "paper-ground": None, "paper-gold": None, "paper-metallic": None, "paper-detail": None,
         "eye": None, "at": None, "fov": None,
         "window-metal": None, "lace": "described", "lace-seen": "as-made", "pano": None,
         "sky": "autumn", "sun-seen": "off", "caustics": "on", "sun-take": "0.25", "view-out": "pictures", "leaf": "0.3", "tree-through": "0.35", "lawn": "0.08,0.10,0.035"}
    i = 0
    while i < len(argv):
        name = argv[i][2:]
        if name == "save-blend":
            f[name] = True
            i += 1
            continue
        f[name] = argv[i + 1]
        i += 2
    if f["pano"] and f["size"] == "960x540":
        f["size"] = "1024x512"
    if f["out"] is None:
        f["out"] = os.path.join(f["scene"], f["view"])
    return f


F = flags()
scene_dir = os.path.join(REPO, F["scene"]) if not os.path.isabs(F["scene"]) else F["scene"]
S = json.load(open(os.path.join(scene_dir, "scene.json")))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.wm.obj_import(filepath=os.path.join(scene_dir, "room.obj"), forward_axis="Y", up_axis="Z")


# ---- materials

def node_material(name):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    return m, nt, out


def diffuse(name, color, metallic=0.0, rough=1.0, spec=None):
    # spec: the Principled's Specular IOR Level, 0.5 a dielectric's f0 of 0.04 (the shaders').
    m, nt, out = node_material(name)
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    if spec is None:
        spec = 0.0 if metallic == 0.0 else 0.5
    b.inputs["Specular IOR Level"].default_value = spec
    nt.links.new(b.outputs[0], out.inputs["Surface"])
    return m, nt, b


def coated(m, b, weight, rough):
    # A clear coat over the albedo (the wax, the polish), f0 0.04; the base then matte, as
    # the shaders light the wood under it.
    b.inputs["Specular IOR Level"].default_value = 0.0
    b.inputs["Coat Weight"].default_value = weight
    b.inputs["Coat Roughness"].default_value = rough
    b.inputs["Coat IOR"].default_value = 1.5
    return m


def textured(name, image, scale, gain):
    # An albedo picture stored at a 2.2 gamma (design/materials/README.md), times gain, on
    # the mesh's uv over `scale` (the uv's units a tile).
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(image)
    tex.image.colorspace_settings.name = "Non-Color"
    uv = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0 / scale, 1.0 / scale, 1.0)
    gamma = nt.nodes.new("ShaderNodeGamma")
    gamma.inputs["Gamma"].default_value = 2.2
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    mul.inputs["B"].default_value = (gain, gain, gain, 1.0)
    nt.links.new(uv.outputs["UV"], mp.inputs["Vector"])
    nt.links.new(mp.outputs[0], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Color"], gamma.inputs["Color"])
    nt.links.new(gamma.outputs[0], mul.inputs["A"])
    nt.links.new(mul.outputs["Result"], b.inputs["Base Color"])
    return m


def glass(name, lets):
    # A pane: what it lets through straight on, no refraction, so the sun's shadow rays pass;
    # ROOM_FRAG's reflection over it, 0.6 of Fresnel's (a glass's, 0.04 straight on), sharp.
    m, nt, out = node_material(name)
    t = nt.nodes.new("ShaderNodeBsdfTransparent")
    t.inputs["Color"].default_value = (lets, lets, lets, 1.0)
    g = nt.nodes.new("ShaderNodeBsdfGlossy")
    g.inputs["Roughness"].default_value = 0.0
    fres = nt.nodes.new("ShaderNodeFresnel")
    fres.inputs["IOR"].default_value = 1.5
    k = nt.nodes.new("ShaderNodeMath")
    k.operation = "MULTIPLY"
    k.inputs[1].default_value = 0.6
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(fres.outputs[0], k.inputs[0])
    nt.links.new(k.outputs[0], mix.inputs["Fac"])
    nt.links.new(t.outputs[0], mix.inputs[1])
    nt.links.new(g.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    return m


def lace_described(name, d):
    # The lace as room_light describes it (scene.json's "lace", task 124): its thread covers
    # `density` of the cloth where its mask is 1, more at a slant, 1 - (1 - cover)^(1 / max(|cos|,
    # 0.5)); the rest is open. The thread scatters its albedo diffusely, `through` of it on
    # through the cloth and the rest back. The mask on the uv as LIGHT_FN's lace_place lays it:
    # the field's tile (its first 1024 rows) repeating up the cloth, the hem's strip (its last
    # 384) at the foot; nothing where the mask is under 0.02 or past the hem, as ROOM_FRAG.
    m, nt, out = node_material(name)
    N = Nodes(nt)
    tile = d["tile"]
    uv = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    N.link(uv.outputs["UV"], sep.inputs[0])
    k = N.math("DIVIDE", N.math("SUBTRACT", 0.375 * tile, sep.outputs["Y"]), tile)
    hem = N.math("GREATER_THAN", k, 0.0)
    row = N.math("ADD", N.math("MULTIPLY", hem, N.math("ADD", 1.0, N.math("MINIMUM", k, 0.3745))),
                 N.math("MULTIPLY", N.math("SUBTRACT", 1.0, hem), N.math("FRACT", k)))
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    N.link(N.math("DIVIDE", sep.outputs["X"], tile), comb.inputs[0])
    # The app's rows run down from the image's top; Blender's v up from its bottom.
    N.link(N.math("SUBTRACT", 1.0, N.math("MULTIPLY", row, 1024.0 / 1408.0)), comb.inputs[1])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(REPO, "design/materials/lace_f3.png"), check_existing=True)
    tex.image.colorspace_settings.name = "Non-Color"
    tex.interpolation = "Linear"
    N.link(comb.outputs[0], tex.inputs["Vector"])
    mask = tex.outputs["Color"]
    shown = N.math("MULTIPLY", N.math("GREATER_THAN", mask, 0.02), N.math("LESS_THAN", k, 0.3745))
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    N.link(geo.outputs["Incoming"], dot.inputs[0])
    N.link(geo.outputs["Normal"], dot.inputs[1])
    slant = N.math("DIVIDE", 1.0, N.math("MAXIMUM", N.math("ABSOLUTE", dot.outputs["Value"]), 0.5))
    open_part = N.math("POWER", N.math("SUBTRACT", 1.0, N.math("MULTIPLY", mask, d["density"])), slant)
    thread = N.math("MULTIPLY", N.math("SUBTRACT", 1.0, open_part), shown)
    seen = F["lace-seen"]
    path = nt.nodes.new("ShaderNodeLightPath")
    if seen != "as-made":
        # The thread's own light where the camera sees the cloth, the rest of the light as made.
        thread = N.math("MAXIMUM", thread, path.outputs["Is Camera Ray"])
    a = d["albedo"]
    hole = nt.nodes.new("ShaderNodeBsdfTransparent")
    fwd = nt.nodes.new("ShaderNodeBsdfTranslucent")
    fwd.inputs["Color"].default_value = (*[c * d["through"] for c in a], 1.0)
    back = nt.nodes.new("ShaderNodeBsdfDiffuse")
    back.inputs["Color"].default_value = (*[c * (1.0 - d["through"]) for c in a], 1.0)
    add = nt.nodes.new("ShaderNodeAddShader")
    mix = nt.nodes.new("ShaderNodeMixShader")
    N.link(thread, mix.inputs["Fac"])
    N.link(fwd.outputs[0], add.inputs[0])
    N.link(back.outputs[0], add.inputs[1])
    N.link(hole.outputs[0], mix.inputs[1])
    thread_bsdf = add.outputs[0]
    if seen in ("front", "back"):
        # The camera sees only the light the thread sends back (front) or on through (back).
        cam = nt.nodes.new("ShaderNodeMixShader")
        N.link(path.outputs["Is Camera Ray"], cam.inputs["Fac"])
        N.link(add.outputs[0], cam.inputs[1])
        N.link((back if seen == "front" else fwd).outputs[0], cam.inputs[2])
        thread_bsdf = cam.outputs[0]
    N.link(thread_bsdf, mix.inputs[2])
    N.link(mix.outputs[0], out.inputs["Surface"])
    return m


def lace(name, lets, scatter):
    # The lace as a sheet: `lets` passes straight through its holes; the thread (near white,
    # 0.8) throws `scatter` of what it stops on forward and as much back.
    m, nt, out = node_material(name)
    hole = nt.nodes.new("ShaderNodeBsdfTransparent")
    fwd = nt.nodes.new("ShaderNodeBsdfTranslucent")
    fwd.inputs["Color"].default_value = (scatter, scatter, scatter, 1.0)
    back = nt.nodes.new("ShaderNodeBsdfDiffuse")
    back.inputs["Color"].default_value = (scatter, scatter, scatter, 1.0)
    add = nt.nodes.new("ShaderNodeAddShader")
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.inputs["Fac"].default_value = 1.0 - lets
    nt.links.new(fwd.outputs[0], add.inputs[0])
    nt.links.new(back.outputs[0], add.inputs[1])
    nt.links.new(hole.outputs[0], mix.inputs[1])
    nt.links.new(add.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    return m


def srgb_to_linear(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


LUM = (0.2126, 0.7152, 0.0722)


def map_mean(path):
    # The albedo map's mean luminance in linear light: TABLE_FRAG's last mip.
    img = bpy.data.images.load(path, check_existing=True)
    px = np.asarray(img.pixels[:], np.float32).reshape(-1, 4)[:, :3]
    lin = np.where(px <= 0.04045, px / 12.92, ((px + 0.055) / 1.055) ** 2.4)
    return float((lin.mean(0) * np.array(LUM)).sum())


def table_wood(name, part):
    # The table's wood as TABLE_FRAG draws it from the maps (tools/blender_export.goose
    # --maps), on the uv the export gives (where the shader reads the maps). part: "top"
    # (the top and its edge), "base" (its own wood: base_wood, base_look), "chair" (the
    # base's map darker and less red, CHAIR_WOOD). Under the polish: a coat of strength
    # coat.y, its roughness the map's alpha on the top, coat.x elsewhere.
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    L = nt.links
    alb = nt.nodes.new("ShaderNodeTexImage")
    alb.image = bpy.data.images.load(ALBEDO_MAP, check_existing=True)
    alb.image.colorspace_settings.name = "sRGB"
    alb.image.alpha_mode = "CHANNEL_PACKED"
    alb.interpolation = "Cubic"

    def math(op, a, bb=None):
        n = nt.nodes.new("ShaderNodeMath")
        n.operation = op
        for i, x in enumerate((a, bb)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                L.new(x, n.inputs[i])
        return n.outputs[0]

    def mix_rgb(fac, a, c):
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        n.inputs["Factor"].default_value = fac
        L.new(a, n.inputs["A"])
        L.new(c, n.inputs["B"])
        return n.outputs["Result"]

    def scale_rgb(c, k):
        n = nt.nodes.new("ShaderNodeVectorMath")
        n.operation = "SCALE"
        L.new(c, n.inputs[0])
        if isinstance(k, (int, float)):
            n.inputs["Scale"].default_value = k
        else:
            L.new(k, n.inputs["Scale"])
        return n.outputs[0]

    lum = nt.nodes.new("ShaderNodeRGBToBW")   # the scene's luminance, Rec. 709's
    L.new(alb.outputs["Color"], lum.inputs[0])
    l = lum.outputs[0]
    grey = nt.nodes.new("ShaderNodeCombineColor")
    for i in range(3):
        L.new(l, grey.inputs[i])
    color = alb.outputs["Color"]
    if part == "chair":
        # TABLE_FRAG: mix(vec3(l), albedo, 0.75) * CHAIR_WOOD (0.6).
        color = scale_rgb(mix_rgb(0.75, grey.outputs[0], color), 0.6)
    elif part == "base":
        # TABLE_FRAG's own base: mix(vec3(l), albedo, base_look.w)
        #     * (mean * base_wood.y + (l - mean) * base_wood.z) / l
        bw, bl = G["base_wood"], G["base_look"]
        mean = map_mean(ALBEDO_MAP)
        k = math("DIVIDE", math("ADD", math("MULTIPLY", math("SUBTRACT", l, mean), bw[2]), mean * bw[1]),
                 math("MAXIMUM", l, 1e-4))
        color = scale_rgb(mix_rgb(bl[3], grey.outputs[0], color), k)
    L.new(color, b.inputs["Base Color"])
    coat = G["table_coat"]
    coated(m, b, coat[1], coat[0])       # tables::Table.coat: x the edge's roughness, y strength
    if part != "top":
        return m
    # The top's faces (facing straight up) take the map's roughness (BAKE_FRAG's polish, alpha)
    # and its normal; the edge keeps coat.x and the mesh's normal.
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["True Normal"], sep_n.inputs[0])
    on_top = math("GREATER_THAN", sep_n.outputs["Z"], 0.999)
    rough = nt.nodes.new("ShaderNodeMix")
    rough.data_type = "FLOAT"
    L.new(on_top, rough.inputs["Factor"])
    rough.inputs["A"].default_value = coat[0]
    L.new(alb.outputs["Alpha"], rough.inputs["B"])
    L.new(rough.outputs["Result"], b.inputs["Coat Roughness"])
    table_top_normal(nt, b, coat[2])
    return m


def table_top_normal(nt, b, coat_follow):
    # The top's faces (facing straight up) take the baked normal, the polish following coat_follow
    # of it; the edge keeps the mesh's. The normal map: r and g the normal's x and z over the top
    # seen from above (0.5 flat), along the uv's u and the app's v (the export flips v, so g flips
    # back); its height worked out, as TABLE_FRAG's sqrt(1 - t.t). b holds the wear's patches.
    k = Nodes(nt)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep_n = nt.nodes.new("ShaderNodeSeparateXYZ")
    k.link(geo.outputs["True Normal"], sep_n.inputs[0])
    on_top = k.math("GREATER_THAN", sep_n.outputs["Z"], 0.999)
    nm = nt.nodes.new("ShaderNodeTexImage")
    nm.image = bpy.data.images.load(NORMAL_MAP, check_existing=True)
    nm.image.colorspace_settings.name = "Non-Color"
    nm.image.alpha_mode = "CHANNEL_PACKED"
    nm.interpolation = "Cubic"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    k.link(nm.outputs["Color"], sep.inputs[0])
    for strength, socket in ((1.0, "Normal"), (coat_follow, "Coat Normal")):
        n = k.normal_map(sep.outputs[0], sep.outputs[1], True, strength)
        k.link(k.mix("VECTOR", on_top, geo.outputs["Normal"], n), b.inputs[socket])


class Nodes:
    # A material's node tree with small helpers: maths on sockets or numbers, a picture on
    # the mesh's uv scaled and moved, a vertex colour.
    def __init__(self, nt):
        self.nt = nt

    def link(self, a, b):
        self.nt.links.new(a, b)

    def math(self, op, a, b=None):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation = op
        for i, x in enumerate((a, b)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                self.link(x, n.inputs[i])
        return n.outputs[0]

    def scale_rgb(self, c, k):
        n = self.nt.nodes.new("ShaderNodeVectorMath")
        n.operation = "MULTIPLY"
        self.link(c, n.inputs[0])
        if isinstance(k, (list, tuple)):
            n.inputs[1].default_value = k
        elif isinstance(k, (int, float)):
            n.inputs[1].default_value = (k, k, k)
        else:
            comb = self.nt.nodes.new("ShaderNodeCombineXYZ")
            for i in range(3):
                self.link(k, comb.inputs[i])
            self.link(comb.outputs[0], n.inputs[1])
        return n.outputs[0]

    def mix(self, kind, fac, a, b):
        n = self.nt.nodes.new("ShaderNodeMix")
        n.data_type = kind
        sockets = {"RGBA": ("A", "B", "Result"), "FLOAT": ("A", "B", "Result"), "VECTOR": ("A", "B", "Result")}
        ia, ib, out = sockets[kind]
        ins = [i for i in n.inputs if i.enabled]
        fac_in, a_in, b_in = ins[0], [i for i in ins if i.name == ia][0], [i for i in ins if i.name == ib][0]
        for sock, x in ((fac_in, fac), (a_in, a), (b_in, b)):
            if isinstance(x, (int, float)):
                sock.default_value = x
            elif isinstance(x, (list, tuple)):
                sock.default_value = (*x, 1.0) if kind == "RGBA" else x
            else:
                self.link(x, sock)
        return [o for o in n.outputs if o.enabled and o.name == out][0]

    def picture(self, path, scale, at, colour):
        # The picture at uv * scale + at (the uv in the OBJ's units), repeating.
        tex = self.nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(path, check_existing=True)
        tex.image.colorspace_settings.name = "sRGB" if colour else "Non-Color"
        tex.image.alpha_mode = "CHANNEL_PACKED"
        tex.interpolation = "Cubic"
        uv = self.nt.nodes.new("ShaderNodeTexCoord")
        mp = self.nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (scale[0], scale[1], 1.0)
        mp.inputs["Location"].default_value = (at[0], at[1], 0.0)
        self.link(uv.outputs["UV"], mp.inputs["Vector"])
        self.link(mp.outputs[0], tex.inputs["Vector"])
        return tex

    def vertex_colour(self):
        # The export's vertex colour: r the occlusion, g the piece's own tone.
        a = self.nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Color"
        sep = self.nt.nodes.new("ShaderNodeSeparateColor")
        self.link(a.outputs["Color"], sep.inputs[0])
        if F["vertex-colour"] != "written":
            return sep.outputs[0], sep.outputs[1]
        # The OBJ importer decodes the vertex colour from sRGB: encoded again, as written (the
        # tone's 0.5 arrived as 0.21; brass.py does the same for the wear).
        enc = lambda c: self.math("SUBTRACT", self.math("MULTIPLY", self.math("POWER", c, 1.0 / 2.4), 1.055), 0.055)
        return enc(sep.outputs[0]), enc(sep.outputs[1])

    def normal_map(self, r, g, flip_g, strength=1.0):
        # A tangent normal from slopes stored at 0.5 flat along the uv's u and v (g flipped
        # where the picture's rows run against Blender's v).
        tx = self.math("SUBTRACT", self.math("MULTIPLY", r, 2.0), 1.0)
        ty = self.math("SUBTRACT", self.math("MULTIPLY", g, 2.0), 1.0)
        if flip_g:
            ty = self.math("MULTIPLY", ty, -1.0)
        return self.slopes_normal(tx, ty, strength)

    def slopes_normal(self, tx, ty, strength=1.0):
        # A tangent normal from its slopes along the uv's u and v, its height worked out.
        tz = self.math("SQRT", self.math("MAXIMUM", self.math("SUBTRACT", 1.0, self.math(
            "ADD", self.math("MULTIPLY", tx, tx), self.math("MULTIPLY", ty, ty))), 0.0))
        enc = self.nt.nodes.new("ShaderNodeCombineColor")
        for i, t in enumerate((tx, ty, tz)):
            self.link(self.math("ADD", self.math("MULTIPLY", t, 0.5), 0.5), enc.inputs[i])
        n = self.nt.nodes.new("ShaderNodeNormalMap")
        n.inputs["Strength"].default_value = strength
        self.link(enc.outputs[0], n.inputs["Color"])
        return n.outputs[0]


def floor_maps(name):
    # The floor as --light physical --woods ours lays it (blender_export --maps on), over the uv's
    # rectangle floor_laid: floor_albedo.png stained, its joints rounded, the base's roughness in
    # alpha; floor_normal.png the normal's slopes along u and v in r and g, the wax film's (ROOM_FRAG's
    # n_film) in b and a. The oak matte under the wax, a coat of floor_finish's weight and roughness
    # (room_woods::WOOD_FINISHES) along the film.
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    lo_u, lo_v, su, sv = SF["floor_laid"]
    scale, at = (1.0 / su, 1.0 / sv), (-lo_u / su, -lo_v / sv)
    alb = k.picture(FLOOR_ALBEDO, scale, at, True)
    k.link(alb.outputs["Color"], b.inputs["Base Color"])
    k.link(alb.outputs["Alpha"], b.inputs["Roughness"])
    coated(m, b, *SF["floor_finish"])
    nm = k.picture(FLOOR_NORMAL, scale, at, False)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    k.link(nm.outputs["Color"], sep.inputs[0])
    k.link(k.normal_map(sep.outputs[0], sep.outputs[1], False), b.inputs["Normal"])
    k.link(k.normal_map(sep.outputs[2], nm.outputs["Alpha"], False), b.inputs["Coat Normal"])
    return m


def case_mahogany(name):
    # The glazed case's French-polished mahogany as ROOM_FRAG's mahogany reads its atlas
    # (blender_export --maps on: case_albedo.png, roughness in alpha; case_normal.png, the polish's
    # slopes along the field's u and v): the field's place the uv (world units), each piece's band
    # and tone the vertex colour's g (case_bands); the figured leaves mirrored about their seam
    # every leaf_period, the frame's ribbon tile repeating. Each piece a shade redder or browner,
    # grime where the occlusion falls, under the polish (gloss.case_coat) along the same relief.
    # Left out: the fibres' lean (chatoyance) and mahogany_age's wear, wax, fade and dust.
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    metre, (aw, ah) = SF["metre"], SF["case_atlas"]
    gutter, leaf_top, ribbon, period = SF["case_gutter"], SF["case_leaf_top"], SF["case_ribbon"], SF["leaf_period"]
    frame_band, veneer_band, tone_w = SF["case_bands"]
    ao, own = k.vertex_colour()
    uv = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    k.link(uv.outputs["UV"], sep.inputs[0])
    fx, fy = sep.outputs["X"], sep.outputs["Y"]
    mod = lambda x, y: k.math("FLOORED_MODULO", x, y)
    figured = k.math("GREATER_THAN", own, veneer_band - 0.0005)
    d = k.math("SUBTRACT", mod(k.math("ADD", fx, 0.5 * period), period), 0.5 * period)
    flip = k.math("SUBTRACT", 1.0, k.math("MULTIPLY", k.math("LESS_THAN", d, 0.0), 2.0))
    leaf_u = k.math("DIVIDE", k.math("ADD", gutter, k.math("DIVIDE", k.math("ABSOLUTE", d), metre)), aw)
    leaf_v = k.math("DIVIDE", k.math("ADD", gutter, k.math("DIVIDE", mod(fy, period), metre)), ah)
    frame_u = k.math("DIVIDE", fx, metre * aw)
    frame_v = k.math("DIVIDE", k.math("ADD", leaf_top + gutter, mod(k.math("DIVIDE", fy, metre), ribbon)), ah)
    at = nt.nodes.new("ShaderNodeCombineXYZ")
    k.link(k.mix("FLOAT", figured, frame_u, leaf_u), at.inputs[0])
    # The atlas's rows run down from its top; Blender's v up from its bottom.
    k.link(k.math("SUBTRACT", 1.0, k.mix("FLOAT", figured, frame_v, leaf_v)), at.inputs[1])

    def atlas(path, colour):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(path, check_existing=True)
        t.image.colorspace_settings.name = "sRGB" if colour else "Non-Color"
        t.image.alpha_mode = "CHANNEL_PACKED"
        t.interpolation = "Cubic"
        k.link(at.outputs[0], t.inputs["Vector"])
        return t
    alb, nm = atlas(CASE_ALBEDO, True), atlas(CASE_NORMAL, False)
    tone = k.math("MINIMUM", k.math("MAXIMUM", k.math("DIVIDE", k.math(
        "SUBTRACT", own, k.mix("FLOAT", figured, frame_band, veneer_band)), tone_w), 0.0), 1.0)
    t5 = k.math("SUBTRACT", tone, 0.5)
    shade = nt.nodes.new("ShaderNodeCombineXYZ")
    k.link(k.math("ADD", 1.0, k.math("MULTIPLY", t5, 0.08)), shade.inputs[0])
    shade.inputs[1].default_value = 1.0
    k.link(k.math("SUBTRACT", 1.0, k.math("MULTIPLY", t5, 0.08)), shade.inputs[2])
    color = k.scale_rgb(alb.outputs["Color"], k.math("ADD", 1.0, k.math("MULTIPLY", t5, 0.16)))
    tinted = nt.nodes.new("ShaderNodeVectorMath")
    tinted.operation = "MULTIPLY"
    k.link(color, tinted.inputs[0])
    k.link(shade.outputs[0], tinted.inputs[1])
    step = nt.nodes.new("ShaderNodeMapRange")
    step.interpolation_type = "SMOOTHSTEP"
    step.inputs["From Min"].default_value, step.inputs["From Max"].default_value = 0.5, 1.0
    k.link(ao, step.inputs["Value"])
    k.link(k.scale_rgb(tinted.outputs[0], k.math("ADD", 0.55, k.math("MULTIPLY", step.outputs[0], 0.45))), b.inputs["Base Color"])
    k.link(k.math("ADD", alb.outputs["Alpha"], k.math("MULTIPLY", k.math("SUBTRACT", 1.0, ao), 0.15)), b.inputs["Roughness"])
    ns = nt.nodes.new("ShaderNodeSeparateColor")
    k.link(nm.outputs["Color"], ns.inputs[0])
    tx = k.math("MULTIPLY", k.math("SUBTRACT", k.math("MULTIPLY", ns.outputs[0], 2.0), 1.0), flip)
    ty = k.math("SUBTRACT", k.math("MULTIPLY", ns.outputs[1], 2.0), 1.0)
    relief = k.slopes_normal(tx, ty)
    k.link(relief, b.inputs["Normal"])
    weight, rough = G["case_coat"]
    coated(m, b, weight, min(max(rough, 0.05), 0.6))
    k.link(relief, b.inputs["Coat Normal"])
    return m


def crown_glass(name):
    # The glazed case's panes (case_glass) as real glass: crown glass 3.5 mm thick (the object's
    # Solidify), refracting at 1.52, smooth, letting 0.965 through square on as ROOM_FRAG's
    # CASE_GLASS keeps it (two crossings). Each pane a little wavy and tilted by its own random
    # (the vertex colour's g) as CASE_GLASS draws it: two long waves across the pane, slopes 0.004
    # and 0.0025, and a tilt of up to 0.003 each way, as a height in metres on the bump.
    m, nt, out = node_material(name)
    k = Nodes(nt)
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    through = math.sqrt(0.965)
    b.inputs["Base Color"].default_value = (through, through, through, 1.0)
    b.inputs["Transmission Weight"].default_value = 1.0
    b.inputs["IOR"].default_value = 1.52
    b.inputs["Roughness"].default_value = 0.0
    k.link(b.outputs[0], out.inputs["Surface"])
    _, own = k.vertex_colour()
    ang = k.math("MULTIPLY", own, 2.0 * math.pi)
    c1 = k.math("COSINE", k.math("MULTIPLY", ang, 0.3))
    s1 = k.math("SINE", k.math("MULTIPLY", ang, 0.3))
    # The pane's own place in metres: along the case (y) and up (z); the panes face along x.
    pos = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    k.link(pos.outputs["Object"], sep.inputs[0])
    qy, qz = sep.outputs["Y"], sep.outputs["Z"]
    dot1 = k.math("ADD", k.math("MULTIPLY", qy, c1), k.math("MULTIPLY", qz, s1))
    dot2 = k.math("ADD", k.math("MULTIPLY", qy, k.math("MULTIPLY", s1, -1.0)), k.math("MULTIPLY", qz, c1))
    wave = lambda dq, freq, amp, phase: k.math("MULTIPLY", k.math("SINE", k.math("ADD", k.math("MULTIPLY", dq, freq),
                                                                                    k.math("MULTIPLY", own, phase))), amp / freq)
    tilt_y = k.math("MULTIPLY", k.math("SUBTRACT", k.math("FRACT", k.math("MULTIPLY", own, 7.31)), 0.5), 0.006)
    tilt_z = k.math("MULTIPLY", k.math("SUBTRACT", k.math("FRACT", k.math("MULTIPLY", own, 3.17)), 0.5), 0.006)
    h = k.math("ADD", k.math("ADD", wave(dot1, 23.0, 0.004, 9.0), wave(dot2, 37.0, 0.0025, 5.0)),
               k.math("ADD", k.math("MULTIPLY", qy, tilt_y), k.math("MULTIPLY", qz, tilt_z)))
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value, bump.inputs["Strength"].default_value = 1.0, 1.0
    k.link(h, bump.inputs["Height"])
    k.link(bump.outputs["Normal"], b.inputs["Normal"])
    return m


def table_image(name, rows):
    # A row of colours (sRGB, as given) as a picture one texel high, read at its texels' middles.
    img = bpy.data.images.new(name, len(rows), 1, alpha=False, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.array([[*c, 1.0] for c in rows], np.float32).ravel())
    img.pack()
    return img


def book_spines(name):
    # The books as ROOM_FRAG colours them (model3d::books): each book's code in the vertex colour's
    # g (its material's fraction, book_fade.z steps): the cover (32), the label (4), ink rather than
    # gilt, the fade. On the spine (uv's u from 0) the atlas (books_atlas.png: r the tone, g the gilt
    # or ink, b the label, a the wear) mixes the label over the cover, the tone, the wear rubbed
    # lighter, the gilt or ink over all, in sRGB; the boards' sides (v -1) the cover at 0.8; the page
    # edges (v -2, -3 sprinkled) the label table's last two. Faded toward a dull brown, the gilt less.
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    fade_show, fade_step, codes = SF["book_fade"]
    _, own = k.vertex_colour()
    code = k.math("FLOOR", k.math("MULTIPLY", own, codes))   # books::material: (code + 0.5) / CODES
    cover_i = k.math("FLOORED_MODULO", code, 32.0)
    label_i = k.math("FLOORED_MODULO", k.math("FLOOR", k.math("DIVIDE", code, 32.0)), 4.0)
    ink = k.math("FLOORED_MODULO", k.math("FLOOR", k.math("DIVIDE", code, 128.0)), 2.0)
    fade = k.math("MULTIPLY", k.math("FLOOR", k.math("DIVIDE", code, 256.0)), fade_step * fade_show)
    covers, labels = table_image("book_cover", SF["book_cover"]), table_image("book_label", SF["book_label"])

    def row(img, i, n):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        t.interpolation = "Closest"
        t.extension = "EXTEND"
        at = nt.nodes.new("ShaderNodeCombineXYZ")
        k.link(k.math("DIVIDE", k.math("ADD", i, 0.5), float(n)), at.inputs[0])
        at.inputs[1].default_value = 0.5
        k.link(at.outputs[0], t.inputs["Vector"])
        return t.outputs["Color"]
    cover = row(covers, cover_i, 32)
    uv = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    k.link(uv.outputs["UV"], sep.inputs[0])
    u, v = sep.outputs["X"], sep.outputs["Y"]
    # The atlas's rows run down from its top; Blender's v up from its bottom.
    at = nt.nodes.new("ShaderNodeCombineXYZ")
    k.link(u, at.inputs[0])
    k.link(k.math("SUBTRACT", 1.0, v), at.inputs[1])
    atlas = nt.nodes.new("ShaderNodeTexImage")
    atlas.image = bpy.data.images.load(os.path.join(REPO, "design/materials/books_atlas.png"), check_existing=True)
    atlas.image.colorspace_settings.name = "Non-Color"
    atlas.image.alpha_mode = "CHANNEL_PACKED"
    atlas.interpolation = "Linear"
    k.link(at.outputs[0], atlas.inputs["Vector"])
    ms = nt.nodes.new("ShaderNodeSeparateColor")
    k.link(atlas.outputs["Color"], ms.inputs[0])
    mr, mg, mb, ma = ms.outputs[0], ms.outputs[1], ms.outputs[2], atlas.outputs["Alpha"]
    c = k.mix("RGBA", mb, cover, row(labels, label_i, 8))
    c = k.scale_rgb(c, k.math("ADD", 0.4, mr))
    worn = nt.nodes.new("ShaderNodeVectorMath")
    worn.operation = "ADD"
    k.link(k.scale_rgb(c, 0.75), worn.inputs[0])
    worn.inputs[1].default_value = (0.105, 0.0825, 0.06)
    c = k.mix("RGBA", k.math("MULTIPLY", ma, 0.6), c, worn.outputs[0])
    gilt = k.scale_rgb(row(labels, k.math("ADD", 4.0, ink), 8), k.math("ADD", 0.85, k.math("MULTIPLY", mr, 0.3)))
    spine_c = k.mix("RGBA", mg, c, gilt)
    spine_rough = k.math("ADD", k.mix("FLOAT", mg, 0.62, k.mix("FLOAT", ink, 0.38, 0.75)), k.math("MULTIPLY", ma, 0.12))
    spine_metal = k.math("MULTIPLY", k.math("SUBTRACT", 1.0, ink), k.math("MULTIPLY", mg, 0.8))
    spine = k.math("GREATER_THAN", u, -0.0001)
    side = k.math("GREATER_THAN", v, -1.5)
    edges = k.mix("RGBA", k.math("LESS_THAN", v, -2.5), row(labels, 6.0, 8), row(labels, 7.0, 8))
    other_c = k.mix("RGBA", side, edges, k.scale_rgb(cover, 0.8))
    col = k.mix("RGBA", spine, other_c, spine_c)
    g = k.math("MULTIPLY", mg, spine)
    lum = nt.nodes.new("ShaderNodeVectorMath")
    lum.operation = "DOT_PRODUCT"
    k.link(col, lum.inputs[0])
    lum.inputs[1].default_value = (0.3, 0.59, 0.11)
    dull = nt.nodes.new("ShaderNodeVectorMath")
    dull.operation = "ADD"
    k.link(k.scale_rgb(lum.outputs["Value"], [1.08, 0.98, 0.82]), dull.inputs[0])
    dull.inputs[1].default_value = (0.06, 0.06, 0.06)
    col = k.mix("RGBA", k.math("MULTIPLY", fade, k.math("SUBTRACT", 1.0, k.math("MULTIPLY", g, 0.6))), col, dull.outputs[0])
    clamp = nt.nodes.new("ShaderNodeMix")   # clamp(c, 0, 1): a mix with its result clamped
    clamp.data_type = "RGBA"
    clamp.clamp_result = True
    clamp.inputs["Factor"].default_value = 0.0
    k.link(col, clamp.inputs["A"])
    gamma = nt.nodes.new("ShaderNodeGamma")   # the shaders' srgb(): a 2.2 power
    gamma.inputs["Gamma"].default_value = 2.2
    k.link(clamp.outputs["Result"], gamma.inputs["Color"])
    k.link(gamma.outputs[0], b.inputs["Base Color"])
    other_rough = k.mix("FLOAT", side, 0.85, 0.65)
    k.link(k.mix("FLOAT", spine, other_rough, spine_rough), b.inputs["Roughness"])
    k.link(k.math("MULTIPLY", spine_metal, spine), b.inputs["Metallic"])
    return m


def oak_panels(name):
    # The panelling as ROOM_FRAG draws it: the oak's field (wall_albedo.png, roughness in
    # alpha; wall_normal.png, its slopes along u and v) a tile of wall_field on the uv, the
    # picture's rows down v; each piece its own tone, a threshold paler and smoother, grime
    # where the occlusion falls (the vertex colour).
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    f = SF["wall_field"]
    alb = k.picture(WALL_ALBEDO, (1.0 / f, -1.0 / f), (0.0, 0.0), True)
    ao, own = k.vertex_colour()
    color = k.scale_rgb(alb.outputs["Color"], k.math("ADD", 1.0, k.math("MULTIPLY", k.math("SUBTRACT", own, 0.5), SF["oak_tone"])))
    sill = k.math("GREATER_THAN", own, 0.925)
    color = k.mix("RGBA", sill, color, k.scale_rgb(color, SF["threshold"]))
    rough = k.math("MULTIPLY", alb.outputs["Alpha"], k.math("SUBTRACT", 1.0, k.math("MULTIPLY", sill, 0.2)))
    # mix(0.55, 1, smoothstep(0.5, 1, ao))
    step = nt.nodes.new("ShaderNodeMapRange")
    step.interpolation_type = "SMOOTHSTEP"
    step.inputs["From Min"].default_value = 0.5
    step.inputs["From Max"].default_value = 1.0
    k.link(ao, step.inputs["Value"])
    grime = k.math("ADD", SF["oak_grime"], k.math("MULTIPLY", step.outputs[0], 1.0 - SF["oak_grime"]))
    k.link(k.scale_rgb(color, grime), b.inputs["Base Color"])
    rough = k.math("ADD", rough, k.math("MULTIPLY", k.math("SUBTRACT", 1.0, ao), 0.15))
    k.link(rough, b.inputs["Roughness"])
    nm = k.picture(WALL_NORMAL, (1.0 / f, -1.0 / f), (0.0, 0.0), False)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    k.link(nm.outputs["Color"], sep.inputs[0])
    k.link(k.normal_map(sep.outputs[0], sep.outputs[1], True), b.inputs["Normal"])
    # The varnish: a clear coat at the oak's roughness, following a quarter of the grain's
    # relief (ROOM_FRAG's PHYSICAL_COAT), the oak under it matte.
    coated(m, b, 1.0, 0.0)
    k.link(rough, b.inputs["Coat Roughness"])
    k.link(k.normal_map(sep.outputs[0], sep.outputs[1], True, 0.25), b.inputs["Coat Normal"])
    return m


def wallpaper(name):
    # The wallpaper as ROOM_FRAG draws it: its mask (design/materials/wallpaper_mask.png) a
    # tile of paper_tile on the uv, from the ground to the gold print in linear light, their
    # roughness likewise.
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    t = SF["paper_tile"]
    mask = k.picture(PAPER_MASK, (1.0 / t, 1.0 / t), (0.0, 0.0), False)
    ground, gold = SF["paper_ground"], SF["paper_gold"]
    mm = nt.nodes.new("ShaderNodeSeparateColor")
    k.link(mask.outputs["Color"], mm.inputs[0])
    mk = mm.outputs[0]
    k.link(k.mix("RGBA", mk, srgb_to_linear(ground[:3]), srgb_to_linear(gold[:3])), b.inputs["Base Color"])
    k.link(k.mix("FLOAT", mk, ground[3], gold[3]), b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.5
    return m


# --paper physical (the default; look the paper before task 122's): the wallpaper as the app
# draws it under --light physical (ROOM_FRAG's paper under PHYSICAL_COAT and paper_close; the
# light tuner's PHYSICAL_PAPER_GROUND, _GOLD, _METALLIC and _DETAIL): a matte distemper ground
# that reflects nothing, and a warm ochre-binder print dusted with rough bronze powder (metallic
# share PAPER_METALLIC). Its mask the engraved one, as the app's under --light physical
# (--paper-mask today the plain one). --paper-ground and --paper-gold: sRGB and roughness;
# --paper-metallic K (0 pure matte ochre to 1 pure metal); --paper-detail LINES,POWDER,GRAIN,RELIEF
# as the tuner's (0,0,0,0 the flat print). Cycles needs no fade with distance: its samples average
# the detail over a pixel.
PAPER_GROUND = [0.226, 0.207, 0.261, 0.66]
PAPER_GOLD = [0.63, 0.54, 0.38, 0.60]
PAPER_METALLIC = 0.25
PAPER_TARNISH = [0.8, 0.68, 0.5]
PAPER_FINE = 6.0
PRINT_RELIEF, GRAIN_RELIEF = 40e-6, 20e-6


def floor_hash(x, y):
    # surfaces::floor_hash, in float32 as the app's.
    f = lambda v: v - np.floor(v)
    a, b = f(x * np.float32(0.1031)), f(y * np.float32(0.1031))
    d = a * (b + np.float32(33.33)) + b * (a + np.float32(33.33)) + a * (a + np.float32(33.33))
    return f((a + d + b + d) * (a + d))


def paper_grain(side):
    # render3d::paper_grain over the whole tile: three value noises 2, 4 and 8 texels a cell.
    y, x = np.mgrid[0:side, 0:side].astype(np.float32)

    def noise(cell, seed):
        cells = side // cell
        fx, fy = (x + 0.5) / cell, (y + 0.5) / cell
        ix, iy = np.floor(fx), np.floor(fy)
        ux, uy = (fx - ix) ** 2 * (3 - 2 * (fx - ix)), (fy - iy) ** 2 * (3 - 2 * (fy - iy))
        i0, j0 = ix.astype(int) % cells, iy.astype(int) % cells
        i1, j1 = ((i0 + 1) % cells).astype(np.float32) + seed, ((j0 + 1) % cells).astype(np.float32) + seed
        i0, j0 = i0.astype(np.float32) + seed, j0.astype(np.float32) + seed
        a, b, c, d = floor_hash(i0, j0), floor_hash(i1, j0), floor_hash(i0, j1), floor_hash(i1, j1)
        low = a + (b - a) * ux
        return low + (c + (d - c) * ux - low) * uy
    return 0.5 + 0.9 * (noise(2, 0.0) - 0.5) + 0.7 * (noise(4, 11.0) - 0.5) + 0.5 * (noise(8, 23.0) - 0.5)


def paper_texture():
    # One float picture: r the mask, g the grain, b the mask blurred about as its mip 1.5
    # (ROOM_FRAG's `wide`: a tileable 3-texel box twice), sampled linearly so the outline's
    # cut at 0.4 falls between texels.
    img = bpy.data.images.load(PAPER_MASK_PHYSICAL, check_existing=True)
    side = img.size[0]
    m = np.asarray(img.pixels[:], np.float32).reshape(side, side, 4)[:, :, 0]
    wide = m
    for _ in range(2):
        for ax in (0, 1):
            wide = (np.roll(wide, -1, ax) + wide + np.roll(wide, 1, ax)) / 3.0
    rgba = np.ones((side, side, 4), np.float32)
    rgba[:, :, 0], rgba[:, :, 1], rgba[:, :, 2] = m, np.clip(paper_grain(side), 0, 1), wide
    out = bpy.data.images.new("paper_detail", side, side, alpha=False, float_buffer=True)
    out.colorspace_settings.name = "Non-Color"
    out.pixels.foreach_set(rgba.ravel())
    out.pack()
    return out


def wallpaper_physical(name):
    m_, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    t = SF["paper_tile"]
    ground, gold = PAPER_GROUND_SET, PAPER_GOLD_SET
    dx, dy, dz, dw = PAPER_DETAIL_SET
    pic = paper_texture()

    def sample(scale, at):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = pic
        tex.interpolation = "Linear"
        uv = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (scale / t, scale / t, 1.0)
        mp.inputs["Location"].default_value = (at, at, 0.0)
        k.link(uv.outputs["UV"], mp.inputs["Vector"])
        k.link(mp.outputs[0], tex.inputs["Vector"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        k.link(tex.outputs["Color"], sep.inputs[0])
        return sep.outputs

    def smooth(x, lo, hi):
        n = nt.nodes.new("ShaderNodeMapRange")
        n.interpolation_type = "SMOOTHSTEP"
        n.inputs["From Min"].default_value, n.inputs["From Max"].default_value = lo, hi
        k.link(x, n.inputs["Value"])
        return n.outputs[0]

    def clamp(x, lo, hi):
        return k.math("MINIMUM", k.math("MAXIMUM", x, lo), hi)

    def rgb(c):
        return list(srgb_to_linear(c[:3]))

    s = sample(1.0, 0.0)
    m, wide = s[0], s[2]
    coarse = k.math("SUBTRACT", s[1], 0.5)
    fine = k.math("SUBTRACT", sample(PAPER_FINE, 0.37)[1], 0.5)
    # The print's outline cut sharp at 0.4, its lines deepened about 0.85 away from it.
    tone = k.mix("FLOAT", smooth(wide, 0.45, 0.75), 0.8, clamp(k.math("ADD", 0.85, k.math("MULTIPLY", 2.2, k.math("SUBTRACT", m, 0.85))), 0.15, 1.0))
    mottle = k.mix("FLOAT", smooth(wide, 0.1, 0.3), k.math("MINIMUM", m, 0.08), 0.03)
    ink = k.mix("FLOAT", dx, m, k.math("MAXIMUM", k.math("MULTIPLY", smooth(m, 0.38, 0.42), tone), mottle))
    # The powder: uneven, tarnished in the low patches, burnished to flecks on the tops.
    tarnish = k.math("MULTIPLY", clamp(k.math("MULTIPLY", coarse, -2.0), 0.0, 1.0), 0.2 * dy)
    burnish = k.math("MULTIPLY", smooth(fine, 0.33, 0.45), dy)
    gl = rgb(gold)
    pr = k.scale_rgb(k.mix("RGBA", tarnish, (1.0, 1.0, 1.0), PAPER_TARNISH), k.math("ADD", 1.0, k.math("MULTIPLY", dy, k.math("ADD", k.math("MULTIPLY", coarse, 0.1), k.math("MULTIPLY", fine, 0.2)))))
    pr = k.scale_rgb(pr, gl)
    pr = k.mix("RGBA", burnish, pr, [min(1.6 * c, 1.0) for c in gl])
    # The ground: its mottle and grain, a few pale flecks.
    fleck = k.math("MULTIPLY", smooth(fine, 0.4, 0.48), dz)
    gk = k.math("ADD", 1.0, k.math("ADD", k.math("MULTIPLY", dz, k.math("ADD", k.math("MULTIPLY", fine, 0.35), k.math("MULTIPLY", coarse, 0.45))), k.math("MULTIPLY", fleck, 0.5)))
    gr = k.scale_rgb(gk, rgb(ground))
    k.link(k.mix("RGBA", ink, gr, pr), b.inputs["Base Color"])
    pr_rough = k.math("ADD", gold[3], k.math("MULTIPLY", dy, k.math("ADD", k.math("SUBTRACT", k.math("MULTIPLY", tarnish, 0.15), k.math("MULTIPLY", burnish, 0.08)), clamp(k.math("MULTIPLY", fine, -0.3), -0.05, 0.15))))
    k.link(k.mix("FLOAT", ink, ground[3], pr_rough), b.inputs["Roughness"])
    k.link(k.math("MULTIPLY", ink, PAPER_METALLIC_SET), b.inputs["Metallic"])
    b.inputs["Specular IOR Level"].default_value = 0.0   # the ground and binder reflect nothing
    # The relief in metres: the print on the paper, the grain under both.
    if dw > 0.0 or dz > 0.0:
        h = k.math("ADD", k.math("MULTIPLY", m, dw * PRINT_RELIEF), k.math("MULTIPLY", fine, dz * GRAIN_RELIEF * 2.0))
        bu = nt.nodes.new("ShaderNodeBump")
        bu.inputs["Distance"].default_value, bu.inputs["Strength"].default_value = 1.0, 1.0
        k.link(h, bu.inputs["Height"])
        k.link(bu.outputs["Normal"], b.inputs["Normal"])
    return m_


nums = lambda v, d: [float(x) for x in v.split(",")] if v else d
PAPER_GROUND_SET = nums(F["paper-ground"], PAPER_GROUND)
PAPER_GOLD_SET = nums(F["paper-gold"], PAPER_GOLD)
PAPER_METALLIC_SET = float(F["paper-metallic"]) if F["paper-metallic"] else PAPER_METALLIC
PAPER_DETAIL_SET = nums(F["paper-detail"], [1.0, 1.0, 1.0, 1.0])
A = S["albedo"]
G = S["gloss"]
SF = S.get("surfaces", {})
table = A["table"]
lum = 0.2126 * table[0] + 0.7152 * table[1] + 0.0722 * table[2]
# TABLE_FRAG's chairs' wood: the base's albedo a quarter toward grey, times CHAIR_WOOD.
chair_wood = [0.6 * (0.25 * lum + 0.75 * c) for c in table]
BRAID = [0.38, 0.29, 0.15]
MAHOGANY = [0.075, 0.024, 0.012]   # ROOM_FRAG's MAHOGANY: the case's atlas's mean, without the maps
# The pictures' means in linear light (tapestry 0.8 × its mean, TABLE_FRAG's CHAIR_CLOTH).
TAPESTRY_MEAN = [0.8 * c for c in (0.5159, 0.3405, 0.2105)]
RUG_MEAN = [0.1573, 0.0754, 0.0495]
ALBEDO_MAP = os.path.join(scene_dir, "table_albedo.png")
NORMAL_MAP = os.path.join(scene_dir, "table_normal.png")
FLOOR_ALBEDO = os.path.join(scene_dir, "floor_albedo.png")
FLOOR_NORMAL = os.path.join(scene_dir, "floor_normal.png")
CASE_ALBEDO = os.path.join(scene_dir, "case_albedo.png")
CASE_NORMAL = os.path.join(scene_dir, "case_normal.png")
WALL_ALBEDO = os.path.join(scene_dir, "wall_albedo.png")
WALL_NORMAL = os.path.join(scene_dir, "wall_normal.png")
PAPER_MASK = os.path.join(REPO, "design/materials/wallpaper_mask.png")
PAPER_MASK_PHYSICAL = (PAPER_MASK if F["paper-mask"] == "today"
                       else os.path.join(REPO, "design/materials/wallpaper_engraved.png"))
textures = F["textures"] == "on"
maps = textures and os.path.exists(ALBEDO_MAP) and os.path.exists(NORMAL_MAP)
if textures and not maps:
    print("no table maps in", scene_dir, "(blender_export --maps on): the table flat")
room_maps = (textures and "floor_finish" in SF
             and all(os.path.exists(p) for p in (FLOOR_ALBEDO, FLOOR_NORMAL, WALL_ALBEDO, WALL_NORMAL)))
if textures and not room_maps:
    print("no room maps in", scene_dir, "(blender_export --maps on): the floor, oak and paper flat")
case_maps = room_maps and "case_atlas" in SF and os.path.exists(CASE_ALBEDO) and os.path.exists(CASE_NORMAL)


def wood(name, color, part):
    # The table's wood: its maps, or with --textures off (or no maps) its mean albedo,
    # matte, for the light alone.
    if maps:
        return table_wood(name, part)
    if not textures:
        return diffuse(name, color)[0]
    m, nt, b = diffuse(name, color)
    return coated(m, b, G["table_coat"][1], G["table_coat"][0])


def gloss(name, color, rough, spec=0.5):
    # A dielectric at f0 0.04 and the shader's roughness; matte with --textures off.
    if not textures:
        return diffuse(name, color)[0]
    return diffuse(name, color, rough=rough, spec=spec)[0]


def floor_wax(name, color):
    # The floor's wax: ROOM_FRAG's mirror over it (rooms::Room.planar: x its strength, its
    # roughness the oak's times y), one layer; the oak's own sheen (FLOOR_OAK.base.w) left out.
    m, nt, b = diffuse(name, color, rough=G["floor_rough"])
    return coated(m, b, G["floor_wax"], G["floor_wax_rough"]) if textures else m


# ---- --wood SPEC.json: the oak panels, the table and chairs, and the floor as finished woods
# (build/notes/wood-materials/): each surface's picture, ours (the maps above) or a downloaded
# texture at its physical size, optionally stained to three sRGB anchors by its luminance (the
# grain kept), under a Principled base and a clear coat. SPEC: {"oak"|"table"|"floor": {"tex":
# DIR (from the repository's root if relative) or "ours", "mm": its side, "turn": 90, "anchors":
# [3 hex] or null, "rough": [lo, hi], "coat": [weight, roughness], "bump": [distance, strength],
# "spec": the base's Specular IOR Level (0 if left out: the wood matte under its coat, as the
# app's coat model and coated() take it; the docx's 0.5 gave a second, rough reflection), "coat_bump":
# the share of the bump the coat follows (0 if left out: the coat flat)}}. --wood ours and
# --wood picks: tools/blender/woods/ours.json and picks.json, the app's --woods ours and picks.

def finished_wood(name, w, ours_map, ours_uv):
    m, nt, b = diffuse(name, (0.5, 0.5, 0.5))
    k = Nodes(nt)
    if w["tex"] == "ours":
        col = k.picture(ours_map, *ours_uv, True)
        rough_src, height = col.outputs["Alpha"], None
        lo, hi = map_percentiles(ours_map)
    else:
        w = dict(w, tex=os.path.join(REPO, w["tex"]))
        mm = w["mm"] / 1000.0
        if name == "oak":
            uv = nt.nodes.new("ShaderNodeTexCoord")
            mp = nt.nodes.new("ShaderNodeMapping")
            mp.inputs["Scale"].default_value = (1.0 / (SF["metre"] * mm),) * 3
            mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(w.get("turn", 0)))
            k.link(uv.outputs["UV"], mp.inputs["Vector"])
        else:
            uv = nt.nodes.new("ShaderNodeTexCoord")
            mp = nt.nodes.new("ShaderNodeMapping")
            mp.inputs["Scale"].default_value = (1.0 / mm,) * 3
            mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(w.get("turn", 0)))
            k.link(uv.outputs["Object"], mp.inputs["Vector"])

        def tex(f, colour):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(os.path.join(w["tex"], f), check_existing=True)
            t.image.colorspace_settings.name = "sRGB" if colour else "Non-Color"
            if name != "oak":
                t.projection = "BOX"
                t.projection_blend = 0.15
            k.link(mp.outputs[0], t.inputs["Vector"])
            return t
        files = os.listdir(w["tex"])
        pick = lambda stem: next(f for f in files if f.startswith(stem))
        col = tex(pick("diff"), True)
        rough_src = tex(pick("rough"), False).outputs["Color"]
        height = tex(pick("disp"), False).outputs["Color"]
        lo, hi = map_percentiles(os.path.join(w["tex"], pick("diff")))
    color = col.outputs["Color"]
    if w.get("anchors"):
        bw = nt.nodes.new("ShaderNodeRGBToBW")
        k.link(color, bw.inputs[0])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = lo, hi
        k.link(bw.outputs[0], mr.inputs["Value"])
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        e = ramp.color_ramp.elements
        hexes = [srgb_to_linear([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]) for h in w["anchors"]]
        e[0].position, e[0].color = 0.0, (*hexes[0], 1.0)
        e[1].position, e[1].color = 1.0, (*hexes[2], 1.0)
        e.new(0.5).color = (*hexes[1], 1.0)
        k.link(mr.outputs[0], ramp.inputs["Fac"])
        color = ramp.outputs["Color"]
    rr = nt.nodes.new("ShaderNodeMapRange")
    rr.inputs["To Min"].default_value, rr.inputs["To Max"].default_value = w["rough"]
    k.link(rough_src, rr.inputs["Value"])
    rough = rr.outputs[0]
    if name == "oak" and F["oak-pieces"] == "on":
        # The panelling's pieces after the stain, as the app's ours keeps them (ROOM_FRAG): each
        # its own tone, the thresholds paler and smoother, grime where the occlusion falls.
        ao, own = k.vertex_colour()
        color = k.scale_rgb(color, k.math("ADD", 1.0, k.math("MULTIPLY", k.math("SUBTRACT", own, 0.5), SF["oak_tone"])))
        sill = k.math("GREATER_THAN", own, 0.925)
        color = k.mix("RGBA", sill, color, k.scale_rgb(color, SF["threshold"]))
        rough = k.math("MULTIPLY", rough, k.math("SUBTRACT", 1.0, k.math("MULTIPLY", sill, 0.2)))
        step = nt.nodes.new("ShaderNodeMapRange")
        step.interpolation_type = "SMOOTHSTEP"
        step.inputs["From Min"].default_value = 0.5
        step.inputs["From Max"].default_value = 1.0
        k.link(ao, step.inputs["Value"])
        color = k.scale_rgb(color, k.math("ADD", SF["oak_grime"], k.math("MULTIPLY", step.outputs[0], 1.0 - SF["oak_grime"])))
    k.link(color, b.inputs["Base Color"])
    k.link(rough, b.inputs["Roughness"])
    if height is not None:
        bu = nt.nodes.new("ShaderNodeBump")
        bu.inputs["Distance"].default_value, bu.inputs["Strength"].default_value = w["bump"]
        k.link(height, bu.inputs["Height"])
        k.link(bu.outputs["Normal"], b.inputs["Normal"])
        if w.get("coat_bump"):
            cb = nt.nodes.new("ShaderNodeBump")
            cb.inputs["Distance"].default_value = w["bump"][0]
            cb.inputs["Strength"].default_value = w["bump"][1] * w["coat_bump"]
            k.link(height, cb.inputs["Height"])
            k.link(cb.outputs["Normal"], b.inputs["Coat Normal"])
    elif name == "oak":
        # Our oak keeps its field's normal (wall_normal.png), the varnish following a quarter of it
        # (ROOM_FRAG's PHYSICAL_COAT), as oak_panels.
        nm = k.picture(WALL_NORMAL, *ours_uv, False)
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        k.link(nm.outputs["Color"], sep.inputs[0])
        k.link(k.normal_map(sep.outputs[0], sep.outputs[1], True), b.inputs["Normal"])
        k.link(k.normal_map(sep.outputs[0], sep.outputs[1], True, 0.25), b.inputs["Coat Normal"])
    elif name == "table_top":
        # Our table's top keeps its baked normal, the polish following tables::Table.coat.z of it.
        table_top_normal(nt, b, G["table_coat"][2])
    b.inputs["Specular IOR Level"].default_value = w.get("spec", 0.0)
    b.inputs["IOR"].default_value = 1.5
    b.inputs["Coat Weight"].default_value, b.inputs["Coat Roughness"].default_value = w["coat"]
    b.inputs["Coat IOR"].default_value = 1.5
    return m


def map_percentiles(path):
    # The picture's luminance at its 5th and 95th percentiles, linear (the stain's range).
    im = bpy.data.images.load(path, check_existing=True)
    px = np.array(im.pixels[:]).reshape(-1, 4)[::97, :3]
    px = np.where(px <= 0.04045, px / 12.92, ((px + 0.055) / 1.055) ** 2.4)
    y = px @ [0.2126, 0.7152, 0.0722]
    return float(np.percentile(y, 5)), float(np.percentile(y, 95))


def painted_wood(name, colour, rough, tile_path, relief):
    # Painted joinery (task 136): box-projected paint_tile.ppm (R/G slopes, B broad tone/sheen),
    # driving subtle albedo variation, satin roughness variation, and brush/grain normal relief.
    # The paint's gloss as gloss()'s, f0 0.04 (ROOM_FRAG's): Specular IOR Level 0 left it matt.
    m, _, b = diffuse(name, colour, rough=rough, spec=0.5)
    N, L = m.node_tree.nodes, m.node_tree.links
    tile_m, slope_rad, strength = relief
    tc = N.new("ShaderNodeTexCoord")
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0 / tile_m, 1.0 / tile_m, 1.0 / tile_m)
    L.new(tc.outputs["Object"], mp.inputs["Vector"])
    tex = N.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tile_path, check_existing=True)
    tex.image.colorspace_settings.name = "Non-Color"
    tex.projection = "BOX"
    tex.projection_blend = 0.15
    L.new(mp.outputs["Vector"], tex.inputs["Vector"])
    sep = N.new("ShaderNodeSeparateColor")
    L.new(tex.outputs["Color"], sep.inputs["Color"])
    # Broad tone variation (±3% linear reflectance from B channel)
    sub = N.new("ShaderNodeMath"); sub.operation = "SUBTRACT"; sub.inputs[1].default_value = 0.5
    L.new(sep.outputs["Blue"], sub.inputs[0])
    mul_c = N.new("ShaderNodeMath"); mul_c.operation = "MULTIPLY"; mul_c.inputs[1].default_value = 0.06
    L.new(sub.outputs["Value"], mul_c.inputs[0])
    add_c = N.new("ShaderNodeMath"); add_c.operation = "ADD"; add_c.inputs[1].default_value = 1.0
    L.new(mul_c.outputs["Value"], add_c.inputs[0])
    mix_c = N.new("ShaderNodeMix"); mix_c.data_type = "RGBA"; mix_c.blend_type = "MULTIPLY"
    mix_c.inputs["Factor"].default_value = 1.0
    mix_c.inputs["A"].default_value = (*colour, 1.0)
    comb_c = N.new("ShaderNodeCombineColor")
    L.new(add_c.outputs["Value"], comb_c.inputs["Red"])
    L.new(add_c.outputs["Value"], comb_c.inputs["Green"])
    L.new(add_c.outputs["Value"], comb_c.inputs["Blue"])
    L.new(comb_c.outputs["Color"], mix_c.inputs["B"])
    L.new(mix_c.outputs["Result"], b.inputs["Base Color"])
    # Roughness variation (±0.055 from B channel)
    mul_r = N.new("ShaderNodeMath"); mul_r.operation = "MULTIPLY"; mul_r.inputs[1].default_value = 0.11 * strength
    L.new(sub.outputs["Value"], mul_r.inputs[0])
    add_r = N.new("ShaderNodeMath"); add_r.operation = "ADD"; add_r.inputs[1].default_value = rough
    add_r.use_clamp = True
    L.new(mul_r.outputs["Value"], add_r.inputs[0])
    L.new(add_r.outputs["Value"], b.inputs["Roughness"])
    # Normal relief from R/G slopes (tangent-space normal map approximation from R/G)
    comb_n = N.new("ShaderNodeCombineColor")
    L.new(sep.outputs["Red"], comb_n.inputs["Red"])
    L.new(sep.outputs["Green"], comb_n.inputs["Green"])
    comb_n.inputs["Blue"].default_value = 1.0
    nm = N.new("ShaderNodeNormalMap")
    nm.space = "TANGENT"
    nm.inputs["Strength"].default_value = slope_rad * strength * 2.0
    L.new(comb_n.outputs["Color"], nm.inputs["Color"])
    L.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m


brass = G["brass"]
paint_tile_path = os.path.join(scene_dir, "paint_tile.ppm")
paint_mat = (painted_wood("paint", A["paint"], G["paint_rough"], paint_tile_path, G["paint_relief"])
             if "paint_relief" in G and os.path.exists(paint_tile_path)
             else gloss("paint", A["paint"], G["paint_rough"]))
mats = {
    "floor": floor_maps("floor") if room_maps else floor_wax("floor", A["floor"]),
    "oak": oak_panels("oak") if room_maps else gloss("oak", A["oak"], G["oak_rough"]),   # WALL_OAK.base.w
    "paper": ((wallpaper_physical("paper") if F["paper"] == "physical" else wallpaper("paper")) if room_maps
              else gloss("paper", A["paper"], G["paper_rough"])),   # LOOK.paper.w
    "stone": gloss("stone", A["stone"], G["stone_rough"]),            # LOOK.stone.w
    "plaster": gloss("plaster", A["plaster"], G["plaster_rough"]),    # LOOK.plaster_shade.w, _light.w
    "ceiling": gloss("ceiling", A["ceiling"], G["ceiling_rough"]),    # LOOK.ceiling_shade.w, _light.w
    "paint": paint_mat,                                               # LOOK.paint_quiet.x, the doors'
    # The books' spines from the atlas (book_spines); without it (--textures off or an older
    # export) CASE_ALBEDO, the cases' fronts with the shelves' shadows in, the books alone a guess
    # half again lighter, their cloth 0.65 rough.
    "books": (book_spines("books") if textures and "book_cover" in SF
              else gloss("books", [1.5 * c for c in A["books"]], 0.65)),
    "stove_tile": gloss("stove_tile", A["stove_tile"], 0.08),          # ROOM_FRAG's STOVE_ROUGH, the glaze
    # LOOK.brass: its colour at normal incidence (sRGB) and roughness.
    "brass": diffuse("brass", srgb_to_linear(brass[:3]), metallic=1.0, rough=brass[3])[0],
    # room_shell::WINDOW_METAL: the windows' hardware, as LOOK.brass.
    "window_metal": diffuse("window_metal", srgb_to_linear(G["window_metal"][:3]), metallic=1.0, rough=G["window_metal"][3])[0],
    "cord": diffuse("cord", (0.30, 0.16, 0.07))[0],
    "glass": glass("glass", 0.92),
    "case_glass": crown_glass("case_glass") if textures else glass("case_glass", 0.965),
    # MAHOGANY, ROOM_FRAG's atlas's mean, under the polish, without the maps.
    "case_wood": case_mahogany("case_wood") if case_maps else gloss("case_wood", MAHOGANY, G.get("case_coat", [1.0, 0.08])[1]),
    "lace": (lace_described("lace", S["lace"]) if F["lace"] == "described" and "lace" in S
             else lace("lace", 1.0, 0.0) if F["lace"] == "off"
             else lace("lace", S["lace_lets"], 0.4)),
    "table_top": wood("table_top", table, "top"),
    "table_base": wood("table_base", table, "base"),
    "chair_wood": wood("chair_wood", chair_wood, "chair"),
    "chair_seat": (textured("chair_seat", os.path.join(REPO, "design/materials/tapestry.png"), 7.3152, 0.8)
                   if textures else diffuse("chair_seat", TAPESTRY_MEAN)[0]),
    "chair_trim": diffuse("chair_trim", [0.85 * c for c in BRAID])[0],
    "rug": (textured("rug", os.path.join(REPO, "design/materials/rug.png"), 1.0, 1.0)
            if textures else diffuse("rug", RUG_MEAN)[0]),
}
look = G.get("window_metal_look", [0.0, 0.5, 0.0, 0.3])
# The doors' handle's relief map (task 135), on the window metal as ROOM_FRAG has it.
handle_relief = ((os.path.join(scene_dir, "handle_relief.ppm"), G["handle_relief"])
                 if "handle_relief" in G and os.path.exists(os.path.join(scene_dir, "handle_relief.ppm")) else None)
if F["window-metal"] is not None:
    look = [0.0 if F["window-metal"] == "flat" else float(F["window-metal"])] + look[1:]
if look[0] >= 1.0:
    # Task 129's antique brass as ROOM_FRAG has it (the tuner's --window-metal, which the export
    # writes): its level, mottling and roughness; the panes' share is the game's own (Cycles sees them).
    sys.path.insert(0, os.path.dirname(__file__))
    import brass
    mats["window_metal"] = brass.antique_brass("window_metal", look[0], os.path.join(scene_dir, "brass_tile.ppm"),
                                               mottle=look[1], rough_add=look[2], relief=handle_relief)
elif handle_relief:
    sys.path.insert(0, os.path.dirname(__file__))
    import brass
    mats["window_metal"] = brass.flat_metal("window_metal", srgb_to_linear(G["window_metal"][:3]), G["window_metal"][3],
                                            relief=handle_relief)
# --wood ours (the default) needs the maps; without them (blender_export --maps off, or
# --textures off) the woods stay flat, as the rest.
if F["wood"] == "ours" and not (room_maps and maps):
    if textures:
        print("no maps in", scene_dir, "(blender_export --maps on): --wood ours left out")
elif F["wood"] != "off":
    spec = F["wood"]
    if spec in ("ours", "picks"):
        spec = os.path.join(REPO, "tools/blender/woods", spec + ".json")
    WOOD = json.load(open(spec))
    f = SF["wall_field"]
    lo_u, lo_v, su, sv = SF["floor_laid"]
    if "oak" in WOOD:
        mats["oak"] = finished_wood("oak", WOOD["oak"], WALL_ALBEDO, ((1.0 / f, -1.0 / f), (0.0, 0.0)))
    # Our floor (its tex "ours") is the export's as the app finishes it (floor_maps), stained already.
    if "floor" in WOOD and not (WOOD["floor"]["tex"] == "ours" and room_maps):
        mats["floor"] = finished_wood("floor", WOOD["floor"], FLOOR_ALBEDO, ((1.0 / su, 1.0 / sv), (-lo_u / su, -lo_v / sv)))
    if "table" in WOOD:
        for part in ("table_top", "table_base", "chair_wood"):
            mats[part] = finished_wood(part, WOOD["table"], ALBEDO_MAP, ((1.0, 1.0), (0.0, 0.0)))


# The maple outside (blender_export --tree on): the bark as TREE_WOOD_FRAG's BARK, matte; the
# leaves the atlas's colour (leaf_atlas.png, sRGB, at the leaves' mean tint) times each leaf's
# own over it (the vertex colour, halved), cut where the outline's alpha is under a half as
# TREE_LEAF_FRAG cuts it, and --tree-through of their light on through the blade (a physical
# leaf's, about 0.3 to 0.4 of it: published leaf transmittance), both sides alike.
def tree_leaves(name):
    m, nt, out = node_material(name)
    n = Nodes(nt)
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.join(scene_dir, "leaf_atlas.png"))
    t.image.alpha_mode = "CHANNEL_PACKED"
    t.interpolation = "Linear"
    t.extension = "CLIP"
    a = nt.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Color"
    tint = n.scale_rgb(a.outputs["Color"], [2.0, 2.0, 2.0])
    colour = nt.nodes.new("ShaderNodeVectorMath")
    colour.operation = "MULTIPLY"
    n.link(t.outputs["Color"], colour.inputs[0])
    n.link(tint, colour.inputs[1])
    d = nt.nodes.new("ShaderNodeBsdfDiffuse")
    tr = nt.nodes.new("ShaderNodeBsdfTranslucent")
    n.link(colour.outputs[0], d.inputs["Color"])
    n.link(colour.outputs[0], tr.inputs["Color"])
    mix = nt.nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = float(F["tree-through"])
    n.link(d.outputs[0], mix.inputs[1])
    n.link(tr.outputs[0], mix.inputs[2])
    clear = nt.nodes.new("ShaderNodeBsdfTransparent")
    cut = nt.nodes.new("ShaderNodeMixShader")
    n.link(n.math("GREATER_THAN", t.outputs["Alpha"], 0.5), cut.inputs[0])
    n.link(clear.outputs[0], cut.inputs[1])
    n.link(mix.outputs[0], cut.inputs[2])
    n.link(cut.outputs[0], out.inputs["Surface"])
    return m


mats["tree_wood"] = diffuse("tree_wood", (0.16, 0.14, 0.12))[0]
if os.path.exists(os.path.join(scene_dir, "leaf_atlas.png")):
    mats["tree_leaves"] = tree_leaves("tree_leaves")
for ob in scene.objects:
    if ob.type != "MESH":
        continue
    name = ob.name.split(".")[0]
    m = mats.get(name)
    if m is None:
        print("no material for", ob.name)
        m = diffuse(name, (0.5, 0.5, 0.5))[0]
    ob.data.materials.clear()
    ob.data.materials.append(m)
    # The lace sheets hang in thin layers; let the panes and lace through for shadows.
    if name in ("glass", "lace"):
        ob.visible_shadow = True
    if name == "case_glass" and textures:
        # The panes as made are one face each: real glass needs its thickness. Flat, without
        # the OBJ's normals, or the rim's corners bend each pane's normals into a lens.
        if ob.data.has_custom_normals:
            with bpy.context.temp_override(object=ob, active_object=ob):
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
        ob.data.shade_flat()
        solid = ob.modifiers.new("thickness", "SOLIDIFY")
        solid.thickness = 0.0035
        solid.offset = 0.0
        solid.use_even_offset = True


def caustics_flag(holder, name):
    # Shadow caustics' (MNEE's) flags, where this Blender has them (3.2 on, on .cycles).
    settings = getattr(holder, "cycles", None)
    if settings is not None and hasattr(settings, name):
        setattr(settings, name, True)
    else:
        print("no", name, "on", holder.name, "in Blender", bpy.app.version_string)


# --caustics on (the default): the case's panes cast shadow caustics (MNEE) onto the floor, the
# books and the case's own wood, from the sun and the sky (caustics_flag below), and Cycles keeps
# its reflective and refractive caustics on (the render's settings).
CAUSTICS = F["caustics"] == "on" and textures
if CAUSTICS:
    for ob in scene.objects:
        name = ob.name.split(".")[0]
        if name == "case_glass":
            caustics_flag(ob, "is_caustics_caster")
        elif name in ("floor", "books", "case_wood"):
            caustics_flag(ob, "is_caustics_receiver")


# ---- the box: the shell is made for rasterising and has gaps the sun and sky would leak
# through; a closed box round it, black, open only at the windows' outer openings.

def blocker():
    import bmesh
    room = [o for o in scene.objects if not o.name.startswith("tree_")]   # the maple outside is not the room's
    lo = Vector((min(o.bound_box[i][0] + o.location.x for o in room for i in range(8)) - 1.0,
                 min(o.bound_box[i][1] + o.location.y for o in room for i in range(8)) - 1.0, -0.5))
    hi = Vector((max(o.bound_box[i][0] + o.location.x for o in room for i in range(8)) + 1.0,
                 S["window_wall_outer_y"] + 0.01, S["ceiling"] + 1.0))
    W = S["windows"]
    holes = sorted((x - 0.5 * W["width"], x + 0.5 * W["width"]) for x in W["x"])
    quads = []

    def quad(a, b, c, d):
        quads.append((Vector(a), Vector(b), Vector(c), Vector(d)))

    x0, y0, z0 = lo
    x1, y1, z1 = hi
    quad((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0))   # under
    quad((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))   # over
    quad((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1))   # the hall's side
    quad((x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1))
    quad((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1))
    # The window wall's outer face with its three openings.
    sill, top = W["sill"], W["top"]
    quad((x0, y1, z0), (x1, y1, z0), (x1, y1, sill), (x0, y1, sill))
    quad((x0, y1, top), (x1, y1, top), (x1, y1, z1), (x0, y1, z1))
    edges = [x0] + [e for h in holes for e in h] + [x1]
    for i in range(0, len(edges), 2):
        quad((edges[i], y1, sill), (edges[i + 1], y1, sill), (edges[i + 1], y1, top), (edges[i], y1, top))
    me = bpy.data.meshes.new("box")
    bm = bmesh.new()
    for q in quads:
        bm.faces.new([bm.verts.new(v) for v in q])
    bm.to_mesh(me)
    ob = bpy.data.objects.new("box", me)
    scene.collection.objects.link(ob)
    ob.data.materials.append(diffuse("box", (0.0, 0.0, 0.0))[0])
    ob.visible_camera = False


blocker()


# ---- light

sun_dir = Vector(S["sun_toward"]).normalized()
E = S["sun_irradiance"]
peak = max(E)
sun = bpy.data.lights.new("sun", "SUN")
sun.energy = peak               # W/m², irradiance on a plane facing it, as the shaders' sun.light
sun.color = [c / peak for c in E]
sun.angle = math.radians(0.53)
sun_ob = bpy.data.objects.new("sun", sun)
scene.collection.objects.link(sun_ob)
sun_ob.rotation_euler = sun_dir.to_track_quat("Z", "Y").to_euler()   # its -Z along the light

world = bpy.data.worlds.new("sky")
bg = world.node_tree.nodes["Background"]
sky = [c * S["sky_gain"] for c in S["sky_radiance"]]
bg.inputs["Color"].default_value = (*sky, 1.0)
bg.inputs["Strength"].default_value = 1.0
scene.world = world
if CAUSTICS:
    caustics_flag(sun, "is_caustics_light")
    caustics_flag(world, "is_caustics_light")

# --sky: sky_model.py's sun and sky for one air (its haze, aerosol), in place of the export's
# sun and plain sky; a season's made here from seasons_air.json at the export's sun height (two
# seconds). The units: the model's clear sun (aerosol 1) is put at the app's clear sun, the
# export's over --sun-take's strength (0.25 by default, the export's).
if F["sky"] != "off":
    sky_file = F["sky"]
    if not sky_file.endswith(".json"):
        import subprocess
        sky_file = os.path.join(scene_dir, "sky-" + F["sky"] + ".json")
        subprocess.run([bpy.app.binary_path, "-b", "--python-exit-code", "1", "--python",
                        os.path.join(REPO, "tools", "blender", "sky_model.py"), "--", "--season", F["sky"],
                        "--elevation", str(math.degrees(math.asin(sun_dir.z))), "--out", sky_file],
                       check=True, stdout=subprocess.DEVNULL)
    M = json.load(open(os.path.join(REPO, sky_file)))
    lum = lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    units = lum(E) / float(F["sun-take"]) / lum(M["clear_sun"])
    Es = [c * units for c in M["sun"]]
    sun.energy = max(Es)
    sun.color = [c / max(Es) for c in Es]
    tex = world.node_tree.nodes.new("ShaderNodeTexSky")
    tex.sky_type = "MULTIPLE_SCATTERING"
    tex.sun_disc = False
    tex.sun_elevation = math.asin(sun_dir.z)
    tex.sun_rotation = math.atan2(sun_dir.x, sun_dir.y)   # sky_model.py: 0 along +y, positive toward +x
    tex.altitude = 100.0
    tex.air_density, tex.aerosol_density, tex.ozone_density = M["air"], M["aerosol"], M["ozone"]
    world.node_tree.links.new(tex.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = units
    print("sky model: aerosol", M["aerosol"], "units", units, "sun", Es)
    # --sun-seen on: the camera sees the model's sun disc; everything else is lit by the lamp.
    if F["sun-seen"] == "on":
        wn = world.node_tree.nodes
        disc = wn.new("ShaderNodeTexSky")
        for k in ("sky_type", "sun_elevation", "sun_rotation", "altitude", "air_density", "aerosol_density", "ozone_density"):
            setattr(disc, k, getattr(tex, k))
        disc.sun_disc = True
        bg2 = wn.new("ShaderNodeBackground")
        bg2.inputs["Strength"].default_value = units
        world.node_tree.links.new(disc.outputs["Color"], bg2.inputs["Color"])
        path = wn.new("ShaderNodeLightPath")
        mix = wn.new("ShaderNodeMixShader")
        wout = [n for n in wn if n.type == "OUTPUT_WORLD"][0]
        seen = wn.new("ShaderNodeMath")   # through the panes the camera's ray is a transmission ray
        seen.operation = "MAXIMUM"
        world.node_tree.links.new(path.outputs["Is Camera Ray"], seen.inputs[0])
        world.node_tree.links.new(path.outputs["Is Transmission Ray"], seen.inputs[1])
        world.node_tree.links.new(seen.outputs[0], mix.inputs[0])
        world.node_tree.links.new(bg.outputs[0], mix.inputs[1])
        world.node_tree.links.new(bg2.outputs[0], mix.inputs[2])
        world.node_tree.links.new(mix.outputs[0], wout.inputs["Surface"])

# --view-out pictures: the app's view out (model3d::view_out) as things lit by the sun and sky,
# not pictures of light: the lawn a metre under the floor, the tree line on its cylinder 110 m
# round the middle window, the oak's card 70 m out, their pictures as albedo (sRGB decoded),
# each leaf --leaf of its light through to the back (a translucent share).
if F["view-out"] in ("pictures", "emit"):
    W_ = S["windows"]
    cx, cy = W_["x"][1], S["window_wall_outer_y"]
    lawn_z = -1.0

    def toward(theta):   # theta degrees right of straight out (+y), in the export's x, y
        a = math.radians(theta)
        return Vector((math.sin(a), math.cos(a)))

    def picture_material(name, png):
        m, nt, out = node_material(name)
        im = bpy.data.images.load(os.path.join(REPO, "design", "materials", png))
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = im
        t.interpolation = "Linear"
        t.extension = "CLIP"
        d = nt.nodes.new("ShaderNodeBsdfDiffuse")
        tr = nt.nodes.new("ShaderNodeBsdfTranslucent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        mix.inputs[0].default_value = float(F["leaf"])
        nt.links.new(t.outputs["Color"], d.inputs["Color"])
        nt.links.new(t.outputs["Color"], tr.inputs["Color"])
        nt.links.new(d.outputs[0], mix.inputs[1])
        nt.links.new(tr.outputs[0], mix.inputs[2])
        if F["view-out"] == "emit":   # the picture as its own light, 1 a white: what the app draws
            e = nt.nodes.new("ShaderNodeEmission")
            nt.links.new(t.outputs["Color"], e.inputs["Color"])
            mix = e
        clear = nt.nodes.new("ShaderNodeBsdfTransparent")
        cut = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(t.outputs["Alpha"], cut.inputs[0])
        nt.links.new(clear.outputs[0], cut.inputs[1])
        nt.links.new(mix.outputs[0], cut.inputs[2])
        nt.links.new(cut.outputs[0], out.inputs["Surface"])
        return m

    def mesh_of(name, verts, faces, uvs, mat):
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        uv = me.uv_layers.new()
        for poly in me.polygons:
            for li, vi in zip(poly.loop_indices, poly.vertices):
                uv.data[li].uv = uvs[vi]
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        return ob

    # The lawn: --lawn's albedo, linear (grass with some fallen leaves; the app's LAWN colour, a
    # yellow of B/R 0.06 in linear light, sent a yellow bounce up onto the ceiling).
    lawn = diffuse("outside_lawn", [float(v) for v in F["lawn"].split(",")])[0]
    if F["view-out"] == "emit":
        lawn = bpy.data.materials.new("outside_lawn_off")   # no lawn: only the pictures are measured
        lawn.use_nodes = True
        lnt = lawn.node_tree
        lnt.nodes.clear()
        lout = lnt.nodes.new("ShaderNodeOutputMaterial")
        lnt.links.new(lnt.nodes.new("ShaderNodeBsdfTransparent").outputs[0], lout.inputs["Surface"])
    mesh_of("outside_lawn", [(-300, cy, lawn_z), (300, cy, lawn_z), (300, 400, lawn_z), (-300, 400, lawn_z)],
            [(0, 1, 2, 3)], [(0, 0)] * 4, lawn)
    # The tree line, its picture's top row at v 1 (Blender's images are bottom up).
    verts, uvs, faces = [], [], []
    N = 64
    for j, h in enumerate((-14.05, 26.26)):
        for i in range(N + 1):
            k = i / N
            d = toward(-64 + 128 * k)
            verts.append((cx + 110 * d.x, cy + 110 * d.y, lawn_z + h))
            uvs.append((k, j))
    faces = [(i, i + 1, N + 2 + i, N + 1 + i) for i in range(N)]
    mesh_of("outside_band", verts, faces, uvs, picture_material("outside_band", "outside_band.png"))
    foot = Vector((cx, cy)) + toward(22) * 70
    side = toward(22 + 90) * 14.9
    verts = [(foot.x - side.x, foot.y - side.y, lawn_z), (foot.x + side.x, foot.y + side.y, lawn_z),
             (foot.x + side.x, foot.y + side.y, lawn_z + 20), (foot.x - side.x, foot.y - side.y, lawn_z + 20)]
    mesh_of("outside_oak", verts, [(0, 1, 2, 3)], [(0, 0), (1, 0), (1, 1), (0, 1)], picture_material("outside_oak", "outside_oak.png"))
    if F["view-out"] == "emit":   # a black world and no sun, so only the pictures show
        sun.energy = 0.0
        wn = world.node_tree.nodes
        black = wn.new("ShaderNodeBackground")
        black.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        wout = [n for n in wn if n.type == "OUTPUT_WORLD"][0]
        world.node_tree.links.new(black.outputs[0], wout.inputs["Surface"])


# ---- camera

if F["pano"]:
    # --pano X,Y,H: a plan point as the tuner's --plan-eye, seen all round.
    tx, ty = S["table_at"][:2]
    px, py, ph = (float(c) for c in F["pano"].split(","))
    v = {"eye": [tx - px, py - ty, ph], "fov": 0.0}
    v["at"] = [v["eye"][0], v["eye"][1] + 1.0, ph]   # toward the plan's +y (world +y)
elif "plan-eye" in F:
    # The tuner's --plan-eye, --plan-at and --fov, turned into this frame (x mirrored).
    tx, ty = S["table_at"][:2]
    plan = [[float(c) for c in F[k].split(",")] for k in ("plan-eye", "plan-at")]
    v = {"eye": [tx - plan[0][0], plan[0][1] - ty, plan[0][2]], "at": [tx - plan[1][0], plan[1][1] - ty, plan[1][2]],
         "fov": float(F["fov"] or 50)}
else:
    v = dict(S["views"][F["view"]]) if F["view"] in S["views"] else {}
    for key in ("eye", "at"):     # --eye X,Y,Z --at X,Y,Z --fov DEG: a view of one's own (Blender's metres)
        if F[key]:
            v[key] = nums(F[key], None)
    if F["fov"]:
        v["fov"] = float(F["fov"])
eye, at = Vector(v["eye"]), Vector(v["at"])
cam = bpy.data.cameras.new("cam")
cam.sensor_fit = "VERTICAL"
cam.angle_y = math.radians(v["fov"])
cam.clip_start = 0.02
cam.clip_end = 1000.0   # the view out reaches 110 m (the tree line) and the lawn 400 m
cam_ob = bpy.data.objects.new("cam", cam)
scene.collection.objects.link(cam_ob)
cam_ob.location = eye
cam_ob.rotation_euler = (eye - at).to_track_quat("Z", "Y").to_euler()
if F["pano"]:
    cam.type = "PANO"
    cam.panorama_type = "EQUIRECTANGULAR"
    cam.latitude_min, cam.latitude_max = -math.pi / 2, math.pi / 2
    cam.longitude_min, cam.longitude_max = math.pi, -math.pi   # turned round: the plan is mirrored against this world, and +x is to be at u 0.75
    cam_ob.rotation_euler = (math.pi / 2, 0.0, 0.0)   # the middle looks along +y (Blender's looks along -Z)
scene.camera = cam_ob


# ---- render

w, h = (int(x) for x in F["size"].split("x"))
r = scene.render
r.engine = "CYCLES"
r.resolution_x, r.resolution_y = w, h
r.resolution_percentage = 100
c = scene.cycles
c.samples = int(F["samples"])
c.use_denoising = True
c.max_bounces = 16
c.diffuse_bounces = 12
c.glossy_bounces = 4
c.transmission_bounces = 12
c.transparent_max_bounces = 32
if "tree_leaves" in mats:
    c.transparent_max_bounces = 128   # a ray crosses many leaves' cards, most of each card cut away
c.caustics_reflective = CAUSTICS
c.caustics_refractive = CAUSTICS
c.sample_clamp_indirect = 0.0
if F["device"] == "gpu":
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = True
        c.device = "GPU"
        print("devices:", [(d.name, d.type) for d in prefs.devices])
    except Exception as e:
        print("no GPU:", e)
        c.device = "CPU"
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "None"
scene.view_settings.exposure = float(F["exposure"])
layer = scene.view_layers[0]
layer.use_pass_diffuse_direct = True
layer.use_pass_diffuse_indirect = True
layer.use_pass_diffuse_color = True
layer.use_pass_glossy_direct = True
layer.use_pass_glossy_indirect = True
layer.use_pass_glossy_color = True
layer.use_pass_normal = True
layer.use_pass_object_index = True
# The props' parts numbered for the statistics of their light by facing, and the windows'
# hardware (its index the brass's mask for comparisons).
STAT_PARTS = ["table_top", "table_base", "chair_wood", "chair_seat", "window_metal"]
for ob in scene.objects:
    if ob.name.split(".")[0] in STAT_PARTS:
        ob.pass_index = 1 + STAT_PARTS.index(ob.name.split(".")[0])

out = os.path.join(REPO, F["out"]) if not os.path.isabs(F["out"]) else F["out"]
os.makedirs(os.path.dirname(out), exist_ok=True)
if F["save-blend"]:
    bpy.ops.wm.save_as_mainfile(filepath=out + ".blend")

t0 = time.time()
r.image_settings.media_type = "MULTI_LAYER_IMAGE"
r.image_settings.file_format = "OPEN_EXR_MULTILAYER"
r.image_settings.color_depth = "32"
r.filepath = out + ".exr"
bpy.ops.render.render(write_still=True)
seconds = time.time() - t0
print(f"render {F['view']} {w}x{h} {c.samples} samples: {seconds:.1f} s")

# The PNG and the light alone from the EXR's passes, through the scene's view transform.
import OpenImageIO as oiio


# A multilayer EXR is multipart: a pass a part.
passes = {}
inp = oiio.ImageInput.open(out + ".exr")
part = 0
while inp.seek_subimage(part, 0):
    spec = inp.spec()
    names = list(spec.channelnames)
    px = np.asarray(inp.read_image(oiio.FLOAT)).reshape(spec.height, spec.width, spec.nchannels)
    for n in names:
        if n.endswith(".X") or n.endswith(".V"):
            k = names.index(n)
            passes[n.split(".")[1]] = px[:, :, k:k + 3] if n.endswith(".X") else px[:, :, k:k + 1]
        if n.endswith(".R"):
            k = names.index(n)
            passes[n.split(".")[1]] = px[:, :, k:k + 3]
    part += 1
inp.close()
combined = passes["Combined"]
# The combined light as is, for tools/blender/app_camera.py (the light tuner's camera on it).
np.save(out + "-combined.npy", combined.astype(np.float32))
# The light alone: the denoised image less the gloss (noisy) over the albedo where there is
# one, else the noisy diffuse passes (the lace, the brass).
color = passes["Diffuse Color"]
raw = passes["Diffuse Direct"] + passes["Diffuse Indirect"]
# The glossy passes are the light over the glossy colour, as the diffuse ones are over theirs.
glossy = (passes["Glossy Direct"] + passes["Glossy Indirect"]) * passes.get("Glossy Color", 1.0)
light = np.where(color > 0.01, np.maximum(combined - glossy, 0.0) / np.maximum(color, 1e-4), raw)


def save(rgb, path):
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=False, float_buffer=True)
    rgba = np.ones((h, w, 4), np.float32)
    rgba[:, :, :3] = rgb
    img.pixels.foreach_set(rgba[::-1].ravel())   # Blender's rows bottom up; OIIO's top down
    img.save_render(path, scene=scene)
    bpy.data.images.remove(img)


r.image_settings.media_type = "IMAGE"
r.image_settings.file_format = "PNG"
r.image_settings.color_depth = "8"
save(combined, out + ".png")
save(light, out + "-light.png")
# The light on the props by which way their surface faces (the normal's largest axis):
# toward the window (+y), away (-y), up, down, along the wall (+-x); mean of the light's
# luminance over the pixels, and how many.
stats = {}
if "Normal" in passes and "Object Index" in passes:
    nrm = passes["Normal"]
    idx = np.rint(passes["Object Index"][:, :, 0]).astype(int)
    Y = 0.2126 * light[:, :, 0] + 0.7152 * light[:, :, 1] + 0.0722 * light[:, :, 2]
    ways = {"window": (1, 1), "away": (1, -1), "up": (2, 1), "down": (2, -1), "x+": (0, 1), "x-": (0, -1)}
    axis = np.argmax(np.abs(nrm), axis=2)
    sign = np.sign(np.take_along_axis(nrm, axis[:, :, None], 2)[:, :, 0])
    for k, part_name in enumerate(STAT_PARTS):
        here = idx == k + 1
        row = {}
        for way, (a, sg) in ways.items():
            m = here & (axis == a) & (sign == sg)
            if m.sum() > 30:
                row[way] = [round(float(Y[m].mean()), 4), int(m.sum())]
        stats[part_name] = row
meta = {"view": F["view"], "size": [w, h], "samples": c.samples, "seconds": round(seconds, 1),
        "maple": S.get("maple", "unknown"), "device": c.device, "exposure": scene.view_settings.exposure,
        "mean_combined": [float(x) for x in combined.reshape(-1, 3).mean(0)],
        "mean_light": [float(x) for x in light.reshape(-1, 3).mean(0)], "light_by_facing": stats}
json.dump(meta, open(out + ".json", "w"), indent=1)
print(json.dumps(meta))
