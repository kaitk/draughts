# 132: The maple's bark made to read as real old bark

Status: done

Task 117 gave the maple outside the library's windows a bark texture, junctions and a root
flare, all behind light-tuner switches. The user's verdict on round two (2026-11-28): the
bark looks bad and unrealistic, too white, like plaster or rubber, not like the old Norway
maple in the photos. This task starts again from the research and the photos, diagnoses
why, and rebuilds the bark's look so it holds up close to the window and from the chair.

It is written to be picked up cold, by a session that has not seen task 117.

## Before starting

1. Check out branch `maple-117` (all of task 117's tree work is there, not on
   `room-light` yet). Read `AGENTS.md`, `agents/goose.md`, `agents/testing.md`,
   `agents/design.md`, and task 117's sections "Step three" and "Round two: the bark's
   material" (`tasks/117-maple-branches-and-leaves.md`).
2. The references are local material kept out of git; a copy is in git under
   `handoff-117/notes/`. Copy `handoff-117/notes/*` to `build/notes/` (see
   `handoff-117/README.md`), so the paths below resolve.
3. On Windows: never `git worktree remove --force`, and remove any junction inside a
   worktree (`cmd //c rmdir build\ngfx\goose-ngfx`) before removing the worktree. Git
   followed that junction and deleted the user's goose-ngfx checkout twice
   (`docs/development.md`). Better: don't build ngfx inside a worktree at all.

## The research to read first

- `build/notes/bark-roots/norway_maple_bark_material.txt` (and `.docx`): the user's
  material spec, the main reference. In short:
  - Old bark is an opaque, rough dielectric.
  - Grey-brown and corky, with elongated, narrow ridges and furrows that cross each other.
  - No oak-like plates, no pine-like scales.
  - The priority is geometry and normals first, then albedo and roughness, and
    scattering last. Scattering weight is 0 on mature bark (0.02 at most, close up).
  - Roughness is high. The IOR is 1.45.
  - Desaturated grey-brown, warm grey and occasional olive grey.
  - No baked lighting and no heavy ambient occlusion.
  - The spec asks for tests in four lights (overcast, low sun, strong backlight, grazing
    close-up) and rejects waxy, fleshy, rubbery or glowing bark and any loss of crack
    contrast.
- `build/notes/bark-roots/tree-bark-roots-brief.md` and `tree-bark-roots-reference.svg`:
  the user's three systems (growth-driven bark, junction morphology, root flare), with
  the photos beside them in the same folder.
- `build/notes/tree/bark-roots/index.html`: round one's study, the fracture tile
  (Lefebvre and Neyret 2002) and its ages; `ref/` and `img/` hold the crops it compared
  against.
- `build/notes/tree/round-2/bark.html`: round two, each switch alone, each light, the
  distances, and the specular. The user judged this the bad one.
- The photos: `build/notes/tree/photos/` (`tartu-maple-*.jpg`, `bare-maple/`, the user's
  `user-maple-*.png`), and the bark close-ups in `build/notes/bark-roots/*.jpg`.

Look further where the notes are thin, and record what you use. Useful places:
- measured bark albedo and reflectance (spectral libraries such as ECOSTRESS/ASTER,
  remote-sensing papers on bark reflectance);
- texture-synthesis and procedural bark papers (Lefebvre and Neyret 2002; Wang et al.
  2003; Dale et al. 2014 on bark fracture);
- how film and game pipelines build bark (height-blended layers, a cavity mask, roughness
  by exposure).

Old Norway maple bark: fine, shallow, regular furrows in a net of long narrow ridges,
darker and less blocky than oak's.

## Where the bark is now (code)

- The tile is made on the CPU at startup: `src/model3d/tree_bark.goose` (`bark_layers`,
  `bark_detail`). It holds four ages blended by the wood's radius (height and cavity), a
  third detail texture (fine relief, secondary cracks, colour drift, lichen), and the
  constants `BARK_CROWN` (0.45, a height), `BARK_EDGE_JAG` (0.7) and the like.
