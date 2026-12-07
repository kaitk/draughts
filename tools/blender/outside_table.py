# The light from outside the library's windows by direction, for the app's bake and its view
# out (model3d::outside_light), a block per season that has its own air: Cycles' panorama of
# the outside (scene.py --pano from just past the middle window, with --sky and --view-out
# pictures) averaged into 5° cells by azimuth and elevation, over the luminance of the sun's
# light in the same render; the sun itself; and VIEW, the light on the view out's pictures.
#
#   python3 tools/blender/outside_table.py SCENE.json OUT.goose SEASON:PANO:LIT:EMIT:SKY.json ...
#   (then goose format OUT)
#
# PANO, LIT and EMIT are scene.py's -combined.npy: PANO the panorama the cells are averaged from,
# LIT and EMIT a pair for VIEW (LIT may be PANO).
#
# SCENE.json is the export's (its sun's light sets the units, as scene.py's --sky does); SKY.json
# sky_model.py's for the season (tools/blender/seasons_air.json holds each season's inputs).
# EMIT is the same panorama with --view-out emit: the pictures as their own light (white 1) on a
# black world, so lit over emitted, pixel by pixel, is the light on them; its median over the
# pictures, over the sun's luminance, is VIEW (the app draws a picture times VIEW times the sun's
# luminance). SKY is the sky's gain over the pictures': the panorama's sky away from the sun (20
# to 45° up, 20 to 60° to the side away from it) over OUTSIDE_FRAG's painted sky there (sky_painted,
# kept equal to the shader's), over VIEW. AUREOLE is the sky by the sun the painted sky lacks,
# fitted by the angle from it (OUTSIDE_FRAG adds it). The panorama's middle looks along the plan's +y (out), u 0.75 along the plan's +x,
# so a cell's azimuth is atan2(v.x, v.y) of the plan's direction v outward.
import json
import sys

import numpy as np

AZ0, AZ_STEP, COLS = -85.0, 5.0, 34      # azimuths -85 to 85 degrees from straight out
EL0, EL_STEP, ROWS = -30.0, 5.0, 24      # elevations -30 to 90 degrees
SEASONS = ["autumn", "winter", "spring", "summer"]   # render3d's season index, the light tuner's SEASONS


def lum(c):
    return 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]


# OUTSIDE_FRAG's sky() without the sun's disc and halo (far from it), linear: el, ang in degrees.
ZENITH = np.array([0.28, 0.44, 0.72])
HOR_COOL = np.array([0.62, 0.70, 0.82])
HOR_WARM = np.array([0.98, 0.82, 0.56])
CORE = np.array([1.0, 0.9529, 0.8392])


