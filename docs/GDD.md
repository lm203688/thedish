# Compile Errors: The Dish - Game Design Document (v1.0, M2 verified)

Compile Errors: Volume II, Book 06. A calm colony-inhibition grid puzzle for iPhone and iPad, built with Godot 4.8 (GDScript, self-drawn UI, runtime audio).

- Edition: Compile Errors: Volume II, Book 06
- Bundle ID: com.lixing.compileerrorsthedish
- Data seed: 20261230 (generated 2026-12-30)
- Price target: USD 3.99, premium, English only, offline
- Platforms: iPhone and iPad, portrait, iOS 16.0+

## 1. Concept

A living culture plate sits on a kitchen laboratory bench. Coral circles are wild blooms, teal slashed squares are inhibited zones, dark slashed squares are sealed walls, and warm cream squares are open agar. Each plate lends you one house culture. Tapping an open cell drops that culture: every non-wall cell in its footprint becomes inhibited for good, and every bloom inside the footprint is cleared. If any bloom survives, every remaining bloom spreads one step into each orthogonally adjacent empty agar cell. Clear the last bloom before the drop budget runs out.

The name The Dish works on two levels: a laboratory dish of agar and a finished kitchen plate. Both are present in the flat, warm, ceramic-and-bench-green art direction.

## 2. Design pillars

1. Readable at a glance: four cell states, one footprint card, one drop counter. Every state has a distinct shape as well as a colour.
2. Deterministic and provable: no randomness during play. Each plate has a stored solution whose length equals an independent breadth-first search minimum.
3. Never a dead end: four spare drops beyond par, plus UNDO and RESTART on every plate.
4. Quiet premium object: no timers, no lives, no ads, no accounts, no analytics. One local save file.
5. Short sessions, long tail: 90 plates across six chapters plus one seeded daily dish for each of 366 calendar dates.

## 3. Core rules (formal specification)

### 3.1 State

A plate is a finite grid of n x n cells, n in {4, 5, 6}. Each cell holds one value:

- 0 = EMPTY (open agar)
- 1 = BACTERIA (a wild bloom)
- 2 = WALL (a sealed wall)
- 3 = INHIBITED (a permanent inhibited zone)

The state also holds the current drop count u and the budget b.

### 3.2 Footprint

Every strain has a footprint F, a set of offsets (dr, dc) relative to the tapped cell. A drop at cell p has footprint cells C(p) = {q in grid : q = p + (dr, dc) for some (dr, dc) in F}. Off-grid offsets are clipped. A drop at p is legal if and only if:

1. p is inside the grid and its value is EMPTY or BACTERIA (not WALL, not INHIBITED); and
2. C(p) contains at least one BACTERIA cell.

### 3.3 Transition function

For a legal drop at p:

1. Inhibit: set every q in C(p) with value != WALL to INHIBITED. Count the BACTERIA cells overwritten this way as killed.
2. Check clear: if no BACTERIA remain on the whole grid, the plate is CLEARED and the turn ends; no growth happens.
3. Growth: otherwise compute simultaneously, from the grid after step 1, every EMPTY cell that has at least one orthogonally adjacent BACTERIA cell. Set all of those cells to BACTERIA at once. Count them as born. Growth never enters WALL or INHIBITED.
4. Budget: increment u. If the plate is not cleared and u >= b, the plate is SPOILED (failed). UNDO restores the previous snapshot; RESTART restores the initial grid.

Illegal drops leave the state unchanged and show a one-line reason. A cleared plate is idempotent: further drops and UNDO are ignored until REPLAY or NEXT.

### 3.4 Budget and ratings

Budget b = par + 4. A plate is rated by the number of drops used when it clears:

- CLEAN PLATE: u <= par (rank 3)
- STEADY PLATE: par < u <= par + 2 (rank 2)
- FULL PLATE: u > par + 2 (rank 1)

Replaying a cleared plate keeps the best rating (higher rank wins). Clearing with a strain sets seen[strain] = true. Daily dishes store the best rating under their date key.

### 3.5 Required invariants

