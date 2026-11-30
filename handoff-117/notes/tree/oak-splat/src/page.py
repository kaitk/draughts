"""Writes ../index.html from ../results.json (analyze.py) and the PNGs (render.py)."""
import html, json, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
r = json.load(open(os.path.join(OUT, 'results.json')))
O = r['orders']
H = r['H']


def f(x, d=2):
    return '–' if x is None else ('%.*f' % (d, x))


def med(g, k, d=2, rng=True):
    s = O.get(g, {}).get(k)
    if not s: return '–'
    t = f(s['median'], d)
    return t + (' <span class="r">(%s–%s)</span>' % (f(s['p10'], d), f(s['p90'], d)) if rng else '')


def mean(g, k, d=2):
    s = O.get(g, {}).get(k)
    return f(s['mean'], d) if s else '–'


ORDER_COL = ['#d6a06e', '#c86e46', '#dcb446', '#82be5a', '#46b4aa', '#5a82dc', '#be78dc']


def sw(o): return '<span class="sw" style="background:%s"></span>' % ORDER_COL[min(int(o), 6)]


# Table 1: every branch by order
rows1 = []
for o in range(7):
    g = str(o); d = O[g]
    rows1.append('<tr><td>%s%s</td><td>%d</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%d%%</td></tr>' % (
        sw(o), 'trunk' if o == 0 else o, d['count'], f(d['total_length'] / H, 1), med(g, 'length_H', 3),
        med(g, 'nodes', 0), med(g, 'children', 0), round(100 * r['radius_at_floor'][g])))

# Table 2: resolved branches and the long limbs
groups = [('limb', 'limbs ≥ 0.15 H'), ('r1', '1'), ('r2', '2'), ('r3', '3'), ('r4', '4')]
rows2 = []
spec = [
    ('count', 'Count', lambda g: str(O[g]['count'])),
    ('length_H', 'Length / H', lambda g: med(g, 'length_H', 3)),
    ('ratio_parent', 'Length / parent length', lambda g: med(g, 'ratio_parent')),
    ('ratio_parent_rest', 'Length / parent beyond the fork', lambda g: med(g, 'ratio_parent_rest')),
    ('offset', 'Fork along parent (0 base, 1 tip)', lambda g: med(g, 'offset')),
    ('children', 'Children (median, mean)', lambda g: '%s, %s' % (med(g, 'children', 0, False), mean(g, 'children', 1))),
    ('children_per_H', 'Children per H of length', lambda g: med(g, 'children_per_H', 0)),
    ('angle', 'Angle off parent at the fork (°)', lambda g: med(g, 'angle', 0)),
    ('angle_vertical', 'Start angle off vertical (°)', lambda g: med(g, 'angle_vertical', 0)),
    ('elev_start', 'Elevation at start (°, + up)', lambda g: med(g, 'elev_start', 0)),
    ('elev_end', 'Elevation at end (°)', lambda g: med(g, 'elev_end', 0)),
    ('droop', 'Droop: start − end elevation (°)', lambda g: med(g, 'droop', 0)),
    ('turn_total', 'Turn, start to end direction (°)', lambda g: med(g, 'turn_total', 0)),
    ('sag_1', 'Tip above start line / length', lambda g: med(g, 'sag_1')),
    ('bow', 'Largest offset from chord / length', lambda g: med(g, 'bow')),
    ('path_over_chord', 'Path / chord', lambda g: med(g, 'path_over_chord')),
    ('path_over_chord_s4', 'Path / chord, every 4th node', lambda g: med(g, 'path_over_chord_s4')),
    ('share', 'Cross-section share at fork (r²/R²)', lambda g: med(g, 'share')),
    ('radius_ratio', 'Radius / parent radius at fork', lambda g: med(g, 'radius_ratio')),
    ('tip_taper', 'Tip radius / base radius', lambda g: med(g, 'tip_taper')),
]
head2 = '<tr><th>Measure</th>' + ''.join('<th>%s</th>' % (sw(g[-1]) + n if g != 'limb' else sw(1) + n) for g, n in groups) + '</tr>'
for k, name, fn in spec:
    rows2.append('<tr><td class="l">%s</td>%s</tr>' % (name, ''.join('<td>%s</td>' % fn(g) for g, _ in groups)))