def sky_painted(el, ang):
    warm = (np.exp(-(ang / 28.0) ** 2) * np.exp(-np.maximum(el, 0.0) / 14.0))[..., None]
    up = (1.0 - np.exp(-np.maximum(el, 0.0) / 18.0))[..., None]
    c = HOR_COOL + (HOR_WARM - HOR_COOL) * warm
    c = c + (ZENITH - c) * up
    c = c + (CORE - c) * np.exp(-(ang / 5.0) ** 2)[..., None]
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def block(name, pano, lit, emit, sky_json, S):
    c = np.load(pano)[..., :3].astype(np.float64)
    H, W = c.shape[:2]
    lat = 90 - (np.arange(H) + 0.5) * 180 / H
    lon = (np.arange(W) + 0.5) * 360 / W - 180
    M = json.load(open(sky_json))
    units = lum(np.array(S["sun_irradiance"])) / 0.25 / lum(np.array(M["clear_sun"]))   # scene.py's --sky, --sun-take 0.25
    sun = np.array(M["sun"]) * units
    clear = lum(np.array(S["sun_irradiance"])) / 0.25
    w = np.cos(np.radians(lat))[:, None] * np.ones((1, W))
    cells = []
    for j in range(ROWS):
        e0 = EL0 + j * EL_STEP
        rows = (lat >= e0) & (lat < e0 + EL_STEP)
        for i in range(COLS):
            a0 = AZ0 + i * AZ_STEP
            cols = (lon >= a0) & (lon < a0 + AZ_STEP)
            m = rows[:, None] & cols[None, :]
            cells.append((c[m] * w[m][:, None]).sum(0) / w[m].sum() / lum(sun))
    e = np.load(emit)[..., :3].astype(np.float64)
    li = np.load(lit)[..., :3].astype(np.float64)
    pictures = (lum(e) > 0.05) & (np.abs(lon)[None, :] < 85)
    view = float(np.median(lum(li)[pictures] / lum(e)[pictures]) / lum(sun))
    s = np.array(S["sun_toward"])
    sun_az, sun_el = np.degrees(np.arctan2(-s[0], s[1])), np.degrees(np.arcsin(s[2]))   # the plan's x is the export's -x
    side = -1.0 if sun_az >= 0 else 1.0
    m = ((lat >= 20) & (lat <= 45))[:, None] & ((lon * side >= 20) & (lon * side <= 60))[None, :]
    LAT, LON = np.radians(lat)[:, None] * np.ones((1, W)), np.radians(lon)[None, :] * np.ones((H, 1))
    d = np.stack([np.cos(LAT) * np.sin(LON), np.cos(LAT) * np.cos(LON), np.sin(LAT)], -1)
    sd = np.array([np.cos(np.radians(sun_el)) * np.sin(np.radians(sun_az)), np.cos(np.radians(sun_el)) * np.cos(np.radians(sun_az)),
                   np.sin(np.radians(sun_el))])
    ang = np.degrees(np.arccos(np.clip(d @ sd, -1, 1)))
    painted = lum(sky_painted(np.degrees(LAT), ang))
    sky = float((lum(c)[m] * w[m]).sum() / (painted[m] * w[m]).sum() / lum(sun) / view)
    # The aureole: the sky by the sun over the painted sky drawn at VIEW and SKY, by the angle
    # from the sun (the sky's pixels above the horizon, the pictures left out), fitted as two
    # Gaussians in that angle with their widths shared by the channels, in the painted sky's
    # units (over VIEW times SKY), for OUTSIDE_FRAG to add above the horizon.
    open_sky = (lum(e) < 0.01) & (LAT > 0)
    edges = np.concatenate([np.arange(0, 10, 1.0), np.arange(10, 60, 2.5)])
    mid, resid = [], []
    for a0, a1 in zip(edges[:-1], edges[1:]):
        k = open_sky & (ang >= a0) & (ang < a1)
        if k.sum() < 8:
            continue
        drawn = sky_painted(np.degrees(LAT)[k], ang[k]).mean(0) * view * sky
        mid.append(0.5 * (a0 + a1))
        resid.append(np.maximum(c[k].mean(0) / lum(sun) - drawn, 0.0) / (view * sky))
    mid, resid = np.array(mid), np.array(resid)
    best = None
    for w1 in np.arange(2.0, 20.0, 0.5):
        for w2 in np.arange(w1 + 2.0, 45.0, 1.0):
            X = np.stack([np.exp(-(mid / w1) ** 2), np.exp(-(mid / w2) ** 2)], 1)
            amp = np.maximum(np.linalg.lstsq(X, resid, rcond=None)[0], 0.0)
            err = (((X @ amp - resid) / (resid + 0.05)) ** 2).sum()
            if best is None or err < best[0]:
                best = (err, w1, w2, amp)
    _, w1, w2, amp = best
    U = name.upper()
    lines = [
        "// %s's air (%s): the sun's light over the clear sun's" % (name, ", ".join(
            "%s %g" % (k, M[k]) for k in ("aerosol", "air", "ozone"))),
        "// luminance (rgb), the light on the view out's pictures over the sun's luminance (VIEW), the",
        "// painted sky's gain over the pictures' (SKY), and the outside's radiance by direction over",
        "// the sun's luminance, OUTSIDE_COLS azimuths from OUTSIDE_AZ0 by OUTSIDE_STEP degrees,",
        "// OUTSIDE_ROWS elevations from OUTSIDE_EL0, row by row from the lowest.",
        "let %s_SUN = float3 { %.5f, %.5f, %.5f };" % ((U,) + tuple(sun / clear)),
        "let %s_VIEW: f32 = %.6g;" % (U, view),
        "let %s_SKY: f32 = %.6g;" % (U, sky),
        "// The aureole by the sun over the painted sky (rgb; w its width, degrees): two Gaussians.",
        "let %s_AUREOLE: float4[2] = [float4 { %.5g, %.5g, %.5g, %.4g }, float4 { %.5g, %.5g, %.5g, %.4g }];" % (
            (U,) + tuple(amp[0]) + (w1,) + tuple(amp[1]) + (w2,)),
        "let %s_OUTSIDE: float3[%d] = [" % (U, len(cells)),
    ]
    for k in range(0, len(cells), 4):
        lines.append("    " + " ".join("float3 { %.5g, %.5g, %.5g }," % tuple(v) for v in cells[k:k + 4]))
    lines.append("];")
    print(name, "aureole", amp, w1, w2, "fit", np.round(resid @ [0.2126, 0.7152, 0.0722], 3))
    print(name, "sun over the clear sun", sun / clear, "view", view, "sky", sky, "brightest cell", max(lum(v) for v in cells))
    return lines