1. Determinism: identical grid, strain and tap sequence always yields the identical grid, killed and born counts.
2. Boundedness: no cell ever leaves the n x n grid; values stay in {0, 1, 2, 3}.
3. Immediate count monotonicity: after any single drop, the BACTERIA count never exceeds the count before the drop (killed >= born always), because grown cells come only from EMPTY, never from BACTERIA, and inhibited/wall cells are excluded.
4. No-op legality: drops on WALL, INHIBITED, out of range or with no bloom in the footprint are rejected with ok=false and no state change.
5. Completed idempotence: a cleared grid reports ok=false, reason "cleared" and stays cleared.
6. Minimal reference: for every shipped plate, replaying the stored solution clears the plate exactly on its last drop, never earlier, and no shorter legal sequence exists (verified by an independent BFS).

## 4. Content inventory

### 4.1 Strains (8 original house cultures)

| id | name | tag | lab | footprint (dr, dc) | cells |
|----|------|-----|-----|--------------------|-------|
| pin | THE LARDER PIN | PIN | Doorstep Bench | (0,0),(1,0),(-1,0),(0,1),(0,-1) | 5 |
| ex | THE CROSS STREAK | EX | Slant Bench | (0,0),(1,1),(1,-1),(-1,1),(-1,-1) | 5 |
| fork | THE FORK LINE | FORK | Service Bench | (0,0),(-1,0),(0,-1),(0,1) | 4 |
| comb | THE COMB RAKE | COMB | Larder Bench | (0,-1),(0,0),(0,1) | 3 |
| post | THE STANDING POST | POST | Pantry Bench | (-1,0),(0,0),(1,0) | 3 |
| tile | THE SEALED TILE | TILE | Cold Room Bench | all 9 offsets in {-1,0,1} x {-1,0,1} | 9 |
| hook | THE CORNER HOOK | HOOK | Night Bench | (0,0),(-1,0),(0,-1) | 3 |
| wedge | THE CORNER WEDGE | WEDGE | Pastry Bench | (0,0),(-1,0),(0,-1),(-1,-1) | 4 |

Each strain also carries a one-sentence field note of original fiction. No real organism, laboratory, product or person is named.

### 4.2 Chapters (6 x 15 = 90 plates)

| chapter | name | strain(s) | size | par range | avg par | root legal drops min/avg/max |
|---------|------|-----------|------|-----------|---------|------------------------------|
| I | THE AGAR BENCH | pin | 4x4 | 1-2 | 1.80 | 4 / 5.53 / 8 |
| II | THE CROSS STREAK | ex | 5x5 | 2-3 | 2.53 | 3 / 5.13 / 8 |
| III | THE FORK LINE | fork | 5x5 | 2-3 | 2.67 | 2 / 4.67 / 7 |
| IV | THE COMB RAKE | comb | 6x6 | 3-4 | 3.40 | 2 / 3.47 / 6 |
| V | THE STANDING POST | post | 6x6 | 3-4 | 3.47 | 1 / 2.40 / 4 |
| VI | THE SEALED PLATE | tile (plates 76-80), hook (81-85), wedge (86-90) | 6x6 | 2-4 | 3.20 | 2 / 7.00 / 14 |

Par histogram across all 90 plates: {1: 3, 2: 26, 3: 43, 4: 18}. Budget = par + 4, so the longest plate allows 8 drops. Root legal drops across all 90: min 1, average 4.70, max 14. The high average in chapter VI comes from the wide tile footprint, which has many contact points; its difficulty comes from breadth and regrowth rather than narrow branching.

### 4.3 Daily dishes (366 dates)

One 5x5 plate per calendar date key MM-DD, covering all 366 keys of a leap year including 02-29. Par histogram: {2: 154, 3: 212}; max par 3. Strain distribution: pin 46, ex 46, fork 46, comb 45, post 46, hook 45, tile 46, wedge 46. No streak, no timer, no missed-day penalty.

### 4.4 Generation and independent verification

- `tools/gen_levels.py` (Python standard library only, deterministic seed 20261230) builds plates by random wall/bloom layouts with the chapter's strain, then runs a layered breadth-first search over grid states to find the minimum drop count. The generator only accepts a plate when the BFS minimum equals the target par and the stored solution replays cleanly. Reverse lookup tables `inv` map each bloom set to legal drop cells to keep the search bounded (25k-30k state cap).
- `tools/verify_levels.py` is a separate implementation that does not import the generator. It re-implements the rules and BFS from scratch, replays all 90 stored solutions (checking no early clear, exact par length, clean final state) and confirms that its independent BFS minimum matches every stored par. It also replays all 366 daily solutions.
- Local result: `VERIFY PASS: 90 levels, 366 daily; par histogram {1: 3, 2: 26, 3: 43, 4: 18}; independent BFS matched all 90` (1.5-2.1 s across runs).

