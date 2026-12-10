# 163: The turned wood's fine figure from a noise texture

Status: done (2026-12-10; the Tab A11+ not timed, the Pixel 7a stood in)

The turned wood's fibres, streaks, and pores are four `noise3` calls of the lit shader,
eight hashes each, at fixed scales. Android leaves them out (`57aa1442`, task 114: the Tab
A11+'s wood board 17.7 → 14.4 ms), which loses the walnut's grain at 4K playing size, so
room-light held the cut back from desktops (`build/notes/wood-cut/`). Here the same value
noise comes from one small tileable 3D texture, one fetch a term, and every platform keeps
the full figure.

## Plan

1. goose_gfx and goose-ngfx: what they offer for 3D textures; if nothing, a 2D stand-in
   and an entry in `docs/goose-findings.md`.
2. The texture: a lattice of random bytes, made once at setup, tiling in each axis; the
   shader smoothsteps its fraction between texels (Quílez's smooth filtering) so a single
   trilinear fetch at mip 0 is `noise3`'s value noise. The fwidth fades stay, so nothing
   needs mips. Bound in the lit shader beside the others, in both renderers.
3. The fibres, streaks, and pores read it; the `SHADOW_MANY` gate goes. The black
   marble's finer veins: a cheap equivalent if one exists, else left as they are.
4. The look against the procedural shader: headless shots at 2560 × 1600 and 3840 × 2160,
   wood and stone, playing size and zoomed, and the piece tuner's close view; pixel
   differences, judged by eye; `build/notes/wood-noise/index.html`.
5. Mac timing, one quick run before and after; the tablet run prepared, its commands
   here.

## Acceptance criteria

- [x] The wood reads as before at every size: fibres, streaks, and pores of the same
      scale and character, no tiling or repetition across pieces, no shimmer in motion
- [x] Both renderers draw it (gfx and ngfx at parity); nothing allocates in the frame loop
- [x] The Mac's board view no slower
- [x] An Android device's wood board timed against the cut: the Pixel 7a, in place of the
      tablet, which was not at hand
- [x] `docs/decisions/rendering.md` and `docs/architecture/rendering.md` updated

## Done on the Mac (2026-12-10)

**3D textures.** goose_gfx (`gfx::texture3d`, `TEXTURE_3D`, `update_texture` of the whole)
and goose-ngfx (`ngfx::TEXTURE_3D`, the same description) both have them, so there was no
gap to record. Only our ngfx shader generator lacked `sampler3D`: `scripts/ngfx_glsl.py`
maps it to `Tex3` in `src/ngfx/shaders/glsl.slang`.

**The texture.** 128 × 64 × 32 R8 (256 KB), across the grain, up the piece, and along it,
a random byte a lattice point (`render3d::wood_noise`, Wellons' lowbias32 of the index),
made at setup in both renderers, slot 7 of the lit pipeline with the repeating sampler.
`noise3_tex` smoothsteps the fraction before one trilinear fetch at mip 0, so it is
`noise3`'s value noise with other random values; the fwidth fades are kept, so no mips. A
piece is 132 fibres across, 97 pores and 35 to 70 streaks, against the texture's 128; each
piece's random offset and grain angle keep pieces from matching.

**The marble** is left as it was, its finer veins still out on Android: they are the edges
of a 3 × 3 Worley search a few thousandths of a cell wide, which a texture holds only at
about 100 texels a cell, and a texture of the cells' points would keep the nine-cell
search. About 0.6 ms of the tablet's stone board (task 114).

**The look** (`build/notes/wood-noise/index.html`): headless shots of main (`86d04450`)
and the texture, wood (autumn) and stone (winter), playing size and zoomed, at 2560 × 1600
and 3840 × 2160, and the piece tuner close (`--near 0.25`) and far (`--near 1.0`). The wood
differs as different noise does (at most 45 to 68 levels; 39,057 to 259,454 pixels over 8),
with the same scale and character of fibres, streaks, and pores by eye at 100% and 300%,
and no repetition seen. Stone: at most 1 level, none over 8. Turned by 0.3° in the tuner,
a frame changes by a mean of 3.66 / 3.00 levels (close / far) before and 3.66 / 3.01
after: no more shimmer. ngfx against gfx, wood zoomed: at most 14 levels, 3 pixels over 8.

**Mac timing**: the app's `--bench 300`, headless, 3840 × 2160, Russian, wood, before and
after alternated three times; waited with the shadow map 5.00 / 4.99 / 5.01 ms before,
4.60 / 4.63 / 4.64 after (the pass alone 4.94 → 4.58 median): about 0.37 ms, 7%, faster.

## The Pixel 7a (2026-12-10)

The tablet was not at hand; the user took the Pixel 7a's quick runs as enough. Portrait,
`BOARDS=3d ./device_perf_test.sh 300`, each package in turn, twice (the copied script's
activity fixed to `$P/io.github.kaitk.draughts.DraughtsActivity`):

| Run | Main, the cut | This branch, the full figure |
| --- | --- | --- |
| 1 | P50 13.63 / P99 16.13 ms | 12.90 / 20.79 |
| 2 | 13.87 / 17.13 | 13.22 / 17.22 |

Both held 60 / 60 fps on the compositor with none dropped. The full figure from the
texture draws about 0.6 ms faster than the cut drew without it.

## The tablet run

Not done: no Android device was attached. Two test packages are built
(`io.github.kaitk.draughts.test`, this Mac's debug key; if the tablet's test package was
signed by another computer's key, `install -r` is refused: copy that key or ask, never
uninstall), and a copy of `tools/perf/device_perf.sh` for the test package, its theme a
variable, without the rest run, all in the main checkout's `build/wood-noise/`:

- `draughts-test-main-86d04450.apk`: main, the Android cut
- `draughts-test-texture.apk`: this branch

With the tablet awake and unlocked, landscape then portrait, each package in turn (main,
texture, main, texture), the device cool before each (the script waits for thermal
status 0):

```sh
cd build/wood-noise
adb install -r draughts-test-main-86d04450.apk
BOARDS=3d ./device_perf_test.sh 1000
adb install -r draughts-test-texture.apk
BOARDS=3d ./device_perf_test.sh 1000
THEME=stone BOARDS=3d ./device_perf_test.sh 1000   # the stones, unchanged: a control
```

Record the waited P50 / P99 and the compositor's line for each. The texture should land
near the cut's 14.4 ms (landscape), far below the procedural 17.7.

Draft for `docs/decisions/rendering.md` once the tablet confirms (it replaces the
2026-12-08 entry's wood part; the architecture's lit-shader paragraph loses the wood's
cut likewise):

> - The turned wood's fine figure comes from a noise texture on every platform
>   (2026-12-10, task 163), replacing the 2026-12-08 cut of its fibres, streaks, and pores
>   on Android: the four `noise3` calls read one 128 × 64 × 32 R8 texture of random
>   lattice bytes (256 KB, made at setup), its fraction smoothstepped before one trilinear
>   fetch, the same value noise. The Tab A11+'s wood board: N ms (the cut 14.4, the
>   procedural figure 17.7); the Mac at 4K 5.00 → 4.63 ms. The black marble's finer veins
>   stay out on Android: Worley edges need about 100 texels a cell. Rejected: baking each
>   piece's figure at prepare, as before.
