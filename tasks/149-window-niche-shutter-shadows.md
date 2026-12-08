# 149: The window niches' shutters in the corners' shade and the interior shadow map

Status: done (2026-12-08)

Check the window niches (the shutters folded and ajar, the casements, the sills) against
Cycles for missing occlusion and missing direct-sun shadows, and fix the clear gaps with no
cost a frame and no more `ROOM_FRAG` register pressure. Follow-up to task 142, whose static
interior shadow map left out the window wall (`py >= 6.80 m`) and so the shutters, and to
the corners' shade (`model3d::corner_map`), which knew the niche as a box of planes.

## Acceptance criteria

- [x] The tuner (`--light physical --season autumn --woods ours --tree 0,11,70,1`) against
  Cycles (`tools/blender/scene.py`, through `app_camera.py`) at the same cameras: the ajar
  shutter's close-up, the shutters from both sides, the middle niche, the room, the corner
  and the menu view, at the default sun and with the sun ±35° across the wall at 25°.
- [x] Occlusion: the shutters as boxes in the corners' map (`corner_map::shutters_leave`):
  the sill at their feet, the reveal in the wedge behind the pair ajar, the linings beside
  them. Baked once with the mesh; its bake time measured.
- [x] Direct sun: the shutters as casters in `render3d::shell_map`, the sills sampling it;
  the map's texel size unchanged; no false shadow in the room.
- [x] The casements and the wainscot checked; nothing changed where the analytic
  `casement()` and task 142's map already match.
- [x] gfx and ngfx build; `scripts/test.sh ui` passes; `mac_room_bench.py` shows no
  regression; the docs updated.

## Findings (2026-12-08)

The results page with the crops: `build/notes/niche-shadows/index.html` (local).

- Occlusion was missing at the shutters: the sill at the leaves' feet and the wedge reveal
  behind the ajar pair read as open. The corners' map's shutter boxes bring the wedge's
  patch from 140, 132, 122 to 131, 124, 114 sRGB, against Cycles' 135, 91, 47. The level
  is now right; the remaining gap is the bounce's colour. The bake goes from 420 to 550 ms
  on the Mac (1.49 M texels reach the box test). The frame cost and memory are unchanged.
- Sun shadows were missing with the sun turned. At +35° the reveal behind the ajar leaf was
  sunlit, and at −35° so was the 2 cm strip in front of the folded stack; Cycles shades
  both. Every pair now casts into `shell_map`, and the sills sample it. The ajar pair
  alone as casters loses the −35° strip (14,215 px, max 164), so all pairs cast.
- The casements' and mouldings' sun shadows already match: the analytic `casement()` rails
  step where Cycles' do, and the map adds nothing at the moulding scale. The sills' sun
  patches and task 142's wainscot match too.
- The ajar leaf narrows a floor sun patch's side edge by about 1 cm (one pixel at
  1200 × 800, 641 px, about 12 levels). This is inside Cycles' softer penumbra, so it is
  accepted. The map's longer depth range alone changes nothing there.
- 4K `menu` 25.92 → 25.90 ms, `corner` 28.35 → 28.30 ms, `room` 24.23 → 24.20 ms.
  `scripts/test.sh ui` passes.
- Left for other tasks: the niches' casements and linings get about half Cycles' indirect
  light (64% against 81% sRGB on the frame with no occlusion at all), and the panels'
  shaded faces turn cyan under a raking sun.