## 5. Flow and screens

Single Control scene (`scenes/Main.tscn`, `scripts/main.gd`), seven logical screens plus three overlay states:

1. Title: dish illustration, progress counts, BEGIN/CONTINUE, DAILY DISH / date, STRAIN CODEX, HOW TO PLAY, SETTINGS.
2. Game (campaign or daily): back button, plate number or daily date, chapter or daily subtitle, DROPS x/budget, PAR, strain tag, plate grid, status line, culture card with footprint and (on tall screens) a spread legend, bottom UNDO / RESTART / HOW TO PLAY.
3. Solved overlay: rating word, drops used and par, one-line verdict, best rating if different; bottom NEXT PLATE (or TITLE for daily), REPLAY, PASS (or TITLE).
4. Spoiled overlay: "DISH SPOILED", budget explanation, "Lift the last drop or bring a fresh plate"; bottom controls remain UNDO / RESTART / HOW TO PLAY.
5. Ledger ("THE PASS"): chapter panel with previous/next arrows, 15 plate tokens coloured by rating, CONTINUE CHAPTER, HOW TO PLAY, TITLE.
6. Strain Codex: two pages of four cards; unlocked cards clickable, locked cards dimmed with "NOT YET SEEN".
7. Strain File detail: footprint diagram, name, lab and larder status, field note, footprint cell count, back buttons.
8. How to Play: five numbered rules with a four-chip legend (circle, inhibited slash, wall slash, agar), footer tip about UNDO/RESTART, START COOKING.
9. Settings: SOUND toggle, ERASE PROGRESS (two taps inside three seconds), LOCAL SAVE and FICTION cards, TITLE.

The 14 captured screens are: 01 title, 02 plate 1 fresh, 03 plate 4 after one drop, 04 plate 4 solved, 05 plate 16 chapter II, 06 plate 46 chapter IV, 07 plate 90 final, 08 ledger chapter II, 09 codex page 1, 10 codex page 2, 11 strain file, 12 how to play, 13 daily dish, 14 settings.

## 6. Visual, audio and accessibility

- Palette: bench dark `#0f1615`, panel `#1c2c29`, line `#36524b`, agar `#e8e0c6`, bloom `#d6644c` with ring `#7d2f24` and highlight `#f0a48f`, inhibited `#3f8f86` with slash `#23564f`, wall `#3a4652` with slash `#586978`, gold `#f2c66d`, mint `#9ad8c8`, text `#f3ecd8`, muted `#a7b9ad`.
- Shape backup (not colour alone): bloom = filled circle with dark ring and offset highlight; inhibited = teal square with diagonal slashes; wall = dark square with bright slash and edge; empty agar = blank square; drop marker = cream ring and centre dot; solved overlay = dark panel with rating in words.
- Measured WCAG contrast ratios (normal / deuteranopia-simulated / protanopia-simulated using Machado 2009 severity 1.0 matrices): bloom vs agar 2.75 / 2.87 / 3.73; inhibited vs agar 2.90 / 3.36 / 2.75; wall vs agar 7.30 / 7.52 / 7.01; bloom vs inhibited 1.06 / 1.17 / 1.36; text vs background 15.53 / 15.72 / 15.31; muted text vs panel 7.07 / 7.12 / 7.08; gold vs background 11.41 / 11.89 / 10.48. The bloom/inhibited pair has low luminance separation once hue is removed, so the design deliberately pairs them with different shapes and patterns (circle with ring vs square with diagonal slashes) and never relies on hue alone for a cell that changes state.
- Motion: drop pulse ring on the tapped cell, solved pulse on the plate, subtle clock-driven dish highlight on the title. No rapid flashing.
- Audio: runtime-synthesized tones (click, drop, grow, alarm, success) built as small WAV buffers; no external audio assets. Sound can be turned off in Settings; default on.
- Layout: viewport 360x640, canvas_items stretch with expand. Board is the smaller of width minus 36 and height minus 292, so 360x640 yields a 324 px board, 360x780 yields a 324 px board with extra vertical spacing and a spread legend in the culture card, and 480x640 yields a 348 px board. Back buttons are 78 px wide at x=10; 360 px headers were visually checked for overlap in all 14 captures at all three sizes.
- Typography: Lato Black/Bold/Regular/Semibold and ShareTechMono (OFL) with `OFL-Lato.txt` in `assets/fonts`.

## 7. Technical architecture

