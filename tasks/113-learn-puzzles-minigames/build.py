"""Builds tasks/113-learn-puzzles-minigames/concept.html from concept.md (a small Markdown subset,
plus <!-- board ... --> comments drawn as inline SVG). Usage: md2html.py IN.md OUT.html"""
import html
import re
import sys

src, out = sys.argv[1], sys.argv[2]
lines = open(src, encoding="utf-8").read().replace(
    "[concept.html](concept.html) is this page with pictures.",
    "[concept.md](concept.md) is its source.").split("\n")


def slug(t):
    t = re.sub(r"[`*]", "", t).lower()
    t = re.sub(r"[^\w\- ]", "", t)
    return t.strip().replace(" ", "-")


def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"&lt;(https?://[^&\s]+)&gt;", r'<a href="\1">\1</a>', t)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    t = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"(?<![\w*])\*([^*\s][^*]*)\*(?![\w*])", r"<em>\1</em>", t)
    def link(m):
        text, href = m.group(1), m.group(2)
        if href.endswith(".md") and not href.startswith("http"):
            pass
        return f'<a href="{href}">{text}</a>'
    t = re.sub(r"\[([^\]]+)\]\(([^)\s]+)\)", link, t)
    return t


# --- boards -------------------------------------------------------------------------

LIGHT, DARK = "#eadcbf", "#9b7653"
WHITE, WHITE_EDGE = "#f1e3c4", "#8f7450"
BLACK, BLACK_EDGE = "#34312e", "#8a8580"
PATH = "#4f8a3c"


def sq(name):
    return ord(name[0]) - ord("a"), int(name[1:]) - 1


def board_svg(attrs):
    n = int(attrs.get("size", "8"))
    s = 32
    m = 18  # margin for the coordinates
    w = n * s + m
    def xy(name):
        x, y = sq(name)
        return m + x * s + s / 2, (n - 1 - y) * s + s / 2
    out = [f'<svg viewBox="0 0 {w} {w}" role="img" aria-label="{html.escape(attrs.get("caption", ""))}">']
    out.append(f'<rect x="{m}" y="0" width="{n*s}" height="{n*s}" fill="{LIGHT}"/>')
    for y in range(n):
        for x in range(n):
            if (x + y) % 2 == 0:
                out.append(f'<rect x="{m+x*s}" y="{(n-1-y)*s}" width="{s}" height="{s}" fill="{DARK}"/>')
    for x in range(n):
        out.append(f'<text x="{m+x*s+s/2}" y="{n*s+13}" class="co">{chr(97+x)}</text>')
    for y in range(n):
        out.append(f'<text x="{m/2}" y="{(n-1-y)*s+s/2+4}" class="co">{y+1}</text>')
    def names(key):
        v = attrs.get(key, "")
        return [p for p in v.split(",") if p]
    for r in names("rocks"):
        cx, cy = xy(r)
        out.append(f'<path d="M{cx-11},{cy+8} L{cx-8},{cy-5} L{cx-1},{cy-10} L{cx+8},{cy-7} L{cx+11},{cy+3} '
                   f'L{cx+6},{cy+9} Z" fill="#8d8a85" stroke="#5d5a55" stroke-width="1.5"/>')
    path = names("path")
    if len(path) > 1:
        pts = " ".join(f"{xy(p)[0]:.1f},{xy(p)[1]:.1f}" for p in path)
        out.append(f'<polyline points="{pts}" fill="none" stroke="{PATH}" stroke-width="4" '
                   f'stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="1 7" marker-end="url(#ah)"/>')
    for st in names("stars"):
        cx, cy = xy(st)
        pts = []
        import math
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = 11 if i % 2 == 0 else 4.8
            pts.append(f"{cx + r*math.cos(a):.1f},{cy + r*math.sin(a):.1f}")
        out.append(f'<polygon points="{" ".join(pts)}" fill="#f2c641" stroke="#a9811c" stroke-width="1"/>')
    for side, fill, edge in (("white", WHITE, WHITE_EDGE), ("black", BLACK, BLACK_EDGE)):
        for p in names(side):
            king = p.startswith("K")
            cx, cy = xy(p[1:] if king else p)
            out.append(f'<circle cx="{cx}" cy="{cy}" r="12" fill="{fill}" stroke="{edge}" stroke-width="2"/>')
            if king:
                c = "#b08a3c"
                out.append(f'<path d="M{cx-7},{cy+4} L{cx-7},{cy-4} L{cx-3.5},{cy} L{cx},{cy-6} L{cx+3.5},{cy} '
                           f'L{cx+7},{cy-4} L{cx+7},{cy+4} Z" fill="{c}"/>')
    out.append("</svg>")
    return "".join(out)


