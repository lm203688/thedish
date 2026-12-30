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
| ASC app record | DONE | App Apple ID 6853897543; bundle `com.lixing.compileerrorsthedish` (resource F5J64LGTD5); SKU `thedish-ios-001`; version 1.0 id f593739b-f63f-40c6-b61b-36c302fbdccb; review detail 371299f9-96e3-4e1c-abf4-6782d4ea05c4 |
| Metadata / screenshots / price / privacy / availability / age | DONE | read back: description 2,961 chars, keywords 81, promo 157, subtitle `Clear the Living Plate`; copyright `2026 Xing Li`; VAT `DOES_NOT_USE_THIRD_PARTY_CONTENT`; categories GAMES / GAMES_PUZZLE / GAMES_BOARD; age FOUR_PLUS; price USD 3.99; App Privacy Data Not Collected published; availability 175 territories with only CHN off (174 on); 8 iPhone + 6 iPad screenshots all COMPLETE |
| Xcode 27 / iOS 27 archive upload | DONE | followdeck-ios workflow `thedish-ios-archive.yml` commit 0bc0cbd7d5ee; run 52644292907 success 2026-12-30T00:21:35Z; build 1 id bb994451-1395-4284-8997-344890d46470 processed VALID (min iOS 16.0, usesNonExemptEncryption=false); bound to version 1.0 (204) |
| Review recording | DONE | `thedish-1.0-review-recording.mp4` 720x1280, 74.95 s, 979,770 bytes, md5 fde59d05d9706a4b861661a314ae1ec3; trimmed from x11-demo run 52644441801 (artifact 18196252347); attached as 2302ae06-5238-44fb-badb-dd26e1af89b5, state COMPLETE; notes extended from 1,983 to 2,855 chars with recording section |
| Review submission | DONE | submission c0f50b5e-c738-4234-bfac-2ca429049e73, state WAITING_FOR_REVIEW, submittedDate 2026-12-30T00:25:37.013Z; version appStoreState and appVersionState WAITING_FOR_REVIEW; item YzBmNTBiNWUtYzczOC00MjM0LWJmYWMtMmNhNDI5MDQ5ZTczfDZ8ODk5Mjg3ODE1 |
| Post-release Windows backup | PENDING | on READY_FOR_SALE, back up into `C:\Users\xing\Desktop\应用\游戏\iOS游戏备份\TheDish` (zip + extracted; source, 42 in-app screenshots across three resolutions, 14 store frames, metadata, pages, release artifacts; exclude `.git`, `.godot`, build caches, keys/tokens/credentials) and update that folder's backup manifest Markdown and verification JSON |

## Next actions

1. DONE: push to `lm203688/thedish`, enable Pages, all three pages HTTP 200, thedish-ci green (run 52624081688).
2. DONE: ASC bundle ID, app record, metadata, USD 3.99 price, 174 of 175 territories with only CHN off, App Privacy Data Not Collected published, age FOUR_PLUS, 8 iPhone + 6 iPad screenshots COMPLETE.
3. DONE: Xcode 27 / iOS 27 archive run 52644292907 success, build 1 VALID, bound to version 1.0, review recording attached COMPLETE, notes finalized at 2,855 chars, submitted 2026-12-30T00:25:37Z, state WAITING_FOR_REVIEW.
4. WAITING: on READY_FOR_SALE share https://apps.apple.com/app/id6853897543 and run the Windows local backup into `TheDish`; refresh the postmortem with real ASC data when available. On rejection read the ASC message and fix per the 2.1 guard.