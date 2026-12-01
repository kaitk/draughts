# 135: The doors' brass handle

Status: in-progress

The library doors' lever furniture rebuilt after the user's concept (`~/Downloads/Antique
Brass Handle on Manor Door(1).png`, local) for its design and the door specification's
sections 05, 06 and 08 (`~/Downloads/Baltic_manor_door_and_brass_hardware-1.pdf`, local) for
its sizes, on the windows' hardware's metal (task 129). Only the handle; the door's leaf,
joinery, hinges and lock mechanics are left for later.

## What was built (2026-12-01)

`src/model3d/door_handle.goose` (`room_shell::door_handle`), called from `shell_mesh::door` at
the old `DOOR_LEVER` place (6 cm from the meeting, spindle 1.05 m up), on both doors.

Geometry, millimetres:

- Escutcheon 250 × 38: long parallel sides, each end an arch of radius 14 on 6 mm of straight
  side, the shoulder scallops round notches of radius 5 cut into the full width's corners
  (a sharp cusp where they meet the long side). A raised outer rim 2.6 high, its edge rounded
  over, a cove down to the field at 2.0 (the specification's 2–3 thick). The field runs in
  under the cove, so the two meet with no crack.
- Boss 31 across, 10 proud over the field, stepped: a wide ring rounded over, a narrower ring
  on it, a cove up to the neck (20 sides).
- Lever: axis 50 before the door's face, the neck straight out of the boss and bent to the
  horizontal on a 22 mm radius; two collars 16 across at 26–34 from the spindle, a groove
  between; the grip from 12.6 at 38 swelling to 24 at 90–99, then a neck, a bead (12.6) and a
  rounded finial ending 121 from the spindle; the grip's section 0.88 as deep as high (10
  sides; the neck round).
- Domed screws (Ø 6) 114 above and below the escutcheon's middle; the spindle 30 above it, so
  95 from the top as in the concept.
- Keyhole 78 under the spindle: a round of Ø 7.6 over a slot widening downward, 18 high in
  all, through a 22 × 35 oval surround 1 mm proud with a rounded rim and two Ø 3.2 domed
  screws either side; its lip bevelled, its walls down to a floor 0.2 mm before the door's face
  (2.8 deep), the brass darkening down them by the vertices' occlusion (0.03 at the floor).
  The field has a real hole round the oval's footprint.

Relief map (shading only): a height field baked at startup by our code into the stove's relief
atlas below its 256 rows (256 × 768 RGBA8 with five mips now; the handle two blocks of 128 ×
512, the upper and lower halves side by side, 0.30 × 0.25 mm a texel): the palmettes at both
ends (seven petals round at their tips, the middle one pointed, two scrolls at the foot, a
collar and a drop; about 23 mm across), the rim's inner bead (the border's second line, 3.3 mm
in), the four screws' slots, the oval's bead. R and G the slopes along the uv (2 full scale),
B the height (1 mm). The handle's vertices carry x and y (mm) past 1000 in their uv; ROOM_FRAG
reads the atlas there with `textureGrad`, turns the normal as the stove's relief does, and adds
0.8 times the height to the brass's wear (the relief rubbed brighter, the slots darker). At
play distance the mips flatten it.

Material: `WINDOW_HARDWARE` with each vertex's wear in its fraction, as the window's grip:
the rim's top and the screws' domes a little rubbed, the cove darker; the boss's rings by their
bulge; the grip rubbed all over, its top and front more, its collars and bead most, the groove
between the collars dark. Without the box window it falls back to the curtains' brass, as the
hinges do (`hinge_metal`). Under `--light physical` it is task 129's antique brass at level
1.5, otherwise bronze B.

Cycles: the same mesh through the export; `handle_relief.ppm` (the same bake over one block of
128 × 1024) and `gloss.handle_relief`; `brass.py` applies it as a tangent normal map on the
uv and its height into the wear, and makes the keyhole's cavity black (its occlusion under
0.1), since the door's face stops the cavity at 2.8 mm where a real one runs into the lock.
`room_scene`'s view `door-handle` frames the hall door's handle.

Cost: about 2,300 triangles a handle (the old lever about 170); the shell's mesh 64,382 →
68,758 triangles, so `corner_map::MAX_TRIANGLES` went from 65,536 (1,154 to spare) to 81,920
(brass takes no corner-map charts). The atlas grows by 512 KB with mips. The shader adds one
`textureGrad` on the handle's pixels. Not timed (no frame timing while others render).

