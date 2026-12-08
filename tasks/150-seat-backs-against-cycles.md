# 150: The sitting group's backs and right seat against Cycles

Status: todo

Follow-up to task 147, which brought the seats' bounce, the maple, the stove's bounce, the
ceiling's albedo and the props' read of the probes to Cycles. Its boxes at the end (app light
over Cycles', the maple in both, EV 1.21): L_back 0.80, L_seat 1.07, L_crease 1.35, R_back
1.20, R_seat 1.22, R_crease 1.61. Task 147's file has the views, the boxes, the measuring
scripts and where each number comes from; start there. Its pages are in `build/notes/seat-bounce/`
and `build/notes/seat-fronts/`, its measuring scripts in `build/notes/seat-bounce/scripts/` by the
folder they ran from; the Cycles scenes and renders were not kept: export and render them again.

What is known to keep them off:

- The left chair's front probes get 0.65 of Cycles' light: the short hall wall and the floor
  round the suite are dark (task 147, "The probes' fronts").
- The right chair's front reads 1.6 of Cycles because the cube is read toward a diagonal,
  summing two wide faces; Cycles' own faces read the same way give the same excess.
- The left back keeps 1.39 times the share of its probes' light that Cycles keeps; no read
  model tried fixed it without breaking the right back (task 147, "The props' read of the
  probes").
- The creases' dark wedge where the cushions meet the arms is finer than the cushions'
  triangles carry per vertex.

Measure lean: the boxes after each change with the existing scripts, one diagnosis pass a
cause, the full tables and timing once at the end.

Also: ngfx's frame at 3840 x 2160 in the `room` view was about 170 ms against gfx's 27-28 ms
after task 147, with no earlier number to compare. One quiet ngfx run at ec10ee58 tells
whether task 147 caused it.

## Acceptance criteria

- [ ] The seats' and backs' boxes within about 15% of Cycles' light, the creases nearer.
- [ ] ngfx's frame in the `room` view explained against gfx's, and fixed if task 147 caused it.
- [ ] `goose format`, `scripts/check_roots.py`, `scripts/test.sh ui` pass.
