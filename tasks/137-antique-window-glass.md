# 137: Era-appropriate antique window glass

Status: in-review

Replace the modern flat/scratched window glass look (`ROOM_GLASS` in
`src/render3d/shaders/room.goose` and `src/model3d/glass_tile.goose`) with subtle c. 1900
hand-blown Baltic manor glass (cylinder/crown glass): gentle low-frequency waviness /
refraction distortion and restrained corner dust/putty film rather than modern insulated-unit
wiping scratches.

## References

- `ref-putty-macro.jpg` (corner glazing bead, 45° mitre, bevelled putty fillet, and subtle
  edge dust/film on the glass)
- Winter Kirna Manor window photo (gentle low-frequency distortion in old hand-blown panes)

## Scope

1. **Gentle hand-blown glass waviness**: low-frequency, per-pane smooth normal perturbation
   affecting grazing reflections and subtle refraction/distortion of the exterior view, kept
   calm and artifact-free in motion and at room distance.
2. **Restrained corner dust & putty film**: subtle organic film/dust concentrated near the
   putty fillet edges and pane corners, replacing or toning down the modern flat wiping
   scratches (`glass_tile`).
3. **Motion & distance check**: verify across close-up (`vc-win-close`, `vc-hinge-macro`),
   oblique, and room-distance views under `--light physical` that there is no shimmer,
   banding, or harsh distortion.

## Acceptance criteria

- [x] Window panes show subtle, believable c. 1900 hand-blown low-frequency waviness in
      reflections and view-through without motion shimmer or banding at room distance
- [x] Corner dust and putty-edge film read naturally against `ref-putty-macro.jpg` and the
      winter Kirna Manor reference, without modern flat/scratched glass artifacts
- [x] `scripts/test.sh ui` passes and `ngfx` shader translation builds cleanly
- [ ] User visual review on Mac
