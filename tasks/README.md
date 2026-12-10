# Tasks

Markdown-based task tracking. One file per task, or one folder for a task with several
subtasks or its own supporting files.

## Naming

`NNN-short-slug.md`: a zero-padded sequential number plus a kebab-case slug. A task with
subtasks is a folder `NNN-short-slug/` holding the task as `README.md` and one file per
subtask as `NN-short-slug.md`, numbered within the folder.

## Format

```markdown
# NNN: Title

Status: todo | in-progress | done | cancelled

Short description of what and why.

## Acceptance criteria

- [ ] Concrete, verifiable outcome
```

Update the status line as work progresses, and tick criteria as they are met. A cancelled
task says who cancelled it, when, and why. A task that measures something records the
numbers in its own file.

## Archive

When a task is done and nothing still builds on its file, move what a current doc needs
from it into that doc, delete the file, and add one line to `000-archive/README.md`: its
number, title, outcome, file name, and the commit that last has it. Numbers stay unique:
pick the next number after the highest in the folder or the archive. Refer to tasks by
number ("task 004"), not by path.

## Open

Done and cancelled tasks are listed in `000-archive/README.md`; the MVP in
`docs/product.md` is built.

- Release: 114 the toolchain for 1.0 (Goose v2026.6, NoGraphicsAPI after petafab), 096 ngfx shipped on Mac, iOS and Windows as 0.9.1, 029 Google Play (closed test running), 046 the App Store (in review), 036 the
  announcement after the Play release, 075 the Linux build, 064 Steam (low priority,
  scoped only; the board under the mouse first).
- Content and play: 115 more badges, then 116 more players (the prototype first); 113 Learn, Puzzles and Mini-games (an epic; the prototype next); 112 offering a draw and giving up; 038 the badges' final silhouettes; 097 testers' puzzle feedback (kings in
  the solver, take puzzles, refilling the libraries).
- Menus and layout: 072 keyboard and controller focus; 098 How to play within reach while learning.
- Small fixes: 091, built; the mouse drag on Windows left to check.
- Settings: 092 About and the battery saver's cap, built; the devices left to check.
- The 3D board: 163 the turned wood's fine figure from a noise texture (done, timed on the Pixel 7a; the tablet's timing
  left), 042 the idle wakeup, 071 its memory, 094 the pieces' materials, 095 a
  table under it, then 099 the taken pieces on it before its props, 100 an antique chess clock on it, 102 the pieces' box, 103 the score sheet and pencil. 104 the board's light per season and the window's shadow, 105 a real tree's shadow through the window, 106 the library around the board on the home screen, all under the epic 107, the manor scene; 108 the writing desk (postponed); 109 the library as a whole room, done for now, its plan for 106 to model. 110 the manor scene's costs, paid down once its look is settled; 111 the depth of field for the scenic views. 113 the park's trees as baked impostors, and no baked blur outside. 114 the light baked and shipped (ASTC, BC7), the last optimization once the sun is settled. 115 the room on a tablet: its cost there, part by part, for 110. 116 the window's light map: the shell's window pattern baked in the wall's plane, for 115. 117 the maple's branches and leaves grown like a real tree; 132 its bark made to read as real old bark; 133 tree skeletons measured against real trees, the splat oak first; 134 the autumn view outside (grove impostors, instanced 3D fallen leaves, anisotropic leaf carpet, sharp horizon with DoF-only blur); 137 pre-lit park cards, unified bark, authentic oak leaves, all seasons, and outside speed. 138 the stove wall's glazed bookcase and its glass, the first piece filling the room; 139 its model and walnut rebuilt to the close-up, in the window corner; 146 bookcase reflections, mahogany veneer/polish, anti-aliased pilasters, and upper door hardware. 154 the hall bookcases' improvements, the ends' open slits first. 157 the glazed case's books, glass and mahogany, round 2, proposed behind flags. 159 its patina and uneven stain, baked behind flags. 101 a
  progress bar while it is set up.
- Frames: 055 the boards locked to the display's rate, with even pacing and the A33 at
  60 fps.
- Renderer: 065 NoGraphicsAPI through goose-ngfx, with the renderer chosen at run time,
  the uncapped Windows runs, and MSAA and older Apple GPUs.
- Code health: 118 the 3D shaders split into files by what they draw (done but the material split, after 120); 119 a lean test suite, done: `scripts/test.sh ui`, `logic`, or all.
- Light: 120 the props' light baked per vertex (the chairs and table, then every prop; Mali by a colour a vertex); 121 SSAO kept to what the bake can't reach, after 120. 122 the room's light rebuilt from physical inputs against a path-traced reference; 123 the scene to Blender and back; 124 one model of the lace's light, for 122. 125 the look tuned in Blender and carried to the app (a plan, after 122). 126 the 3D settings as data: presets, layers, the stored overrides, `lighting = baked` hidden above them. 127 the box window rebuilt from its reference. 132 the scene's remaining look regressions from the blind review (brass from afar, the grazing view under a window, and others). 135 the doors' brass handle rebuilt after the concept. 136 painted joinery details, surface relief and trim antialiasing. 141 direct-sun shadows for all room furniture, bookcases, and stove (2-tile `table_map` atlas plus analytic bookcase exterior and stove shadows); 142 prebaked static interior shadow map replacing `contact_lit` and `case_shade`; 144 autumn outside palette, oak scale/distance from the sofa, foliage/grass shading, and background grove impostor replacement; 145 the props' window sky apart in the probes, with each vertex's view of the windows (done); 147 the props' bounce at the seats and the fabric's own bounce (done); 150 the sitting group's backs and right seat against Cycles, after 147; 148 the sitting group's contact AO and reflection blockers, and Cycles' materials brought up to the app. 149 the window niches' shutters in the corners' shade and the interior shadow map (done). 151 the grazing window highlights on the furniture's bevels and the painted doors against Cycles. 153 the lake's flicker outside (done).
- Upstream: 010 goose_gfx changes in order, Wayland's branches among them, then SDL's;
  cute_spirv's Direct3D 12 fix for cute_framework and Goose, and the first instance.
- The manor room: 093, a whole room around the 3D board; exploratory, concept art only.
- Later: 013 season effects, 060 shared blocks for a second board game.

To decide later: a puzzle rating and the computer's level shown as a rating.