- The shader: `src/render3d/shaders/tree.goose`, `TREE_WOOD_FRAG` (from about line 260).
  It holds:
  - the albedo `BARK_CROWN` 0.155,0.145,0.13 and `BARK_FURROW` 0.045,0.038,0.032
    (linear), with drift to `BARK_OLIVE`/`BARK_WARM`;
  - wrap scatter `tree_matte.x`, Oren-Nayar `tree_matte.y`, a GGX broad specular, the
    microshadow, and the per-tier normals (high, `TREE_BARK_STANDARD`,
    `TREE_BARK_PHONE`).
- Junctions and roots: `src/model3d/tree_junctions.goose`.
- Light-tuner switches (all off by default):
  - round one: `--tree-bark on`, `--tree-relief K`, `--tree-scatter W`,
    `--tree-rough S`, `--tree-junctions on`, `--tree-roots on`,
    `--tree-wood-tier high|standard|phone`;
  - round two: `--tree-detail K`, `--tree-albedo K`, `--tree-lichen K`, `--tree-spec K`.
- Build the tuner with `python scripts/windows.py tools/light_tune.goose` (or the Mac's
  equivalent in `docs/development.md`) and run it from `tools/`. `--shot FILE` saves a
  picture; `--tree-draw wood` draws the wood alone; `--tree-light` sets the sun.

The ridge albedo of 0.155 is already in the right range for bark, yet the trunk reads
nearly white in round two's close-ups and light in sun from the room. So the whiteness is
not the base colour alone. Find where it comes from before tuning numbers. Candidates:
- the exposure and tonemap of the tuner's close views compared with the room's;
- the weathered-top and cell-dome lightening of `--tree-albedo`;
- the lichen's pale tint;
- the cavity and microshadow too weak, so ridge tops fill most of each pixel;
- the wrap or Oren-Nayar terms brightening the lit side;
- the sky term;
- the relief too rounded, so it shades like clay, not cork.

## What the user wants

- Real old maple bark from the chair behind the table, and close to the window: stark
  contrast between ridges and dark furrows (the user asked for this in task 117 and still
  wants it), and no plastic, plaster, rubber or chalk look.
- Starting points from task 117's review (2026-11-28), to confirm against the photos, not
  to take as given:
  - the trunk's overall brightness in sun near the photos' mid grey;
  - ridges flatter on top with sharper edges into the furrows;
  - no lighter weathered tops;
  - lichen only as sparse patches, never as a tint;
  - keep the fine relief and small cracks of `--tree-detail`, which the user liked.
- High-end desktop quality first, with a define per tier for cheaper paths
  (`TREE_BARK_STANDARD`, `TREE_BARK_PHONE`).

## Boundaries

- Every change behind a light-tuner switch, off by default, until the user picks. With
  every switch off, the tree is byte-identical to before.
- Lean, game-like code (`AGENTS.md`): flat data, fixed buffers, no allocation in the frame
  loop, literal names (the user reads English as a second language), no user-facing
  strings in code.
- The bark textures are made once at startup: keep them under about 100 ms on the Mac
  (57-60 ms on the Windows PC today). The frame cost on the high tier stays within
  about +0.05 ms on the RTX 4090.
- Don't touch the branches' growth (`tree_whole.goose`, `tree_skeleton.goose`,
  `tree_leaves.goose`): task 133 works there.
- Check `tasks/README.md`'s open list for files other tasks own before editing a shared
  shader (`table.goose`, `light.goose`, the probes, `model3d::room_light`). Ask before
  changing `WIND_FN`.
- `scripts/test.sh ui` before each commit; all of `scripts/test.sh` before a push.
  Commit messages are one lean sentence with no body and no trailers. Push only when
  the user asks.
- Record each decision in `docs/decisions/rendering.md` and update
  `docs/architecture/rendering.md` (`AGENTS.md`).

## Acceptance criteria

- [x] A short written diagnosis: what made round two's bark white and plastic, each cause
      shown by a picture with it on and off (`build/notes/tree/bark-3/diagnosis.jpg`).
