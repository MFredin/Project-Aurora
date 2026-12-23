# Ravnory brand toolkit

**Thought travels. Memory returns.**

This folder is the source of truth for Ravnory's look and voice. Ravnory is the new name for the app
still called Edda in code; the app and website have not adopted it yet.

Start with [`guide/Ravnory-Brand-Guide.pdf`](guide/Ravnory-Brand-Guide.pdf).

| Path | Holds | Edit by hand? |
|---|---|---|
| `tokens/tokens.json` | Colours, type, spacing, radius | Yes |
| `src/marks.py` | Logo geometry | Yes |
| `src/guide.py` | Guide content | Yes |
| `tokens/generated/` | Flutter (`.dart`), web (`.css`), iOS (`.swift`) tokens | No |
| `logos/`, `icons/`, `imagery/`, `guide/` | Exports | No |
| `fonts/` | Alegreya and Alegreya Sans (SIL Open Font License) | No |

## Rebuild

```sh
pip install fonttools skia-pathops
npm install --no-save playwright && npx playwright install chromium
python3 brand/build.py && node brand/render.js
```

`build.py` stops if any text colour pairing falls below 4.5:1 contrast.