def board_figure(comment):
    attrs = dict(re.findall(r'(\w+)=("[^"]*"|\S+)', comment))
    attrs = {k: v.strip('"') for k, v in attrs.items()}
    cap = inline(attrs.get("caption", ""))
    cls = "b10" if attrs.get("size") == "10" else "b8"
    return f'<figure class="board {cls}">{board_svg(attrs)}<figcaption>{cap}</figcaption></figure>'


# --- blocks -------------------------------------------------------------------------

body = []
toc = []
i = 0
title = ""
first_para_done = False


def flush_para(buf):
    if buf:
        body.append("<p>" + inline(" ".join(x.strip() for x in buf)) + "</p>")


para = []
while i < len(lines):
    ln = lines[i]
    if ln.startswith("<!-- board"):
        flush_para(para); para = []
        figs = []
        while i < len(lines) and (lines[i].startswith("<!-- board") or (lines[i].strip() == "" and i + 1 < len(lines) and lines[i+1].startswith("<!-- board"))):
            if lines[i].startswith("<!-- board"):
                figs.append(board_figure(lines[i]))
            i += 1
        body.append('<div class="boards">' + "".join(figs) + "</div>")
        continue
    m = re.match(r"^(#{1,3}) (.*)$", ln)
    if m:
        flush_para(para); para = []
        level, text = len(m.group(1)), m.group(2)
        if level == 1:
            title = re.sub(r"[`*]", "", text)
            body.append(f"<h1>{inline(text)}</h1>")
        else:
            sid = slug(text)
            if level == 2:
                toc.append((sid, inline(text), []))
            elif toc:
                toc[-1][2].append((sid, inline(text)))
            body.append(f'<h{level} id="{sid}">{inline(text)}</h{level}>')
        i += 1
        continue
    if re.match(r"^!\[", ln):
        flush_para(para); para = []
        icons = re.findall(r"!\[([^\]]*)\]\(([^)]+)\)", ln)
        body.append('<div class="icons">' + "".join(
            f'<figure><img src="{h}" alt="{html.escape(a)}"><figcaption>{html.escape(a)}</figcaption></figure>'
            for a, h in icons) + "</div>")
        i += 1
        continue
    if ln.startswith("|"):
        flush_para(para); para = []
        rows = []
        while i < len(lines) and lines[i].startswith("|"):
            rows.append([c.strip() for c in lines[i].strip().strip("|").split("|")])
            i += 1
        head, rest = rows[0], rows[2:]
        t = ['<div class="table"><table><thead><tr>']
        t += [f"<th>{inline(c)}</th>" for c in head]
        t.append("</tr></thead><tbody>")
        for r in rest:
            t.append("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>")
        t.append("</tbody></table></div>")
        body.append("".join(t))
        continue
    mb = re.match(r"^(\s*)(- |\d+\. )(.*)$", ln)
    if mb and not mb.group(1):
        flush_para(para); para = []
        ordered = mb.group(2) != "- "
        items = []
        while i < len(lines):
            m2 = re.match(r"^(- |\d+\. )(.*)$", lines[i])
            if m2 and (m2.group(1) == "- ") != ordered:
                items.append([m2.group(2)])
                i += 1
            elif items and lines[i].startswith("  ") and lines[i].strip():
                items[-1].append(lines[i].strip())
                i += 1
            else:
                break
        tag = "ol" if ordered else "ul"
        body.append(f"<{tag}>" + "".join("<li>" + inline(" ".join(it)) + "</li>" for it in items) + f"</{tag}>")
        continue
    if ln.strip() == "":
        if para:
            flush_para(para); para = []
            if not first_para_done:
                first_para_done = True
                body.append("<!--TOC-->")
        i += 1
        continue
    para.append(ln)
    i += 1