- Engine: Godot 4.8 stable, GL Compatibility renderer, iOS export preset (`export_presets.cfg`, team 98KA35Y747, bundle `com.lixing.compileerrorsthedish`, version 1.0 build 1, min iOS 16.0, targeted_device_family=0 for iPhone+iPad, export_project_only=true).
- `scripts/engine.gd`: pure static rules (decode/encode cells, initial grid, bacteria count, clear check, footprint cells, legal drop check, legal count, growth step, apply drop, replay solution, rating and rank, first unsolved helpers, level lookup). `apply_drop` never mutates its input grid.
- `scripts/main.gd`: one Control draws every screen in `_draw()`; buttons and cell hit zones are stored in dictionaries and hit-tested in `_pointer_down`, which is fed by `_gui_input` (mouse and touch). State: screen, level_index, level, chapter_view, is_daily, daily_date, grid, drops, history, drops_used, solved, failed, run_rating, stored_rating, message, codex_page, codex_detail, manual_from, progress, today_override, buttons, cell_hits, timers.
- Save: single JSON file `user://the_dish_save.json` with keys `solved`, `ratings`, `daily`, `seen`, `settings` (sound) and `current`. Progress is normalized on load; malformed or missing fields fall back to defaults.
- Data: `data/levels.json` (56,728 bytes, ASCII), containing meta, strains, chapters, levels and daily.
- Tests: `tests/test_rules.gd` (rules, data, invariants, chapter 0 brute-force par cross-check, daily replay) and `tests/smoke_ui.gd` (end-to-end UI flow including pointer drops, undo, restart, dead-board recovery, ledger, codex, daily, settings, erase and a full 90-plate sweep).
- Asset tools: `tools/make_icon.py`, `tools/make_store_shots.py`, `tools/make_web_shots.py`, `tools/make_contact_sheet.py`, `tools/check_pages.py`.
- Web: static `index.html`, `privacy.html`, `support.html` using local `web/fonts`, `web/icon.png` and 12 gallery shots; no scripts and no external URLs. GitHub Actions CI runs import, config checks, both test suites, icon, three-resolution captures, store frames, web shots, contact sheet and Pages validation.

## 8. M2 verification evidence (2026-12-30, local Windows)

| Check | Command | Result |
|-------|---------|--------|
| Level generator | `python tools/gen_levels.py` | 90 campaign plates (par histogram {1:3, 2:26, 3:43, 4:18}) + 366 daily dishes |
| Independent verifier | `python tools/verify_levels.py` | VERIFY PASS: 90 levels, 366 daily; independent BFS matched all 90 |
| Godot rules test | `godot --headless --path . --script tests/test_rules.gd` | RULES PASS 25,868 checks, 0 fails |
| UI smoke | `godot --headless --path . --quit-after 4000 --script tests/smoke_ui.gd` | SMOKE PASS 70 checks, 0 fails |
| Capture std | `TDH_SHOT_DIR=shots godot --resolution 360x640 --script scripts/capture_shots.gd` | 14 shots, pointer_ok=true |
| Capture tall | `TDH_SHOT_DIR=shots_tall godot --resolution 360x780 ...` | 14 shots, pointer_ok=true |
| Capture wide | `TDH_SHOT_DIR=shots_wide godot --resolution 480x640 ...` | 14 shots, pointer_ok=true |
| Asset render | icon, store frames, web shots, contact sheet | 1024 icon RGB; 8 iPhone + 6 iPad frames; 12 web shots; contact sheet |
| Pages guard | `python tools/check_pages.py` | PAGES PASS: 3 pages, 12 gallery shots, ASCII guard, icon, 14 store frames, 42 captures (std/tall/wide), export preset, docs |
| CI / repo / Pages | GitHub Actions + GitHub Pages | see RELEASE_STATUS.md (updated after push) |

Notes on defects found and fixed during M2 evidence gathering:

1. `main.gd` used `String.upper()` (invalid in GDScript 4); changed to `to_upper()`.
2. Solved and spoiled overlays used `Color(10, 16, 15, 0.90)` float literals, which clamp to white; changed to explicit 0-255 divisions so the intended dark panels render.
3. Settings wrapped text assigned `ty = _draw_wrapped(...) + 12` without adding the previous `ty`, causing the FICTION block to draw over the header; changed to `ty = ty + _draw_wrapped(...) + 12`.
4. Title dish illustration overlapped the subtitle at 360x640 and overlapped the progress line at 360x780; dish moved to cy=234, radius min(88, w*0.25).
5. Tall 360x780 game screens left a large empty culture card; added a shape legend and one-line spread reminder when card height >= 180 px, and pinned lab/footprint metadata to the card bottom.

