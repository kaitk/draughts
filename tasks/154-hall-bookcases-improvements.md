# 154: Hall bookcases improvements

Status: in-progress

The open bookcases built into the hall wall either side of the door
(`src/model3d/bookcases.goose`, `shell.goose`'s `bookcase_at`), not the glazed case: what
the user finds off in them, an item each.

## Acceptance criteria

- [x] No light line down the ends' inner edges

## The light lines down the ends' inner edges (2026-12-08)

Seen in the dark, a case roughly straight on: a light line one or two pixels wide down
each end's inner edge, where the compartments meet the side board and the pilaster strip,
the whole height of the base and the upper case, stepping sideways where shelves and books
cross it.

A crack, not the polish: the line's colour was a flat grey (sRGB 103, 88, 80) from top to
bottom, the same with `--refl off`. Each end's inside face (`bookcase`'s `in_face` boxes)
stopped 10 mm short of the front (`base - 0.01`, `upper - 0.01`), and the pilaster strip
(`sunk_front`) has only its front face, so a 10 mm slit along the front of each end looked
into the hollow end and out behind it. The inside faces now reach the front. Their grain
moves by up to 1 cm (the piece map takes a face's size); the mesh's T-junction pass cuts 4
triangles more where they now meet the fronts (107,206 to 107,210 triangles).

Views (the light tuner, `--light physical --season autumn --woods ours`):

- the user's close-up of the right case's right end: `--size 932x1143 --plan-eye
  6.25,1.9,1.65 --plan-at 6.62,0.3,1.65 --fov 30`
- the right case straight on: `--size 608x876 --plan-eye 6.02,3.2,1.65 --plan-at
  6.02,0.0,1.65 --fov 40`
- each end from inside the case: `--size 1000x2400 --plan-eye X±0.35,1.6,1.45 --plan-at
  X,0.3,1.45 --fov 75`, X the end's edge (2.38, 3.58, 5.42, 6.62)

Before and after: the line's two columns were gone in both views; diffing the frames, only
the ends' inside faces changed (their grain, at most 57/255 on those faces), and nothing
else in the hall view. Crops: `build/notes/hall-bookcases/crops/` in the main checkout.