def main():
    S = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    names = []
    lines = [
        "// Generated by tools/blender/outside_table.py from Cycles' panoramas of the outside; don't edit.",
        "namespace outside_light;",
        "",
        "let OUTSIDE_COLS = %d;" % COLS,
        "let OUTSIDE_ROWS = %d;" % ROWS,
        "let OUTSIDE_AZ0: f32 = %.1f;" % AZ0,
        "let OUTSIDE_EL0: f32 = %.1f;" % EL0,
        "let OUTSIDE_STEP: f32 = %.1f;" % AZ_STEP,
        "",
    ]
    for spec in sys.argv[3:]:
        name, pano, lit, emit, sky = spec.split(":")
        names.append(name)
        lines += block(name, pano, lit, emit, sky, S) + [""]
    seasons = [SEASONS.index(n) for n in names]
    cond = lambda: " || ".join("season == %d" % k for k in seasons)
    lines += [
        "// The seasons with their own air, by render3d's season index; the others keep the sky's one",
        "// colour and the sun's own.",
        "fn has_air(season: i64) -> bool { %s }" % cond(),
        "fn sun_of(season: i64) -> float3 {",
    ] + ["    if season == %d { return %s_SUN; }" % (k, n.upper()) for k, n in zip(seasons, names)] + [
        "    return float3_0;", "}",
        "fn view_of(season: i64) -> f32 {",
    ] + ["    if season == %d { return %s_VIEW; }" % (k, n.upper()) for k, n in zip(seasons, names)] + [
        "    return 0.0;", "}",
        "fn sky_of(season: i64) -> f32 {",
    ] + ["    if season == %d { return %s_SKY; }" % (k, n.upper()) for k, n in zip(seasons, names)] + [
        "    return 1.0;", "}",
        "fn aureole_of(season: i64) -> float4[2] {",
    ] + ["    if season == %d { return %s_AUREOLE; }" % (k, n.upper()) for k, n in zip(seasons, names)] + [
        "    return [float4_0, float4_0];", "}",
        "fn outside_of(season: i64) -> float3[%d] {" % (COLS * ROWS),
    ] + ["    if season == %d { return %s_OUTSIDE; }" % (k, n.upper()) for k, n in zip(seasons[:-1], names[:-1])] + [
        "    return %s_OUTSIDE;" % names[-1].upper(), "}",
    ]
    open(out, "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