flush_para(para)

toc_html = ['<nav class="toc"><h2>Contents</h2><ol>']
for sid, text, subs in toc:
    toc_html.append(f'<li><a href="#{sid}">{text}</a>')
    if subs:
        toc_html.append("<ol>" + "".join(f'<li><a href="#{s}">{t}</a></li>' for s, t in subs) + "</ol>")
    toc_html.append("</li>")
toc_html.append("</ol></nav>")
doc = "\n".join(body).replace("<!--TOC-->", "".join(toc_html), 1)

css = """
:root { --bg: #f7f3ec; --fg: #2b2723; --muted: #6b635a; --line: #ddd2c2; --card: #fffdf8;
        --link: #2f6d8a; --code: #efe7da; }
@media (prefers-color-scheme: dark) {
  :root { --bg: #1f1d1b; --fg: #ece5da; --muted: #b0a698; --line: #3d3833; --card: #282522;
          --link: #8cc3dc; --code: #34302b; }
}
* { box-sizing: border-box; }
html { -webkit-text-size-adjust: 100%; }
body { margin: 0; background: var(--bg); color: var(--fg);
       font: 17px/1.55 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
main { max-width: 46rem; margin: 0 auto; padding: 24px 16px 64px; }
h1 { font-size: 1.75rem; line-height: 1.2; margin: 0.4em 0 0.6em; }
h2 { font-size: 1.35rem; margin: 2em 0 0.5em; padding-top: 0.6em; border-top: 1px solid var(--line); }
h3 { font-size: 1.1rem; margin: 1.6em 0 0.4em; }
a { color: var(--link); }
code { background: var(--code); padding: 0.05em 0.3em; border-radius: 4px; font-size: 0.88em;
       overflow-wrap: anywhere; }
p, li { overflow-wrap: break-word; }
li { margin: 0.25em 0; }
.toc { background: var(--card); border: 1px solid var(--line); border-radius: 10px; padding: 4px 18px 10px; }
.toc h2 { border: 0; margin: 0.6em 0 0.2em; padding: 0; font-size: 1.05rem; }
.toc ol { margin: 0.2em 0; padding-left: 1.3em; }
.toc ol ol { font-size: 0.93em; }
.table { overflow-x: auto; margin: 1em 0; border: 1px solid var(--line); border-radius: 8px; }
table { border-collapse: collapse; width: 100%; font-size: 0.86rem; line-height: 1.4; background: var(--card); }
th, td { text-align: left; vertical-align: top; padding: 6px 9px; border-bottom: 1px solid var(--line); }
th { background: var(--code); }
tr:last-child td { border-bottom: 0; }
.icons { display: flex; flex-wrap: wrap; gap: 14px; margin: 0.6em 0 1em; }
.icons figure { margin: 0; text-align: center; width: 76px; }
.icons img { width: 52px; height: 52px; display: block; margin: 0 auto; padding: 9px; box-sizing: border-box; border-radius: 50%; background: #ece5da; color: #2b2723; }
.icons figcaption { font-size: 0.75rem; color: var(--muted); line-height: 1.25; margin-top: 3px; }
.boards { display: flex; flex-wrap: wrap; gap: 18px; margin: 1.2em 0; align-items: flex-start; }
.board { margin: 0; flex: 0 1 auto; }
.board.b8 { width: min(100%, 280px); }
.board.b10 { width: min(100%, 340px); }
.board svg { width: 100%; height: auto; display: block; }
.board figcaption { font-size: 0.85rem; color: var(--muted); margin-top: 6px; line-height: 1.35; }
.co { font: 10px system-ui, sans-serif; fill: var(--muted); text-anchor: middle; }
"""

page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Learn, Puzzles, Mini-games</title>
<style>{css}</style>
</head>
<body>
<main>
{doc}
<svg width="0" height="0" style="position:absolute"><defs><marker id="ah" viewBox="0 0 10 10" refX="5" refY="5"
 markerWidth="4" markerHeight="4" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{PATH}"/></marker></defs></svg>
</main>
</body>
</html>
"""
open(out, "w", encoding="utf-8", newline="\n").write(page)
print("wrote", out, len(page), "bytes;", len(toc), "sections")