All five fixes were followed by fresh three-resolution captures, regenerated store/web assets, and a full rerun of both test suites (25,868 + 70 checks, 0 fails).

## 9. Difficulty and pacing review

- Par rises from chapter I (1-2 drops) to chapters IV-V (3-4 drops), matching the growth in board size from 4x4 to 6x6. Chapter VI mixes tile, hook and wedge on 6x6 and stays in the 2-4 par range while adding three distinct footprint shapes.
- Root branching is moderate in chapters I-IV (avg 3.47-5.53) and collapses in chapter V (avg 2.40, min 1) because the vertical post only touches blooms in its own column; this makes chapter V feel more like a precise sequence than a search.
- Chapter VI's wide tile raises root branching (avg 7.00, max 14), compensated by a large budget (par + 4 up to 8) and by the late introduction of hook and wedge.
- Risk: players may perceive chapter V as harder than chapter IV because fewer legal moves means fewer recoverable mistakes per drop, even though par is similar. Monitor chapter completion and restart rates after release; hypothesis only until real ASC data exists.

## 10. Pre-release engineering retrospective (M2)

### What worked

1. Writing a standalone Python verifier before the Godot engine meant the GDScript rules could be checked against an independent implementation instead of self-confirming the generator.
2. Layered BFS with reverse-lookup candidates produced all 90 plates and 366 daily dishes quickly (about 53 s total) and guaranteed exact par values rather than heuristic estimates.
3. A single self-drawn Control with explicit hit dictionaries made three-resolution layout adaptation and headless UI testing straightforward: the smoke test can call `_pointer_down` on real hit rects without a device or input injection.
4. Reusing the Three Pages data schema and save/UI skeleton shortened the path from rules to a working 14-screen build.

### What hurt and the concrete fix

1. GDScript 4 API differences (`upper` vs `to_upper`) and Pillow not being installed in the default Python 3.14 environment cost two early detours. Fix: keep a project-local `pydeps` target for Pillow and run a parse check via headless import before capturing.
2. Float-clamped `Color` constructor silently produced white overlays instead of dark panels, which was only visible after rendering. Fix: always express non-normalized RGB channels as explicit divisions and inspect rendered screenshots, not just headless state checks.
3. The initial title layout was checked only at 360x640 in code; 360x780 exposed overlap with the progress line. Fix: capture and inspect all three resolutions after every layout change, not only at the end.
4. First smoke run hung because a parse error prevented `quit()`; adding `--quit-after 4000` bounded the run and made the error visible in the log. Fix: always run headless scripted tests with a frame cap and log to file.

### Open hypotheses to validate after release (not facts)

- Whether 90 plates at par 1-4 feels long enough for a $3.99 puzzle, or whether later chapters need more par-5 plates.
- Whether chapter V's low branching reads as elegant or as constrained.
- Whether the daily dish returns players without streak mechanics.
- Whether the culture card's shape legend on tall screens helps enough to justify adding a condensed version to 360x640.

### Skill and flow learnings to carry forward

- Keep the independent verifier separate from the generator and run it before every data commit.
- Render first when touching layout; headless state tests cannot catch colour clamping or overlap.
- Cap every scripted Godot run with `--quit-after` and write logs to files on Windows.
- Use the Book 06 thresholds from Three Pages GDD section 10 as a checklist; every item is addressed in sections 3, 6, 8 and the ship records.

## 11. Current status and next steps

1. DONE: rules, generator, independent verifier, Godot engine, 25,868-check rules test, 70-check UI smoke, 14-screen captures at 360x640 / 360x780 / 480x640, icon, 14 store frames, 12 web shots, contact sheet, static Pages bundle, `tools/check_pages.py` PASS.
2. DONE: GitHub repository lm203688/thedish pushed (107 files, commit 6199a3da09119ad5be2eddc6051ea09c761dd4e2); GitHub Pages live at https://lm203688.github.io/thedish/ with /privacy.html and /support.html returning HTTP 200; thedish-ci workflow run 52624081688 completed success.
3. DONE: App Store Connect app record 6853897543, metadata, privacy, availability (174 of 175 territories, CHN off), USD 3.99 price, 8 iPhone + 6 iPad screenshots COMPLETE, archive build 1 VALID, review recording attached COMPLETE, notes 2,855 chars, submitted 2026-12-30T00:25:37Z, version WAITING_FOR_REVIEW. Windows local backup remains pending until READY_FOR_SALE.

