# 124: One model of the lace's light

Status: in-progress

The lace curtains pass the sun and the sky through their pattern, and scatter some of it.
The renderer, the probe bake, the CPU tracer and the Cycles scene each modelled this their
own way, with terms tuned by eye. Task 122 can't judge the lace's terms until all of them
share one model.

## Where it stands (2026-11-29)

All under the tuner's `--light physical` (`--lace-light old` for the picture before). The
description, its sources and its decisions are in `docs/decisions/rendering.md` and
`docs/architecture/rendering.md` ("The physical light"); the measurements of each step are
in this file's history (e591a1cb's file has them all).

Done, each in a line:

- One description in `model3d::room_light` for the bake, the shaders, the tracer and Cycles
  (`scene.py --lace described`): the open share from the mask (`LACE_DENSITY` 0.8, more at a
  slant), the twisted ivory cotton thread (`surfaces::LOOK.lace_thread` 0.94, 0.91, 0.84,
  linear lum 0.81) sending `LACE_THROUGH` 0.45 into the room and 0.55 back (updated
  2026-12-06 from Kotey, Wright and Collins 2009's 0.65 solar voile + lum 0.655, which left
  shaded skirts too dark; `lace_into_mesh` also adds cylindrical wrap 0.30 and fold occlusion
  0.45, lifting `near_shade / door_shade` from 0.24 to 0.43 while keeping backlit lace and
  room bounce within 1%).
- The cloth's light per vertex after each bake (`render3d::lace_on_vertices`), its window
  side from the window wall's cells, its room side from the probes without its own light.
- The lace as a source in the bake on both sides, each band's sky through the niche's
  outline, its split as the panel hangs, several folds crossed at a slant.
- The folds drawn back to front (`render3d::lace_order`); the wallpaper over the arches on
  the band's own segments, no slit showing the view out.

The lace's share of the light at the reference view against Cycles' (the thread black in
both): the ceiling 1.03, the floor in shade 1.01, the far wainscot 1.14, the tapestry 0.94,
the floor's sun 0.98, the door 0.94, the rug 1.67. The paper is short by its print's
reflection, not the lace's light (task 122). Bake cost: the lace 7,068 vertices' light a
bake, the mesh 180 ms.

## Open

- Near white and opaque at a slant: from the far corner (the room view's block (0,0), 2.92
  of Cycles') the right window's upper lights and lace read solid where Cycles' cloth is
  thin with the sky through it.
- The lace in shade 1.24 of Cycles' (the near panel's lower part takes 0.44 of Cycles'
  light from the forward share against Cycles' 0.02): `lace_glow` gives each vertex its
  band's mean light, the band's sun in it, so folds in shade beside a sunlit patch take it.
- The stove's share at the lace's probe row (window 0's room side 0.33–0.69 of the tracer)
  waits for the new stove (task 122).
- The window side's cavity share is the room side's phase mirrored, not traced (1.15–1.47
  of the tracer under 0.6 m); the per-vertex light carries the cloth's mean colour.
- A scratch build with `LACE_THROUGH` 0 needs the shader's described lace gated apart from
  it (the `lace_shade.w > 0` gate turns the described lace off).

## Handover

1. The lace at a slant against Cycles from the room view's far corner.
2. The lace in shade: each vertex's own sun in `lace_glow` (the bake's ray nearest its
   crossing, as `board_sun`), not its band's.

Tools, all scratch (not in git): `build/lace-room/lr`, the tracer with the bake run in it
(`lace`, `lacefront`, `src --air --at IX IZ IH AXIS`: each probe's light by source);
`shot.sh`, `vshot.sh`, `cy.sh`, `vcy.sh`, `lin2.py`, `vcmp.py` beside it; `cysceneA0/`
Cycles' scene with the thread black.

## Acceptance criteria

- [x] One description of the lace (open part from its mask, the thread's transmission and
      scattering) used by the bake, the shaders, the CPU tracer and the Cycles scene
      (2026-11-27, `LACE_THROUGH` from a measured sheer the same night)
- [x] The light under the lace in the tuner within a stated error of the reference
      (2026-11-29: the lace's share 0.94 to 1.14 of Cycles' on the ceiling, the floor, the far
      wainscot and the tapestry at the reference view, 1.67 on the rug; the paper short by its
      print's reflection, not the lace's light)
- [x] The lace's hand-tuned terms kept, fitted or removed, as in task 122
