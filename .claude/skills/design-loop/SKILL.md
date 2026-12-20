---
name: design-loop
description: Polish a Power BI report by looking at it. Keeps the report open in Power BI Desktop, captures each page after every change (about 5 seconds a round), scores what it sees against the review rubric, fixes the cause at the source (spec, theme, layout or generator), regenerates and looks again until no defect is left. Use when the user asks to review, polish, upgrade or "check the design" of a report or pilot, to look at the screens and keep improving them, or after new-report to finish a report.
---

# Design loop: look, fix, look again

JSON that validates can still render wrong, so this loop works from the screen.
`tools/live.ps1` keeps one Desktop window open through the Desktop Bridge, reloads the report files after each
change and saves every page as a 1280x720 PNG that you read.

## 0. Before the first round

- Needs the **Microsoft Store** Power BI Desktop 2.157+ (the installer build has no Bridge) and
  `npm i -g @microsoft/powerbi-desktop-bridge-cli`. If either is missing, say so and stop.
- `git status` must be clean, or the user's changes committed: this loop edits sources (CLAUDE.md §5, baseline first).
- Never save in Desktop. The PBIR files are the source, and the next generation overwrites them anyway.

## 1. Build and open

Build into `out/` (git-ignored), never into `templates/` directly:

```bash
python tools/design_check.py <spec>                       # what a script can settle, before Desktop
python tools/quickstart.py --purpose <p> --theme <t> --lang <l>          # a pilot -> out/<p>-<t>-<l>
python tools/generate_pbir.py <spec> --local-data --out out/<Name>       # any other spec
powershell -ExecutionPolicy Bypass -File tools\live.ps1 -Dir out\<folder>
```

The first run opens Desktop and loads the data (2-5 minutes). After that, each run takes 3-8 seconds:

| Changed | live.ps1 does |
|---|---|
| report files: pages, visuals, theme, layout | `reload`; the loaded data stays |
| model files (TMDL: measures, tables) | closes and opens the report again (about a minute); `reload` misses new measures and shows them as broken fields |

Captures go to `out/live/<Report>/NN-<page>.png`. The previous round of the same pages moves to `prev/`.

## 2. Look

- Read each page PNG once, at full page (about 1,200 tokens each). Use `-Pages 2,Bridge` to look only at what a fix touched.
- Zoom only where you doubt what you see: `-Region x,y,w,h` in page coordinates (1280x720) captures that area at 3x.
  For example, `-Region 0,520,192,200` is the foot of the left rail.
- Look for **render defects** first. They are the ones a validator never sees:
  text cut off or wrapped out of its box, visuals overlapping, a scrollbar on a chart, an empty visual, an error icon
  ("one or more fields" / "이 항목 수정"), units doubled or a strange number format, and anything that moves between pages
  (the page menu, the rail, the header).
- Then score the rubric items that need eyes (`design-system/review-rubric.md`): A1-A2, C1-C2, C4, D1-D2, E1-E2,
  F1-F2, G2-G3, H1-H4, H6-H7. Items marked ⚙ are already checked by scripts.
- Ignore strings that come from Desktop's own display language, such as "모두" in a dropdown on a Korean Desktop. Report viewers see their own language.
- Write the findings in the rubric format: `issue · location · severity · fix`, with ★ items first.

## 3. Fix at the source

Fix the cause, not the symptom, and never edit a generated `visual.json` (the next generation overwrites it).

| Where the cause is | Edit |
|---|---|
| one report: text, chart choice, sizes, fields | its spec (`report.spec.json`, or `templates/<p>/pilot.spec.json` for a pilot) |
| colours, fonts, card style | `design-system/tokens.json`, then `python tools/build_themes.py` |
| region boxes of a page type | `design-system/layouts/layouts.json`, then `python tools/build_layouts.py` |
| would hit every report (the rail, number formats, spacing rules) | `tools/generate_pbir.py`, with a comment saying what the capture showed |

When a defect could be caught from the spec alone, also add the check to `tools/design_check.py`, so the next report never reaches Desktop with it.

## 4. Look again

Regenerate, run `live.ps1` again for the pages you touched **plus one page you did not touch** (a shared part such as
the rail changes every page), and compare with `prev/`. A fix is done when you have seen it on screen.
A generator fix changes every pilot that uses that path: `python tools/check.py` lists the pilots whose files changed. Look at each of them.

Keep going while you still find defects. Stop when no ★ item scores 0, no render defect is left, and the last round
found only taste-level points. Ask the user only for direction calls, such as dropping a page, changing what a chart
says, or a new colour.

## 5. Finish

1. `python tools/check.py` (the same as CI). If a pilot changed, commit its regenerated files and replace its
   screenshots in `templates/<p>/screenshots/` with the new captures (`tools/render_report.py` holds the name map).
2. `powershell -ExecutionPolicy Bypass -File tools\live.ps1 -Dir out\<folder> -Action close`. Close only the window this loop opened.
3. Record in `docs/progress-log.md`: what the captures showed, what you changed, and how many rounds it took.
   Then follow the publishing routine in CLAUDE.md §7.

Report back with before/after captures (paths in `out/live/<Report>/` and `prev/`), the findings fixed, any findings left and why.
