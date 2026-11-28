# 132: The maple's bark made to read as real old bark

Status: todo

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

- [ ] A short written diagnosis: what made round two's bark white and plastic, each cause
      shown by a picture with it on and off.
- [ ] A research note (local page, `build/notes/tree/bark-3/index.html`, dark background,
      with its `file:///` URL given to the user). It holds:
  - [ ] the sources read and the numbers taken from them (albedo of ridges and furrows,
        roughness);
  - [ ] the photos' crops beside the renders under the same light.
- [ ] The tile's relief reworked so ridges and furrows read as old Norway maple: long
      narrow crossing ridges, dark furrows, broken edges, no clay roundness.
- [ ] The material set by the spec's priority (geometry and normals, then albedo and
      roughness). Scattering stays 0 on old bark unless a test shows a gain.
- [ ] Checked in the spec's four lights, close (2.5 m) and from the chair's view
      (`--view table-window`). Crack contrast kept: the darkest 5% of the trunk stays dark
      under overcast light.
- [ ] Times recorded in this file (startup texture cost, frame cost per tier), on the PC
      and, if possible, on the Mac.
- [ ] The user has seen the pictures and picked the settings. The chosen settings become
      the defaults only then.