Small decisions made here, not asked: the sizes above within the specification's ranges (the
boss at 31, its low end, as the concept's boss is under the plate's width; the lever 121; the
grip 24); the spindle kept at 1.05 m; the scallop and arch radii read off the concept; the
slots' angles; the palmette drawn as a petal fan rather than the concept's exact leaves; the
cavity's depth limited by the door's face.

Page: `build/notes/door-handle/index.html`.

## The lever's halo (2026-12-01)

The user: a pale yellow band round the lever's silhouette in the game, none in Cycles. Measured
at the side view (`--light physical`), each term of ROOM_FRAG's colour drawn alone on the brass
(scratch debug outputs through `--window-metal`'s third value, not kept): only the environment
term (`hardware_seen`, the branch outside a niche, `refl_seen`) carried the band, 1.35 times the
lever's middle; base and specular, Fresnel, specular occlusion (1), the widened lobe, the
back-facing normals (a few pixels) and a horizon fade (rim 1.24 → 1.23) did not. The band is
exactly the pixels whose ray meets the room's box within 0.2 m toward the hall wall: the map's
lit door just behind the handle, where Cycles' rays meet the lever's neck, the boss and plate
and the door in their shade. The silhouette band (5 px) over the lever's middle, linear (the
tuner's `--tone-probe`, Cycles' combined): game 1.24, Cycles 0.68; the door over the lever's
middle 1.9 in both.

Fix: `hardware_seen` dims the map's light on a ray that meets its own wall, by 0.65
(`HARDWARE_WALL_SHADE`) within 3 cm, fading out by 30 cm. Band over middle 1.24 → 0.96. The
window grip's view: 10 pixels change by over 8 levels (a corner of other hardware at the frame's
edge); the niche view byte-identical, the window's hardware taking the niche branch. The doors'
hinges, on the same branch, take it too. Without `--light physical` (niche_seen) unchanged.

Softened (the user: 0.65 took some life out of the edge reflections; an independent check found
the halo an inaccuracy, the probe lacking the handle's self-occlusion, so the fix stays): 0.5.
Band over middle: before the fix 1.24, at 0.65 0.96, at 0.5 1.03 (Cycles 0.68). The doors'
hinges (the right jamb's middle one, close up): their barrel's mean 63.1 before, 61.6 at 0.65,
62.0 at 0.5 (tone-probe levels), the brightest 5% 86.7 in all three; the hinge sits in the
jamb's corner, so its reflections come from the room, not its own wall, and it keeps its
life: no narrower reach needed for it.

## After the blind review (2026-12-01)

A reviewer judging the page's pictures alone. What changed, the handle only:

- The palmettes are an anthemion now: a central spear, two leaves a side sweeping out from
  the foot into scrolls curled down and out, a collar, and a drop with two curls under it as a
  fleur-de-lis (`handle_palmette`).
- The relief meets the face with no slope (`handle_swell`, (1 - q²)²): the steep edges of the
  old ribs drew thin dark outlines round the petals.
- The end screws 7 mm across, domed 0.74 of their radius (14 sides), the surround's 4 mm (10);
  their wear higher on the dome, so they catch a highlight.
- The boss 34 across, 11 proud, in three clear steps with risers (the neck hid the old one).
- The rim a half-round bead, its crest 0.85 over the field and rubbed bright, a cove down to
  the field; the inner bead in the map higher and rounder; the scallops and arches on 6 and 10
  segments.
- The keyhole's surround and outline on 48 directions; the collars and the finial rounded on
  more points, the lever 14 sides round.

The shell's triangles 68,758 → 72,406: about 4,100 a handle (2,300 before). Under the limit
of 81,920.

## Open

- The material's tone is the shared one: in the game the escutcheon reads pale and grey-green
  under `--light physical` at the close-up and lighter than Cycles at the hall view (task 132's
  brass from afar); Cycles' level 1.5 mottling reads strong at this close-up. Tuning the brass
  is for task 129 and 132, for both the window and the door.
- The game draws a bright rim on the lever's silhouette that Cycles doesn't (the metal's edge
  tint, as on the window's grip).
- The palmettes are simpler than the concept's (no leaf veins, no curled tips); the concept's
  border reads as two equal beads, ours one raised rim and a finer bead.
- The keyhole's round is a polygon of the oval's 36 directions at the close-up.
- No back plate or lever on the hall side; the lever doesn't turn.

## Acceptance criteria

- [x] The escutcheon, boss, lever, screws and keyhole as geometry, the small relief as a map
      baked by our code, in the game and Cycles from the same mesh and bake
- [x] On the windows' hardware's metal and its wear
- [x] Shots of the concept, Cycles and the game, before and after, on a page
- [ ] The user's look at it, then the brass tuned with the window's
