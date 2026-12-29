extends SceneTree
## Deterministic screenshot and pointer-hit driver for Compile Errors: The Dish.
## Run: TDH_SHOT_DIR=shots godot --path . --resolution 360x640 --script scripts/capture_shots.gd

const E = preload("res://scripts/engine.gd")

var main: Control
var out_dir := ""
var tag := ""
var pointer_ok := false


func _initialize() -> void:
	out_dir = OS.get_environment("TDH_SHOT_DIR")
	if out_dir == "":
		out_dir = "res://shots"
	tag = OS.get_environment("TDH_SHOT_TAG")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _shot(file_name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_root().get_texture().get_image()
	var path := out_dir.path_join(file_name)
	var err := img.save_png(path)
	print("SHOT ", tag, " ", file_name, " ", img.get_width(), "x", img.get_height(), " err=", err)


func _reset_progress(sound_on: bool = false) -> void:
	main.progress = {"solved": {}, "ratings": {}, "daily": {}, "seen": {},
		"settings": {"sound": sound_on}, "current": 0}
	main._normalize_progress()


func _hit_idx(idx: int) -> void:
	for h in main.cell_hits:
		if int(h["idx"]) == idx:
			main._pointer_down((h["rect"] as Rect2).get_center())
			return


func _solve_pointer() -> void:
	for mv in main.level.get("solution", []):
		_hit_idx(int(mv))
		await _frames(1)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	get_root().add_child(main)
	await _frames(3)
	main.today_override = "2026-12-30"
	_reset_progress(false)
	main._go_title()
	main.clock_t = 0.85
	await _frames(2)
	await _shot("01_title.png")

	# Plate 1 fresh.
	main._start_level(0, true)
	await _frames(3)
	await _shot("02_plate_01_fresh.png")

	# Plate 4 (par 2) after one drop: inhibited zones and fresh growth visible.
	main._start_level(3, true)
	await _frames(3)
	var sol3: Array = main.level.get("solution", [])
	main._drop_at(int(sol3[0]))
	main.drop_pulse_t = 0.0
	await _frames(3)
	await _shot("03_plate_04_mid.png")

	# Solve plate 4 through pointer taps.
	main._restart()
	await _frames(2)
	await _solve_pointer()
	var solved_ptr: bool = bool(main.solved) and str(main.stored_rating) == E.RATING_CLEAN
	# Pointer test on UNDO / RESTART earlier state check.
	main._start_level(1, true)
	await _frames(3)
	var lv1: Dictionary = main.level
	var legal_idx := -1
	for i in range(16):
		if E.is_legal_drop(main.grid, main._strain(), 4, i):
			legal_idx = i
			break
	_hit_idx(legal_idx)
	var drop_ok: bool = main.drops_used == 1
	main._pointer_down((main.buttons["undo"] as Rect2).get_center())
	var undo_ok: bool = main.drops_used == 0
	print("POINTER ", tag, " solve=", solved_ptr, " drop=", drop_ok, " undo=", undo_ok)
	pointer_ok = solved_ptr and drop_ok and undo_ok

	main._start_level(3, true)
	await _frames(2)
	await _solve_pointer()
	await _shot("04_plate_04_solved.png")

	# Chapter II, plate 16 with one drop landed.
	main._start_level(15, true)
	await _frames(2)
	var sol15: Array = main.level.get("solution", [])
	main._drop_at(int(sol15[0]))
	main.drop_pulse_t = 0.0
	await _frames(3)
	await _shot("05_plate_16_ch2.png")

	# Chapter IV, plate 46 fresh (comb rake on 6x6).
	main._start_level(45, true)
	await _frames(3)
	await _shot("06_plate_46_ch4.png")

	# Final plate 90 fresh (wedge).
	main._start_level(89, true)
	await _frames(3)
	await _shot("07_plate_90_final.png")

	# Ledger with believable progress in chapter II.
	_reset_progress(false)
	for i in [0, 1, 2, 4, 5, 6, 7]:
		main.progress["solved"][str(i)] = true
		main.progress["ratings"][str(i)] = E.RATING_CLEAN if i % 3 != 1 else E.RATING_STEADY
	for i in [15, 16, 18, 19]:
		main.progress["solved"][str(i)] = true
		main.progress["ratings"][str(i)] = E.RATING_CLEAN if i != 16 else E.RATING_FULL
	main._go_ledger(1)
	await _frames(3)
	await _shot("08_ledger_ch2.png")

	# Codex page 1: four cultures in the larder.
	_reset_progress(false)
	for sid in ["pin", "ex", "fork", "comb", "post", "tile", "hook"]:
		main.progress["seen"][sid] = true
	main._go_codex(0)
	await _frames(3)
	await _shot("09_codex_p1.png")

	# Codex page 2: tile and hook seen, wedge still locked.
	main._go_codex(1)
	await _frames(3)
	await _shot("10_codex_p2.png")

	# Strain file: THE SEALED TILE.
	main._go_detail(5)
	await _frames(3)
	await _shot("11_strain_file.png")

	# Manual.
	main._go_manual("title")
	await _frames(3)
	await _shot("12_manual.png")

	# Daily dish for 30 Dec 2026, one drop landed.
	main._go_title()
	main._start_daily()
	await _frames(2)
	var sold: Array = main.level.get("solution", [])
	main._drop_at(int(sold[0]))
	main.drop_pulse_t = 0.0
	await _frames(3)
	await _shot("13_daily_dish.png")

	# Settings.
	main.progress["settings"]["sound"] = true
	main._go_settings()
	await _frames(3)
	await _shot("14_settings.png")

	# Clean demo save.
	_reset_progress(true)
	main._write_save()
	await _frames(1)
	print("CAPTURE DONE ", tag, " pointer_ok=", pointer_ok)
	quit(0 if pointer_ok else 2)