# 155: The room's speed close up

Status: in-progress

On the Mac (M1 Pro, the built-in Retina, a 2318 × 1932 window) the light tuner under the
physical light ran about 50 fps looking down at the floor, far less with one of the
sitting group's chairs filling the view, and 28 fps (36 ms, worst 75) facing a hall
bookcase. First the costs that buy nothing, with no change to the look; a change to the
look is an option for the user, behind a flag, with shots.

## Acceptance criteria

- [ ] The diagnosis recorded: where each view's time goes
- [ ] The fixes that leave the shots identical applied (`agents/perf.md`, "Identical or not"),
  motion checked
- [ ] A second sweep after them, by shader part
- [ ] The options that change the look listed with shots for the user

## Diagnosis (2026-12-08, 78c8295c)

Headless at 2318 × 1932 with SMAA, two rounds (headless runs about 0.6 of the windowed
times); `build/notes/room-perf/`. Views: down (perf.md's), chair (a sitting-group chair
filling the screen), case (a hall bookcase filling it).

| View | Frame ms | Main pass ms |
|---|---|---|
| Down | 12.6–13.0 | 8.2 |
| Chair | 24.4–25.3 | 20.5 |
| Case | 21.2–22.4 | 19.7 |

The other passes are small and the same in each view: GTAO and its blur 0.8–0.9, the glow
0.5, the tone 0.5–0.9, SMAA 0.7, the prepass 0.1–0.2. No shadow, window-map or furniture
map pass runs each frame; one command buffer a frame, the encoders back to back, the next
frame's prepass and GTAO overlapping this one's main pass: reordering gains nothing.

Main pass, one term knocked out at a time (ms saved, overlapping):

- Chair: the props' shader 16.4, of it their `window_open` 10 (no window map: each pixel
  traces the three windows, casements, lace and tree), the probe grid's 24 fetches 6.5,
  the seat's reflection 2.1, `table_map_at` 2.2.
- Case: the books 9.5, the walls group (the case's oak) 9.0; the room's `window_open` 7.6,
  `refl_look`'s window wall 6.3 (`refl_wall` 4.8, `refl_lace` 0.6).

Performance limiters over the main pass: in the chair and case views no unit is the bound
(ALU 27%, texture 7–10%, last-level cache 23–25%, occupancy 12%) and the pipelines spill
224–560 bytes; down, ALU 56%. They wait on spilled registers: removing code that never
runs, or a term's state, pays more than its instructions suggest. The worst frames run no
extra work: the GPU's clock drops out of its top state.
