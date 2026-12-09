# 158: The books' pipeline split by material

Status: done. The split was measured, then dropped (2026-12-09); only the loop stays.

The split was measured, then dropped (2026-12-09). The loop alone timed the same as split plus
loop: case view 18.40 to 16.85 ms at 4K, the room and corner views within noise. The split only
moved edge pixels between spines. Its code is not in the tree; the tables below record it.

Task 155's follow-up: the books' pipeline spilled about 448 bytes, and the gilt's sharp box
cost about 0.8 ms facing the glazed case. Split the books' draw by material, each pipeline with
only its material's code, and make the gilt's sharp box cheaper without losing its glints.

## Acceptance criteria

- [x] The books drawn in pipelines by material, each with only the code it needs (dropped, see above)
- [x] The gilt's sharp box cheaper, its warm glints kept
- [x] The shots against the base: only edge pixels moved
- [x] Spill bytes and 4K timing before and after; the phone tier and ngfx checked

## What the code shows

The shader has no leather apart from cloth: a book's cover is a colour from its code, and the
spine's atlas gives the gilt (or ink) per texel. What differs is the metal: only a spine
lettered in gilt (`ink` 0 in its code) has metal, and only metal sees the room's box sharply;
everything else got `room_wide` out of `room_reflection` (px 1). So two groups:

- `GROUP_GILT` (`BOOKS_GILT`): the spines lettered in gilt, with `SHARP_BOX`.
- `GROUP_BOOKS`: the inked spines, the boards' sides, the page edges, without `SHARP_BOX`.
  Identical by construction: they took `room_wide` anyway.

`render3d::triangle_group` sorted the triangles. ngfx and the phone tier draw both groups with the
metals' pipeline, as they drew the books before (one more draw).

The plain group stopped spilling; the gilt kept its 448 bytes. Knock-outs in the gilt's pipeline
(case view, 2318 × 1932, Metal System Trace): without the box's sun (`box_sun`) or without the
second face at a corner, no spill at all, the main pass 6.4 → 6.1 ms. `room_seen_parts` inlined
`box_face_seen`, the sun through the windows with it, twice, and the compiler overlaps the
copies. Drawn once in a loop of two faces, the gilt spills 80 bytes, the brass 176 instead of
624, the stove 80 instead of 224.

Tried and dropped:

- The gilt's sharp box worked out right after its albedo, while little else is live: no change
  in the spill alone; 32 instead of 80 bytes with the loop, no time gained. Left out.
- The gilt without the box's sun: the glints lose their light (close-up case up to 109 levels,
  51,773 pixels over 8). Without the second face: up to 62 levels, 9,465 over 8. Not options.

## Spills (2026-12-09)

Metal System Trace at 2318 × 1932, `--light physical --season autumn --woods ours`, the main
pass's events in draw order after the props' (48, 80, 64 × 17, unchanged in all builds):

| View | Base 3afbb3e4 | Split bc4eb033 | Split and loop 63798848 |
|---|---|---|---|
| Case | metals 624, books 448, 32 | 624, gilt 448, 32 | 176, gilt 80, 32 |
| Corner | 624, 448, stove 224, 32 | 624, 448, 224, 32 | 176, 80, stove 80, 32 |
| Total, case / corner | 2320 / 2544 | 2320 / 2544 | 1504 / 1584 |

The plain books' pipeline raises no event. The loop alone without the split: the one books'
pipeline 64 bytes.

## Timing (2026-12-09)

`tools/perf/mac_room_bench.py`, 3840 × 2160, three rounds alternated, the pinned flags; the
median of the rounds, ms a frame (each build's rounds in brackets):

| View | Base | Split | Split and loop |
|---|---|---|---|
| Case | 18.40 (37.8, 18.4, 17.4) | 17.50 (17.5, 17.1, 17.5) | 16.85 (16.8, 16.85, 17.1) |
| Room | 16.90 (16.7, 18.7, 16.9) | 16.85 | 16.70 |
| Corner | 18.00 (17.9, 19.4, 18.0) | 18.00 | 17.85 (20.0, 17.85, 17.7) |

Single runs 2 to 20 ms slow came in every batch (the browsers held the GPU at 9 to 42%); the
medians stand. Case −1.55 ms (−8%); room and corner within the 0.3 ms two runs agree to. An
earlier two-round batch agreed (case 17.3 for the split against 18.55 for the base's steady run)
and put the loop alone, without the split, at the split's figures (case 17.1, room 16.8, corner
17.8): the split's own gain beyond the loop is under the noise.

## Look

Against the base at 3840 × 2160 (pixels differing / over 8 / the largest, in levels): case 612 /
5 / 10, corner 710 / 50 / 16, room 392 / 2 / 12, close-up of the glazed case 1265 / 0 / 7, stove
view 1673 / 28 / 16, hall 624 / 0 / 3, down 106 / 0 / 1, menu 173 / 0 / 1 (its own noise). Two
causes:

- The split: edge pixels between spines, where the draw is cut (`agents/perf.md`, "Identical or
  not"). The split alone against the base: case 612 / 5, close-up 1265 / 0, corner 688 / 48.
- The loop: the brass's rims that see the box sharply round differently, a few pixels (the door
  handle: stove view 6 over 8, up to 13; corner 2 over 8, up to 14; the books identical). At 1 cm
  aside, none over 8.

The same build against itself: byte-identical. The phone tier's case view: identical.
`room_fixed.goose` not stale in the room view; in the case framing it reports stale at `plank`
on the base too.

Page: `build/notes/books-split/index.html` in the main checkout.

## Open

- The metals still spill 176 bytes and the gilt 80; the trailing 32-byte event has no name.
- 5120 × 2880 not timed (a scaling check only).
- Device timing waits until the room is complete.
