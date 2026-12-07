#!/usr/bin/env python3
"""Bakes the sitting group's 1024x1024 carving relief atlas and crest height/SDF grids
from the local 3D scans in design/manor/scans/.

Run:
    /Applications/Blender.app/Contents/MacOS/Blender -b --python tools/materials/suite_carving.py

Outputs:
    design/materials/suite_carving.png   1024x1024 RGBA8:
        R = tangent normal X (128 = 0, +1 = right/+U)
        G = tangent normal Y (128 = 0, +1 = up/+V)
        B = normalized relief height (0..255)
        A = cavity (0 = ridge, 255 = deep crevice)
    design/materials/settee_crest.bin    72x36x2 bytes (height, signed distance) for right half
    design/materials/armchair_crest.bin  44x24x2 bytes (height, signed distance) for right half
    build/notes/sitting-group/img/suite_carving_lit.png  visual verification preview
"""

import math
import os
import struct
import tempfile
import zipfile

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SCANS = os.path.join(ROOT, 'design', 'manor', 'scans')
OUT_MAT = os.path.join(ROOT, 'design', 'materials')
OUT_PREVIEW = os.path.join(ROOT, 'build', 'notes', 'sitting-group', 'img', 'suite_carving_lit.png')

ATLAS_SIZE = 1024

# Atlas cells: (x, y, w, h) in texels, top-left origin (matching PNG row order and UV v=0 at top)
CELLS = {
    'settee_crest':    (0,   0,   512, 256),
    'armchair_crest':  (512, 0,   512, 256),
    'apron_shell':     (0,   256, 512, 256),
    'knee_fan':        (512, 256, 256, 256),
    'stump_husk':      (768, 256, 256, 256),
    'table_cartouche': (0,   512, 512, 256),
    'rosette':         (512, 512, 256, 256),
    'arm_volute':      (768, 512, 256, 256),
}

# Crest mesh grids (half-crest from centreline x=0 out, y=0 up)
SETTEE_GRID = (52, 26)     # 280 mm x 135 mm at ~5.4 mm step (smooth full-res SDF)
ARMCHAIR_GRID = (38, 22)   # 176 mm x 96 mm at ~4.6 mm step (smooth full-res SDF)


def extract_glb(tmp_dir, zip_name, inner_glb, out_name):
    out_p = os.path.join(tmp_dir, out_name)
    if not os.path.exists(out_p):
        with zipfile.ZipFile(os.path.join(SCANS, zip_name)) as z:
            with open(out_p, 'wb') as f:
                f.write(z.read(inner_glb))
    return out_p


