# Ravnory brand toolkit

**Thought travels. Memory returns.**

This folder is the source of truth for Ravnory's look and voice. Ravnory is the new name for the app
formerly called Edda. The app follows this kit; the website does not yet.
Some internal identifiers (package name, storage box, Firebase project) keep their old names.

Start with [`guide/Ravnory-Brand-Guide.pdf`](guide/Ravnory-Brand-Guide.pdf).

| Path | Holds | Edit by hand? |
|---|---|---|
| `tokens/tokens.json` | Colours, type, spacing, radius | Yes |
| `src/marks.py` | Logo geometry | Yes |
| `src/guide.py` | Guide content | Yes |
| `tokens/generated/` | Flutter (`.dart`), web (`.css`), iOS (`.swift`) tokens | No |
| `logos/`, `icons/`, `imagery/`, `guide/` | Exports | No |
| `fonts/` | Alegreya and Alegreya Sans (SIL Open Font License) | No |

The build also writes the app's copies (tokens, fonts, illustrations, web icons) into `aurora_reader_flutter/`.

## Rebuild

```sh
pip install fonttools skia-pathops
npm install --no-save playwright && npx playwright install chromium
python3 brand/build.py && node brand/render.js
```

`build.py` stops if any text colour pairing falls below 4.5:1 contrast.
