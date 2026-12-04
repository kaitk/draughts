# 138: The stove wall's glazed bookcase

Status: replaced by 139 (the model, its size and place, and the wood rebuilt); the glass stands

The first piece of furniture filling the room after the light fixes (epic 107): a
freestanding glazed mahogany bookcase on the stove's end wall, as in the concepts
library-autumn-02 and style-01, with a glass shader of its own for glass seen inside the
room. The user chose the freestanding mahogany case over the built-in oak case of the
2026-11-25 plan (2026-12-04).

## Built (2026-12-04)

- `src/model3d/glazed_case.goose`: the case in the shell's mesh, its wood in the oak
  group's mahogany band (fraction 0.901 to 0.923), its panes in `GROUP_CASE_GLASS`. The
  light tuner's `--glazed-case off` leaves it out.
- `CASE_GLASS` in `room.goose`: Fresnel off a pane's two faces, the room reflected
  box-projected (the reflection map under `--light physical`, else the box's surface lit
  by the SH times its albedo), the view out where a reflected ray meets a window. A
  pipeline per tier on gfx and ngfx (room, phone, HDR, HDR physical on gfx).
- The sun's shade in `case_shade` (`glazed_shade`: three boxes, and inside the upper case
  only the light through the glass under the shelf over it); the corners' map's contact
  shade round its foot and sides.
- Shots: `build/glazed-case/shots.sh`, output in `build/notes/glazed-case/shots/`.

## Measured

Mac, 3840 × 2160, `--light physical --season autumn --woods ours`, two rounds, means with
the spread between rounds (`tools/perf/mac_room_bench.py --seconds 20`):

| View | Before | With the case |
|---|---|---|
| case (its front) | 32.50 (±2.30) ms | 28.05 (±0.45) ms |
| corner | 30.85 (±3.25) ms | 31.82 (±2.43) ms |
| room | 34.08 (±3.58) ms | 31.20 (±0.60) ms |

All within the spread: no measurable cost. The case covers wallpaper and panelling that
cost more per pixel. The shell went from 86,754 to 87,998 triangles without books, and from
92,283 to 96,510 with them.

The bench's 6 s runs printed nothing for any build: `--fps-seconds` counts from the
program's start, which now takes longer than that. Its default is 20 s.

## Left

- The tablet over USB.
- The baked light (`room_light`) doesn't see the case: the wall behind it gets no darker
  albedo there, as the hall cases' `CASE_ALBEDO` does.
- ngfx has no physical light, so at `--light physical` it differs from gfx everywhere,
  not only at the case. At the default light the two match.
- The base doors' grain runs across them (fixed in 139).