def load_bvh(glb_path, only_names=None):
    """Imports a GLB into a fresh scene and returns a combined world-space BVHTree + bbox."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    verts = []
    polys = []
    v_off = 0
    mn = Vector((1e18, 1e18, 1e18))
    mx = Vector((-1e18, -1e18, -1e18))
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        if only_names and obj.name not in only_names:
            continue
        mesh = obj.data
        mat = obj.matrix_world
        for v in mesh.vertices:
            w = mat @ v.co
            verts.append(w)
            if w.x < mn.x: mn.x = w.x
            if w.y < mn.y: mn.y = w.y
            if w.z < mn.z: mn.z = w.z
            if w.x > mx.x: mx.x = w.x
            if w.y > mx.y: mx.y = w.y
            if w.z > mx.z: mx.z = w.z
        for p in mesh.polygons:
            pv = p.vertices
            if len(pv) == 3:
                polys.append((pv[0] + v_off, pv[1] + v_off, pv[2] + v_off))
            elif len(pv) == 4:
                polys.append((pv[0] + v_off, pv[1] + v_off, pv[2] + v_off))
                polys.append((pv[0] + v_off, pv[2] + v_off, pv[3] + v_off))
            else:
                for k in range(1, len(pv) - 1):
                    polys.append((pv[0] + v_off, pv[k] + v_off, pv[k + 1] + v_off))
        v_off = len(verts)
    bvh = BVHTree.FromPolygons(verts, polys)
    return bvh, mn, mx


def raycast_cell(bvh, w, h, origin, u_axis, v_axis, ray_dir, u_range, v_range, depth_range):
    """Orthographic raycast of a BVH into (h, w) arrays: mask, height (0..1), nx, ny, nz.
    Row 0 is v_range[1] (top), row h-1 is v_range[0] (bottom) to match PNG / UV convention.
    """
    u_ax = Vector(u_axis).normalized()
    v_ax = Vector(v_axis).normalized()
    r_dir = Vector(ray_dir).normalized()
    # Front normal points opposite to ray_dir
    f_ax = -r_dir
    orig = Vector(origin)

    mask = np.zeros((h, w), dtype=bool)
    depth = np.zeros((h, w), dtype=np.float32)
    nx = np.zeros((h, w), dtype=np.float32)
    ny = np.zeros((h, w), dtype=np.float32)
    nz = np.ones((h, w), dtype=np.float32)

    u0, u1 = u_range
    v0, v1 = v_range
    d_start, d_end = depth_range
    max_dist = d_end - d_start

    du = (u1 - u0) / w
    dv = (v1 - v0) / h

    rc = bvh.ray_cast
    for j in range(h):
        # Row 0 = top (v1), row h-1 = bottom (v0)
        vv = v1 - (j + 0.5) * dv
        row_base = orig + v_ax * vv + r_dir * d_start
        for i in range(w):
            uu = u0 + (i + 0.5) * du
            p0 = row_base + u_ax * uu
            loc, norm, idx, dist = rc(p0, r_dir, max_dist)
            if loc is not None:
                mask[j, i] = True
                depth[j, i] = max_dist - dist  # higher = closer to viewer
                # Project hit normal onto (u_ax, v_ax, f_ax)
                gnx = norm.dot(u_ax)
                gny = norm.dot(v_ax)
                gnz = norm.dot(f_ax)
                if gnz < 0.0:
                    gnx, gny, gnz = -gnx, -gny, -gnz
                nx[j, i] = gnx
                ny[j, i] = gny
                nz[j, i] = max(gnz, 0.05)

    # Normalize height to 0..1 across hit pixels (robust 2nd..99.5th percentile)
    height = np.zeros((h, w), dtype=np.float32)
    if np.any(mask):
        vals = depth[mask]
        lo = float(np.percentile(vals, 2.0))
        hi = float(np.percentile(vals, 99.5))
        span = max(hi - lo, 1e-6)
        height[mask] = np.clip((depth[mask] - lo) / span, 0.0, 1.0)
    return mask, height, nx, ny, nz


def box_blur(img, radius):
    """Fast separable box blur in pure NumPy."""
    if radius <= 0:
        return img.copy()
    k = 2 * radius + 1
    # Pad edge
    p = np.pad(img, ((0, 0), (radius, radius)), mode='edge')
    cs = np.cumsum(p, axis=1)
    cs = np.pad(cs, ((0, 0), (1, 0)), mode='constant')
    tmp = (cs[:, k:] - cs[:, :-k]) / k
    p2 = np.pad(tmp, ((radius, radius), (0, 0)), mode='edge')
    cs2 = np.cumsum(p2, axis=0)
    cs2 = np.pad(cs2, ((1, 0), (0, 0)), mode='constant')
    return (cs2[k:, :] - cs2[:-k, :]) / k


def dilate_edges(arr, mask, iters=6):
    """Dilates valid pixels outward into empty background so mipmaps never bleed flat edges."""
    out = arr.copy()
    m = mask.copy()
    for _ in range(iters):
        if np.all(m):
            break
        # 4-neighbor average of valid pixels
        acc = np.zeros_like(out)
        cnt = np.zeros(out.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ms = np.roll(m, (dy, dx), axis=(0, 1))
            vs = np.roll(out, (dy, dx), axis=(0, 1))
            # Zero out wrapped border
            if dy == 1: ms[0, :] = False
            elif dy == -1: ms[-1, :] = False
            if dx == 1: ms[:, 0] = False
            elif dx == -1: ms[:, -1] = False
            acc += np.where(ms, vs, 0.0)
            cnt += ms.astype(np.float32)
        fill = (~m) & (cnt > 0)
        out[fill] = acc[fill] / cnt[fill]
        m |= fill
    return out


def signed_distance(mask):
    """Computes approximate Euclidean signed distance (in pixels, positive inside) via chamfer sweeps."""
    h, w = mask.shape
    big = 1e6
    # Distance to outside (for inside pixels)
    d_in = np.where(mask, big, 0.0).astype(np.float32)
    # Distance to inside (for outside pixels)
    d_out = np.where(mask, 0.0, big).astype(np.float32)

    for d in (d_in, d_out):
        for j in range(h):
            for i in range(w):
                v = d[j, i]
                if v == 0.0:
                    continue
                if j > 0:
                    v = min(v, d[j - 1, i] + 1.0)
                    if i > 0:
                        v = min(v, d[j - 1, i - 1] + 1.4142)
                    if i + 1 < w:
                        v = min(v, d[j - 1, i + 1] + 1.4142)
                if i > 0:
                    v = min(v, d[j, i - 1] + 1.0)
                d[j, i] = v
        for j in range(h - 1, -1, -1):
            for i in range(w - 1, -1, -1):
                v = d[j, i]
                if v == 0.0:
                    continue
                if j + 1 < h:
                    v = min(v, d[j + 1, i] + 1.0)
                    if i > 0:
                        v = min(v, d[j + 1, i - 1] + 1.4142)
                    if i + 1 < w:
                        v = min(v, d[j + 1, i + 1] + 1.4142)
                if i + 1 < w:
                    v = min(v, d[j, i + 1] + 1.0)
                d[j, i] = v

    return np.where(mask, d_in - 0.5, -(d_out - 0.5))


def pack_cell(mask, height, nx, ny, nz, cavity_radius=7, cavity_gain=3.2, dilate=6):
    """Packs (mask, height, nx, ny, nz) into an (h, w, 4) uint8 RGBA cell."""
    # Compute cavity from local mean height minus height (multi-scale)
    h_fill = dilate_edges(height, mask, iters=dilate)
    mean_s = box_blur(h_fill, cavity_radius)
    mean_l = box_blur(h_fill, cavity_radius * 2)
    cav = np.clip((0.55 * (mean_s - h_fill) + 0.45 * (mean_l - h_fill)) * cavity_gain, 0.0, 1.0)
    # Also darken steep crevices slightly
    steep = np.clip(1.0 - nz, 0.0, 1.0)
    cav = np.clip(cav + 0.25 * steep * steep, 0.0, 1.0)
    cav = np.where(mask, cav, 0.0)

    # Dilate normals and cavity slightly outside silhouette so bilinear/mips stay clean
    nx_d = dilate_edges(nx, mask, iters=dilate)
    ny_d = dilate_edges(ny, mask, iters=dilate)
    nz_d = dilate_edges(nz, mask, iters=dilate)
    cav_d = dilate_edges(cav, mask, iters=dilate)

    # Renormalize normals
    ln = np.sqrt(nx_d * nx_d + ny_d * ny_d + nz_d * nz_d)
    ln = np.maximum(ln, 1e-6)
    nx_d /= ln
    ny_d /= ln

    # Gentle 1-px smoothing on normals to suppress scan faceting
    nx_d = 0.65 * nx_d + 0.35 * box_blur(nx_d, 1)
    ny_d = 0.65 * ny_d + 0.35 * box_blur(ny_d, 1)

    h_img, w_img = height.shape
    rgba = np.zeros((h_img, w_img, 4), dtype=np.uint8)
    rgba[:, :, 0] = np.clip(nx_d * 127.0 + 128.0, 0, 255).astype(np.uint8)
    rgba[:, :, 1] = np.clip(ny_d * 127.0 + 128.0, 0, 255).astype(np.uint8)
    rgba[:, :, 2] = np.clip(h_fill * 255.0, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(cav_d * 255.0, 0, 255).astype(np.uint8)
    return rgba


def write_crest_bin(path, mask, height, cols, rows):
    """Computes a smooth full-resolution signed distance field from `mask`, then downsamples
    (height, sdf) to (rows, cols) (bottom-up j=0..rows-1, left-to-right i=0..cols-1)
    and writes 2 bytes/point: height_u8, sdf_u8 (128 on outline, +inside, 8 grid cells full scale).
    """
    h_src, w_src = mask.shape
    # Ensure top and right outer borders are outside so marching-squares closes cleanly.
    m_clean = mask.copy()
    m_clean[0:3, :] = False
    m_clean[:, w_src - 3:] = False

    # Full-resolution Euclidean-approx SDF, gently smoothed to remove pixel stair-stepping.
    sdf_full = signed_distance(m_clean)
    sdf_full = box_blur(sdf_full, 4)
    h_smooth = box_blur(dilate_edges(height, m_clean, iters=6), 2)

    cell_px = 0.5 * (w_src / float(cols) + h_src / float(rows))
    sdf_scale = 8.0 * cell_px  # +/- 8 grid cells map to +/- 127

    buf = bytearray(rows * cols * 2)
    inside_cnt = 0
    for j in range(rows):
        # j=0 is bottom (src row h_src-1), j=rows-1 is top (src row 0)
        fy = (1.0 - (j + 0.5) / rows) * (h_src - 1)
        y0 = max(0, min(h_src - 2, int(math.floor(fy))))
        ty = max(0.0, min(1.0, fy - y0))
        for i in range(cols):
            fx = ((i + 0.5) / cols) * (w_src - 1)
            x0 = max(0, min(w_src - 2, int(math.floor(fx))))
            tx = max(0.0, min(1.0, fx - x0))

            # Bilinear sample of smooth full-res height and SDF
            hv = ((1.0 - ty) * ((1.0 - tx) * h_smooth[y0, x0] + tx * h_smooth[y0, x0 + 1]) +
                  ty * ((1.0 - tx) * h_smooth[y0 + 1, x0] + tx * h_smooth[y0 + 1, x0 + 1]))
            sv = ((1.0 - ty) * ((1.0 - tx) * sdf_full[y0, x0] + tx * sdf_full[y0, x0 + 1]) +
                  ty * ((1.0 - tx) * sdf_full[y0 + 1, x0] + tx * sdf_full[y0 + 1, x0 + 1]))
            if j == rows - 1 or i == cols - 1:
                sv = min(sv, -cell_px)
            if sv > 0.0:
                inside_cnt += 1
            idx = (j * cols + i) * 2
            buf[idx] = int(np.clip(hv * 255.0, 0, 255))
            buf[idx + 1] = int(np.clip(sv / sdf_scale * 127.0 + 128.0, 0, 255))
    with open(path, 'wb') as f:
        f.write(buf)
    print(f'Wrote {path} ({cols}x{rows}, {len(buf)} bytes, {inside_cnt}/{cols*rows} inside)')


def save_png_rgba(path, arr):
    """Saves an (H, W, 4) uint8 numpy array as a PNG using Blender's image writer."""
    h, w, _ = arr.shape
    img = bpy.data.images.new('out_tmp', width=w, height=h, alpha=True)
    # Blender images are bottom-to-top float32
    flipped = np.flipud(arr).astype(np.float32) / 255.0
    img.pixels.foreach_set(flipped.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def main():
    os.makedirs(OUT_MAT, exist_ok=True)
    os.makedirs(os.path.dirname(OUT_PREVIEW), exist_ok=True)
    atlas = np.zeros((ATLAS_SIZE, ATLAS_SIZE, 4), dtype=np.uint8)
    atlas[:, :, 0] = 128
    atlas[:, :, 1] = 128

    with tempfile.TemporaryDirectory() as tmp_dir:
        # 1. Settee crest (right half): graceful floral flower-and-acanthus arch matching the
        #    armchairs as one unified Rococo Revival suite (zero holes, clean arched base).
        print('Baking settee_crest (floral suite crest)...')
        e_path = extract_glb(tmp_dir, 'emerald-green-velvet-french-provincial-armchair.zip', 'source/01.glb', 'emerald.glb')
        bvh_em, mn, mx = load_bvh(e_path)
        cx, cy, w, h = CELLS['settee_crest']
        m_sc0, h_sc, nx_sc, ny_sc, nz_sc = raycast_cell(
            bvh_em, w, h,
            origin=(0.0, 0.0, 1.01),
            u_axis=(1.0, 0.0, 0.0),
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=(0.0, 1.0, 0.0),
            u_range=(0.0, 0.25),
            v_range=(-0.01, 0.20),
            depth_range=(-0.55, 0.55),
        )
        yy, xx = np.mgrid[0:h, 0:w]
        u_norm = xx / float(w)
        v_norm = 1.0 - yy / float(h)
        # Clip cleanly along the inner arch so the crest seats flush on the settee's arched top rail.
        rail_arch_sc = 0.44 - 0.36 * (u_norm ** 1.45)
        m_sc = m_sc0 & (v_norm >= rail_arch_sc)
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_sc, h_sc, nx_sc, ny_sc, nz_sc)
        write_crest_bin(os.path.join(OUT_MAT, 'settee_crest.bin'), m_sc, h_sc, *SETTEE_GRID)

        # 2. Rosette cell (for sofa table corner blocks): centre of floral_ornament
        print('Baking rosette...')
        f_path = extract_glb(tmp_dir, 'floral-ornament.zip', 'source/model.glb', 'floral_ornament.glb')
        bvh_fl, _, _ = load_bvh(f_path)
        cx, cy, w, h = CELLS['rosette']
        m_r, h_r, nx_r, ny_r, nz_r = raycast_cell(
            bvh_fl, w, h,
            origin=(0.0, 0.0, 0.0),
            u_axis=(1.0, 0.0, 0.0),
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=(0.0, 1.0, 0.0),
            u_range=(-0.38, 0.38),
            v_range=(-0.38, 0.38),
            depth_range=(-0.15, 0.15),
        )
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_r, h_r, nx_r, ny_r, nz_r, cavity_radius=5)

        # 3. Modenese sofa Object_5: apron scallop shell + flanking acanthus
        print('Baking apron_shell...')
        m_path = os.path.join(SCANS, 'rococo_cream_sofa_by_modenese.glb')
        bvh_sh, mn, mx = load_bvh(m_path, only_names={'Object_5'})
        cx, cy, w, h = CELLS['apron_shell']
        # Object_5: x=(-226..226), y=(478..501), z=(196..277), front faces -Y
        m_sh, h_sh, nx_sh, ny_sh, nz_sh = raycast_cell(
            bvh_sh, w, h,
            origin=(0.0, 490.0, 236.0),
            u_axis=(1.0, 0.0, 0.0),
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=(0.0, 1.0, 0.0),
            u_range=(-232.0, 232.0),
            v_range=(-44.0, 44.0),
            depth_range=(-30.0, 30.0),
        )
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_sh, h_sh, nx_sh, ny_sh, nz_sh)

        # 4. Emerald armchair: armchair_crest, knee_fan, stump_husk, arm_volute
        print('Baking emerald_armchair cells (crest, knee, stump, volute)...')
        e_path = extract_glb(tmp_dir, 'emerald-green-velvet-french-provincial-armchair.zip', 'source/01.glb', 'emerald.glb')
        bvh_em, mn, mx = load_bvh(e_path)

        # 4a. Armchair cartouche crest (right half: x=0..0.24, z=1.01..1.21, front faces -Y)
        cx, cy, w, h = CELLS['armchair_crest']
        m_ac, h_ac, nx_ac, ny_ac, nz_ac = raycast_cell(
            bvh_em, w, h,
            origin=(0.0, 0.0, 1.01),
            u_axis=(1.0, 0.0, 0.0),
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=(0.0, 1.0, 0.0),
            u_range=(0.0, 0.25),
            v_range=(-0.01, 0.20),
            depth_range=(-0.55, 0.55),
        )
        # Clip away the tufted upholstery below the curved show-wood rail so the crest mesh is wood-only
        yy_ac, xx_ac = np.mgrid[0:h, 0:w]
        u_ac = xx_ac / float(w)
        v_ac = 1.0 - yy_ac / float(h)
        rail_arch = 0.44 - 0.36 * (u_ac ** 1.45)
        m_ac_wood = m_ac & (v_ac >= rail_arch)
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_ac_wood, h_ac, nx_ac, ny_ac, nz_ac)
        write_crest_bin(os.path.join(OUT_MAT, 'armchair_crest.bin'), m_ac_wood, h_ac, *ARMCHAIR_GRID)

        # 4b. Cabriole knee acanthus fan (front-right knee, centered on the carved knee leaf)
        cx, cy, w, h = CELLS['knee_fan']
        a_kn = math.radians(30.0)
        r_kn = Vector((-math.sin(a_kn), math.cos(a_kn), 0.0))
        u_kn = Vector((math.cos(a_kn), math.sin(a_kn), 0.0))
        m_kn, h_kn, nx_kn, ny_kn, nz_kn = raycast_cell(
            bvh_em, w, h,
            origin=(0.34, -0.34, 0.27),
            u_axis=u_kn,
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=r_kn,
            u_range=(-0.055, 0.055),
            v_range=(-0.075, 0.075),
            depth_range=(-0.20, 0.18),
        )
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_kn, h_kn, nx_kn, ny_kn, nz_kn, cavity_radius=5)

        # 4c. Arm stump vertical acanthus husk (centered on the vertical husk leaf)
        cx, cy, w, h = CELLS['stump_husk']
        m_st, h_st, nx_st, ny_st, nz_st = raycast_cell(
            bvh_em, w, h,
            origin=(0.35, -0.30, 0.51),
            u_axis=u_kn,
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=r_kn,
            u_range=(-0.065, 0.025),
            v_range=(-0.085, 0.085),
            depth_range=(-0.22, 0.18),
        )
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_st, h_st, nx_st, ny_st, nz_st, cavity_radius=5)

        # 4d. Arm roll spiral volute
        cx, cy, w, h = CELLS['arm_volute']
        m_vo, h_vo, nx_vo, ny_vo, nz_vo = raycast_cell(
            bvh_em, w, h,
            origin=(0.36, -0.32, 0.67),
            u_axis=(1.0, 0.0, 0.0),
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=(0.0, 1.0, 0.0),
            u_range=(-0.085, 0.085),
            v_range=(-0.085, 0.085),
            depth_range=(-0.25, 0.18),
        )
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_vo, h_vo, nx_vo, ny_vo, nz_vo, cavity_radius=5)

        # 5. Victorian coffee table: apron floral cartouche
        print('Baking table_cartouche...')
        t_path = extract_glb(tmp_dir, 'the-royal-victorian-coffee-table.zip', 'source/table.glb', 'victorian_table.glb')
        bvh_vt, mn, mx = load_bvh(t_path)
        cx, cy, w, h = CELLS['table_cartouche']
        # victorian_table: x=(-0.50..0.50), y=(-0.297..0.297), z=(-0.306..0.306)
        m_tc, h_tc, nx_tc, ny_tc, nz_tc = raycast_cell(
            bvh_vt, w, h,
            origin=(0.0, -0.25, 0.14),
            u_axis=(1.0, 0.0, 0.0),
            v_axis=(0.0, 0.0, 1.0),
            ray_dir=(0.0, 1.0, 0.0),
            u_range=(-0.24, 0.24),
            v_range=(-0.10, 0.11),
            depth_range=(-0.15, 0.18),
        )
        atlas[cy:cy + h, cx:cx + w] = pack_cell(m_tc, h_tc, nx_tc, ny_tc, nz_tc)

    # Save 1024x1024 RGBA8 atlas
    atlas_path = os.path.join(OUT_MAT, 'suite_carving.png')
    save_png_rgba(atlas_path, atlas)
    print(f'Wrote {atlas_path}')

    # Render a raking-light walnut preview of the atlas so we can visually inspect every cell
    nx_a = (atlas[:, :, 0].astype(np.float32) - 128.0) / 127.0
    ny_a = (atlas[:, :, 1].astype(np.float32) - 128.0) / 127.0
    nz_a = np.sqrt(np.clip(1.0 - nx_a * nx_a - ny_a * ny_a, 0.01, 1.0))
    cav_a = atlas[:, :, 3].astype(np.float32) / 255.0
    lx, ly, lz = -0.45, 0.55, 0.70
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ll, ly / ll, lz / ll
    diff = np.clip(nx_a * lx + ny_a * ly + nz_a * lz, 0.0, 1.0)
    hx, hy, hz = lx, ly, lz + 1.0
    hl = math.sqrt(hx * hx + hy * hy + hz * hz)
    spec = np.clip((nx_a * hx + ny_a * hy + nz_a * hz) / hl, 0.0, 1.0) ** 28.0
    shade = (0.24 + 0.76 * diff) * (1.0 - 0.55 * cav_a)
    lit = np.zeros((ATLAS_SIZE, ATLAS_SIZE, 4), dtype=np.uint8)
    lit[:, :, 0] = np.clip((0.46 * shade + 0.30 * spec) * 255.0, 0, 255).astype(np.uint8)
    lit[:, :, 1] = np.clip((0.31 * shade + 0.26 * spec) * 255.0, 0, 255).astype(np.uint8)
    lit[:, :, 2] = np.clip((0.20 * shade + 0.22 * spec) * 255.0, 0, 255).astype(np.uint8)
    lit[:, :, 3] = 255
    save_png_rgba(OUT_PREVIEW, lit)
    print(f'Wrote preview {OUT_PREVIEW}')


if __name__ == '__main__':
    main()
