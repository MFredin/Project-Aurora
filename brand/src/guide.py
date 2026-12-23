"""Builds guide/guide.html from the tokens and generated assets."""
import pathlib
ROOT = pathlib.Path(__file__).resolve().parents[1]

def build(T, contrast):
    C = T["color"]; L, D = C["light"], C["dark"]
    pages = []
    def page(kicker, title, body):
        pages.append(f'<section><div class="kick">{kicker}</div><h1>{title}</h1>{body}<footer><span>RAVNORY BRAND GUIDE · 1.0</span><span>{len(pages)+1}</span></footer></section>')
    def table(rows, head=None):
        h = "<tr>" + "".join(f"<th>{x}</th>" for x in head) + "</tr>" if head else ""
        return "<table>" + h + "".join("<tr>" + "".join(f"<td>{c}</td>" for c in r) + "</tr>" for r in rows) + "</table>"
    def ul(items): return "<ul>" + "".join(f"<li>{i}</li>" for i in items) + "</ul>"
    def img(src, w, bg=None, pad=18):
        st = f"background:{bg};padding:{pad}px;border-radius:12px" if bg else ""
        return f'<span class="art" style="{st}"><img src="../{src}" style="width:{w}px"></span>'
    def swatches(mode):
        return '<div class="sw">' + "".join(f'<div><i style="background:{v}"></i><b>{k}</b><span>{v}</span></div>' for k, v in C[mode].items()) + "</div>"

    pages.append(f'<section class="cover"><img src="../imagery/world-tree-light.svg" width="400"><div><h1>Ravnory</h1><div class="rule"></div><p>{T["tagline"]}</p><small>Brand guide · 1.0</small></div></section>')
    page("FOUNDATION", "What Ravnory is", '<p class="lead">A reading companion that keeps what you read. Odin\'s ravens fly out each day and come home with what they have seen: <b>Huginn is thought, Muninn is memory.</b> Reading does the same.</p><div class="two"><div>'
         + table([("Mythic", "Stories matter and endure. Depth, never costume."), ("Warm", "Welcoming at any level. No guilt, no nagging."), ("Crafted", "Real typography, detail where you linger."), ("Scholarly", "Respects the text and your notes.")], ["Personality", "Meaning"])
         + "</div><div>" + table([("Occasional", "A calm shelf and “Resume”."), ("Casual", "Gentle progress, a yearly look back."), ("Semi-Pro", "Highlights, review, goals, tags."), ("Hardcore", "Library tools, notes, export, statistics.")], ["Reader (later)", "What they see"])
         + "<p>One brand for all four. Only the depth of the interface changes.</p></div></div>")
    page("VOICE", "How it speaks", '<p class="lead">A well-read friend: plain, warm, exact. Myth belongs in moments, not in menus.</p>'
         + table([("“You left off in Völuspá.”", "“Don’t lose your streak!”"), ("“Two passages came back today.”", "“Crush your reading goals!”"), ("“Nothing to bring home yet. Mark a line while you read.”", "“No data.”"), ("“We couldn’t open that file. It may not be an EPUB.”", "“The ravens got lost!”")], ["Say", "Don’t say"])
         + "<h3>Vocabulary</h3>" + table([("Library", "Books and shelves"), ("Memory", "Highlights, notes and review"), ("Journey", "Progress, goals and history"), ("Settings", "Preferences, import and export")], ["Navigation", "Holds"])
         + "<p>Huginn and Muninn are named in onboarding and empty states only. Errors are always literal.</p>")
    page("LOGO", "Three marks, one family", '<div class="row">' + img("logos/ravnory-lockup-horizontal-color.svg", 420, L["background"]) + img("logos/ravnory-lockup-horizontal-color-on-dark.svg", 420, D["background"]) + '</div><div class="row">'
         + "".join(f'<figure>{img(s, 150, L["background"])}<figcaption><b>{a}</b><br>{b}</figcaption></figure>' for s, a, b in [("logos/ravnory-pair-color.svg", "The pair", "The brand mark. 48 px and up."), ("logos/ravnory-raven-color.svg", "The raven", "App icon and avatars. 48 px and up."), ("logos/ravnory-head-color.svg", "The head", "Favicons and anything under 48 px.")])
         + f'<figure>{img("logos/ravnory-lockup-stacked-color.svg", 200, L["background"], 10)}<figcaption><b>Stacked</b><br>With the tagline.</figcaption></figure></div>')
    page("LOGO", "Using it well", '<div class="two"><div><h3>Space and size</h3>' + ul(["Clear space on every side: a quarter of the mark’s height.", "Horizontal lockup: at least 120 px wide on screen.", "Below 48 px, switch to the head.", "Single colour: use the mono files. Their cut lines are truly transparent."])
         + "<h3>Don’t</h3>" + ul(["Recolour the ravens in the accent colour.", "Stretch, rotate, outline or add effects. The same marks appear on every screen.", "Separate the pair’s birds from the book.", "Retype the wordmark. Use the supplied files."]) + '</div><div><h3>Single colour</h3><div class="row">'
         + img("logos/ravnory-pair-mono-ink.svg", 130, L["background"]) + img("logos/ravnory-pair-mono-light.svg", 130, L["accent"]) + '</div><h3>App icons</h3><div class="row">'
         + img("icons/app-icon-192.png", 110) + img("icons/app-icon-maskable-192.png", 110) + img("icons/favicon-48.png", 48) + img("icons/favicon-16.png", 16) + "</div></div></div>")
    page("COLOUR", "Vellum for day, leather for night", '<p class="lead">Light is the default. Red is for actions, initials and the book in the mark, never large fields of text.</p><h3>Light</h3>' + swatches("light") + "<h3>Dark</h3>" + swatches("dark") + "<p>One visual identity everywhere: onboarding, the app, share images and marketing all use these two themes. Gilt is decoration only, never text.</p>")
    low = {m: min(r[3] for r in contrast if r[0] == m) for m in ("light", "dark")}
    page("COLOUR", "Highlights and legibility", '<p class="lead">Five highlight inks, laid over the page at low opacity.</p><div class="two"><div>'
         + "".join(f'<div class="hl" style="background:{L["background"]};color:{L["text"]}"><span style="background:{h}{round(C["highlightOpacity"]["light"]*255):02x}">{k.title()}: old tales I remember</span></div><div class="hl" style="background:{D["background"]};color:{D["text"]}"><span style="background:{h}{round(C["highlightOpacity"]["dark"]*255):02x}">{k.title()}: old tales I remember</span></div>' for k, h in C["highlight"].items())
         + "</div><div>" + table([(m.title(), f"{v:.1f} : 1") for m, v in low.items()], ["Theme", "Lowest text contrast"])
         + "<p>The build fails if any text pairing drops below 4.5 : 1, the WCAG AA minimum for body text.</p><p>Colour is never the only signal: progress, selection and errors also carry a label, icon or weight.</p></div></div>")
    scale = "".join(f'<div class="ty"><small>{k} · {s["size"]} / {s["weight"]}</small><span style="font:{s["weight"]} {s["size"]}px/{s["height"]} \'{T["font"][s["family"]]}\'">{"Old tales I remember of men long ago" if s["family"] != "interface" else "Library · Resume · 14 min left"}</span></div>' for k, s in T["type"].items())
    page("TYPE", "Alegreya and Alegreya Sans", '<p class="lead">Alegreya was drawn for long reading and has a calligraphic rhythm that suits manuscripts. Both are open-licensed (OFL) and bundled in <code>brand/fonts</code>.</p>' + scale
         + "<p>Readers can change reading size and face. Interface text never goes below 13 px. Old-style and accented characters (ð, þ, á) are supported.</p>")
    page("LAYOUT", "Space, shape and craft", '<div class="two"><div>' + table([(k, f"{v} px") for k, v in T["space"].items()], ["Space", "Size"]) + "<br>" + table([(k, f"{v} px") for k, v in T["radius"].items()], ["Radius", "Size"])
         + "</div><div><h3>Rules</h3>" + ul([f'Reading column: at most {T["measure"]["readingMaxWidth"]} px.', f'Wide screens: content at most {T["measure"]["contentMaxWidth"]} px, with more columns, not stretched cards.', f'Touch targets: at least {T["measure"]["minTouchTarget"]} px.', "“Resume” is the first action on the library screen.", "One accent-filled button per screen.", "Sheets and panels over text are opaque."])
         + "<h3>Manuscript details</h3>" + ul(["A red initial opens a chapter.", "A thin margin rule in the reader.", "Faint vellum grain on backgrounds, never under small text at strength.", "Flat surfaces; hairline borders instead of shadows."]) + "</div></div>")
    def screen(m, pic, head, text, button, step):
        dots = "".join(f'<i style="background:{m["accent"] if i == step else m["border"]}"></i>' for i in range(3))
        return (f'<div class="phone" style="background:{m["background"]};color:{m["text"]}"><img src="../imagery/{pic}.svg" width="196">'
                f'<h2><span style="color:{m["accent"]}">{head[0]}</span>{head[1:]}</h2><p>{text}</p><div class="dots">{dots}</div>'
                f'<em style="background:{m["accent"]};color:{m["onAccent"]}">{button}</em></div>')
    steps = [("world-tree", "Ravnory", "Thought travels. Memory returns.", "Begin"),
             ("huginn", "Thought goes out", "Open a book and Huginn flies with you.", "Next"),
             ("muninn", "Memory returns", "The lines you mark, Muninn brings home.", "Open your library")]
    page("ONBOARDING", "The World Tree, drawn in the margin", '<p class="lead">The same page, ink, red and type as the rest of the app, so the last step leads straight into the library.</p><div class="phones">'
         + "".join(screen(L, f"{p}-light", h, t, b, i) for i, (p, h, t, b) in enumerate(steps))
         + screen(D, "world-tree-dark", *steps[0][1:], 0) + '</div><p class="note">Light theme, then the first screen in dark. Onboarding follows the reader’s theme.</p>')
    page("IMAGERY", "Illustration and share images", '<p class="lead">Illustrations are manuscript drawings: a ruled frame, ink line, red and a little gilt. Never behind a page you are reading.</p><div class="row">' + img("imagery/social-card.png", 600) + img("imagery/muninn-dark.svg", 260) + '</div><div class="two"><div><h3>Use</h3>'
         + ul(["Onboarding, empty states, year in review and share images.", "Photography: ink, paper, wood, stone, northern light."]) + "</div><div><h3>Never</h3>"
         + ul(["A separate colour theme or art style for special screens.", "Horned helmets, skulls, axes or battle scenes.", "Runes that hate groups have adopted, including Algiz (the “life” and “death” runes) and Othala.", "Fire, glow effects or fantasy-game styling."]) + "</div></div>")
    page("GOVERNANCE", "The source of truth", '<p class="lead">When the app, the website and this guide disagree, this guide wins. Change the source, rebuild, then update the product.</p>'
         + table([("tokens/tokens.json", "Every colour, type, space and radius value"), ("src/marks.py", "Logo geometry"), ("src/guide.py", "This document"), ("tokens/generated/", "Flutter, CSS and Swift files. Never edited by hand"), ("logos/ icons/ imagery/", "Generated. Never edited by hand")], ["Path", "Holds"])
         + "<h3>Still open</h3>" + ul(["The name has had web searches only, not a trademark or domain check.", "The raven marks are clean vector drawings; an illustrator’s pass is worth paying for before a public launch.", "The app and website have not yet adopted this guide."]))

    faces = "".join(f"@font-face{{font-family:'{n}';src:url('../fonts/{f}');font-weight:{w}}}" for n, f, w in [("Alegreya", "Alegreya-Variable.ttf", "400 900"), ("Alegreya Sans", "AlegreyaSans-Regular.ttf", "400"), ("Alegreya Sans", "AlegreyaSans-Bold.ttf", "700")])
    css = faces + f"""@page{{size:1123px 794px;margin:0}}*{{box-sizing:border-box;margin:0;padding:0;-webkit-print-color-adjust:exact;print-color-adjust:exact}}
body{{font:15px/1.45 'Alegreya Sans';color:{L['text']};width:1123px}}section{{width:1123px;height:794px;position:relative;overflow:hidden;break-after:page;padding:46px 56px;background:{L['surface']}}}
h1{{font:600 38px/1.2 Alegreya;margin:2px 0 14px}}h3{{font:600 20px Alegreya;margin:14px 0 8px}}.kick{{font-size:12px;font-weight:700;letter-spacing:.14em;color:{L['accent']}}}
.lead{{font-size:18px;margin-bottom:16px;max-width:900px}}p{{margin-top:10px}}ul{{padding-left:20px}}li{{margin-bottom:3px}}footer{{position:absolute;left:56px;right:56px;bottom:20px;display:flex;justify-content:space-between;font-size:11px;letter-spacing:.1em;color:{L['textMuted']}}}
.two{{display:grid;grid-template-columns:1fr 1fr;gap:36px}}.row{{display:flex;gap:22px;align-items:center;margin-bottom:22px;flex-wrap:wrap}}.art{{display:inline-flex;border:0}}figure{{text-align:center;width:230px;font-size:14px}}figcaption{{margin-top:8px}}
table{{width:100%;border-collapse:collapse}}th,td{{text-align:left;padding:6px 12px 6px 0;border-bottom:1px solid {L['border']};vertical-align:top}}th{{font-size:12px;color:{L['textMuted']}}}
.sw{{display:grid;grid-template-columns:repeat(10,minmax(0,1fr));gap:8px;font-size:11px}}.sw i{{display:block;height:62px;border-radius:8px;border:1px solid #0002}}.sw b{{display:block;margin-top:4px}}.sw span{{color:{L['textMuted']}}}
.hl{{font:17px Alegreya;padding:7px 14px}}.ty{{display:flex;align-items:baseline;gap:24px;border-bottom:1px solid {L['border']};padding:7px 0}}.ty small{{width:150px;color:{L['textMuted']}}}
.cover{{display:flex;align-items:center;justify-content:center;gap:64px;background:{L['background']}}}.cover h1{{font-size:88px;margin:0}}.cover .rule{{height:2px;background:{L['accent']};margin:4px 0 14px}}.cover p{{font:26px Alegreya;margin:0 0 18px}}.cover small{{color:{L['textMuted']}}}
.phones{{display:flex;gap:20px}}.phone{{width:236px;height:486px;border-radius:26px;border:1px solid {L['border']};display:flex;flex-direction:column;align-items:center;text-align:center;padding:30px 18px}}.phone h2{{font:600 23px Alegreya;margin-top:20px}}.phone p{{font-size:15px;margin-top:6px}}
.dots{{margin-top:auto;display:flex;gap:6px}}.dots i{{width:7px;height:7px;border-radius:4px}}.phone em{{font-style:normal;font-weight:700;border-radius:22px;padding:9px 26px;margin-top:14px}}.note{{font-size:13px;color:{L['textMuted']}}}"""
    out = ROOT / "guide/guide.html"; out.parent.mkdir(exist_ok=True)
    out.write_text(f"<!DOCTYPE html><meta charset='utf-8'><style>{css}</style>" + "".join(pages))