- [x] A research note (local page, `build/notes/tree/bark-3/index.html`, dark background,
      with its `file:///` URL given to the user). It holds:
  - [x] the sources read and the numbers taken from them (albedo of ridges and furrows,
        roughness);
  - [x] the photos' crops beside the renders under the same light.
- [x] The tile's relief reworked so ridges and furrows read as old Norway maple: long
      narrow crossing ridges, dark furrows, broken edges, no clay roundness.
- [x] The material set by the spec's priority (geometry and normals, then albedo and
      roughness). Scattering stays 0 on old bark unless a test shows a gain.
- [x] Checked in the spec's four lights, close (2.5 m) and from the chair's view
      (`--view table-window`). Crack contrast kept: the darkest 5% of the trunk stays dark
      under overcast light.
- [x] Times recorded in this file (startup texture cost, frame cost per tier), on the PC
      and, if possible, on the Mac.
- [x] The user has seen the pictures and picked the settings. The chosen settings become
      the defaults only then. (2026-11-29: user picked the matte maple bark with `+15%`
      albedo lift, `tree_rough = 0.82`, `tree_moss = 0.65`, `tree_detail = 1`,
      `tree_albedo = 1`, `tree_lichen = 1`, `tree_spec = 0`; made default and legacy
      `bark_tile` and round 1/2 `bark_layers` removed.)

## Round three: diagnosis and rebuilt Norway maple bark (2026-11-28)

