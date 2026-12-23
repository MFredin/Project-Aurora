"""Master geometry for the Ravnory marks. Edit here, then run build.py."""
# Full raven, facing right, 100x100 artboard.
RAVEN = ("M93 37C92 25 81 17 68 18C57 14 46 19 41 29C37 37 30 46 23 57C16 67 9 79 3 93L11 90L12 97"
         "C20 88 26 82 31 78C47 78 60 70 66 58L59 59L69 51L62 51L72 44L66 43C69 40 73 39 77 38"
         "C83 37 89 37 90 42C92 41 93 39 93 37Z")
EYE = (65.5, 29, 3.4)
BILL = "M70 30.500C78 29 86 31 92 36"                       # cut line along the bill
WING = "M52 40C51 53 39 64 17 82"                          # cut line along the folded wing
# Head only, for 32px and below.
HEAD = ("M96 49C95 29 77 15 55 17C36 17 24 31 21 49C18 66 13 78 6 90L23 85L24 96L38 84L43 94L52 79"
        "L62 84L62 70C66 62 72 57 80 56C87 55 92 57 93 63C96 59 97 54 96 49Z")
HEAD_EYE = (58, 37, 6.5)
HEAD_BILL = "M65 41C76 38 87 41 95 49"
BOOK = "M6 79C22 72 39 74 50 84C61 74 78 72 94 79M50 71V84"

def raven(fill, hole, eye=None, detail=True):
    x, y, r = EYE
    cuts = f'<path d="{BILL}" stroke="{hole}" stroke-width="1.800" fill="none" stroke-linecap="round"/><path d="{WING}" stroke="{hole}" stroke-width="2.200" fill="none" stroke-linecap="round"/>' if detail else ''
    return f'<path d="{RAVEN}" fill="{fill}"/>{cuts}<circle cx="{x}" cy="{y}" r="{r}" fill="{eye or hole}"/>'

def head(fill, hole, eye=None):
    x, y, r = HEAD_EYE
    return f'<path d="{HEAD}" fill="{fill}"/><path d="{HEAD_BILL}" stroke="{hole}" stroke-width="3.500" fill="none" stroke-linecap="round"/><circle cx="{x}" cy="{y}" r="{r}" fill="{eye or hole}"/>'

def pair(fill, hole, accent, book=None):
    """Huginn and Muninn over an open book, 100x100."""
    one = f'<g transform="translate(.5 17) scale(.515)">{raven(fill, hole, accent)}</g>'
    two = f'<g transform="translate(99.500 17) scale(-.515 .515)">{raven(fill, hole, accent)}</g>'
    book = f'<path d="{BOOK}" stroke="{book or accent}" stroke-width="5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
    return one + two + book
