# Release Status - Compile Errors: The Dish

Last updated: 2026-12-30

| Area | Status | Evidence / note |
|------|--------|-----------------|
| Local Godot project | DONE | `app/` Godot 4.8, `export_presets.cfg` (iOS, team 98KA35Y747, bundle `com.lixing.compileerrorsthedish`, 1.0 build 1, min iOS 16.0, project-only export) |
| Content data | DONE | 90 campaign plates across 6 chapters, 8 strains, 366 daily dishes; 56,728 bytes ASCII; generated seed 20261230 |
| Independent verifier | DONE | `tools/verify_levels.py`: VERIFY PASS, 90 levels + 366 daily, independent BFS matched all 90; par histogram {1:3, 2:26, 3:43, 4:18} |
| Rule tests | DONE | `tests/test_rules.gd`: RULES PASS 25,868 checks, 0 fails |
| UI smoke test | DONE | `tests/smoke_ui.gd`: SMOKE PASS 70 checks, 0 fails, includes pointer drops, undo, restart, dead-board recovery, ledger, codex, daily, settings, erase and full 90-plate sweep |
| Three-resolution captures | DONE | `shots/` 14 at 360x640; `shots_tall/` 14 at 360x780; `shots_wide/` 14 at 480x640; pointer_ok=true at all three |
| App icon | DONE | `assets/icon.png` 1024x1024 RGB; `web/icon.png` |
| Store frames | DONE | `store/iphone-01..08.png` 1320x2868; `store/ipad-01..06.png` 2064x2752 |
| Web gallery | DONE | `web/shots/shot-01..12.jpg` |
| Contact sheet | DONE | `docs/contact_sheet.png` inspected at 360x640 |
| Pages bundle | DONE | `index.html`, `privacy.html`, `support.html`; `tools/check_pages.py` PASS (3 pages, 12 gallery shots, ASCII guard, icon, 14 store frames, 42 captures, export preset, docs) |
| CI workflow | DONE | `.github/workflows/ci.yml` ran green on GitHub: thedish-ci run 52624081688, conclusion success, head 6199a3da0911 |
| GDD and M2 retrospective | DONE | `docs/GDD.md` with formal rules, evidence, difficulty review, M2 retrospective, open hypotheses |
| Metadata draft | DONE | `docs/APP_STORE_METADATA_DRAFT.md`; draft counts name 24, subtitle 22, promo 157, description 2,961, keywords 81 |
| GitHub repository | DONE | https://github.com/lm203688/thedish public, 107 files, commit 6199a3da09119ad5be2eddc6051ea09c761dd4e2 |
| GitHub Pages | DONE | https://lm203688.github.io/thedish/ , /privacy.html , /support.html , /web/shots/shot-01.jpg and /web/icon.png all HTTP 200; pages build run 52624073509 success |
| ASC app record | PENDING | planned bundle `com.lixing.compileerrorsthedish`; SKU `thedish-ios-001` |
| Metadata / screenshots / price / privacy / availability / age | PENDING | target USD 3.99, Data Not Collected, 175 territories with only CHN off, age questionnaire to be answered truthfully |
| Xcode 27 / iOS 27 archive upload | PENDING | workflow template `followdeck-ios/.github/workflows/threepages-ios-archive.yml` |
| Review recording | PENDING | attach to review detail before submission |
| Review submission | PENDING | not submitted |
| Post-release Windows backup | PENDING | on READY_FOR_SALE, back up into the `TheDish` folder under the iOS game backup directory on the Windows Desktop (zip + extracted; source, 42 in-app screenshots across three resolutions, 14 store frames, metadata, pages, release artifacts; exclude `.git`, `.godot`, build caches, keys/tokens/credentials) and update that folder's backup manifest Markdown and verification JSON |

## Next actions

1. DONE: push to `lm203688/thedish`, enable Pages, all three pages HTTP 200, thedish-ci green (run 52624081688).
2. Create the ASC bundle ID and app record, fill metadata (read back stored lengths), price USD 3.99, availability excluding CHN, App Privacy Data Not Collected, age questionnaire truthfully, upload 8 iPhone + 6 iPad screenshots.
3. Archive with Xcode 27 / iOS 27 SDK via GitHub Actions, poll build to VALID, bind to version 1.0, record and attach the complete-flow review video, finalize review notes, submit for review.
4. On READY_FOR_SALE share https://apps.apple.com/app/id pending and run the Windows local backup into `TheDish`; append the final ship record and postmortem to `docs/GDD.md` section 12 and refresh the postmortem with real ASC data when available.