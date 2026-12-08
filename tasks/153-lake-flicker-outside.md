# 153: Lake flicker outside

Status: done

The lake seen through the library's windows (autumn, the grove's park) flickered with the
camera still: a one-pixel line along the water's far edge, near the sun's azimuth, jumped
between the water's grey and near white from frame to frame.

The cause: `PARK_FN`'s lake called `sky()` for the mirrored sky inside `if (lake_edge >
0.001)`, and `sky()` takes `fwidth` of the angle to the sun for the disc's edge. Where a
2×2 quad straddles the water's edge, part of it skips the branch, so the derivative read
undefined values; a huge one widened the sun's disc over the mirrored direction, a white
line that changed each frame. Not the wind, the dust, SMAA or HDR: the line flickered with
the wind frozen, `--aa off` and `--hdr off` alike.

The fix: `sky_px(d, px)` takes the pixel's width; `sky()` keeps the screen's `fwidth`, and
the lake passes the view's own pixel width, taken before the branch. The water's look is
otherwise the same: every pixel of a frame after the fix equals the same pixel in one of
the frames before (the line now always takes its clean value). No ripple or motion
changed; the water has none over time.

## Measured (2026-12-08)

The light tuner, `--light physical --season autumn --woods ours --size 1600x1000
--plan-eye 4.5,6.0,1.5 --plan-at 4.5,9.0,1.35 --fov 40`, a still walk (`--walk-frames DIR
--walk-path turn --walk-turn 0 --walk-count 24`), mean absolute change of luminance
between consecutive frames (sRGB levels):

| Region | Before | After |
| --- | --- | --- |
| The water's far edge by the sun (500,436 60×10), SMAA | mean 2.63, p99 110, max 131, 6.7% of pixels | 0 |
| The same, `--aa off` | mean 1.84, p99 108, max 130 | 0 |
| The whole frame: pixels that change over 24 frames | 110 (30 with `--aa off`) | 0 |

Before and after, four frames each: `build/notes/lake-flicker/before-after-4-frames.png`
(the full frames `before-full.png`, `after-full.png`).

## Acceptance criteria

- [x] The lake steady from a still camera, its look otherwise unchanged
- [x] `scripts/test.sh ui` passes
