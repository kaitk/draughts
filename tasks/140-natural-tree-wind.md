# 140: Natural tree wind from wind-spectrum and branch-dynamics research

Status: todo

Replace the current tree wind (constant sine/noise sway plus fixed-interval sideways gusts
in `rooms::wind_of` and `shaders::TREE_WOOD_VERT` / `TREE_LEAF_VERT`) with a physically
grounded wind model built from the ground up from wind-engineering and tree-animation
literature.

## What is wrong now (2026-12-06 review in `light_tune`)

- The base wind is barely visible at low amplitudes and reads as constant mechanical motion
  when turned up; real trees are never in steady constant oscillation.
- Gusts fire on a fixed timer (`Gust every`) rather than arriving sporadically with random
  inter-arrival times and durations (e.g. 4–5 s gusts separated by quiet lulls).
- A gust shifts the whole tree sideways as one body, instead of a travelling turbulent
  eddy exciting branches and leaves locally at their own natural frequencies.
- The short lawn grass currently sways in the wind much more than the tree; short, low
  lawn grass should barely move at all, whereas the large maple leaves and distal branches
  should show much stronger response to gusts.

## Goal

- **Slow, organically swelling base breeze:** long-period, non-repeating modulation so the
  tree alternates between near-stillness and gentle slow breathing, never constant motion.
- **Sporadic 4–5 s gusts:** stochastic arrival times and amplitudes (Poisson / filtered
  noise bursts) travelling spatially across the crown so near and far boughs respond out
  of phase and leaves ruffle locally rather than swinging the whole tree sideways.
- **Hierarchical branch & leaf response:** grounded in real prior art — e.g. von Kármán /
  Davenport atmospheric wind spectra for turbulent velocity, and Habel et al. 2009
  (*Physically Guided Animation of Trees*) / Stam 1997 (*Stochastic Dynamics*) / Pirk et
  al. 2014 for damped second-order branch modes (stiff trunk/primary boughs swaying slowly,
  secondary branches oscillating faster with phase lag, and high-frequency petiole leaf
  flutter driven by local gust energy).
- **Consistent with the room shadow:** the tree shadow map / wind shift into the library
  follows the same travelling gust field so sunbeams on the table and floor breathe and
  ruffle in sync with the leaves seen through the window.
- **Performance:** zero frame-loop allocations; cheap enough to run on desktop and tablet
  within the existing vertex-shader wind budget.

## Plan

1. **Literature survey & model design:** review Habel et al. 2009, Stam 1997, Akagi &
   Kitajima 2006, and von Kármán / Davenport gust spectra; pick the leanest formulation
   that captures slow swelling base wind, stochastic travelling gusts, per-branch natural
   frequencies/damping, and leaf flutter without per-frame CPU mesh rebuilds.
2. **Prototype & verify:** implement the wind field on CPU (small fixed state in `rooms`
   or `render3d`, updated per frame) and spatial/hierarchical displacement in the wood and
   leaf vertex shaders; check stillness between gusts, 4–5 s gust ruffling, and synchronized
   room-floor shadows in `light_tune` on the Espoo QSM maple.
3. **Measure & integrate:** verify zero allocations and frame cost on Mac and tablet, and
   record the design decision in `docs/decisions/rendering.md`.
