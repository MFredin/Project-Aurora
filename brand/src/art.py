"""Manuscript illustrations: ink, rubric and gilt on the page, in the light or dark theme."""
import math
from marks import raven

def frame(w, h, m):
    """A scribe's ruled border: ink rule, red rule, gilt lozenges at the corners."""
    lozenge = lambda x, y: f'<path d="M{x} {y-5}L{x+5} {y}L{x} {y+5}L{x-5} {y}Z" fill="{m["ornament"]}"/>'
    return (f'<rect x="6" y="6" width="{w-12}" height="{h-12}" fill="none" stroke="{m["text"]}" stroke-width="1"/>'
            f'<rect x="11" y="11" width="{w-22}" height="{h-22}" fill="none" stroke="{m["accent"]}" stroke-width="1.6"/>'
            + "".join(lozenge(x, y) for x in (6, w-6) for y in (6, h-6)))

def bird(m, x, y, s, flip=False):
    art = raven(m["text"], m["background"], m["accent"])
    return f'<g transform="translate({x} {y}) scale({-s if flip else s} {s})">{art}</g>'

def leaf(x, y, angle, fill):
    return f'<path transform="translate({x} {y}) rotate({angle})" d="M0 0C3 -5 10 -5 14 0C10 5 3 5 0 0Z" fill="{fill}"/>'

def tree(m):
    """Yggdrasil as a marginal drawing, on a 200 x 220 page."""
    ink, red, gilt = m["text"], m["accent"], m["ornament"]
    line = lambda d, w: f'<path d="{d}" fill="none" stroke="{ink}" stroke-width="{w}" stroke-linecap="round"/>'
    trunk = f'<path d="M91 176C97 160 97 134 95 112L100 96L105 112C103 134 103 160 109 176C104 172 96 172 91 176Z" fill="{ink}"/>'
    limbs = "".join(line(d, w) for d, w in [
        ("M96 122C78 122 52 126 30 116", 4), ("M104 122C122 122 148 126 170 116", 4),
        ("M97 108C84 96 66 96 54 82C47 73 50 63 59 63", 3.2), ("M103 108C116 96 134 96 146 82C153 73 150 63 141 63", 3.2),
        ("M100 98C100 80 90 70 80 60C74 52 76 42 84 42", 2.8), ("M100 98C100 80 110 70 120 60C126 52 124 42 116 42", 2.8),
        ("M100 98V38", 2.2),
        ("M94 172C80 178 70 194 40 192C32 191 30 184 36 182", 3.4), ("M106 172C120 178 130 194 160 192C168 191 170 184 164 182", 3.4),
        ("M100 172C100 186 93 193 96 202", 3)])
    spots = [(59, 63, -20), (141, 63, 200), (84, 42, -35), (116, 42, 215), (100, 36, -90), (54, 82, 180), (146, 82, 0),
             (68, 96, 120), (132, 96, 60), (80, 60, 190), (120, 60, -10), (100, 66, -40), (100, 66, 220),
             (30, 116, 170), (170, 116, 10)]
    leaves = "".join(leaf(x, y, a, gilt if i % 3 else red) for i, (x, y, a) in enumerate(spots))
    disc = f'<circle cx="100" cy="84" r="62" fill="{gilt}" opacity=".16"/><circle cx="100" cy="84" r="62" fill="none" stroke="{gilt}" stroke-width="1"/>'
    return disc + trunk + limbs + leaves + bird(m, 18, 84, .38) + bird(m, 182, 84, .38, flip=True)

def flight(m, returning):
    """Huginn sets out; Muninn comes home carrying a leaf."""
    gilt, red = m["ornament"], m["accent"]
    disc = f'<circle cx="100" cy="100" r="66" fill="{gilt}" opacity=".16"/><circle cx="100" cy="100" r="66" fill="none" stroke="{gilt}" stroke-width="1"/>'
    trail = f'<path d="M24 184C54 196 110 196 176 166" fill="none" stroke="{red}" stroke-width="2.4" stroke-linecap="round" stroke-dasharray="1 9"/>'
    if not returning:
        return disc + trail + bird(m, 38, 40, 1.3) + leaf(162, 150, -30, gilt) + leaf(172, 138, -60, red)
    return disc + trail + bird(m, 162, 40, 1.3, flip=True) + f'<g transform="translate(42 90) scale(1.7)">{leaf(0, 0, 150, red)}</g>'
