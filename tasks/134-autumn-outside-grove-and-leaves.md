# 134: Autumn view outside: grove impostors, fallen leaves, and sharp horizon

Status: todo

Make the park outside the library's windows read like *Autumn Light in the Manor Library*
under `--light physical` (using the `4b` camera baseline from `2026-11-30`), replacing
both the smeared distant treeline/lake backdrop and the `--park ground` prototype's
confetti-oval leaves that fade abruptly into flat brown soup ~15 m out.

Builds directly on task 113's multi-view impostor architecture (4×3 lit views over the
room's angles, no baked blur) and task 111's lens depth of field, extending it with real
3D curled leaves on the near ground and an anisotropic leaf-carpet tile beyond them.

## Plan

1. **Foreground maple framing and density.** Keep the procedural 3D Norway maple
   (`tree_mesh.goose`, `leaf_atlas::make`) for the near hero tree so wind, backlighting,
   and room shadows stay live. Adjust its placement and lower-crown foliage density so the
   trunk does not bisect the right pane while leaving empty sky beside it; optionally add
   a second lighter procedural tree framing an adjacent window.
2. **Midground grove (12–65 m) as multi-view lit impostors (task 113).** Bake 4–6 distinct
   autumn tree silhouettes (maple, oak, birch, lime — either grown with `tree_whole.goose`
   or rendered in Cycles from open-license 3D tree models into the same 4×3 view atlas
   format: colour + occlusion + coverage, normal + depth, physical foliage reflectance).
   Place 12–18 depth-layered impostors across all three windows so backlit golden-orange
   crowns fill the upper view and dark trunks ground them on the lawn, with shadows cast
   onto the ground.
3. **Near ground (2–12 m): instanced 3D curled leaves.** Reuse the hero maple's curved
   leaf geometry and `leaf_shape` / `leaf_marks` atlas in a single instanced draw call
   reading a fixed storage buffer (`{pos, yaw, pitch, scale, tint}`) built once at room
   setup in natural wind-blown drifts against the house and under the trees. Visible when
   looking down toward the closer ground (e.g. table view); scaled down or omitted on the
   phone tier.
4. **Mid/far ground (6–110 m): anisotropic leaf-carpet tile.** Replace `PARK_FN`'s
   procedural ovals (`park_leaf`) and sharp `far` crossfade to flat `mean` in
   `src/render3d/shaders/outside.goose` with a baked seamless tile of real maple leaves
   over grass and earth (albedo, normal, roughness, mips) sampled with `aniso` and driven
   by large-scale drift, clumping, and tree-shadow fields so the near instanced leaves
   blend smoothly into the distant ground with no soup band.
5. **Sharp distant horizon (>100 m) and DoF-only blur.** Redo the distant treeline/lake
   beyond the midground grove without baked blur (a crisp high-resolution panorama or
   additional distant impostor rows fading into atmospheric haze), remove `OAK_SOFT`,
   `OAK_BLUR`, and `BAND_BLUR` (task 113 step 7), and rely on task 111's lens DoF when
   softening the background relative to the room or board.
6. **Verify and measure.** Check against *Autumn Light in the Manor Library* across the
   reference room view, table view, dusty sunlit menu view (`--view table-window`), and
   window close-up; confirm the default non-physical look is unchanged; record bake time,
   VRAM, and frame cost per tier.

## Acceptance criteria

- [ ] Midground park (12–65 m) shows 12–18 multi-view lit impostors from 4–6 distinct
      autumn tree shapes, holding perspective across all three windows and casting ground
      shadows
- [ ] Near ground (2–12 m) shows instanced 3D curled maple leaves reusing `leaf_shape` /
      `leaf_marks` in one draw call with no per-frame allocation
- [ ] Mid/far ground replaces `PARK_FN`'s ovals and flat-`mean` cutoff with an anisotropic
      mipmapped maple-leaf carpet tile that blends smoothly into distance
- [ ] Distant treeline/background has no baked blur; any background softening comes from
      lens DoF (task 111)
- [ ] Outside matches the `--light physical` `4b` camera exposure without local-adaptation
      halos or scorching on interior shots, and the non-physical default look is unchanged
- [ ] Bake time, memory, and outside-pass cost recorded per tier, and `docs/decisions/`
      updated for the removed baked blur
