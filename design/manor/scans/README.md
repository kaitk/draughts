# Local 3D reference scans and models

Third-party CC0 / CC-BY 3D models and museum scans downloaded as sculptural, structural, and
material references for the manor library. All archives, meshes, and textures in this folder are
gitignored (`.gitignore`); only this catalog is tracked in git. Source materials and textures inside
the archives are preserved as downloaded.

**Attribution rule:** Any CC-BY 4.0 asset used in the app (directly, decimated, or baked into a
height/normal/cavity atlas) must be credited in the app's About / credits notice with its title,
author, Sketchfab URL, and `CC BY 4.0` license. Purely visual inspiration or CC0 assets need no
credit, though we still record them here.

**Format note:** `.glb` is the preferred format here (self-contained binary mesh + PBR textures).
Sketchfab's original `.zip` downloads are kept intact as-is (most contain `source/*.glb` plus
unpacked PBR texture maps).

## Sitting group (current task)

For the sitting group we keep the suite's own materials (`MAT_CHAIR` wood, `MAT_SEAT` floral
tapestry, `MAT_TRIM` gimp braid, no gold on the wood carving) and use these models for sculptural
geometry, proportions, and relief baking.

| File | Size | Author & Source | License | Role & preserved materials |
| --- | --- | --- | --- | --- |
| `rococo_cream_sofa_by_modenese.glb` | 21.3 MB | Modenese Gastone Interiors — [Sketchfab](https://sketchfab.com/3d-models/rococo-cream-sofa-by-modenese-6a6a5b1a970d4636b35cc51552a61c7d) | CC BY 4.0 | 29 separate sub-meshes: isolated central crest (`Object_9`), isolated apron shell (`Object_5`), rolled arms, show-wood rails, cabriole legs. |
| `emerald-green-velvet-french-provincial-armchair.zip` | 55.1 MB | Galaxy Abundant (`@galaxyabundant`) — [Sketchfab](https://sketchfab.com/3d-models/emerald-green-velvet-french-provincial-armchair-4fe2e668d5b34524925f0cd17b0e7e87) | CC BY 4.0 | Armchair & arm-to-leg cues (crest, waisted spoon-back, arm volute, vertical stump husk, carved cabriole knee, shell apron). **Preserved 2048² PBR maps** (`Image_0_1` base color, `Image_1_2@B` metallic, `Image_1_2@G` roughness, `Image_2_0` normal): gilt gold/brass shader for picture frames & optional brass; emerald tufted velvet/leather for future writing desk & chair. |
| `0001.zip` | 85.7 MB | Galaxy Abundant (`@galaxyabundant`) — [Sketchfab](https://sketchfab.com/3d-models/0001-5c5afdf6ad124f748edfee9cf71b18ea) | CC BY 4.0 | Ornate armchair cues (not 1:1): double-beaded frame mouldings, subtle cabriole shin ridge, floral apron boss. |
| `elegant-victorian-tufted-chaise-lounge.zip` | 27.9 MB | Galaxy Abundant (`@galaxyabundant`) — [Sketchfab](https://sketchfab.com/3d-models/elegant-victorian-tufted-chaise-lounge-00c084022a60476b8b11630ab33f77af) | CC BY 4.0 | Victorian carved frame cues (not 1:1): continuous scroll-arm-to-knee flow, shoulder volutes, central apron carving. |
| `golden-rococo-crest.zip` | 18.9 MB | MohamedGhaly — [Sketchfab](https://sketchfab.com/3d-models/golden-rococo-crest-e26394e67f914cf39b64b77ef2d2390f) | CC BY 4.0 | Standalone sculpted Rococo crest: breaking-wave acanthus scrolls, central crown, outer volutes. |
| `floral-ornament.zip` | 7.7 MB | Annestra — [Sketchfab](https://sketchfab.com/3d-models/floral-ornament-eb6ad5f3e0a24124a619144d5a3f3d4b) | CC BY 4.0 | High-res sculpted floral rosette and undulating acanthus scrollwork. |
| `relief_with_a_floral_decoration_c._1700.glb` | 7.3 MB | Minneapolis Institute of Art (`@artsmia`) — [Sketchfab](https://sketchfab.com/3d-models/relief-with-a-floral-decoration-c-1700-f00af376b5214281b66b848fc4978d5f) | CC0 1.0 | Real c. 1700 museum woodcarving scan: reference for hand-carved petal/leaf bevel softness. |
| `the-royal-victorian-coffee-table.zip` | 34.7 MB | KILLZONE88 (`@thomaswachter27`) — [Sketchfab](https://sketchfab.com/3d-models/the-royal-victorian-coffee-table-2d024f5dfc93487f90aaee18119e61f6) | CC BY 4.0 | Deep sculpted Rococo apron cartouche and acanthus cabriole knees. |
| `round_coffee_table_with_wooden_top.glb` | 8.3 MB | Modenese Gastone Interiors — [Sketchfab](https://sketchfab.com/3d-models/round-coffee-table-with-wooden-top-36d64a7dfbf0436db74110818021479c) | CC BY 4.0 | 13 separate sub-meshes: scalloped edge moulding, serpentine apron, carved floral leg blocks. |
| `round_tea_table.glb` | 13.5 MB | Modenese Gastone Interiors — [Sketchfab](https://sketchfab.com/3d-models/round-tea-table-72270fbf830d4c7eadf9bdc262397aa8) | CC BY 4.0 | Tea table height, leg and stretcher cues. |

## Other manor library props & future tasks

Kept here for upcoming room-furnishing tasks (writing desk, side tables, gilt picture frames, small
tabletop props).

| File | Size | Author & Source | License | Future use |
| --- | --- | --- | --- | --- |
| `neoclassical-oak-marble-console-table.zip` | 33.9 MB | Galaxy Abundant (`@galaxyabundant`) — [Sketchfab](https://sketchfab.com/3d-models/neoclassical-oak-marble-console-table-a921f8560183451bb5feab1aadfd2c8f) | CC BY 4.0 | Console / side table reference (oak & marble). |
| `exquisite_vase_stand.glb` | 2.4 MB | Modenese Gastone Interiors — [Sketchfab](https://sketchfab.com/3d-models/exquisite-vase-stand-1d142f6b726f45fab882b6ca74550698) | CC BY 4.0 | Corner/window pedestal or vase stand. |
| `wooden-chess.zip` | 42.4 MB | igi (`@igor.cvitko`) — [Sketchfab](https://sketchfab.com/3d-models/wooden-chess-e359783c98394128956e25c6e1c9b39c) | CC BY 4.0 | Tabletop chess/board-game prop reference. |
| `vintage-rotary-telephone.zip` | 36.1 MB | Galaxy Abundant (`@galaxyabundant`) — [Sketchfab](https://sketchfab.com/3d-models/vintage-rotary-telephone-24c655388db749fe9a679ea4c6edc626) | CC BY 4.0 | Writing desk / side-table prop reference. |
