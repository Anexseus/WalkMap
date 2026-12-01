# Translation sources

WalkMap_Locale_deDE.lua and WalkMap_Locale_frFR.lua are generated from these files. Do not edit the .lua files by hand; change the sources and run the generator.

- `t1.py` - short labels (buttons, settings, menus): `(English, German, French)`
- `t2.py` - sentences and longer texts: `(English, German, French)`
- `t3.py` - `LABELS` and `EXTRA` (more texts) and `P` (patterns with `%s` / `%d`)
- `gen.py` - writes both locale files: `python3 tools/Locale/gen.py`
- `extract.py` - lists the English string literals in WalkMap's .lua files (run from the repo root)

Find strings that still miss a translation: run the tests with `WALKMAP_COLLECT=deDE` (or `frFR`).

A German or French text of `None` means "no translation, show English".