# Pipe exponent, every fork above the radius floor
rows3 = ''.join('<td>%s</td>' % med(str(o), 'pipe_exponent') for o in range(1, 5))

# Limbs
rows4 = ''.join('<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>' % (
    f(l['height_H']), f(l['length_H']), f(l['reach_H']), f(l['tip_height_H']), f(l['elev_start'], 0), f(l['elev_chord'], 0), f(l['elev_end'], 0))
    for l in r['limbs'])

cs, ck = r['crown_splats'], r['crown_skeleton']
fol = ''.join('<td>%d%%</td>' % round(100 * x) for x in r['foliage_by_height'])
taper = ''.join('<td>%s</td>' % f(p['radius']) for p in r['trunk_profile'])
taper_h = ''.join('<th>%s</th>' % f(p['height_H']) for p in r['trunk_profile'])

page = f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Oak splat reference</title><style>body {{ background: #16181b; color: #d8d6d0; font: 15px/1.5 -apple-system, system-ui, sans-serif; margin: 0 auto; max-width: 1500px; padding: 16px; }}
h1 {{ font-size: 22px; }} h2 {{ font-size: 18px; margin-top: 36px; border-top: 1px solid #333; padding-top: 16px; }}
code {{ color: #e8c98a; }} a {{ color: #8fb8e8; }}
.row {{ display: flex; flex-wrap: wrap; gap: 12px; align-items: flex-start; }} figure {{ margin: 0; flex: 1 1 300px; }}
img {{ width: 100%; height: auto; display: block; border: 1px solid #333; }}
figcaption {{ font-size: 13px; color: #a8a6a0; margin-top: 4px; }}
.note {{ background: #22252a; border-left: 3px solid #e8c98a; padding: 8px 12px; }}
.bad {{ color: #e89a8a; }} li {{ margin-bottom: 6px; }}
.scroll {{ overflow-x: auto; }} table {{ border-collapse: collapse; font-size: 13px; font-variant-numeric: tabular-nums; margin: 8px 0; }}
th {{ font-weight: 500; color: #a8a6a0; text-align: right; padding: 4px 8px; border-bottom: 1px solid #333; white-space: nowrap; }}
td {{ text-align: right; padding: 4px 8px; border-bottom: 1px solid #2a2d31; white-space: nowrap; }} td.l {{ text-align: left; }}
.r {{ color: #8a8880; }} .sw {{ display: inline-block; width: 10px; height: 10px; border-radius: 2px; margin-right: 6px; }}</style></head><body>
<h1>An open-grown oak, measured from a Gaussian splat</h1>
<p>A third-party reconstruction from a public claude.ai artifact (no license stated, so it stays local): a Gaussian splat made from a walk-around video, its branch skeleton extracted by code, the radii from a pipe model calibrated on a RANSAC circle fit of the trunk. The species is not stated; the habit and leaves read as an oak grown in the open. The raw files are in <code>source/</code>, the decoder and measurements in <code>src/</code> (<code>decode.py</code>, <code>analyze.py</code>, <code>render.py</code>, <code>page.py</code>; pure Python, run with <code>python -I</code>). For the park's oaks of task 113 and the grower of task 117.</p>
<p class="note">All lengths are shares of the tree's height H (the skeleton's top over its root node, {f(H, 3)} splat units; the source's own figure is 0.827). The real size is unknown: at 15 m, H/100 is 15 cm and one skeleton node gap ({f(r['segment_length'] / H, 4)} H) is about 20 cm. Medians with the 10th–90th percentiles in grey.</p>

<h2>The tree</h2>
<div class="row">
<figure><img src="splats-front.png"><figcaption>The splats from the front (along z), base colour, far to near</figcaption></figure>
<figure><img src="splats-side.png"><figcaption>From the side (along x)</figcaption></figure>
</div>
<div class="row">
<figure><img src="skeleton-front.png"><figcaption>Skeleton from the front, each segment its radius wide, by order: {sw(0)}trunk {sw(1)}1 {sw(2)}2 {sw(3)}3 {sw(4)}4 {sw(5)}5 {sw(6)}6</figcaption></figure>
<figure><img src="skeleton-side.png"><figcaption>From the side</figcaption></figure>
<figure><img src="skeleton-top.png"><figcaption>From above</figcaption></figure>
</div>
<div class="row">
<figure><img src="skeleton-front-main.png"><figcaption>Trunk, limbs and branches only (orders 0–2), front</figcaption></figure>
<figure><img src="skeleton-side-main.png"><figcaption>The same from the side</figcaption></figure>
<figure><img src="splats-wood-side.png"><figcaption>The splats the source flags as wood, side</figcaption></figure>
</div>

<h2>Whole-tree numbers</h2>
<div class="scroll"><table>
<tr><td class="l">Trunk radius at the root node / H</td><td>{f(r['trunk_radius'] / H, 3)}</td><td class="l r">a 15 m tree: 0.5 m radius, a metre across</td></tr>
<tr><td class="l">Lowest limb on the trunk</td><td>{f(r['first_limb_H'])} H</td><td class="l r">three short limbs at 0.07–0.14 H hang to the ground</td></tr>
<tr><td class="l">Lowest long limb (≥ 0.5 H long)</td><td>{f(r['limbs'][3]['height_H'])} H</td><td class="l r">the crown's main scaffold starts here</td></tr>
<tr><td class="l">The trunk's own axis ends at</td><td>{f(r['trunk_tip_height_H'])} H</td><td class="l r">its line from root to tip leans {f(r['trunk_lean_deg'], 0)}°; path {f(O['0']['length_H']['median'])} H long, wandering</td></tr>
<tr><td class="l">Limbs on the trunk (all, ≥ 0.15 H long)</td><td>{O['1']['count']}, {O['limb']['count']}</td><td class="l r">the rest are stubs of 1–3 nodes</td></tr>
<tr><td class="l">Crown width, skeleton (x, z)</td><td>{f(ck['width_x_H'])}, {f(ck['width_z_H'])} H</td><td class="l r">extremes</td></tr>
<tr><td class="l">Crown width, leaf splats (x, z)</td><td>{f(cs['width_x_H'])}, {f(cs['width_z_H'])} H</td><td class="l r">1st–99th percentile, opacity ≥ 0.25, above 0.08 H</td></tr>
<tr><td class="l">Leaves from, to</td><td>{f(cs['low_H'])}–{f(cs['top_H'])} H</td><td class="l r">2nd and 99.5th percentile of height</td></tr>
<tr><td class="l">Wood share of the opaque splats</td><td>{round(100 * cs['wood_share'])}%</td><td class="l r">the source's wood flag</td></tr>
</table></div>
<p>Leaf splats by height (tenths of H, from the ground):</p>
<div class="scroll"><table><tr>{''.join('<th>%d–%d</th>' % (10 * i, 10 * i + 10) for i in range(10))}</tr><tr>{fol}</tr></table></div>
<p>The trunk's radius against its base, up its axis (height in H):</p>
<div class="scroll"><table><tr>{taper_h}</tr><tr>{taper}</tr></table></div>

<h2>Every branch, by order</h2>
<div class="scroll"><table><tr><th>Order</th><th>Count</th><th>Total length / H</th><th>Length / H</th><th>Nodes</th><th>Children</th><th>Nodes at the radius floor</th></tr>
{''.join(rows1)}</table></div>
<p>Most branches of orders 1–4 are one to three nodes long, the extraction's floor (about 0.03 H). The table below keeps the resolved ones.</p>

<h2>Resolved branches (≥ 6 nodes) and the long limbs</h2>
<div class="scroll"><table>{head2}{''.join(rows2)}</table></div>
<p>Pipe exponent at forks above the floor, r₀ⁿ = r₁ⁿ + r₂ⁿ (orders 1, 2, 3, 4):</p>
<div class="scroll"><table><tr><th>1</th><th>2</th><th>3</th><th>4</th></tr><tr>{rows3}</tr></table></div>
<p>The exponent near 2.4–2.5 is the source's pipe model, not a measurement: only the trunk's radius was fitted.</p>
<p>Sibling rotate angle about the parent (all branches): {med('1', 'rotate', 0)}°, {med('2', 'rotate', 0)}°, {med('3', 'rotate', 0)}° for orders 1–3, a mean near 90°: uniform, so no phyllotaxis shows.</p>

<h2>The long limbs</h2>
<div class="scroll"><table><tr><th>Fork height / H</th><th>Length / H</th><th>Reach out / H</th><th>Tip height / H</th><th>Start elevation (°)</th><th>Chord elevation (°)</th><th>End elevation (°)</th></tr>{rows4}</table></div>
<p>The chord, root to tip, runs level low on the trunk and rises up it: about 0° below 0.3 H, 15–35° at 0.35–0.6 H, 35–50° above 0.6 H (off vertical: 90° low to 45° high). A limb leaves the trunk near level whatever its height (median {med('limb', 'elev_start', 0, False)}°) and turns: low limbs run out and droop or curl back up, high limbs climb.</p>

<h2>What to take into our oak</h2>
<p>For an <code>OAK_HABIT</code> beside <code>MAPLE_HABIT</code> in <code>src/model3d/tree_whole.goose</code> and a park oak's <code>Whole</code> (as <code>rooms::whole_tree</code> sets the maple's), and the shadow grower's <code>OAK</code> <code>Species</code> in <code>trees.goose</code>:</p>
<ul>
<li><code>Whole.crown</code>, <code>Whole.middle</code>: the crown wider than tall, half width 0.56–0.62 H (x and z alike), half height 0.42 H, its middle at 0.52 H; leaves from 0.10 H, a skirt of low limbs carrying 40% of the leaves below 0.3 H. The maple's is 0.45 H wide, 0.43 H high at 0.57 H.</li>
<li><code>Whole.fork</code>: 0.06–0.07 H for the lowest (short, hanging) limbs; the long scaffold from 0.2 H. A park oak: about 0.1 H, against the maple's 0.14 H.</li>
<li><code>Whole.leader</code>: the axis goes on to 0.88 H but halves its radius by 0.45 H and wanders (lean 15°): decurrent, so about 0.5–0.6 with the last limb leading on, or 0.9 with <code>Growth.elbows</code> on the trunk.</li>
<li><code>Whole.girth</code>: radius 0.033 H at the foot (0.5 m at 15 m).</li>
<li><code>Whole.limbs</code> (low, high): about <code>{{ 88.0, 45.0 }}</code> from the limbs' chords, against the maple's 62, 28; or <code>Growth.limb_angle</code> <code>1, 90, 45</code>. Since a limb starts near level everywhere, Sapling's down angle at the fork could be 85–90° with <code>Habit.rise[1]</code> doing the climbing.</li>
<li><code>Habit.children</code>: the trunk 20–25 limbs that matter (65 with stubs); a limb {med('limb', 'children', 0, False)} branches (about 30 per H of its length); a branch {med('r2', 'children', 0, False)} median, {mean('r2', 'children', 1)} mean; a branchlet {med('r3', 'children', 0, False)}, {mean('r3', 'children', 1)}. Orders 3–4 are undercounted inside the leaves, so about <code>[22, 20, 8, 8, 0]</code>, against the maple's 12, 12, 10, 8.</li>
<li><code>Habit.ratio</code>: a limb 0.63 H long median (0.22–1.03), about 0.8 of the trunk's axis beyond its fork (the grower takes a limb's length from the crown, not <code>ratio[0]</code>); branches 0.20 of their limb (0.57 at the 90th percentile), branchlets 0.25 (0.59). Divided by the grower's mean shape factor (0.78), <code>ratio</code> about <code>[1.0, 0.4, 0.4, 0.5, 0.0]</code>, shorter than the maple's 0.7, 0.5, 0.42: the oak's long limbs carry many short branches.</li>
<li><code>Habit.start</code>: children from 0.15 of the parent onward (10th percentile of the fork's place 0.15–0.16), evenly to 0.8: the maple's 0.12, 0.1, 0.1 fit.</li>
<li><code>Habit.angle</code>: branches leave their parent at 82–89° median (p10 48–57°, p90 117–127°), wider than the maple's 48–52° and <code>OAK.angle</code>'s 55°: try 70–80°, with the ±14° roll widened to ±25°.</li>
<li><code>Habit.rise</code>, <code>Habit.sag</code>: limbs end higher than they start (+15° chord, tips above the start line by 0.07 L): <code>rise[1]</code> high, <code>sag[1]</code> low. Branches and branchlets droop by 14–15° from start to end and end 0.07–0.09 L below their start line: <code>sag[2]</code>, <code>sag[3]</code> as the maple's or more, <code>rise[2]</code> lower. Twigs (order 4) droop less (12°, 0.02 L).</li>
<li><code>Habit.crook</code>, <code>Habit.wave</code>, <code>Growth.elbows</code>: the limbs' path is 1.39× their chord over every fourth node (1.57× node by node), bowing 0.15 L off it and turning 77° from start to end; branches 1.25×, branchlets 1.22×, twigs 1.13×. Much more crooked than the maple (oak's zig-zag): <code>crook</code> and <code>wave</code> at levels 1–2 about twice the maple's, and elbows on (1–3 a limb).</li>
<li><code>Habit.share</code>: a limb's cross-section 0.26 of the trunk's at the fork (radius 0.51), branches 0.24, branchlets 0.31 (floor-biased): close to the maple's 0.22, 0.2, 0.16, 0.2.</li>
<li>Rotate: nothing to take; keep the golden angle.</li>
</ul>

<h2>Where the extraction is unreliable</h2>
<ul>
<li class="bad">Radii are a model, not measured: only the trunk's circle was fitted, the rest follows a pipe rule (exponent about 2.5), and every radius is clamped to a floor of {f(r['min_radius'] / r['trunk_radius'], 3)} of the trunk's: 61% of order-3 nodes, 76% of order 4, 95% of order 5 sit on it. The shares above order 2 say little.</li>
<li class="bad">Orders 5–6 (91 branches, 2% of the length) are short twigs inside the foliage, two or three nodes each: noise. Orders 3–4 are mostly at the floor of two or three nodes too; the fine twigs, hidden by leaves, are missing, so counts and lengths there are low.</li>
<li class="bad">The paths zig-zag at the node spacing (about 0.014 H): part of the crookedness is the extraction stepping between splat clusters; every fourth node takes the limbs' path/chord from 1.57 to 1.39.</li>
<li class="bad">Angles at forks come from the first fifth of the child (at least 2.5 node gaps), so they carry the same jitter; the spread (p10–p90 about 50–125°) is wide, the medians steadier. Children going back toward the trunk (angle above 90°) are common, partly real (oak's crooked wood), partly the extraction.</li>
<li class="bad">Several long order-1 limbs run beside the trunk for their first 0.2–0.4 H (a thick second stem in the front view), likely the extraction splitting the trunk's splats; the three lowest limbs end at the ground, which may be grass splats joined in.</li>
<li class="bad">The rotate angle is uniform: the extraction does not keep phyllotaxis, if it shows at this scale at all.</li>
</ul>
</body></html>
'''
open(os.path.join(OUT, 'index.html'), 'w', encoding='utf-8').write(page)
print('wrote index.html')
