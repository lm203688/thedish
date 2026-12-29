extends SceneTree
## Headless full-flow UI smoke test for Compile Errors: The Dish.
## Run: godot --headless --path . --script tests/smoke_ui.gd

const E = preload("res://scripts/engine.gd")

var main: Control
var fails := 0
var checks := 0


func _ck(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", msg)


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _reset(sound: bool = false) -> void:
	main.progress = {"solved": {}, "ratings": {}, "daily": {}, "seen": {},
		"settings": {"sound": sound}, "current": 0}
	main._normalize_progress()


func _first_legal(lv: Dictionary, strain: Dictionary, grid: Array) -> int:
	var n: int = int(lv.get("size", 5))
	for i in range(n * n):
		if E.is_legal_drop(grid, strain, n, i):
			return i
	return -1


func _solve_by_pointer() -> void:
	var n: int = int(main.level.get("size", 5))
	for mv in main.level.get("solution", []):
		var idx: int = int(mv)
		var hit_rect := Rect2()
		for h in main.cell_hits:
			if int(h["idx"]) == idx:
				hit_rect = h["rect"]
				break
		main._pointer_down(hit_rect.get_center())
		await _frames(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	get_root().add_child(main)
	await _frames(3)

	main.today_override = "2026-12-30"
	_reset(false)
	_ck(main.screen == "title", "boot to title")
	_ck(main.font_display != null and main.font_bold != null and main.font_body != null and main.font_mono != null, "fonts loaded")
	_ck(main.levels.size() == 90 and main.daily.size() == 366 and main.daily_by_key.size() == 366, "data loaded")
	_ck(main.strains.size() == 8 and main.chapters.size() == 6 and main.strain_by_id.size() == 8, "codex and chapters loaded")
	_ck(main.buttons.has("begin") and main.buttons.has("daily") and main.buttons.has("codex") and main.buttons.has("manual") and main.buttons.has("settings"), "title buttons registered")

	# Title -> manual -> back.
	main._pointer_down((main.buttons["manual"] as Rect2).get_center())
	await _frames(2)
	_ck(main.screen == "manual" and main.buttons.has("manual_back") and main.buttons.has("manual_start"), "manual opens with back and start")
	main._on_button("manual_back")
	await _frames(1)
	_ck(main.screen == "title", "manual back returns title")

	# Begin starts plate 1 fresh.
	main._on_button("begin")
	await _frames(3)
	_ck(main.screen == "game" and not main.is_daily and main.level_index == 0, "begin starts plate 1")
	_ck(not main.solved and not main.failed and main.drops_used == 0 and main.history.is_empty(), "initial plate fresh")
	_ck(main.cell_hits.size() == 16, "4x4 plate exposes 16 cell hit zones")
	_ck(main.buttons.has("undo") and main.buttons.has("restart") and main.buttons.has("to_ledger"), "game controls registered")

	# Illegal wall tap does nothing; legal pointer tap drops.
	var lv0: Dictionary = main.level
	var st0: Dictionary = main._strain()
	var n0: int = int(lv0.get("size", 4))
	var init_key: String = E.encode_cells(E.initial_grid(lv0))
	var wall_idx := -1
	for i in range(n0 * n0):
		if int(main.grid[i]) == E.WALL:
			wall_idx = i
			break
	if wall_idx >= 0:
		for h in main.cell_hits:
			if int(h["idx"]) == wall_idx:
				main._pointer_down((h["rect"] as Rect2).get_center())
		_ck(main.drops_used == 0 and E.encode_cells(main.grid) == init_key, "wall tap is a no-op")
	var legal := _first_legal(lv0, st0, main.grid)
	_ck(legal >= 0, "initial plate has a legal drop")
	for h in main.cell_hits:
		if int(h["idx"]) == legal:
			main._pointer_down((h["rect"] as Rect2).get_center())
	await _frames(1)
	_ck(main.drops_used == 1 and main.history.size() == 1, "pointer drop increments drops and history")
	if not main.solved:
		_ck(main.buttons.has("undo"), "undo available before solve")
		main._on_button("undo")
		_ck(main.drops_used == 0 and main.history.is_empty() and E.encode_cells(main.grid) == init_key, "undo restores exact grid")
		main._on_button("restart")
		_ck(main.drops_used == 0 and E.encode_cells(main.grid) == init_key, "restart returns fresh grid")

	# Solve plate 1 through real pointer hit zones.
	main._start_level(0, true)
	await _frames(3)
	await _solve_by_pointer()
	_ck(main.solved, "plate 1 solved via pointer cells")
	_ck(main.drops_used == int(main.level.get("par", 1)), "plate 1 uses par drops")
	_ck(main.run_rating == E.RATING_CLEAN and main.stored_rating == E.RATING_CLEAN, "clean plate rating recorded")
	_ck(bool(main.progress["solved"].get("0", false)), "plate 1 saved solved")
	_ck(str(main.progress["ratings"].get("0", "")) == E.RATING_CLEAN, "plate 1 rating saved")
	_ck(bool(main.progress["seen"].get("pin", false)), "plate 1 unlocks pin culture")
	_ck(main.buttons.has("next") and main.buttons.has("replay") and main.buttons.has("pass_done"), "solved overlay controls registered")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(main.SAVE_PATH))
	_ck(typeof(saved) == TYPE_DICTIONARY and saved["solved"].has("0"), "save file contains plate 1")
	# Input locks after solve.
	var locked_key: String = E.encode_cells(main.grid)
	main._drop_at(legal)
	main._on_button("undo")
	_ck(E.encode_cells(main.grid) == locked_key and main.drops_used == int(main.level.get("par", 1)), "solved plate ignores drops and undo")
	main._on_button("next")
	await _frames(3)
	_ck(main.level_index == 1 and not main.solved and main.drops_used == 0, "next advances to plate 2")

	# Reopen solved plate 1 shows cleared view and rating.
	main._start_level(0)
	await _frames(2)
	_ck(main.solved and main.stored_rating == E.RATING_CLEAN and main.drops_used == int(main.level.get("par", 1)), "reopened solved plate shows cleared view")
	main._on_button("replay")
	await _frames(1)
	_ck(not main.solved and main.drops_used == 0 and main.history.is_empty(), "replay restarts a solved plate")

	# Anti-softlock: dead board via budget, UNDO or RESTART recovers.
	main._start_level(3, true)
	await _frames(3)
	main.drops_used = int(main.level.get("budget", 6)) - 1
	var legal2 := _first_legal(main.level, main._strain(), main.grid)
	main._drop_at(legal2)
	if not main.solved:
		_ck(main.failed, "exhausted budget spoils the dish")
		_ck(main.buttons.has("restart") and main.buttons.has("undo"), "failed board offers UNDO and RESTART")
		main._on_button("restart")
		await _frames(2)
		_ck(not main.failed and main.drops_used == 0 and main.history.is_empty(), "restart recovers a dead board")
		_ck(E.encode_cells(main.grid) == E.encode_cells(E.initial_grid(main.level)), "recovered board equals initial grid")
	else:
		_ck(true, "budget probe solved early")

	# Ledger navigation, chapter switch, token start, continue.
	main._go_ledger(1)
	await _frames(2)
	_ck(main.screen == "ledger" and main.chapter_view == 1, "ledger opens chapter II")
	_ck(main.buttons.has("ch_prev") and main.buttons.has("ch_next") and main.buttons.has("lvl:15") and main.buttons.has("lvl:29"), "ledger chapter II tokens")
	main._on_button("ch_next")
	await _frames(1)
	_ck(main.chapter_view == 2, "chapter next")
	main._on_button("ch_prev")
	main._on_button("ch_prev")
	_ck(main.chapter_view == 0, "chapter prev")
	main._go_ledger(1)
	await _frames(2)
	main._pointer_down((main.buttons["lvl:15"] as Rect2).get_center())
	await _frames(2)
	_ck(main.screen == "game" and main.level_index == 15, "ledger token opens plate 16")
	main._go_ledger(1)
	await _frames(2)
	main._on_button("continue")
	await _frames(2)
	_ck(main.screen == "game" and main.level_index == 15, "continue chapter starts first unsolved")

	# Manual from ledger returns to ledger.
	main._on_button("manual_ledger")
	await _frames(1)
	_ck(main.screen == "manual" and main.manual_from == "ledger", "manual from ledger")
	main._on_button("manual_back")
	await _frames(1)
	_ck(main.screen == "ledger", "manual back to ledger")

	# Codex: pin unlocked by plate 1, wedge still locked and not clickable.
	main._go_codex(0)
	await _frames(2)
	_ck(main.screen == "codex" and main.codex_page == 0, "codex opens page 1")
	_ck(main.buttons.has("strain:0"), "unlocked pin card is clickable")
	_ck(not main.buttons.has("strain:7"), "locked wedge card ignores taps")
	main._on_button("strain:7")
	_ck(main.screen == "codex", "locked card tap does nothing")
	main._pointer_down((main.buttons["strain:0"] as Rect2).get_center())
	await _frames(2)
	_ck(main.screen == "detail" and main.codex_detail == 0, "pin card opens detail")
	_ck(main.buttons.has("detail_back") and main.buttons.has("detail_back2"), "detail back buttons registered")
	main._on_button("detail_back2")
	await _frames(1)
	_ck(main.screen == "codex", "detail bottom back returns codex")
	main._on_button("codex_next")
	await _frames(1)
	_ck(main.codex_page == 1, "codex next page")
	main._on_button("codex_prev")
	_ck(main.codex_page == 0, "codex prev page")

	# Daily dish: fresh, solve by pointer, save rating, reopen.
	main._on_button("to_title")
	await _frames(1)
	_ck(main.screen == "title", "return to title")
	main._on_button("daily")
	await _frames(3)
	_ck(main.screen == "game" and main.is_daily and main.daily_date == "2026-12-30", "daily dish starts for 30 Dec")
	_ck(main.level.get("key", "") == "12-30", "daily key resolves to 12-30")
	_ck(main.buttons.has("to_title") and not main.buttons.has("to_ledger"), "daily back goes to title")
	await _solve_by_pointer()
	_ck(main.solved, "daily dish solved via pointer")
	_ck(str(main.progress["daily"].get("2026-12-30", "")) != "", "daily rating saved")
	_ck(main.buttons.has("next"), "daily solved offers next/title")
	main._on_button("replay")
	await _frames(1)
	_ck(not main.solved and main.drops_used == 0, "daily replay resets")
	main._start_daily()
	await _frames(2)
	_ck(main.solved, "reopened daily shows cleared view")
	main._on_button("to_title")
	await _frames(1)

	# Settings: sound toggle and two-tap erase.
	main._go_settings()
	await _frames(2)
	_ck(main.screen == "settings" and main.buttons.has("sound") and main.buttons.has("erase") and main.buttons.has("back_settings"), "settings controls registered")
	var before_sound: bool = bool(main.progress["settings"]["sound"])
	main._on_button("sound")
	_ck(bool(main.progress["settings"]["sound"]) != before_sound, "sound toggles")
	main._on_button("sound")
	_ck(bool(main.progress["settings"]["sound"]) == before_sound, "sound toggles back")
	main._on_button("erase")
	_ck(main.reset_armed_t > 0.0 and main.screen == "settings", "first erase tap arms confirmation")
	_ck(bool(main.progress["solved"].get("0", false)), "first erase tap keeps progress")
	main._on_button("erase")
	await _frames(2)
	_ck(main.screen == "title" and main.progress["solved"].is_empty(), "second erase tap clears progress and returns title")

	# Full campaign sweep through the real UI model: every stored solution clears.
	_reset(false)
	main._go_title()
	var all_ok := true
	for i in range(main.levels.size()):
		main._start_level(i, true)
		var lv: Dictionary = main.level
		var strain: Dictionary = main._strain()
		for mv in lv.get("solution", []):
			main._drop_at(int(mv))
		if not main.solved:
			all_ok = false
			print("FAIL campaign sweep plate ", i)
			break
	_ck(all_ok, "all 90 plates clear through UI drop path")
	_ck(E.count_solved(main.levels, main.progress["solved"]) == 90, "campaign sweep saves 90 solved plates")
	_ck(main.progress["seen"].size() == 8, "campaign sweep unlocks all 8 cultures")
	main._go_codex(0)
	await _frames(2)
	_ck(main.buttons.has("strain:0") and main.buttons.has("strain:3"), "all codex cards clickable after full clear")
	main._go_codex(1)
	await _frames(2)
	_ck(main.buttons.has("strain:4") and main.buttons.has("strain:7"), "codex page 2 cards clickable after full clear")

	# Clean demo save for the working tree.
	_reset(true)
	main._write_save()
	await _frames(1)
	if fails == 0:
		print("SMOKE PASS %d checks, 0 fails" % checks)
		quit(0)
	else:
		print("SMOKE FAIL %d checks, %d fails" % [checks, fails])
		quit(1)