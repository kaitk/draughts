# 144: Autumn outside palette, oak scale/distance, foliage shading, and background grove replacement

Status: todo

Follow-up to the crisp October sky update (`aerosol 2, air 2.5, ozone 3`), using the local Estonian October IRL photographs in `design/manor/outside/references/` (OnePlus 6, Tartu, 15 October 2018 ~12:49–12:54, plus the two October morning sky photos).

## Goals

1. **Mid-October Estonian foliage palette & tree trunks**
   - Bring the autumn foliage palette closer to the Tartu 15 Oct 2018 references: rich mid-October yellows and luminous yellow-greens, varying naturally by species (not turning every tree uniformly yellow).
   - Fix the solitary oak's readability, especially from the sofa (`sitting-group` / `room` views): its trunk and branches currently read too dark at distance, and its green leaves feel out of harmony with the rest of the autumn park.
2. **Perceived distance & camera lens/FOV from the sofa vs window**
   - Investigate why the solitary oak and forest read reasonably from the window but feel **too close** from the sofa: check whether camera FOV / lens compression is the culprit or whether the oak and treeline should sit further back in the park.
3. **Replace flat, billboardy background grove impostors**
   - The current pre-lit multi-azimuth park cards (`PARK_CARD_*`) read visibly flat and billboardy, with unrealistic leaf silhouettes.
   - Discuss and prototype alternative approaches (e.g., deeper layered/volumetric or normal-mapped/re-lit impostors, simplified 3D mid-ground crowns, or hybrid depth/normal cards) before committing to one.
4. **Cheap self-shadowing & subsurface scattering (SSS) for static grass and tree leaves**
   - **Static grass** (`PARK_FN` in `src/render3d/shaders/outside.goose`; keep grass static — no wind): height-based self-shadowing from `blade_tip` (`park_grass.a`) on `sun_light` and cavity AO on `sky_light`, tip-weighted backlit SSS (`glow * blade_tip * blade_tip`), and subtle grazing cool-sky sheen.
   - **Tree leaves** (`TREE_LEAF_FRAG` in `src/render3d/shaders/tree.goose`): continuous wrap + vein-masked (`1 - m.r`) view-dependent translucency across the terminator, cheap cuticle specular highlight to separate overlapping sunlit leaves, and subtle leaf-cluster micro-AO.
5. **Minor indoor warmth & sky clarity polish**
   - After interactive inspection in `light_tune`: check whether indoor sunlit wood (tabletop/floor) wants a touch more warm orange back, and whether the sky near the sun can be cleared a hair further (since the October morning photo had light fog).

## Acceptance criteria

- [ ] Local IRL references in `design/manor/outside/references/` used as the visual benchmark for mid-October Estonian foliage, trunks, and leaf carpet.
- [ ] Solitary oak trunk/branch lightness and foliage palette read naturally from both the window and the sofa.
- [ ] Oak and forest perceived scale/distance from the sofa vs window investigated and resolved (lens/FOV or placement).
- [ ] Background grove impostor replacement approach discussed, prototyped, and verified to remove the flat billboard look within the frame budget.
- [ ] Cheap grass self-shadowing/tip-SSS (static) and tree-leaf terminator SSS/cuticle sheen implemented and verified.
- [ ] `scripts/test.sh ui` passes and before/after shots checked on Mac (and tablet where applicable).
