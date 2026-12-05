# Materials

Masks the 3D room's surfaces sample, and the pictures of the view out of its windows,
built into the program from here (`src/native/materials.c`).

| File | What it is |
| --- | --- |
| `wallpaper_mask.png` | The library's wallpaper: the gold flowers as one channel, 1024² L8, tileable, 0.6 MB. 0 is the ground, 1 the gold print; `shaders::ROOM_FRAG` tints it and keys its roughness from `surfaces::LOOK` and tiles it over 1.4 m of wall (`surfaces::PAPER_TILE`). In git. |
| `wallpaper_engraved.png` | The wallpaper's mask with engraved lines drawn in (`tools/materials/wallpaper_engrave.py`, from `wallpaper_mask.png`): the same flowers and tile, a midrib and side veins in the leaves, the petals' partings sharp and dark, the print between brightened to keep its mean; 1024² L8, 0.61 MB. Not built into the app: the light tuner reads it with `--paper-mask engraved` while the user decides (task 122). In git. |
| `plaster_tone.png` | The library's limewash (`tools/materials/plaster.py`): its tone, 1024² L8, tileable over 4 m (`surfaces::PLASTER_TILE`), 0.66 MB. `ROOM_FRAG` tints it from `surfaces::LOOK.plaster_shade` to `.plaster_light` in linear light, with a slow noise in the room's frame over it so the tile's patches don't repeat, on the ceiling, cornice, reveals and arches. In git. |
| `outside_band.png` | The park's far tree line on a cylinder 110 m out (`tools/materials/outside.py`), 2048 × 336 RGBA over ±64° from straight out, 16 px a degree, rows linear in height from 14.05 m under the lawn to 26.26 m over it; sRGB, premultiplied in linear light, its sky cut to clear; 0.44 MB. `model3d::view_out` puts it on its cylinder round the middle window, `shaders::OUTSIDE_FRAG` draws it unlit. In git. |
| `outside_oak.png` | The oak, 29.8 × 20 m, a billboard 70 m out at 22° right of straight out, 584 × 392 RGBA as the band, 0.26 MB. In git. |
| `books_atlas.png` | The library's books' spines (`tools/materials/books.py`), 1024 × 928 RGBA at 0.7 texels a millimetre, 194 cells (a volume each of `book_titles.py`'s 51 titles) packed in rows by height with 4 texels between: R the cover's tone (in 64 steps), G gilt or ink, B the label, A wear (in 16 steps), 1.03 MB. The baker writes its cells and the covers' and labels' colours as `src/model3d/book_cells.goose`; `shaders::ROOM_FRAG` colours a spine from them (`model3d::books`). In git. |
| `rug.png` | The rug under the games table (`tools/materials/rug.py`), ChatGPT's `library-rug-01.png` cut from its floor: 1200 × 800 RGBA at 2.5 mm a texel, the pile alone, 3.0 m along by 2.0 m, with no end bands or fringes; the albedo at a 2.2 gamma (the shader's decode) and A 1; 2.6 MB. `shaders::ROOM_FRAG` lays it on the floor round the table (`render3d::put_rug`). In git. |
| `tapestry.png` | The library chairs' upholstery (`tools/materials/tapestry.py`), ChatGPT's `library-tapestry-01.png` with its caption cut and its light made even: 512² RGBA over 240 mm of fabric, tileable, its seams cut by image quilting; the albedo at a 2.2 gamma and A 1; 0.68 MB. Built into the program (`render3d::put_tapestry`), 1.4 MB on the GPU with its mips. |
| `stove_ornament.png` | The library stove's bands in relief and its crest's shading (`tools/materials/stove_ornament.py`): 1024 × 1280 RGBA, a cell for each band's repeat (the frieze's 0.32 m, the sides' acanthus spray, the large and small egg-and-darts, the small eggs, the waist's running wave scroll) and two for the crest's half (base and lip, 512 × 256 each, R and G the drawing's whole normal along and up, 128 flat), and the glaze's crazing at (768, 832) (a 240 × 176 core wrapped 8 texels round, 0.8 mm a texel: R and G the signed distances to the net's and the finer net's cracks, 128 on a crack, B each piece's own, A the crack's strength) at the places `room_shell::stove_relief` and `ROOM_FRAG` name; R and G the height's slopes along and up the band (2.5 full scale, 128 flat), B the height (20 mm at 255; the crest's 50 mm), A the cavity; 1.0 MB. Built into the program; the doors' handle's relief goes into its empty corner at startup, 7.0 MB on the GPU with its mips. In git. |
| `stove_crest.bin` | The stove's crest on its meshes' 5 mm grid, from the same tool: 89 × 35 points of the half from the middle out, row by row from the bar up, four bytes each (the base's front over 50 mm, its outline's signed distance, 128 on it and ±12.7 mm at 255 and 1, then the lip's two); 12 KB. Built in with `embed_file` (`room_shell::stove_crest`). In git. |
| `lace_f2.png`, `lace_f.png`, `lace_d.png` | The curtains' lace, three ways of it while the choice is open (f2 shown, the light tuner's `--lace` picks another): the way's field tile (1024 rows over 0.56 m, `surfaces::LACE_TILE`) over its hem's border (384 rows, 0.21 m), 1024 × 1408 L8, 0.7 MB each: 0 where the light passes, 1 the thread. `tools/materials/lace_panel.py` puts each together from the lace library's bake (`tools/materials/lace_rose2.py` for f2, `lace_rose.py` for f, `lace_blossom.py` for d); `shaders::ROOM_FRAG` reads down the field's tile and on into the hem at the cloth's foot. In git; the two not chosen go once the user chooses. |

To make the mask again, with numpy and Pillow from Homebrew and the downloads of
`design/manor/` at hand (`library-wallpaper-mask-01.png`, `library-wallpaper-01.png`;
local, not in git):

```sh
python3 tools/materials/wallpaper.py OUT_DIR
cp OUT_DIR/wallpaper_mask.png design/materials/
touch src/native/materials.c    # the compiled C is cached by its source
```

The engraved mask, from the one in git (about 5 s; it also writes `engraved_lines.png`, the lines
by kind, which stays out):

```sh
python3 -I tools/materials/wallpaper_engrave.py OUT_DIR
cp OUT_DIR/wallpaper_engraved.png design/materials/
```

The stove's ornaments: `python3 -I tools/materials/stove_ornament.py OUT_DIR [--preview
[--ref LIBRARY_STOVE_03]]` (about 12 s), then copy `stove_ornament.png` and
`stove_crest.bin` here and touch `src/native/materials.c`; `--preview` also writes
`stove_ornament_lit.png`, the atlas lit from the upper left, and `stove_crest_lit.png`, the
crest lit, over -03's crest with our outline on it when `--ref` names -03 (local, not in
git).

The baker also writes `wallpaper_preview.png` and `wallpaper_rough.png`, which stay out of
git: the shader takes the colours and roughness from the mask. The plaster the same way:
`python3 tools/materials/plaster.py OUT_DIR`, then copy `plaster_tone.png` here and touch
`src/native/materials.c`. The lace, from a way's bake in the lace library:

```sh
python3 tools/materials/lace_rose2.py build/notes/lace-library/f2 --seed 4   # MANOR_DIR as its header says
python3 tools/materials/lace_panel.py build/notes/lace-library f2 design/materials/lace_f2.png
touch src/native/materials.c
```

The books' atlas and its cells, from the titles in `tools/materials/book_titles.py`,
set in the OFL fonts in `tools/materials/fonts/` (each with its `OFL.txt`; the fonts stay
there, only the PNG goes into the program):

```sh
python3 -I tools/materials/books.py OUT_DIR            # --preview adds atlas_colour.png
cp OUT_DIR/books_atlas.png design/materials/
cp OUT_DIR/book_cells.goose src/model3d/
touch src/native/materials.c
```

The view out's band and oak, from task 109's panels and oak in `design/manor/outside/`
(local), as `design/manor/outside/park.py` puts them together; the sky is worked out in the
shader, so the baker's `outside_sky.png` stays out:

```sh
python3 -I tools/materials/outside.py OUT_DIR      # MANOR_DIR=<checkout>/design/manor from a worktree
cp OUT_DIR/outside_band.png OUT_DIR/outside_oak.png design/materials/
touch src/native/materials.c
```

The rug, from `design/manor/pieces/library-rug-01.png` (local; `--preview` adds
`rug_preview.png`, the rug on a floor-brown ground):

```sh
python3 -I tools/materials/rug.py OUT_DIR      # MANOR_DIR=<checkout>/design/manor from a worktree
cp OUT_DIR/rug.png design/materials/
touch src/native/materials.c
```

The chairs' tapestry, from `design/manor/pieces/library-tapestry-01.png` (local; `--preview`
adds `tapestry_3x3.png`, the tile 3 × 3, and prints its mean colour):

```sh
python3 -I tools/materials/tapestry.py OUT_DIR      # MANOR_DIR=<checkout>/design/manor from a worktree
cp OUT_DIR/tapestry.png design/materials/
```
