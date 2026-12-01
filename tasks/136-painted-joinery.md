# 136: Painted joinery details, surface relief and trim antialiasing

Status: done

The doors and windows currently read flat and smooth next to the manor concepts
(`Baltic_manor_door_and_brass_hardware-1.pdf` and `manor_window_sill_spec.docx`, local;
shots on `build/notes/door-handle/index.html`), and the windows' thin painted fillets
alias into dashed bright lines at slight camera angles and in motion.

## Issues

1. **Window trim aliasing**: `joinery::paint_box`'s 0.9 mm `FILLET_WINDOW` strips (notably
   on the active leaf's lip and transom edges) and `box_window::pane_ring`'s 3-band
   `BOX_STEP` bevels are sub-pixel to ~1.5 px wide at room and menu distances, with normals
   turning sharply toward the bright exterior. `ROOM_PAINT`'s `dFdx/dFdy(v_normal)` guard
   (`smoothstep(0.8, 2.2, ...)`) leaks at slight angles and misses `pane_ring`'s 30° bands,
   and there is no geometric-normal specular antialiasing.
2. **Flat painted-wood surface**: `relief.goose` bakes 2.5 µm brush ridges, 1.5 µm grain
   and `RELIEF_SLOPE = 0.02 rad` (halved again on windows), ~10× weaker than the specs'
   10–40 µm brush and 5–25 µm grain telegraphing. Albedo lacks broad spatial tone variation
   (1–3% over 30–150 mm), recess dirt is a uniform gradient without organic noise/dust
   breakup, rail-stile joints have no normal break, and `tools/blender/scene.py` exports
   `"paint"` as a flat Principled BSDF with no relief or variation.
3. **Blunt door joinery**: `joinery::quiet_ring` uses a weak stuck moulding and wide flat
   bevel up to a raised field, and `shell_mesh::door` uses a 28 × 8 mm half-round
   `DOOR_BEAD` beside the handle. The door concept and spec call for recessed panel fields
   (6–10 mm) framed by a proud ovolo/cove/fillet/bevel moulded perimeter, a crisp 2–3 mm
   meeting shadow gap with a clean rebated stile, and taller middle / shorter top and bottom
   panel proportions.
4. **Optional (last)**: painted timber window sill (`manor_window_sill_spec.docx`) tested
   only after steps 1–3, kept only if it improves on the limestone sill.

## Plan

1. **Step 1 — Window and door trim antialiasing**: eliminate sub-pixel fillet dashing and
   shimmer on `paint_box` and `pane_ring` (geometry + geometric specular AA and tightened
   normal filtering in `ROOM_PAINT`), verified across small-step camera angle sweeps.
2. **Step 2 — Painted-wood material and Cycles parity**: raise `relief.goose` to physical
   brush/grain/waviness amplitudes with Toksvig mip variance; add broad tone/roughness
   variation, organic corner/ledge dust, normal-mapped joint hairlines, and sparse
   restrained edge wear (< 1% area, maintained c. 1900 look); export the same material to
   Cycles.
3. **Step 3 — Door joinery geometry**: rebuild door panel mouldings, meeting stile/gap, and
   panel proportions to match the concept and spec, aligned with task 135's `door_handle`.
4. **Step 4 — Window hinges, glazing bead, putty fillet, seams and contact AO**: build
   surface-mounted 3-screw brass hinge plates on the outer frame jamb with 3-knuckle
   finial barrels sitting in the sash-to-frame seam, rebuild `pane_ring` with a stepped
   glazing bead, 45° corner mitre hairlines, and a 2.2 mm bevelled painted putty fillet
   meeting the glass, add vertical mortise-and-tenon seams and tight per-vertex contact AO,
   and upgrade shutter reveal panel mouldings.
5. **Step 5 (optional)**: painted timber window sill comparison.
6. **Follow-up (separate task)**: era-appropriate antique window glass (subtle wavy
   hand-blown glass, corner dust/putty film rather than modern insulated-unit scratches).

## Acceptance criteria

- [x] Window lip, transom and pane-ring edges show no dashed lines or motion shimmer at
      slight camera angles under `--light physical`
- [x] Painted joinery shows subtle directional brush/grain relief, broad tone/sheen
      variation, organic dust in crevices/corners, and restrained joint/edge detail in both
      the game and Cycles (`paint_tile.ppm`), without shimmering from afar
- [x] Door panels, mouldings, meeting gap and proportions match the door concept and spec
      and align cleanly with `door_handle`
- [x] Window geometry rebuilt as a true inward-opening Baltic box window (sash rebated and
      protruding roomward proud of the outer frame, hinges on the outer frame jamb engaging
      the protruding sash stile, bottom sash rail overhanging the lower frame rail, plus
      shutter reveal panels and optional painted wooden sill)
- [x] Before/after and concept/game comparison page under `--light physical` in
      `build/notes/painted-joinery/index.html`
- [x] `scripts/test.sh ui` passes and `ngfx` shader translation builds cleanly
- [x] User visual review on Mac (Step 5 painted timber window sill kept, with satin `niche_seen` reflection; antique glass split out to task 137)

## Handoff notes for next session (window geometry)

Steps 1–3 on branch `painted-joinery` (in `.claude/worktrees/painted-joinery`) are solid:
trim antialiasing (`b90d1a0f`), painted-wood relief/dust/tone + Cycles parity (`911cc898`),
and door panel mouldings/proportions (`20a56826`).

Step 4 (`d4f23923`, `918f804f`) exposed a fundamental geometry mistake inherited from
`src/model3d/box_window.goose`:

- **Sash vs outer frame depth is inverted**: `box_window.goose` places the outer frame
  (`FRAME_ROOM_Z`) *roomward* of the casement sash (`SASH_Z`, recessed 12 mm behind the
  frame). A real inward-opening Baltic/European casement (and double-glazed *kastaken* box
  window) is the opposite: the **casement sash sits proud (protruding roomward)** in front
  of the outer frame (`leng`), overlapping it with a stepped rebate (*valts*).
- **Hinge placement**: Because the sash protrudes roomward, the hinge barrel sits on the
  room side of the seam, with the frame leaf on the recessed outer frame jamb and the sash
  side engaging the protruding sash stile — not tucked deeper inside the frame.
- **Lower window detail**: Because the sash is proud of the frame, the bottom sash rail
  overhangs the lower outer frame rail with a crisp horizontal shadow step above the sill.
- **Cremone bolt compatibility**: The existing surface-mounted cremone bolt (espagnolett)
  on the room-facing meeting stile is **not** a blocker — real Baltic inward-opening box
  windows use that exact full-height surface-mounted cremone bolt on the protruding inner
  casements (with a second sash deeper in the box and a painted wooden sill with a rounded
  overhanging bullnose).
- **Recommended first step**: Sketch the true cross-section (horizontal jamb/sash/meeting
  stile and vertical sill/bottom rail/transom) of a c. 1900 Baltic inward-opening box
  window and verify it with the user before editing `box_window.goose`. Note `books.out`
  is at 79,846 / 81,920 shell triangles (`corner_map::MAX_TRIANGLES`), so bump the cap if
  adding more window/sill geometry.