Built on the Windows PC (RTX 4090) behind `--tree-bark maple` (`trees::bark_maple`,
`TREE_WOOD_FRAG`'s `tree_bark.x > 1.5`) and `--tree-moss K` (`tree_matte.z`), both off by
default; `--tree-bark on` keeps round 1/2 for A/B comparison, and `--tree-bark off` is
unchanged (trunk pixels within 1 sRGB dither level). Full write-up and comparison sheets:
`build/notes/tree/bark-3/index.html`.

### Diagnosis of round two (direct sun, 2.5 m, sRGB 0..255)

1. **Outside exposure × high albedo:** `seen_outside = 1.8` times `tree_light = (2.5, 1.0)`
   gives a ~4.6× irradiance multiplier. `BARK_CROWN = 0.155` linear (boosted to ~0.20 by
   `--tree-albedo`'s weathered-top lift) hit 0.71–0.92 linear before tonemapping — chalk
   white (median 165, p95 230 vs park maple photos 49–75 and dry open trunk 139). Dropping
   `--outside-exposure` to 1.0 alone lowered median to 124 and p95 to 177.
2. **Wrong scale and profile:** `BARK_PLATE_END = 54` mm left ~4.5 giant plates across the
   25 cm tile, shaped as rounded clay domes (`BARK_CROWN = 0.45`, smoothstep, box blur)
   with a sharp binary `smoothstep(-3, 2, mm)` black/white step — producing wide white
   slabs with black ink outlines and obvious tiling at 7 m and from the chair.
3. **Weathered-top lift, olive tint, and soft lichen wash:** `--tree-albedo` lifted bright
   tops further and tinted plates pale `BARK_OLIVE`; `--tree-lichen` spread soft pale
   `0.20–0.25` clouds across ridges (+3.2 median, +3.9 p95).
4. **Unmasked GGX specular:** `--tree-spec 1` added +10 sRGB levels across sunlit ridges
   (155 → 165) and +11 in crevices (p5 38 → 49), and perturbed `nv` without geometric
   horizon masking caused bright white plastic rim sparkles on backlit trunk edges.
5. **Voronoi bubbles and edge jag:** `bark_detail`'s 64×72 Voronoi domes read as pebbled
   plaster, and `BARK_EDGE_JAG = 0.7` chewed furrows into fuzzy static.

### Rebuilt bark (`--tree-bark maple`, `--tree-moss`)

- **Morphology (`trees::bark_maple`):** 250 mm × 1000 mm physical tile (2× vertical span,
  exact wrap around any branch) with ~28 mm ridge spacing, a three-level furrow hierarchy
  (`old^1.35` width, `old^1.30` depth: deep wide master fissures + medium interlacing
  furrows + fine secondary cracks), sloping rough flanks (`pow(u, 0.8)`), flat-ish chipped
  crests (`MAPLE_CROWN = 0.12`, no clay domes), warped anisotropic ridged sub-ribs, stepped
  cork platelets, and fibrous/gritty micro-relief (no Voronoi bubbles). Voronoi bisector
  steps avoided by decoupling crown height from nearest-crack depth and applying a 1-texel
  cross smooth to the base furrow field alone before adding cork fibres.
- **Anti-tiling:** smooth 3D polynomial-hash world-space vertical slip (`bark_noise3` on
  `v_world / 30.48`) and macro tonal breakup eliminate visible tiling at 2.5 m and 7 m.
- **Material (`TREE_WOOD_FRAG`):** linear reflectance grounded in Juola, Hovi & Rautiainen
  2022 (*Acer platanoides* VIS HDRF 0.05–0.15) and PBR dark-bark charts: crests
  `(0.116, 0.105, 0.092)` drifting gently warm/cool, flanks `(0.068, 0.060, 0.052)`,
  furrows `(0.036, 0.031, 0.025)`, cavity floor `0.20`, no weathered-top lightening; crisp
  sparse crustose lichen gated by world-space patches; optional lower/sheltered moss
  (`--tree-moss`, `(0.044, 0.068, 0.022)`). Age-scaled Oren-Nayar (`--tree-rough 0.82`),
  subtle dry GGX (`--tree-spec 0.25`, roughness 0.94 trunk / 0.58 shoots, IOR 1.45) masked
  by geometric horizon visibility (`n0·l`, `n0·v`) and cavity (zero backlit rim sparkles).
  Scattering stays `0` on mature bark (`--tree-scatter 0.5` produced 0.0 sRGB change on the
  trunk).

### Recommended switches for review

`--tree-bark maple --tree-detail 1 --tree-albedo 1 --tree-lichen 1 --tree-rough 0.82 --tree-spec 0.25 --tree-moss 0.45`
(dry variant without `--tree-moss 0.45`).

### Measured tone (2.5 m close-up, sRGB 0..255, Maple +moss)

- Direct sun: mean 110.8, median **125.1**, p5 **7.1**, p95 **158.1** (round 2: med 164.8, p95 229.5).
- Grazing sun: mean 46.2, median **41.1**, p5 **2.8**, p95 **115.8**.
- Overcast (`--tree-light 0,1.8,0.35,0.6`): mean 54.5, median **60.3**, p5 **6.1**, p95 **86.3** (crack contrast kept; park photos med 49–75).
- Backlit: mean 32.8, median **34.9**, p5 **2.9**, p95 **58.1** (zero rim sparkles).

### Times (Windows PC, RTX 4090; Mac/tablet pending)

- **Startup textures (`tools/tree_dump`, best of 5):** `bark maple` **66.7 ms** (round 2
  `bark layers, jagged`: 57.6 ms; budget < 100 ms).
- **Frame time, trunk at 2.5 m (`--fps-wait --no-vsync`, medians of 3 A/B rounds):**
  - 1600 × 1000: High (HDR) off 0.80 ms, round 2 0.90 ms, maple **0.90 ms**; Standard (8-bit) off 0.80 ms, maple **0.90 ms**.
  - 2560 × 1600: High (HDR) off 1.20 ms, round 2 1.30 ms, maple **1.30 ms** (+0.00 ms vs round 2); Standard (8-bit) off 1.20 ms, maple **1.20 ms**.

## Round four: darker sunlight albedo, dual-layer anti-tiling, and grain-coupled moss (2026-11-29)

Review of round three flagged three remaining flaws: the trunk still read too light in direct
sunlight, a triangular crack junction and horizontal ring repeated three times around the 7 m
trunk, and the comparison sheet lacked clear side-by-side specular on/off views with the moss.
Comparison page with large side-by-side panels and an interactive specular flipper:
`build/notes/tree/bark-4/index.html`.

### Changes

- **Darker sunlight reflectance (`TREE_WOOD_FRAG`):** lowered linear albedos into the
  lower dark-bark half of Juola et al. 2022's 0.05–0.15 range (tuned +15% after the user's
  near-window check so the room-facing trunk reads clearly without bleaching the sunlit
  side): crests `(0.067, 0.059, 0.051)`, warm `(0.075, 0.059, 0.045)`, cool
  `(0.061, 0.060, 0.055)`, flanks `(0.039, 0.035, 0.029)`, furrows `(0.018, 0.015, 0.013)`,
  young `(0.063, 0.060, 0.052)`, lichen `(0.106, 0.117, 0.090)`.
- **Dual-layer anti-tiling & narrower ridges (`trees::bark_maple`, `TREE_WOOD_FRAG`):**
  tightened `MAPLE_PLATE_END` `28 → 23` mm (~11 ridges / 25 cm) and calmed crack lean
  (`0.42 → 0.26`) to remove wide V-chevron landmarks; blended a second texture layer in world
  space (`mix_b = smoothstep(0.38, 0.62, bark_noise3(...))`) mirrored horizontally (`-v_uv.x`,
  preserving exact integer wrap on any limb) and stretched vertically by an irrational `0.74×`
  ratio, sampled with precomputed `textureGrad` derivatives (zero mip seams, physical offsets
  flipped in X and scaled in Y so slopes match across layers).
- **Grain-coupled Estonian park moss (`--tree-moss 0.65`):** deep forest-moss colors
  (`MAPLE_MOSS = (0.017, 0.032, 0.008)`, `MAPLE_MOSS_TIP = (0.037, 0.060, 0.013)`) driven by
  anisotropic vertical runoff noise coupled with cork micro-relief and flanks before
  thresholding (eliminating soft camo-blob edges), darker damp bark around the moss border,
  lichen excluded under moss, and zero specular on moss (`spec_mask *= 1.0 - moss_amt`).

### Recommended switches for review

- Matte (specular OFF): `--tree-bark maple --tree-detail 1 --tree-albedo 1 --tree-lichen 1 --tree-rough 0.82 --tree-spec 0 --tree-moss 0.65`
- Subtle dry sheen: same with `--tree-spec 0.25`

### Measured tone (sRGB 0..255, `--tree-moss 0.65`)

- 7 m sunlit park trunk: spec OFF med **84.0** (p95 **109.6**; before +15% lift: 76.8 / 101.1; round 3: 122.1 / 152.3; round 2: 152.3 / 223.7).
- Near-window room-facing trunk (`4.35,6.9,1.6`): med **37.7**, p5 **22.7**, p95 **100.3**; 2.5 m backlit: med **13.0**, p5 **1.0**, p95 **30.4**.
- 2.5 m direct sun: spec OFF med **78.7** (p5 **1.0**, p95 **108.0**); spec 0.25 med **82.7** (p95 **111.8**); spec 0.50 med **86.6** (p95 **115.1**).
- 2.5 m grazing sun: spec OFF med **16.1** (p95 **76.6**); spec 0.25 p95 **82.7**; spec 0.50 p95 **88.6**.
- 2.5 m overcast: med **27.6** (p5 **1.0**, p95 **52.5**); 2.5 m backlit: med **10.1** (p5 **1.0**, p95 **25.4**).
- `--tree-bark off` byte-identical check: **0** differing pixels (max diff 0).

### Times (Windows PC, RTX 4090; Mac/tablet pending)

- **Startup textures (`tools/tree_dump`, best of 5):** `bark maple` **66.8 ms** (budget < 100 ms).
- **Frame time, trunk at 2.5 m, 2560 × 1600 (`--fps-wait --no-vsync`, medians of 3 A/B rounds):**
  High (HDR) off 1.20 ms, round 2 1.20 ms, round 4 spec OFF **1.30 ms**, round 4 spec 0.25 **1.30 ms**;
  Standard (8-bit) off 1.10 ms, round 4 spec OFF **1.20 ms**.
