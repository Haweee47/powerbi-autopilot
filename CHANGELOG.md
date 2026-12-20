# Changelog

What changed, newest first. Issues fixed by a release are linked by number.
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) · versions: [SemVer](https://semver.org/).

## [Unreleased]

### Added
- **A live design loop.** `tools/live.ps1` keeps one report open in Power BI Desktop through the Desktop Bridge: after
  an edit it reloads the report files (about 2 seconds, the data stays loaded) and saves each page as a 1280x720 PNG,
  with `-Region` for a 3x zoom. When the model (TMDL) changes it opens the report again, because `reload` misses new
  measures. The `design-loop` skill runs look → score with the rubric → fix at the source → look again
- The fifth analytical study, **correlation**, is a Power BI page — as a **pair table**, not the matrix the study drew.
  Pearson r for each of the 15 metric pairs over the stores, strongest |r| first, the figure coloured on a diverging
  scale. A new `지표쌍` table derives the pairs from the single axis table, so adding a metric still means editing one
  list. All five analytical studies are now real pages

### Fixed
- With seven pages, the deep-dive rail put the Category dropdown on top of "Data as of" (in the README gallery since
  0.6.0). The page menu now tightens its tabs, 34px down to 28, so the slicers end 24px above the date, with one tab
  height for the whole report so the menu does not move between pages
- Desktop captures were cropped 10px too high: a strip of canvas above the page and the page's bottom 10px missing.
  The page sits flush with the bottom of the canvas host, not centred in it. Pilot screenshots retaken

### Changed
- **The correlation matrix was abandoned on purpose.** The DAX was right — XMLA returned a symmetric 30-row result
  matching the Python figures to four decimals, in 48 ms, including in the rollup shape a matrix sends — but Desktop's
  matrix visual errored while a card using the same measure drew fine. DAX, data loading, the conditional format and
  the query shape were each ruled out; what remains is that two fully disconnected tables cannot be a matrix's rows and
  columns. The pair table carries the same analysis across one disconnected table, and the study README records what the
  matrix shape did better (the obvious pairs clustered visibly) and what it cost

## [0.6.0] - 2026-10-05

Four of the five analytical studies are real Power BI pages now. Building them found a number this repo had already
published, and it was backwards.

### Retracted
- **The correlation finding was reversed.** The study reported margin and average order moving together at **+0.84**;
  the truth is **−0.84** — the bigger the basket, the thinner the margin on it. The derived data had read a cost column
  as profit (margin 59% where the model says 41%) and compared eight months of this year against twelve of last, which
  is the very rule the repo documents. Nothing inside the HTML studies could have caught it. It surfaced only because
  the same numbers were produced a second time, through Power BI, and the two disagreed. Derived values now come from
  `analyse.py`, which reads the source CSVs with the report's own definitions; study and page agree exactly

### Added
- **Four analytical pages**, each on a different footing. A **bridge** (waterfall) from last year to this one; an
  **attainment grid**, category × month, coloured so a miss reads red and a beat blue; a **radar profile**, three stores
  over six axes scaled 0–100; and a **spread** page — median, mean, interquartile range and the outlier count, every
  store as one bar, those at or above the median in the accent
- `waterfallChart` as a placeable visual, and a `diverge` cell format built on `linearGradient3`. No report in the
  collected public corpus uses that gradient, so the shape was settled by building it and looking at the capture
- **AppSource custom visuals work from a generated report.** The visual file never enters the repo: `report.json` names
  it, Desktop fetches it on open, themed to the report's accent. The name comes from the visual's own published
  `pbiviz.json`, not from guesswork. `check.py` exempts the resulting validator warning for registered names only
- Distribution measures in the base model, and a disconnected axis table so a radar can hold six measures on one scale
- Tables take `labels`, so a column header reads "Change" instead of a measure's own name

### Fixed
- Example 07's target measure drops its `TREATAS` workaround, which existed only because nothing joined Budget to
  Products. Attainment is now checked **per category** against the source files rather than only in total
- **The row-fitting check was wrong about a page that was fine.** It ignored the total row, so it had learned "224px
  cannot hold three rows" from a case that was really three rows plus a total. It counts the total now, and its
  constants are measured from a capture rather than solved from two points
- A share column read 40.4% where the truth is 13.1%: `ALLSELECTED` is right everywhere else but wrong under a `top: 3`
  filter, where the denominator shrank to the rows on screen. Its three values summed to 100%, which made it look more
  right. Removed rather than explained
- Four more locale leaks — a waterfall legend and total label, a radar legend, a table header — plus a radar that came
  up **empty** because its `SWITCH` compared an axis name the English build translates. It compares an untranslated key
  now, which is the rule this repo wrote on 2026-09-18 and I broke again
- Twenty store names printed at an angle, against the repo's own rubric item H7
- A walrus assignment inside a comprehension rebound the translation helper in the enclosing scope and broke generation
  for every pilot

### Known limits
- A dropdown slicer still prints "All" in the reader's language; the formatting catalog has no property for it
- A box plot still needs a third-party visual whose identity cannot be verified from a published source, so the
  distribution page is built from built-in visuals instead
- An organisation that blocks AppSource visuals will not open a report that uses one. Untested here

## [0.5.0] - 2026-10-04

Ten themes turned out to be one layout wearing ten palettes. Fixing that led to fifteen design studies, two of them
now real Power BI pages - and, on the way, to a number that had been wrong for weeks while passing every check.

### Added
- **Fifteen dashboard studies in HTML** (`design-system/prototypes/themes/`), composed differently rather than coloured
  differently: bento tiles, a monospace terminal, a ruled ledger, a newspaper masthead, a full-bleed chart, a written
  brief, a monitor wall, a one-number poster, a split colour field, a tool-like workbench — and five analytical ones:
  a correlation matrix, an attainment heat grid, a distribution with outliers, radar profiles and a waterfall bridge.
  Every figure is computed from the example model, so the only thing that differs between them is design. All fixed at
  1280×720, the Power BI page size, so nothing here is a look that cannot survive the move
- **Two of those studies as real pages**, on built-in visuals: a **bridge** that decomposes last year into this year one
  category at a time, and an **attainment grid** — category × month, coloured so a miss reads red and a beat blue.
  `waterfallChart` is now placeable, and cell formatting takes `diverge`, a three-stop scale around a baseline named
  with `divergeAt`. No report in the collected public corpus uses `linearGradient3`, so the shape was settled by
  building it and looking at the capture
- **AppSource custom visuals work from a generated report**, proved end to end. The visual file never enters the repo:
  `report.json` names it under `publicCustomVisuals`, the visual carries that name as its `visualType`, and Desktop
  fetches it from AppSource on open — themed to the report's accent colour. The name is not guessed; Microsoft
  publishes these visuals, so it comes from the visual's own `pbiviz.json` and its roles from `capabilities.json`
- **Three more themes and a typeface axis.** `universal` (Okabe-Ito, separable under all three kinds of colour-vision
  deficiency), `carbon` (IBM Carbon on a near-black rail, for dense operations screens), `broadsheet` (warm paper, serif
  headings, one ink colour). Ten themes now, each also choosing `segoe`, `din` or `editorial` — restricted to fonts
  Power BI ships, because anything else falls back silently on the reader's machine
- **Two page compositions**, `hero` and `compare`, documented with Desktop captures
- **`tools/design_check.py`**: the review rubric, for the items a script can settle. It reads the spec, not the generated
  report, so it costs no tokens and stops before Desktop opens — a KPI without a comparison, a chart with no title, a bar
  with no order, a page over seven tabs, series colours under 3:1, a table asked to show more rows than fit. In CI
- Tables take `labels` to rename a column header instead of printing the measure's own name

### Changed
- **Asking before building is a rule now**, not a step. "Make me a sales dashboard" says nothing about who reads it,
  where it is shown or in what language, and those choices change the output more than anything the agent would infer.
  The `new-report` skill asks purpose, theme, language and layout in one go, ordered by how much each changes the result
- **Every option carries a preview**: an ASCII wireframe for purposes and layouts, the palette, card shape and typeface
  for themes. Choosing a theme no longer means building one to find out. Generated from the real layout coordinates and
  tokens by `tools/build_catalog_previews.py`, in CI, so a preview cannot drift from what it describes
- The README says what PBIP and PBIR are — the project folder and the report definition inside it, not two formats to
  choose between
- The rubric marks which items a script enforces and which are still read off a capture

### Fixed
- **A model built from your own data now splits a shared column into its own table** and joins every holder one-to-many.
  Before, a column in two tables stayed duplicated and unrelated, so a slicer on it filtered one side. On this repo's own
  sample, attainment by category printed **Camping 27.8% where the truth is 82.7%** — the total was right, which is why
  it passed the validator, a Desktop capture and a published example. Both states are captured in
  `examples/07-own-data/screenshots/`. `--no-dimensions` turns it off
- Example 07's target measure drops its `TREATAS` workaround, which existed only because of that missing join
- **Slicer buttons could be invisible**: `carbon` drew its chips at 1.11:1 against their own fill. Theme building now
  computes WCAG contrast on every text-over-its-own-fill pair and fails under 4.5:1 — which also caught `paper` (4.42:1)
  and `midnight` (3.64:1), both already shipped
- **The capture script reported success having captured nothing.** A run producing fewer screenshots than the report has
  pages now fails, and the next report waits for the analysis engine to exit first
- `compare` put its tables in a 224px row where even a three-row list scrolled; `design_check` now computes how many rows
  fit from the region height, using constants measured from captures rather than guessed
- Four locale leaks: a date axis printed in the reader's Desktop language, the waterfall's legend and its total bar
  label. Each is now either bound to a digits-only column or turned off, since nothing renames them

### Known limits
- A dropdown slicer still prints "All" in the reader's language. The formatting catalog was searched in full; no property
  exposes that text
- An organisation that blocks AppSource visuals will not open a report that uses one. Untested here

## [0.4.0] - 2026-09-21

Start from the data you have - a CSV folder, a workbook, or a database - and, for the first time, numbers against the two
public Power BI toolkits instead of a claim.

### Added
- Examples 01 and 02: the same page, on the same model, finished with Microsoft's `powerbi-report-cli` and with data-goblin's
  `pbir` CLI, measured against this repo. Instruction cost with one instrument (`claude plugin details`), bytes the agent writes,
  validator result, Desktop capture and a rubric score where one could fairly be given
- Launch media in `tools/make_launch_media.py`: a demo loop (the request typed in, the pages coming out) as both GIF and
  H.264 MP4, plus square slides. The request in it is a full one - audience, first-priority flow, how the headline measure is
  defined, the axes to break the cause down by, filters, default period, theme - because that is what a good request looks like
- `tools/new_model.py`: build the semantic model from the data itself - a folder of CSVs, an Excel workbook, or a database over
  ODBC (with `--connector sqlserver|mysql|postgres|redshift|oracle` to write that connector's M instead). Types come from the
  source, key relationships and a calendar are inferred, and one SUM measure per numeric column gives the pilots something to map.
  Everything inferred is printed and written as plain TMDL. Example 07 runs the same pilot and the same model map on all three
  sources; the CSV and Excel paths were checked in Desktop against the source files
- A domain pilot for fulfillment-center operations (`--purpose fulfillment`), with its own model (12 tables, 51 measures) and seeded
  sample data: outbound, lost hours vs standard, productivity by hour, teams and their drivers, travel per unit, inbound and
  inventory, and a team drill-through, in English and Korean (data values too). Productivity is measured on paid hours, and travel
  adds DPU (metres walked per unit) with order type as a filter: one dot per day, share of single-unit orders against pick DPU.
  Concepts and formulas: `design-system/domains/fulfillment.md`
- Matrix specs take `"columnTotals": false`; the top-bar layout packs only the slicers a page uses and keeps tab widths equal
  across the report; the rail's page selector grows for more than four pages
- A second layout for every page: `--frame top` puts the report name, page tabs and slicers in a bar across the top and gives
  the body the full width (columns 72 → 88 px). Built from the same layout templates, so specs don't change. The headline keeps
  its rail height, because 24 px clipped its descenders; the title sits directly under the bar
- Table specs take `"top": N`: a Top N visual filter by the table's sort measure, in the shape Desktop saves. The dashboard's
  "weakest stores" card now shows the three weakest instead of a scrolling list, and the watch list the five weakest
- The generator warns when rail text (report name, subtitle) is likely to wrap and be cut off
- Example 06: example 05's dashboard on the same model read through ODBC (the Access Text driver that comes with Office).
  The report builds and validates unchanged, and totals queried through the driver match the CSVs. The Desktop capture waits for the
  one-time sign-in choice; guides in four languages describe the ODBC flow
- Four more themes, seven in all, in three groups: classic (Navy, Paper, Midnight), showcase (Aurora, Coast) and practical
  (Ledger, Contrast). A theme is now a color palette plus a card shape (`soft`, `bold`, `flat`), so shape changes without touching
  layouts or specs. Every series palette passes the color-vision check; Navy, Paper and Midnight render exactly as before
- `tools/brand_theme.py`: a preset from one brand color. Blue, teal and violet brands also become the data accent; other hues only
  tint the rail and selections, so red keeps meaning "below target"
- `docs/cost-per-report.md`: two reports built end to end and priced. About $0.6–4 per report on Claude Opus 5 API pricing,
  2–10 minutes from the request to every page captured in Desktop

### Changed
- A report with one visible page leaves out the page selector and moves the rail slicers up
- The README opens with the page-by-page GIF of the four pilots
- `render_check.ps1 -Theme` accepts any preset in the tokens file; the `new-report` skill offers four themes at a time and names the rest

### Fixed
- `render_check.ps1` says when a data source is probably asking how to sign in, and reports "did not open, or the data did not
  load" instead of only "did not open"
- `render_check.ps1` clicks a second bar ("pending changes") after the refresh and fails a report when a bar is still showing;
  a capture under that bar came out empty but was reported as captured
- `new_report.py` listed names a measure creates inside its own DAX (`SalesV` in the sparkline) as missing measures, which left a
  model-map blank no value could fill. It now shares the generator's rule

## [0.3.0] - 2026-09-15

All four pilots on your own model, sparklines in tables, and a DAX check that catches broken references before Desktop does.

### Added
- `new_report.py --reuse-map`: start another report on the same model from a map already filled. In example 05 the three
  other pilots needed only 5, 1 and 8 new values; hints are written only for what's still empty
- Example 05 covers all four pilots, every headline checked against the CSVs
- Sparklines in tables: a `Sales Trend` measure draws each row's monthly sales as a small SVG line with an end dot that is blue
  when the row grew year over year and red when it shrank. Added to the measure table, the matrix scorecard and the dashboard's
  store ranking; the theme sets the image size once
- The generator checks the DAX of display and adapter measures before writing anything: a column or measure the model doesn't have
  stops the build with the measure's name, instead of a visual that only breaks in Desktop

### Changed
- Korean money measures pick the unit from the size of the selection: charts and tables use 만 (억 from 1조), KPIs use 억
  (만 below 1억). A smaller model shows 63만 instead of 0.0억; the bundled Korean pilots render as before

### Fixed
- The decomposition tree listed its first level alphabetically and only a few bars fit, so the top item could be off screen
  (example 05 hid West, the top region; the bundled pilot hid the 2nd and 3rd). It now sorts by value, as most saved trees do

## [0.2.0] - 2026-09-15

Bring your own model, and checks anyone can run. Reports that use the new unit measures need model compatibility level 1601,
which the generator sets; Power BI Desktop 2.157 or newer is still required.

### Added
- `tools/check.py`: one command that regenerates the committed files, builds all 24 pilot × theme × language combinations
  and runs Microsoft's validator. CI runs it on every push and pull request
- `tools/render_check.ps1` + `tools/render_report.py`: open each pilot in Power BI Desktop, refresh, capture every page and
  compare with the committed screenshots. Works in any Desktop display language. `-Dir` captures any report folder
- Bring your own model: `new_report.py --model` finds every column and measure a pilot needs, inside its DAX too, and writes a
  `model-map.json` skeleton with reference definitions and time rules as hints. The generator applies the map: renames fields and
  DAX columns, adds hidden adapter measures, and finds measures that live on a fact table
- Example 05: the dashboard pilot on a differently shaped English model (outdoor shop), numbers checked against the CSVs

### Changed
- English money measures pick K, M or B from the size of the current selection (dynamic format strings) instead of always M,
  so a smaller model shows 634.3K instead of 0.6M. The reference pilots render exactly as before
- Last-year orders moved into a display measure (`Orders PY`) so other models can replace it without a period flag column

### Fixed
- `new_report.py` split a single field written as text (`"y": "…"`) into characters and missed the measures used inside the pilot's DAX
- `render_check` reported "match" from old captures when a report failed to open. It now clears captures first, fails when a
  report doesn't open, and `render_report` flags missing pages
- Reports that use the unit measures get compatibility level 1601 (required for format string expressions; Desktop refused to
  open 1550), and `formatStringDefinition` is written after the other measure properties
- The generator crashed on Windows when its output was redirected and the console code page lacked a character (≈)
- Theme file names hash line-ending-normalized content, so Windows and Linux generate identical pilot files

## [0.1.0] - 2026-09-14

First public release. Requires **Power BI Desktop 2.157 or newer**: every pilot page was captured in 2.157.1354 before release.

### Added
- Four pilots by purpose: dashboard, measure table, metric check (matrix), deep dive
- Three themes generated from one token file: Navy, Paper, Midnight
- Report languages: English (default) and Korean complete; Japanese and Simplified Chinese registered, mostly English for now
- Spec → PBIP generator with field checks against the model; every pilot passes Microsoft's PBIR validator with 0 errors · 0 warnings
- `new-report` agent skill: asks purpose, theme and language, then starts from a pilot
- One-command start: `tools/quickstart.py` and a double-click `quickstart.cmd`
- Getting-started guides in English, Korean, Japanese and Simplified Chinese (`docs/guide/`)
- Feedback loop: issue forms, Discussions, triage labels, `triage-feedback` agent skill and `docs/feedback-log.md`

### Changed
- Japanese and Chinese reports use English sample data values when no data translation exists (previously Korean)

### Fixed
- Pilots looked broken when the `.pbip` opened in an older Power BI Desktop (2.147): KPI comparison lines missing, takeaway clipped,
  table columns narrow, slicer buttons truncated. `quickstart` now opens the Microsoft Store version when it's installed and warns
  when only an older Desktop is found; the guides state the minimum version. ([#1](https://github.com/Haweee47/powerbi-autopilot/issues/1))

[Unreleased]: https://github.com/Haweee47/powerbi-autopilot/compare/v0.4.0...HEAD
[0.4.0]: https://github.com/Haweee47/powerbi-autopilot/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/Haweee47/powerbi-autopilot/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/Haweee47/powerbi-autopilot/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/Haweee47/powerbi-autopilot/releases/tag/v0.1.0
