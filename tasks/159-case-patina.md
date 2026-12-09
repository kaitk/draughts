# 159: The glazed case's patina and uneven stain

Status: in-progress

The user, on task 157's preferred ChatGPT image (`build/notes/room-perf/case-look/r3/chatgpt/4-preferred-wood.png`):
it makes the side ornaments, crevices and complex geometry darker and the flatter areas
lighter; on the top the stain's difference can be quite stark; our dark blotches barely
register (maybe the light); and one shot with the sun partly on the case. Each change is
behind a light tuner flag, today's look the default, and costs nothing per frame. The page:
`build/notes/room-perf/case-look/patina/index.html`; scripts in the worktree's `build/p/`.

## Acceptance criteria

- [x] A sun view: `--place case-sun` (less-turned's sun turned from 12° to 26°, height 15°,
  autumn), the sun across the case's right half from cornice to plinth
- [x] Patina in recesses baked from the case's own geometry, in its albedo, no light edge
  lines (`--case-patina` x, y, `--case-patina-shape` x)
- [x] Uneven stain: each piece's tone and soft blotches 10 to 30 cm across, baked
  (`--case-patina` z, w)
- [x] Whether the blotches fail by the wood or by the light, measured in shade and sun
- [x] Crops beside library-autumn-02, style-01 and image 4 in shade and sun, each with a
  plain verdict
- [ ] An independent review of the shots, then a second pass

## How it works

The corners' map (`model3d::corner_map`) became RG8: its second byte, on the case's texels
only, is 128 + 64 log2 of what `ROOM_FRAG`'s `mahogany` multiplies its albedo by; 0 leaves
it. At each case texel the bake sums the form factors of the case's own triangles within a
box of the reach, clipped to the hemisphere (`case_hides`, a grid of cells a reach wide),
and darkens by it; a broad face can be lifted by its distance in from the chart's edge
(`edge_distance`); value noise at 30 and 12 cm and the piece's own random add stops.

Proposed: `--case-patina 0.8,0.03,0.6,0.3 --case-patina-shape 0.3,0,0.12,0` (the lift off).

## Findings (2026-12-09, close view in shade, sRGB mean levels)

| Region | Image 4 | Before | Proposal | 10 cm reach |
|---|---|---|---|---|
| Lower door's field | 37.8 | 15.4 | 21.7 | 15.4 |
| Its margin | 18.8 (0.50) | 8.2 (0.53) | 6.7 (0.31) | 7.9 |
| Stile | 34.8 (0.92) | 7.5 (0.49) | 3.8 (0.18) | 6.3 |
| Pilaster | 35.0 (0.93) | 8.3 (0.54) | 5.3 (0.24) | 6.8 |
| Drawer | 39.8 (1.05) | 8.3 (0.54) | 7.9 (0.36) | 8.3 |
| Frieze | 45.9 (1.21) | 18.5 (1.20) | 19.3 (0.89) | 14.5 |
| Cornice | 21.6 (0.57) | 12.1 (0.79) | 10.4 (0.48) | 4.4 |

- Image 4's frame, pilasters and drawers sit at about its field's level; ours at half of it
  before any patina (the frame's ribbon wood against the leaves). Its ornaments read dark by
  thin lines on mid-toned wood, so a wide reach (6 to 10 cm), tried first, darkened the
  frame and cornice away from it; the lift widens the same gap, so it is off.
- The blotches: the door field's figure in shade has image 4's contrast (p90/p10 2.3, 2.6
  after, against 2.8) at a median 2.6 times darker (0.0087 against 0.0225 linear); in sun
  the same patch's contrast falls from 4.9 to 3.0 (the polish's sheen, the camera's
  shoulder). The light, not the wood, keeps them from registering.
- The pilaster's sunk panel (4.8 mm deep) hides too little sky to darken by occlusion.
- Cost: the corners' map's bake 0.69 s to about 1.0 s with the proposal (1.8 s at 10 cm),
  once a mesh; the atlas 4.9 to 9.7 MB on every tier. Nothing per frame but one tap of a
  texel the light already reads. No timing taken: bake only.
- With no flags the close view differs from 8479d35d's in 2 pixel channels by one level;
  `--place case-sun` is byte-identical to `--wall 36,26,-2,2 --sun-height 15`.
- Not in the Cycles export (`tools/blender_export.goose`) yet.