## 12. Final ship record and postmortem at submission

Measured facts at submission (2026-12-30):

- ASC App Apple ID 6853897543; bundle `com.lixing.compileerrorsthedish` (resource F5J64LGTD5); SKU `thedish-ios-001`; version 1.0 `f593739b-f63f-40c6-b61b-36c302fbdccb`; appInfo `4b7f2525-4316-47b9-956d-aeb77cd12e8b`; en-US localization `d4d2d90c-9bcb-461c-b94d-44f8d95cd123`; review detail `371299f9-96e3-4e1c-abf4-6782d4ea05c4`.
- Metadata read-back: description 2,961 chars, keywords 81, promo text 157, subtitle `Clear the Living Plate`; copyright `2026 Xing Li`; content rights `DOES_NOT_USE_THIRD_PARTY_CONTENT`; categories GAMES / GAMES_PUZZLE / GAMES_BOARD; age rating FOUR_PLUS; price USD 3.99 (price point returned 3.99); availability 175 territories, 174 available, only CHN off; App Privacy Data Not Collected published.
- Screenshots: iPhone 6.7-inch set `2d29f84c-7279-4f50-8387-40e54079b3a6` 8 of 8 COMPLETE; iPad 12.9-inch set `470c28ba-be51-4966-b967-70baa4951359` 6 of 6 COMPLETE.
- Archive: `lm203688/followdeck-ios` workflow `thedish-ios-archive.yml` commit 0bc0cbd7d5ee, run 52644292907 completed success at 2026-12-30T00:21:35Z; build 1 `bb994451-1395-4284-8997-344890d46470` processed VALID with min iOS 16.0 and usesNonExemptEncryption=false; bound to version 1.0 with HTTP 204.
- Review recording: driver run `lm203688/review-lab` x11-demo run 52644441801 success, artifact 18196252347; raw capture 720x1280, 20 fps, 100.0 s with black at 0-2.7 s and 77.65-99.95 s; trimmed to 74.95 s, 979,770 bytes, md5 fde59d05d9706a4b861661a314ae1ec3; contact sheet inspected (title, Dish 01 clean solve, Dish 02 drop/undo/solve, ledger and Dish 31, daily dish, strain codex and detail, manual, settings including erase armed, title); attached as `2302ae06-5238-44fb-badb-dd26e1af89b5` state COMPLETE.
- Review notes: 1,983 chars initial seven-part structure, extended to 2,855 chars with section 8 "Review recording" describing the attached video; demoAccountRequired=false.
- Submission: `c0f50b5e-c738-4234-bfac-2ca429049e73`, state WAITING_FOR_REVIEW, submittedDate 2026-12-30T00:25:37.013Z; item `YzBmNTBiNWUtYzczOC00MjM0LWJmYWMtMmNhNDI5MDQ5ZTczfDZ8ODk5Mjg3ODE1`; version appStoreState and appVersionState WAITING_FOR_REVIEW.
- Pages: https://lm203688.github.io/thedish/ , /privacy.html , /support.html all HTTP 200 at submission.

What worked:
- Reusing the proven REST order (build bind 204 -> create submission 201 -> add item 201 -> submit 200) gave a first-time WAITING_FOR_REVIEW without a single 409.
- The review-lab Xvfb/xdotool driver exercised the real Main.tscn end to end (three clean solves, undo, ledger jump, daily dish, codex detail, settings) and gave a complete silent vertical recording in one run.
- Measuring blackdetect before trimming avoided a 22 s black tail in the review attachment.

What hurt and the concrete fix:
- The local WinGet ffmpeg shim under Links was not runnable; call the real binary in the Gyan.FFmpeg package folder instead.
- The archived build stayed PROCESSING about 7 polling rounds (about 2.5 min) after the workflow finished; poll `/v1/apps/{id}/builds` rather than assuming immediate VALID.
- Screenshot verification via a nested `include=appScreenshotSets.appScreenshots` on version localizations returned 400; read each screenshot set's `/appScreenshots` endpoint instead.

Player enjoyment, conversion and retention remain hypotheses until real App Store Connect data exists. Windows local backup under `TheDish` is still pending READY_FOR_SALE.