extends Control
## Compile Errors: The Dish - a colony-inhibition grid puzzle.
## Screens: title, manual, ledger, game (campaign or daily), codex, detail, settings.
## All artwork is drawn in code; all audio is synthesized at runtime.

const E = preload("res://scripts/engine.gd")
const LEVELS_PATH := "res://data/levels.json"
const SAVE_PATH := "user://the_dish_save.json"

const BG := Color("0f1615")
const BG2 := Color("15211f")
const PANEL := Color("1c2c29")
const PANEL_HI := Color("263c37")
const LINE := Color("36524b")
const CREAM := Color("f4ecd7")
const AGAR := Color("e8e0c6")
const AGAR_EDGE := Color("c8bd9d")
const COPPER := Color("e0a458")
const COPPER_HI := Color("f5cd86")
const GOLD := Color("f2c66d")
const BACT := Color("d6644c")
const BACT_DK := Color("7d2f24")
const BACT_HI := Color("f0a48f")
const INH := Color("3f8f86")
const INH_DK := Color("23564f")
const MINT := Color("9ad8c8")
const WALL := Color("3a4652")
const WALL_HI := Color("586978")
const TEXT := Color("f3ecd8")
const MUTED := Color("a7b9ad")
const DIM := Color("6f847a")
const RED := Color("b54a3f")
const RED_HI := Color("e07a6c")

var data: Dictionary = {}
var strains: Array = []
var strain_by_id: Dictionary = {}
var chapters: Array = []
var levels: Array = []
var daily: Array = []
var daily_by_key: Dictionary = {}

var font_display: Font
var font_bold: Font
var font_body: Font
var font_mono: Font

var screen := "title"
var level_index := 0
var level: Dictionary = {}
var chapter_view := 0
var is_daily := false
var daily_date := ""
var grid: Array = []
var drops: Array = []
var history: Array = []
var drops_used := 0
var solved := false
var failed := false
var run_rating := ""
var stored_rating := ""
var message := ""
var message_kind := "hint"
var codex_page := 0
var codex_detail := -1
var manual_from := "title"

var progress: Dictionary = {}
var today_override := ""
var buttons: Dictionary = {}
var cell_hits: Array = []
var drop_pulse_t := 0.0
var drop_pulse_idx := -1
var solved_pulse_t := 0.0
var reset_armed_t := 0.0
var clock_t := 0.0

var audio_player: AudioStreamPlayer
var streams: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_fonts()
	_load_levels()
	_load_save()
	_setup_audio()
	resized.connect(queue_redraw)
	set_process(true)
	_go_title()


func _load_fonts() -> void:
	font_display = ThemeDB.fallback_font
	font_bold = ThemeDB.fallback_font
	font_body = ThemeDB.fallback_font
	font_mono = ThemeDB.fallback_font
	var a = load("res://assets/fonts/Lato-Black.ttf")
	if a is Font:
		font_display = a
	var b = load("res://assets/fonts/Lato-Bold.ttf")
	if b is Font:
		font_bold = b
	var c = load("res://assets/fonts/Lato-Regular.ttf")
	if c is Font:
		font_body = c
	var d = load("res://assets/fonts/ShareTechMono-Regular.ttf")
	if d is Font:
		font_mono = d


func _load_levels() -> void:
	var f := FileAccess.open(LEVELS_PATH, FileAccess.READ)
	if f == null:
		push_error("levels.json missing")
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		data = parsed
		strains = data.get("strains", [])
		chapters = data.get("chapters", [])
		levels = data.get("levels", [])
		daily = data.get("daily", [])
		for s in strains:
			strain_by_id[str((s as Dictionary).get("id", ""))] = s
		for d in daily:
			daily_by_key[str((d as Dictionary).get("key", ""))] = d


func _normalize_progress() -> void:
	if typeof(progress) != TYPE_DICTIONARY:
		progress = {}
	for k in ["solved", "ratings", "daily", "seen"]:
		if typeof(progress.get(k)) != TYPE_DICTIONARY:
			progress[k] = {}
	var st = progress.get("settings")
	if typeof(st) != TYPE_DICTIONARY:
		st = {}
		progress["settings"] = st
	if typeof(st.get("sound")) != TYPE_BOOL:
		st["sound"] = true
	if typeof(progress.get("current")) != TYPE_FLOAT and typeof(progress.get("current")) != TYPE_INT:
		progress["current"] = 0


func _load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			progress = parsed
	_normalize_progress()


func _write_save() -> void:
	_normalize_progress()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(progress))


func _sound_on() -> bool:
	var st: Dictionary = progress.get("settings", {})
	return bool(st.get("sound", true))


func _setup_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.name = "Tones"
	add_child(audio_player)
	streams["click"] = _make_wav([360.0, 460.0], 0.03, 0.22, "soft")
	streams["drop"] = _make_wav([220.0, 150.0], 0.035, 0.28, "plop")
	streams["grow"] = _make_wav([260.0, 320.0, 390.0], 0.05, 0.18, "soft")
	streams["success"] = _make_wav([392.0, 523.25, 659.25, 783.99, 1046.5], 0.085, 0.25, "glass")
	streams["alarm"] = _make_wav([180.0, 130.0], 0.12, 0.26, "soft")


func _make_wav(freqs: Array, step: float, vol: float, timbre: String = "soft") -> AudioStreamWAV:
	var rate := 22050
	var total := int(float(freqs.size()) * step * rate)
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in range(total):
		var t := float(i) / float(rate)
		var idx: int = min(int(t / step), freqs.size() - 1)
		var f := float(freqs[idx])
		var local := fmod(t, step) / step
		var env := (1.0 - local) * 0.8 + 0.06
		var s := sin(TAU * f * t)
		if timbre == "plop":
			s = s * 0.7 + sin(TAU * f * 2.4 * t) * 0.2 + sin(TAU * f * 0.5 * t) * 0.2
		elif timbre == "glass":
			s = s * 0.72 + sin(TAU * f * 2.0 * t) * 0.18 + sin(TAU * f * 3.0 * t) * 0.08
		else:
			s = s * 0.85 + sin(TAU * f * 2.0 * t) * 0.1
		var v := int(clamp(s * vol * env, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav


func _play(kind: String) -> void:
	if not _sound_on() or audio_player == null:
		return
	var s = streams.get(kind)
	if s is AudioStreamWAV:
		audio_player.stream = s
		audio_player.play()


func _today() -> String:
	if today_override != "":
		return today_override
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func _today_md() -> String:
	var t := _today()
	if t.length() >= 5:
		return t.substr(t.length() - 5)
	return "12-30"


func _today_pretty() -> String:
	var t := _today()
	if t.length() < 10:
		return t
	var months := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
	var mi: int = int(t.substr(5, 2)) - 1
	if mi < 0 or mi > 11:
		mi = 0
	return "%s %s" % [t.substr(8, 2), months[mi]]


func _process(delta: float) -> void:
	clock_t += delta
	drop_pulse_t = maxf(0.0, drop_pulse_t - delta)
	solved_pulse_t = maxf(0.0, solved_pulse_t - delta)
	if reset_armed_t > 0.0:
		reset_armed_t = maxf(0.0, reset_armed_t - delta)
	queue_redraw()


# ------------------------------------------------------------------ navigation
func _go_title() -> void:
	screen = "title"
	level = {}
	is_daily = false
	reset_armed_t = 0.0
	message = ""
	queue_redraw()


func _go_manual(from_screen: String = "title") -> void:
	manual_from = from_screen
	screen = "manual"
	queue_redraw()


func _go_ledger(chapter: int = -1) -> void:
	screen = "ledger"
	is_daily = false
	if chapter >= 0:
		chapter_view = clampi(chapter, 0, chapters.size() - 1)
	elif not level.is_empty() and level.has("chapter"):
		chapter_view = clampi(int(level.get("chapter", 0)), 0, chapters.size() - 1)
	else:
		var first_i: int = E.first_unsolved(levels, progress["solved"])
		if first_i >= 0 and first_i < levels.size():
			chapter_view = clampi(int((levels[first_i] as Dictionary).get("chapter", 0)), 0, chapters.size() - 1)
		chapter_view = clampi(chapter_view, 0, chapters.size() - 1)
	queue_redraw()


func _go_codex(page: int = 0) -> void:
	screen = "codex"
	codex_detail = -1
	codex_page = clampi(page, 0, 1)
	queue_redraw()


func _go_detail(idx: int) -> void:
	if idx < 0 or idx >= strains.size():
		return
	codex_detail = idx
	screen = "detail"
	_play("click")
	queue_redraw()


func _go_settings() -> void:
	screen = "settings"
	reset_armed_t = 0.0
	queue_redraw()


func _strain_for(lv: Dictionary) -> Dictionary:
	var sid := str(lv.get("strain", "pin"))
	var s = strain_by_id.get(sid)
	if s is Dictionary:
		return s
	return strains[0]


func _set_fresh() -> void:
	grid = E.initial_grid(level)
	drops = []
	history = []
	drops_used = 0
	solved = false
	failed = false
	run_rating = ""
	message = ""
	message_kind = "hint"
	drop_pulse_t = 0.0
	drop_pulse_idx = -1
	solved_pulse_t = 0.0


func _load_solved_view() -> void:
	var rep: Dictionary = E.replay_solution(level, _strain_for(level))
	grid = rep["grid"]
	drops = []
	for mv in level.get("solution", []):
		drops.append(int(mv))
	history = []
	drops_used = drops.size()
	solved = true
	failed = false
	run_rating = stored_rating
	message = ""
	message_kind = "hint"
	drop_pulse_t = 0.0
	drop_pulse_idx = -1
	solved_pulse_t = 0.8


func _start_level(idx: int, fresh: bool = false) -> void:
	if idx < 0 or idx >= levels.size():
		return
	level_index = idx
	level = levels[idx]
	is_daily = false
	stored_rating = str(progress["ratings"].get(str(int(level.get("id", idx))), ""))
	var already: bool = bool(progress["solved"].get(str(int(level.get("id", idx))), false))
	if already and not fresh:
		_load_solved_view()
	else:
		_set_fresh()
	screen = "game"
	chapter_view = clampi(int(level.get("chapter", 0)), 0, chapters.size() - 1)
	progress["current"] = idx
	_write_save()
	_play("click")
	queue_redraw()


func _start_daily() -> void:
	daily_date = _today()
	var key := _today_md()
	var lv = daily_by_key.get(key)
	if lv == null and daily.size() > 0:
		lv = daily[0]
	if lv == null:
		return
	level = lv
	is_daily = true
	var done := str(progress["daily"].get(daily_date, ""))
	stored_rating = done
	if done == E.RATING_CLEAN or done == E.RATING_STEADY or done == E.RATING_FULL:
		_load_solved_view()
	else:
		_set_fresh()
	run_rating = stored_rating
	screen = "game"
	_play("click")
	queue_redraw()


# ------------------------------------------------------------------ gameplay
func _strain() -> Dictionary:
	return _strain_for(level)


func _drop_at(idx: int) -> void:
	if level.is_empty() or solved:
		return
	if failed:
		return
	var strain: Dictionary = _strain()
	var n: int = int(level.get("size", 5))
	var res: Dictionary = E.apply_drop(grid, strain, n, idx)
	if not bool(res["ok"]):
		var reason := str(res["reason"])
		if reason == "no_contact":
			message = "A DROP NEEDS A BLOOM IN REACH."
		elif reason == "wall":
			message = "THAT CELL IS SEALED."
		elif reason == "inhibited":
			message = "THAT ZONE IS ALREADY INHIBITED."
		elif reason == "cleared":
			message = "THE PLATE IS ALREADY CLEAR."
		else:
			message = "THAT DROP CANNOT LAND THERE."
		message_kind = "warn"
		_play("alarm")
		queue_redraw()
		return
	history.append({"grid": grid.duplicate(), "drops": drops.duplicate(), "drops_used": drops_used})
	grid = res["grid"]
	drops.append(idx)
	drops_used += 1
	drop_pulse_t = 0.36
	drop_pulse_idx = idx
	var killed: int = int(res["killed"])
	var born: int = int(res["born"])
	if bool(res["cleared"]):
		_on_solved()
		return
	if drops_used >= int(level.get("budget", 6)):
		failed = true
		message = "DISH SPOILED. NO DROPS LEFT."
		message_kind = "warn"
		_play("alarm")
	elif born > 0:
		message = "DROP %d: %d CLEARED, %d NEW BLOOMS." % [drops_used, killed, born]
		message_kind = "info"
		_play("grow")
	else:
		message = "DROP %d: %d CLEARED. NO GROWTH." % [drops_used, killed]
		message_kind = "info"
		_play("drop")
	queue_redraw()


func _on_solved() -> void:
	solved = true
	failed = false
	var par: int = int(level.get("par", 1))
	var r: String = E.rating_for(drops_used, par)
	run_rating = r
	var sid := str(level.get("strain", "pin"))
	progress["seen"][sid] = true
	if is_daily:
		var old_d := str(progress["daily"].get(daily_date, ""))
		if E.rating_rank(r) >= E.rating_rank(old_d):
			progress["daily"][daily_date] = r
			stored_rating = r
		else:
			stored_rating = old_d
	else:
		var key := str(level_index)
		progress["solved"][key] = true
		var old := str(progress["ratings"].get(key, ""))
		if E.rating_rank(r) >= E.rating_rank(old):
			progress["ratings"][key] = r
			stored_rating = r
		else:
			stored_rating = old
	_write_save()
	solved_pulse_t = 0.9
	play_success()


func play_success() -> void:
	_play("success")


func _undo() -> void:
	if level.is_empty() or solved:
		return
	if history.is_empty():
		message = "NOTHING TO UNDO."
		message_kind = "hint"
		_play("alarm")
		queue_redraw()
		return
	var snap: Dictionary = history.pop_back()
	grid = snap["grid"]
	drops = snap["drops"]
	drops_used = int(snap["drops_used"])
	failed = false
	run_rating = ""
	message = "LAST DROP LIFTED."
	message_kind = "hint"
	drop_pulse_t = 0.0
	drop_pulse_idx = -1
	_play("click")
	queue_redraw()


func _restart() -> void:
	if level.is_empty():
		return
	_set_fresh()
	message = "FRESH PLATE."
	message_kind = "hint"
	_play("click")
	queue_redraw()


func _on_button(id: String) -> void:
	if id == "begin":
		_start_level(E.first_unsolved(levels, progress["solved"]))
	elif id == "continue":
		_start_level(E.first_unsolved_in_chapter(levels, progress["solved"], chapter_view))
	elif id == "manual":
		_go_manual("title")
	elif id == "manual_ledger":
		_go_manual("ledger")
	elif id == "manual_game":
		_go_manual("game")
	elif id == "manual_back":
		if manual_from == "ledger":
			_go_ledger()
		elif manual_from == "game":
			screen = "game"
			queue_redraw()
		else:
			_go_title()
	elif id == "manual_start":
		_start_level(E.first_unsolved(levels, progress["solved"]))
	elif id == "title" or id == "to_title":
		_go_title()
	elif id == "ledger" or id == "to_ledger":
		_go_ledger()
	elif id == "daily":
		_start_daily()
	elif id == "codex":
		_go_codex(0)
	elif id == "settings":
		_go_settings()
	elif id == "ch_prev":
		chapter_view = clampi(chapter_view - 1, 0, chapters.size() - 1)
		_play("click")
	elif id == "ch_next":
		chapter_view = clampi(chapter_view + 1, 0, chapters.size() - 1)
		_play("click")
	elif id.begins_with("lvl:"):
		_start_level(int(id.substr(4)))
	elif id == "undo":
		_undo()
	elif id == "restart":
		_restart()
	elif id == "replay":
		_restart()
	elif id == "next":
		if is_daily:
			_go_title()
		elif level_index + 1 < levels.size():
			_start_level(level_index + 1)
		else:
			_go_ledger()
	elif id == "codex_prev":
		codex_page = clampi(codex_page - 1, 0, 1)
		_play("click")
	elif id == "codex_next":
		codex_page = clampi(codex_page + 1, 0, 1)
		_play("click")
	elif id.begins_with("strain:"):
		var si := int(id.substr(7))
		if si >= 0 and si < strains.size():
			var sid := str((strains[si] as Dictionary).get("id", ""))
			if bool(progress["seen"].get(sid, false)):
				_go_detail(si)
	elif id == "detail_back" or id == "detail_back2":
		_go_codex(codex_page)
	elif id == "back_settings":
		_go_title()
	elif id == "pass_done":
		if is_daily:
			_go_title()
		else:
			_go_ledger()
	elif id == "sound":
		progress["settings"]["sound"] = not _sound_on()
		_write_save()
		if _sound_on():
			_play("click")
	elif id == "erase":
		if reset_armed_t > 0.0:
			progress = {"solved": {}, "ratings": {}, "daily": {}, "seen": {},
				"settings": {"sound": true}, "current": 0}
			_write_save()
			reset_armed_t = 0.0
			_go_title()
		else:
			reset_armed_t = 3.0
			_play("alarm")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_down(event.position)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		_pointer_down(event.position)
		accept_event()


func _pointer_down(pos: Vector2) -> void:
	for id in buttons.keys():
		var r: Rect2 = buttons[id]
		if r.has_point(pos):
			_on_button(str(id))
			return
	if screen == "game" and not level.is_empty() and not solved and not failed:
		for hit in cell_hits:
			var cr: Rect2 = hit["rect"]
			if cr.has_point(pos):
				_drop_at(int(hit["idx"]))
				return


# ------------------------------------------------------------------ drawing helpers
func _panel(rect: Rect2, fill: Color = PANEL, border: Color = LINE, border_w: float = 1.0) -> void:
	draw_rect(rect, fill, true)
	if border_w > 0.0:
		draw_rect(rect, border, false, border_w)


func _button(id: String, rect: Rect2, label: String, style: String = "secondary", fsize: int = 11, mono: bool = true) -> void:
	buttons[id] = rect
	var f: Font = font_mono if mono else font_bold
	var fill := PANEL_HI
	var border := LINE
	var fg := CREAM
	if style == "primary":
		fill = COPPER
		border = COPPER_HI
		fg = Color("22160d")
	elif style == "copper":
		fill = Color("8a5a33")
		border = COPPER_HI
		fg = CREAM
	elif style == "ghost":
		fill = Color(PANEL, 0.55)
		border = Color(LINE, 0.7)
		fg = MUTED
	elif style == "danger":
		fill = RED
		border = RED_HI
		fg = CREAM
	elif style == "small":
		fill = PANEL_HI
		border = LINE
		fg = MINT
	draw_rect(Rect2(rect.position.x + 1.5, rect.position.y + 2.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.30), true)
	draw_rect(rect, fill, true)
	if style != "primary" and style != "danger":
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1.0), Color(border, 0.9), true)
		draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y - 1.0, rect.size.x, 1.0), Color(border, 0.55), true)
	draw_rect(rect, border, false, 1.0)
	if rect.size.x >= 120.0 and style != "ghost":
		draw_circle(Vector2(rect.position.x + 8.0, rect.position.y + rect.size.y * 0.5), 1.6, Color(border, 0.9))
		draw_circle(Vector2(rect.position.x + rect.size.x - 8.0, rect.position.y + rect.size.y * 0.5), 1.6, Color(border, 0.9))
	var baseline := rect.position.y + rect.size.y * 0.5 + float(fsize) * 0.34
	draw_string(f, Vector2(rect.position.x, baseline), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsize, fg)


func _draw_bg(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), BG, true)
	draw_circle(Vector2(w * 0.14, h * 0.10), minf(w, h) * 0.55, Color(MINT, 0.035))
	draw_circle(Vector2(w * 0.90, h * 0.86), minf(w, h) * 0.50, Color(COPPER, 0.045))
	# Tiled kitchen lab lines.
	var lines := 18
	for i in range(lines):
		var yy := h * float(i) / float(lines - 1)
		var pts := PackedVector2Array()
		for sx in range(0, int(w) + 14, 14):
			var wob := sin(float(sx) * 0.025 + float(i) * 1.3) * 1.4
			pts.append(Vector2(float(sx), yy + wob))
		draw_polyline(pts, Color(MINT, 0.022 if i % 2 == 0 else 0.014), 1.0, true)
	draw_rect(Rect2(0, 0, w, 10), Color(0, 0, 0, 0.25), true)
	draw_rect(Rect2(0, h - 12, w, 12), Color(0, 0, 0, 0.30), true)


func _wrap_lines(text: String, font: Font, fsize: int, max_w: float) -> Array:
	var words := text.split(" ", false)
	var lines: Array = []
	var cur := ""
	for wd in words:
		var word := str(wd)
		var trial := word if cur == "" else cur + " " + word
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	if lines.is_empty():
		lines.append("")
	return lines


func _draw_wrapped(text: String, pos: Vector2, font: Font, fsize: int, color: Color, max_w: float, line_h: float) -> float:
	var lines: Array = _wrap_lines(text, font, fsize, max_w)
	for i in range(lines.size()):
		draw_string(font, Vector2(pos.x, pos.y + float(i) * line_h), str(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, max_w, fsize, color)
	return float(lines.size()) * line_h


func _draw_header(w: float, title: String, sub: String = "", size: int = 22) -> void:
	draw_string(font_display, Vector2(0, 44.0), title, HORIZONTAL_ALIGNMENT_CENTER, w, size, GOLD)
	if sub != "":
		draw_string(font_mono, Vector2(0, 61.0), sub, HORIZONTAL_ALIGNMENT_CENTER, w, 9, MUTED)


func _draw_small_back(id: String, label: String, x: float, y: float) -> void:
	_button(id, Rect2(x, y, 78.0, 28.0), label, "small", 9, true)


func _draw_legend_chip(pos: Vector2, kind: String, label: String, fsize: int = 8) -> void:
	var sz := 14.0
	var r := Rect2(pos.x, pos.y - 11.0, sz, sz)
	if kind == "bact":
		draw_circle(r.get_center(), sz * 0.42, BACT)
		draw_arc(r.get_center(), sz * 0.42, 0.0, TAU, 20, BACT_DK, 1.5, true)
	elif kind == "inh":
		draw_rect(r, INH, true)
		draw_line(Vector2(r.position.x + 3, r.position.y + 11), Vector2(r.position.x + 11, r.position.y + 3), INH_DK, 1.4, true)
	elif kind == "wall":
		draw_rect(r, WALL, true)
		draw_line(Vector2(r.position.x + 4, r.position.y + 11), Vector2(r.position.x + 11, r.position.y + 4), WALL_HI, 1.2, true)
	else:
		draw_rect(r, AGAR, true)
		draw_rect(r, AGAR_EDGE, false, 1.0)
	draw_string(font_mono, Vector2(pos.x + sz + 5.0, pos.y), label, HORIZONTAL_ALIGNMENT_LEFT, 100.0, fsize, MUTED)


func _draw_footprint(strain: Dictionary, rect: Rect2, cell_px: float) -> void:
	var n := 5
	var total := cell_px * float(n)
	var ox := rect.position.x + (rect.size.x - total) * 0.5
	var oy := rect.position.y + (rect.size.y - total) * 0.5
	var cr := n / 2
	var cc := n / 2
	var fp: Array = strain.get("footprint", [])
	var marked: Dictionary = {}
	for pair in fp:
		var rr: int = cr + int(pair[0])
		var c2: int = cc + int(pair[1])
		if rr >= 0 and rr < n and c2 >= 0 and c2 < n:
			marked[rr * n + c2] = true
	for r in range(n):
		for c in range(n):
			var cell := Rect2(ox + float(c) * cell_px + 1.0, oy + float(r) * cell_px + 1.0, cell_px - 2.0, cell_px - 2.0)
			draw_rect(cell, Color(AGAR, 0.16), true)
			draw_rect(cell, Color(AGAR_EDGE, 0.28), false, 1.0)
			if marked.has(r * n + c):
				draw_rect(cell, INH, true)
				var lc := Color(INH_DK, 0.8)
				draw_line(Vector2(cell.position.x + cell.size.x * 0.2, cell.position.y + cell.size.y * 0.8),
					Vector2(cell.position.x + cell.size.x * 0.8, cell.position.y + cell.size.y * 0.2), lc, 1.4, true)
				if r == cr and c == cc:
					draw_arc(cell.get_center(), cell_px * 0.22, 0.0, TAU, 18, CREAM, 1.6, true)
					draw_circle(cell.get_center(), cell_px * 0.08, CREAM)


# ------------------------------------------------------------------ main draw
func _draw() -> void:
	buttons.clear()
	cell_hits.clear()
	var w := size.x
	var h := size.y
	if screen == "title":
		_draw_title(w, h)
	elif screen == "manual":
		_draw_manual(w, h)
	elif screen == "ledger":
		_draw_ledger(w, h)
	elif screen == "game":
		_draw_game(w, h)
	elif screen == "codex":
		_draw_codex(w, h)
	elif screen == "detail":
		_draw_detail(w, h)
	elif screen == "settings":
		_draw_settings(w, h)


# ------------------------------------------------------------------ title
func _draw_dish_illustration(cx: float, cy: float, radius: float) -> void:
	# Outer ceramic plate and inner agar disc.
	draw_circle(Vector2(cx + 3.0, cy + 5.0), radius + 6.0, Color(0, 0, 0, 0.35))
	draw_circle(Vector2(cx, cy), radius + 5.0, Color("d9cfb6"))
	draw_circle(Vector2(cx, cy), radius, Color("f3ecd8"))
	draw_arc(Vector2(cx, cy), radius - 2.0, 0.0, TAU, 64, Color("b8ad91"), 2.0, true)
	draw_circle(Vector2(cx, cy), radius * 0.82, Color("e9e1c7"))
	# A stylised 5x5 dish with blooms, inhibited teal cells and drops.
	var n := 5
	var cell: float = (radius * 1.42) / float(n)
	var ox: float = cx - cell * float(n) * 0.5
	var oy: float = cy - cell * float(n) * 0.5
	var bacts := {1: [0, 1], 4: [0, 3], 7: [1, 0], 8: [1, 1], 12: [2, 2], 13: [2, 3], 17: [3, 2], 21: [4, 1], 22: [4, 2]}
	var inh := {6: [1, 1], 11: [2, 1], 12: [2, 2], 16: [3, 1], 15: [3, 0], 20: [4, 0]}
	var walls := {0: [0, 0], 24: [4, 4], 18: [3, 3]}
	for r in range(n):
		for c in range(n):
			var idx := r * n + c
			var cellr := Rect2(ox + float(c) * cell + 1.5, oy + float(r) * cell + 1.5, cell - 3.0, cell - 3.0)
			draw_rect(cellr, Color(AGAR, 0.85), true)
			if walls.has(idx):
				draw_rect(cellr, WALL, true)
				draw_line(Vector2(cellr.position.x + 4, cellr.position.y + cellr.size.y - 4), Vector2(cellr.position.x + cellr.size.x - 4, cellr.position.y + 4), WALL_HI, 1.4, true)
			elif inh.has(idx):
				draw_rect(cellr, INH, true)
				draw_line(Vector2(cellr.position.x + 5, cellr.position.y + cellr.size.y - 5), Vector2(cellr.position.x + cellr.size.x - 5, cellr.position.y + 5), INH_DK, 1.6, true)
				if idx == 12:
					draw_arc(cellr.get_center(), cell * 0.20, 0.0, TAU, 18, CREAM, 1.8, true)
					draw_circle(cellr.get_center(), cell * 0.07, CREAM)
			elif bacts.has(idx):
				var cc := cellr.get_center()
				draw_circle(cc, cell * 0.32, BACT)
				draw_arc(cc, cell * 0.32, 0.0, TAU, 24, BACT_DK, 1.6, true)
				draw_circle(cc + Vector2(-cell * 0.08, -cell * 0.08), cell * 0.08, Color(BACT_HI, 0.7))
	# Faint steam curls tucked just above the rim, clear of the title copy.
	for k in range(3):
		var sx := cx - 34.0 + float(k) * 34.0
		var pts := PackedVector2Array()
		for i in range(3):
			pts.append(Vector2(sx + sin(float(i) * 0.8 + float(k)) * 2.0, cy - radius - 2.0 - float(i) * 1.6))
		draw_polyline(pts, Color(MINT, 0.18), 1.4, true)


func _draw_title(w: float, h: float) -> void:
	_draw_bg(w, h)
	var oy := maxf(0.0, (h - 640.0) * 0.22)
	draw_string(font_mono, Vector2(0, 30.0 + oy), "COMPILE ERRORS  /  VOLUME II", HORIZONTAL_ALIGNMENT_CENTER, w, 9, MINT)
	draw_string(font_display, Vector2(0, 86.0 + oy), "THE DISH", HORIZONTAL_ALIGNMENT_CENTER, w, 46, GOLD)
	draw_string(font_mono, Vector2(0, 108.0 + oy), "NINETY PLATES. ONE CLEAN KITCHEN.", HORIZONTAL_ALIGNMENT_CENTER, w, 9, MUTED)
	draw_string(font_body, Vector2(24.0, 125.0 + oy), "Place house cultures on a living plate.", HORIZONTAL_ALIGNMENT_CENTER, w - 48.0, 10, Color(CREAM, 0.82))
	draw_string(font_body, Vector2(24.0, 139.0 + oy), "Clear every wild bloom before the dish spoils.", HORIZONTAL_ALIGNMENT_CENTER, w - 48.0, 10, Color(CREAM, 0.82))
	_draw_dish_illustration(w * 0.5, 234.0 + oy, minf(88.0, w * 0.25))
	var solved_n: int = E.count_solved(levels, progress["solved"])
	var seen_n := 0
	for s in strains:
		if bool(progress["seen"].get(str((s as Dictionary).get("id", "")), false)):
			seen_n += 1
	draw_string(font_mono, Vector2(0, 344.0 + oy), "PLATES %d / 90    CULTURES %d / 8" % [solved_n, seen_n], HORIZONTAL_ALIGNMENT_CENTER, w, 10, COPPER_HI)
	var bw := minf(w - 72.0, 280.0)
	var bx := (w - bw) * 0.5
	var begin_label := "BEGIN" if solved_n == 0 else "CONTINUE"
	_button("begin", Rect2(bx, 360.0 + oy, bw, 42.0), begin_label, "primary", 14, true)
	_button("daily", Rect2(bx, 410.0 + oy, bw, 34.0), "DAILY DISH  /  " + _today_pretty(), "copper", 10, true)
	_button("codex", Rect2(bx, 450.0 + oy, bw, 32.0), "STRAIN CODEX", "secondary", 10, true)
	_button("manual", Rect2(bx, 488.0 + oy, bw, 32.0), "HOW TO PLAY", "secondary", 10, true)
	_button("settings", Rect2(bx, 526.0 + oy, bw, 32.0), "SETTINGS", "secondary", 10, true)
	draw_string(font_mono, Vector2(0, h - 22.0), "OFFLINE  /  NO ADS  /  NO ACCOUNTS  /  NO IAP", HORIZONTAL_ALIGNMENT_CENTER, w, 8, DIM)


# ------------------------------------------------------------------ manual
func _draw_manual(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_small_back("manual_back", "< BACK", 10.0, 12.0)
	draw_string(font_display, Vector2(88.0, 34.0), "HOW TO PLAY", HORIZONTAL_ALIGNMENT_LEFT, w - 98.0, 20, GOLD)
	draw_string(font_mono, Vector2(88.0, 50.0), "FIVE RULES ON ONE PLATE", HORIZONTAL_ALIGNMENT_LEFT, w - 98.0, 8, MUTED)
	var card := Rect2(12.0, 66.0, w - 24.0, h - 146.0)
	_panel(card, Color(PANEL, 0.92), LINE, 1.0)
	draw_rect(Rect2(card.position.x + 1, card.position.y + 1, card.size.x - 2, 3), Color(MINT, 0.35), true)
	var x0 := card.position.x + 14.0
	var y := card.position.y + 26.0
	var tw := card.size.x - 28.0
	# Rule 1
	draw_string(font_mono, Vector2(x0, y), "01", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COPPER)
	y = _draw_wrapped("A PLATE IS A GRID OF AGAR, WALLS AND WILD BLOOMS. CLEAR EVERY BLOOM TO WIN.", Vector2(x0 + 26.0, y), font_bold, 10, TEXT, tw - 26.0, 14.0) + y + 2.0
	y += 6.0
	# Legend row (shapes, not colour alone).
	_draw_legend_chip(Vector2(x0, y), "bact", "BLOOM", 8)
	_draw_legend_chip(Vector2(x0 + tw * 0.27, y), "inh", "INHIBITED", 8)
	_draw_legend_chip(Vector2(x0 + tw * 0.55, y), "wall", "WALL", 8)
	_draw_legend_chip(Vector2(x0 + tw * 0.80, y), "agar", "AGAR", 8)
	y += 22.0
	# Rule 2 with mini footprint.
	draw_string(font_mono, Vector2(x0, y), "02", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COPPER)
	y = _draw_wrapped("TAP AN OPEN CELL TO DROP THE DISH'S CULTURE. EVERY NON-WALL CELL IN ITS FOOTPRINT BECOMES INHIBITED FOR GOOD.", Vector2(x0 + 26.0, y), font_bold, 10, TEXT, tw - 26.0, 14.0) + y + 2.0
	y += 8.0
	draw_string(font_mono, Vector2(x0, y), "03", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COPPER)
	y = _draw_wrapped("A DROP MUST TOUCH AT LEAST ONE BLOOM. EVERY BLOOM INSIDE THE FOOTPRINT IS CLEARED.", Vector2(x0 + 26.0, y), font_bold, 10, TEXT, tw - 26.0, 14.0) + y + 2.0
	y += 8.0
	draw_string(font_mono, Vector2(x0, y), "04", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COPPER)
	y = _draw_wrapped("IF ANY BLOOM REMAINS, EACH BLOOM SPREADS INTO EVERY EMPTY NEIGHBOUR. INHIBITED CELLS AND WALLS STOP THE SPREAD.", Vector2(x0 + 26.0, y), font_bold, 10, TEXT, tw - 26.0, 14.0) + y + 2.0
	y += 8.0
	draw_string(font_mono, Vector2(x0, y), "05", HORIZONTAL_ALIGNMENT_LEFT, 24, 10, COPPER)
	y = _draw_wrapped("CLEAR THE PLATE BEFORE THE DROP BUDGET RUNS OUT. MATCH PAR FOR A CLEAN PLATE; TWO EXTRA DROPS STILL EARN A STEADY PLATE.", Vector2(x0 + 26.0, y), font_bold, 10, TEXT, tw - 26.0, 14.0) + y + 2.0
	# Footer tip.
	draw_string(font_mono, Vector2(x0, card.position.y + card.size.y - 34.0), "UNDO LIFTS THE LAST DROP. RESTART BRINGS A FRESH PLATE.", HORIZONTAL_ALIGNMENT_LEFT, tw, 8, MINT)
	var bw := minf(w - 72.0, 260.0)
	var bx := (w - bw) * 0.5
	_button("manual_start", Rect2(bx, h - 68.0, bw, 38.0), "START COOKING", "primary", 13, true)


# ------------------------------------------------------------------ ledger
func _draw_ledger(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_header(w, "THE PASS", "SIX CHAPTERS  /  NINETY PLATES", 22)
	var ch: Dictionary = chapters[chapter_view]
	var top := 78.0
	var panel_rect := Rect2(12.0, top, w - 24.0, 86.0)
	_panel(panel_rect, PANEL, LINE, 1.0)
	_button("ch_prev", Rect2(18.0, top + 29.0, 34.0, 28.0), "<", "small", 13, true)
	_button("ch_next", Rect2(w - 52.0, top + 29.0, 34.0, 28.0), ">", "small", 13, true)
	var ch_title := str(ch.get("name", ""))
	draw_string(font_bold, Vector2(56.0, top + 28.0), ch_title, HORIZONTAL_ALIGNMENT_CENTER, w - 112.0, 13, GOLD)
	draw_string(font_mono, Vector2(56.0, top + 44.0), "CHAPTER %s  /  %d OF 15" % [_roman(chapter_view + 1), _chapter_solved(chapter_view)], HORIZONTAL_ALIGNMENT_CENTER, w - 112.0, 8, MUTED)
	var st: Dictionary = strain_by_id.get(str(ch.get("strain", "pin")), strains[0])
	draw_string(font_body, Vector2(20.0, top + 66.0), str(ch.get("subtitle", "")), HORIZONTAL_ALIGNMENT_CENTER, w - 40.0, 9, TEXT)
	draw_string(font_mono, Vector2(20.0, top + 80.0), "CULTURE: " + str(st.get("name", "")), HORIZONTAL_ALIGNMENT_CENTER, w - 40.0, 8, MINT)
	# 15 tokens: 5 columns x 3 rows.
	var gx := 16.0
	var gy := top + 100.0
	var cols := 5
	var gap := 8.0
	var tw := (w - gx * 2.0 - gap * float(cols - 1)) / float(cols)
	var th := minf(64.0, (h - gy - 130.0) / 3.0 - 8.0)
	for k in range(15):
		var lid := chapter_view * 15 + k
		var lv: Dictionary = levels[lid]
		var rr := k / 5
		var cc := k % 5
		var r := Rect2(gx + float(cc) * (tw + gap), gy + float(rr) * (th + gap), tw, th)
		var is_s: bool = bool(progress["solved"].get(str(lid), false))
		var rating := str(progress["ratings"].get(str(lid), ""))
		var fill := Color(PANEL_HI)
		var border := LINE
		if is_s:
			if rating == E.RATING_CLEAN:
				fill = Color("4f3d1d")
				border = GOLD
			elif rating == E.RATING_STEADY:
				fill = Color("4a3323")
				border = COPPER
			else:
				fill = Color("243d38")
				border = MINT
		_button("lvl:%d" % lid, r, "", "small", 8, true)
		# Overwrite the blank plate with token drawing.
		draw_rect(r, fill, true)
		draw_rect(r, border, false, 1.5 if is_s else 1.0)
		draw_string(font_mono, Vector2(r.position.x, r.position.y + 22.0), "%02d" % (lid + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, GOLD if is_s else TEXT)
		var tag := "OPEN"
		if is_s:
			if rating == E.RATING_CLEAN:
				tag = "CLEAN"
			elif rating == E.RATING_STEADY:
				tag = "STEADY"
			else:
				tag = "FULL"
		draw_string(font_mono, Vector2(r.position.x, r.position.y + r.size.y - 11.0), tag, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 7, border if is_s else DIM)
		if is_s:
			draw_circle(Vector2(r.position.x + r.size.x - 9.0, r.position.y + 9.0), 2.2, border)
	var bw := minf(w - 60.0, 280.0)
	var bx := (w - bw) * 0.5
	var by := h - 118.0
	_button("continue", Rect2(bx, by, bw, 34.0), "CONTINUE CHAPTER", "primary", 11, true)
	_button("manual_ledger", Rect2(bx, by + 40.0, bw, 28.0), "HOW TO PLAY", "secondary", 9, true)
	_button("to_title", Rect2(bx, by + 72.0, bw, 28.0), "TITLE", "secondary", 9, true)


func _chapter_solved(chapter: int) -> int:
	var n := 0
	for k in range(15):
		if bool(progress["solved"].get(str(chapter * 15 + k), false)):
			n += 1
	return n


func _roman(n: int) -> String:
	var rom := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
	if n >= 0 and n < rom.size():
		return rom[n]
	return str(n)


# ------------------------------------------------------------------ game
func _draw_cell(r: Rect2, idx: int, is_drop: bool, pulse: bool) -> void:
	var v: int = int(grid[idx]) if idx < grid.size() else E.EMPTY
	if v == E.WALL:
		draw_rect(r, WALL, true)
		draw_rect(r, Color("1f2830"), false, 1.2)
		draw_line(Vector2(r.position.x + r.size.x * 0.22, r.position.y + r.size.y * 0.78), Vector2(r.position.x + r.size.x * 0.78, r.position.y + r.size.y * 0.22), Color(WALL_HI, 0.85), 1.4, true)
		draw_line(Vector2(r.position.x + r.size.x * 0.22, r.position.y + r.size.y * 0.42), Vector2(r.position.x + r.size.x * 0.42, r.position.y + r.size.y * 0.22), Color(WALL_HI, 0.5), 1.2, true)
		draw_line(Vector2(r.position.x + r.size.x * 0.58, r.position.y + r.size.y * 0.78), Vector2(r.position.x + r.size.x * 0.78, r.position.y + r.size.y * 0.58), Color(WALL_HI, 0.5), 1.2, true)
	elif v == E.INH:
		draw_rect(r, INH, true)
		draw_rect(r, INH_DK, false, 1.0)
		var lc := Color(INH_DK, 0.75)
		draw_line(Vector2(r.position.x + r.size.x * 0.20, r.position.y + r.size.y * 0.62), Vector2(r.position.x + r.size.x * 0.62, r.position.y + r.size.y * 0.20), lc, 1.4, true)
		draw_line(Vector2(r.position.x + r.size.x * 0.34, r.position.y + r.size.y * 0.80), Vector2(r.position.x + r.size.x * 0.80, r.position.y + r.size.y * 0.34), lc, 1.4, true)
		draw_line(Vector2(r.position.x + r.size.x * 0.20, r.position.y + r.size.y * 0.38), Vector2(r.position.x + r.size.x * 0.38, r.position.y + r.size.y * 0.20), lc, 1.2, true)
		if is_drop:
			draw_arc(r.get_center(), r.size.x * 0.23, 0.0, TAU, 20, CREAM, 2.0, true)
			draw_circle(r.get_center(), r.size.x * 0.08, CREAM)
			if pulse:
				draw_arc(r.get_center(), r.size.x * (0.28 + (0.36 - drop_pulse_t) * 0.9), 0.0, TAU, 24, Color(MINT, 0.8), 2.0, true)
	else:
		draw_rect(r, AGAR, true)
		draw_rect(r, Color(AGAR_EDGE, 0.85), false, 1.0)
		if v == E.BACT:
			var cc := r.get_center()
			var rad: float = r.size.x * 0.31
			draw_circle(cc, rad, BACT)
			draw_arc(cc, rad, 0.0, TAU, 24, BACT_DK, 1.7, true)
			draw_circle(cc + Vector2(-rad * 0.30, -rad * 0.30), rad * 0.28, Color(BACT_HI, 0.75))
			draw_circle(cc + Vector2(rad * 0.42, rad * 0.18), rad * 0.20, Color(BACT_DK, 0.35))


func _draw_game(w: float, h: float) -> void:
	_draw_bg(w, h)
	var lv: Dictionary = level
	if lv.is_empty():
		return
	var n: int = int(lv.get("size", 5))
	var strain: Dictionary = _strain()
	var back_id := "to_title" if is_daily else "to_ledger"
	var back_label := "TITLE" if is_daily else "< PASS"
	_draw_small_back(back_id, back_label, 10.0, 12.0)
	var title := "DAILY DISH  /  " + _today_pretty() if is_daily else "DISH %02d / 90" % (level_index + 1)
	draw_string(font_bold, Vector2(92.0, 30.0), title, HORIZONTAL_ALIGNMENT_CENTER, w - 102.0, 16, GOLD)
	var sub := ""
	if is_daily:
		sub = "ONE FRESH PLATE  /  " + str(strain.get("tag", ""))
	else:
		var ch: Dictionary = chapters[clampi(int(lv.get("chapter", 0)), 0, chapters.size() - 1)]
		sub = "CH. %s  /  %s" % [_roman(int(lv.get("chapter", 0)) + 1), str(ch.get("name", ""))]
	draw_string(font_mono, Vector2(92.0, 46.0), sub, HORIZONTAL_ALIGNMENT_CENTER, w - 102.0, 8, MUTED)
	# Top stat badges.
	var par: int = int(lv.get("par", 1))
	var budget: int = int(lv.get("budget", par + 4))
	var badge_y := 58.0
	draw_string(font_mono, Vector2(12.0, badge_y + 13.0), "DROPS %d / %d" % [drops_used, budget], HORIZONTAL_ALIGNMENT_LEFT, 120.0, 9, CREAM if not failed else RED_HI)
	draw_string(font_mono, Vector2(w * 0.5 - 40.0, badge_y + 13.0), "PAR %d" % par, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 9, COPPER_HI)
	draw_string(font_mono, Vector2(w - 118.0, badge_y + 13.0), str(strain.get("tag", "PIN")), HORIZONTAL_ALIGNMENT_RIGHT, 106.0, 9, MINT)
	# Board geometry.
	var extra := maxf(0.0, (h - 640.0) * 0.18)
	var board_px := minf(w - 36.0, maxf(220.0, h - 82.0 - 210.0))
	var bx := (w - board_px) * 0.5
	var by := 80.0 + extra
	# Ceramic dish rim.
	draw_rect(Rect2(bx - 7.0, by - 7.0, board_px + 14.0, board_px + 14.0), Color("d5cab0"), true)
	draw_rect(Rect2(bx - 3.0, by - 3.0, board_px + 6.0, board_px + 6.0), Color("efe7d1"), true)
	draw_rect(Rect2(bx - 7.0, by - 7.0, board_px + 14.0, board_px + 14.0), Color("9e9378"), false, 1.5)
	var cell: float = board_px / float(n)
	var gap: float = maxf(1.3, cell * 0.045)
	for r in range(n):
		for c in range(n):
			var idx := r * n + c
			var cr := Rect2(bx + float(c) * cell + gap, by + float(r) * cell + gap, cell - gap * 2.0, cell - gap * 2.0)
			var is_drop := drops.has(idx)
			_draw_cell(cr, idx, is_drop, drop_pulse_t > 0.0 and idx == drop_pulse_idx)
			cell_hits.append({"rect": cr, "idx": idx})
	# Status line under the board.
	var sy := by + board_px + 22.0
	var mcolor := MUTED
	if message_kind == "warn":
		mcolor = RED_HI
	elif message_kind == "info":
		mcolor = MINT
	var shown := message
	if shown == "":
		shown = "TAP A CELL TO DROP YOUR CULTURE."
	draw_string(font_mono, Vector2(12.0, sy), shown, HORIZONTAL_ALIGNMENT_CENTER, w - 24.0, 8, mcolor)
	# Solved / failed overlay over the dish.
	if solved:
		var ov := Rect2(bx - 4.0, by + board_px * 0.26, board_px + 8.0, board_px * 0.48)
		draw_rect(ov, Color(10.0 / 255.0, 16.0 / 255.0, 15.0 / 255.0, 0.90), true)
		draw_rect(ov, COPPER_HI if run_rating == E.RATING_CLEAN else LINE, false, 2.0)
		var rcolor := GOLD if run_rating == E.RATING_CLEAN else (COPPER_HI if run_rating == E.RATING_STEADY else MINT)
		draw_string(font_display, Vector2(ov.position.x, ov.position.y + 30.0), run_rating, HORIZONTAL_ALIGNMENT_CENTER, ov.size.x, 21, rcolor)
		draw_string(font_mono, Vector2(ov.position.x, ov.position.y + 48.0), "%d DROPS  /  PAR %d" % [drops_used, par], HORIZONTAL_ALIGNMENT_CENTER, ov.size.x, 9, CREAM)
		var sub2 := "A CLEAN PLATE. NO WASTED DROPS." if run_rating == E.RATING_CLEAN else "THE DISH IS CLEAR. TRY FOR PAR NEXT TIME."
		draw_string(font_body, Vector2(ov.position.x + 8.0, ov.position.y + 66.0), sub2, HORIZONTAL_ALIGNMENT_CENTER, ov.size.x - 16.0, 8, MUTED)
		if stored_rating != "" and stored_rating != run_rating:
			draw_string(font_mono, Vector2(ov.position.x, ov.position.y + 80.0), "BEST: " + stored_rating, HORIZONTAL_ALIGNMENT_CENTER, ov.size.x, 8, DIM)
	elif failed:
		var fov := Rect2(bx - 4.0, by + board_px * 0.30, board_px + 8.0, board_px * 0.40)
		draw_rect(fov, Color(22.0 / 255.0, 10.0 / 255.0, 9.0 / 255.0, 0.92), true)
		draw_rect(fov, RED_HI, false, 2.0)
		draw_string(font_display, Vector2(fov.position.x, fov.position.y + 30.0), "DISH SPOILED", HORIZONTAL_ALIGNMENT_CENTER, fov.size.x, 20, RED_HI)
		draw_string(font_mono, Vector2(fov.position.x, fov.position.y + 50.0), "NO DROPS LEFT. THE PLATE OVERGREW.", HORIZONTAL_ALIGNMENT_CENTER, fov.size.x, 8, CREAM)
		draw_string(font_body, Vector2(fov.position.x + 8.0, fov.position.y + 68.0), "Lift the last drop or bring a fresh plate.", HORIZONTAL_ALIGNMENT_CENTER, fov.size.x - 16.0, 8, MUTED)
	# Strain card under board.
	var card_y := by + board_px + 30.0
	var card_h := maxf(74.0, h - card_y - 54.0)
	var card := Rect2(12.0, card_y, w - 24.0, card_h)
	_panel(card, Color(PANEL, 0.94), LINE, 1.0)
	draw_string(font_mono, Vector2(card.position.x + 12.0, card.position.y + 17.0), "TODAY'S CULTURE", HORIZONTAL_ALIGNMENT_LEFT, 150.0, 8, MUTED)
	draw_string(font_bold, Vector2(card.position.x + 12.0, card.position.y + 33.0), str(strain.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 92.0, 12, MINT)
	var note_w := card.size.x - 92.0
	_draw_wrapped(str(strain.get("note", "")), Vector2(card.position.x + 12.0, card.position.y + 48.0), font_body, 8, Color(TEXT, 0.82), note_w, 11.0)
	var diag_side := minf(64.0, card_h - 12.0)
	_draw_footprint(strain, Rect2(card.position.x + card.size.x - diag_side - 10.0, card.position.y + 6.0, diag_side, diag_side), diag_side / 5.0)
	if card_h >= 180.0:
		var ly := card.position.y + card_h * 0.5 + 4.0
		draw_string(font_mono, Vector2(card.position.x + 12.0, ly), "HOW IT SPREADS", HORIZONTAL_ALIGNMENT_LEFT, 160.0, 8, MUTED)
		_draw_legend_chip(Vector2(card.position.x + 12.0, ly + 22.0), "bact", "BLOOM", 8)
		_draw_legend_chip(Vector2(card.position.x + 92.0, ly + 22.0), "inh", "INHIBITED", 8)
		_draw_legend_chip(Vector2(card.position.x + 206.0, ly + 22.0), "wall", "WALL", 8)
		_draw_wrapped("Each drop inhibits its footprint for good, then every living bloom spreads one step into open agar.", Vector2(card.position.x + 12.0, ly + 46.0), font_body, 8, Color(TEXT, 0.72), card.size.x - 24.0, 11.0)
	if card_h >= 104.0:
		var fp_arr: Array = strain.get("footprint", [])
		draw_string(font_mono, Vector2(card.position.x + 12.0, card.position.y + card_h - 26.0), str(strain.get("lab", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 24.0, 7, DIM)
		draw_string(font_mono, Vector2(card.position.x + 12.0, card.position.y + card_h - 12.0), "FOOTPRINT CELLS: %d  /  TOUCH A BLOOM TO LAND" % fp_arr.size(), HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 24.0, 7, COPPER_HI)
	# Bottom controls.
	var bw := (w - 36.0) / 3.0
	var by2 := h - 42.0
	if solved:
		_button("next", Rect2(12.0, by2, bw, 32.0), "NEXT PLATE" if not is_daily else "TITLE", "primary", 9, true)
		_button("replay", Rect2(18.0 + bw, by2, bw, 32.0), "REPLAY", "secondary", 9, true)
		_button("pass_done", Rect2(24.0 + bw * 2.0, by2, bw, 32.0), "PASS" if not is_daily else "TITLE", "secondary", 9, true)
	else:
		_button("undo", Rect2(12.0, by2, bw, 32.0), "UNDO", "secondary", 9, true)
		_button("restart", Rect2(18.0 + bw, by2, bw, 32.0), "RESTART", "copper", 9, true)
		_button("manual_game" if not is_daily else "manual", Rect2(24.0 + bw * 2.0, by2, bw, 32.0), "HOW TO PLAY", "secondary", 8, true)


# ------------------------------------------------------------------ codex
func _draw_mini_card(strain: Dictionary, r: Rect2, seen: bool) -> void:
	var fill := PANEL if seen else Color(PANEL, 0.55)
	var border := LINE if seen else Color(LINE, 0.5)
	draw_rect(r, fill, true)
	draw_rect(r, border, false, 1.0)
	var dside := minf(r.size.x - 16.0, r.size.y - 46.0)
	_draw_footprint(strain, Rect2(r.position.x + 8.0, r.position.y + 6.0, r.size.x - 16.0, dside), dside / 5.0)
	var name_txt := str(strain.get("name", ""))
	draw_string(font_bold, Vector2(r.position.x + 4.0, r.position.y + r.size.y - 27.0), name_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 9, MINT if seen else DIM)
	draw_string(font_mono, Vector2(r.position.x + 4.0, r.position.y + r.size.y - 12.0), "IN THE LARDER" if seen else "NOT YET SEEN", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 7, COPPER_HI if seen else DIM)


func _draw_codex(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_header(w, "STRAIN CODEX", "EIGHT HOUSE CULTURES  /  PAGE %d OF 2" % (codex_page + 1), 22)
	var gx := 14.0
	var gy := 78.0
	var gap := 10.0
	var cw := (w - gx * 2.0 - gap) * 0.5
	var chh := minf(170.0, (h - gy - 130.0) * 0.5 - gap * 0.5)
	for k in range(4):
		var si := codex_page * 4 + k
		if si >= strains.size():
			continue
		var s: Dictionary = strains[si]
		var sid := str(s.get("id", ""))
		var seen := bool(progress["seen"].get(sid, false))
		var rr := k / 2
		var cc := k % 2
		var r := Rect2(gx + float(cc) * (cw + gap), gy + float(rr) * (chh + gap), cw, chh)
		_draw_mini_card(s, r, seen)
		if seen:
			buttons["strain:%d" % si] = r
	var by := h - 104.0
	_button("codex_prev", Rect2(w * 0.5 - 110.0, by, 70.0, 30.0), "< PREV", "secondary", 9, true)
	_button("codex_next", Rect2(w * 0.5 + 40.0, by, 70.0, 30.0), "NEXT >", "secondary", 9, true)
	_button("to_title", Rect2(w * 0.5 - 80.0, by + 38.0, 160.0, 30.0), "TITLE", "secondary", 9, true)
	draw_string(font_mono, Vector2(0, by - 12.0), "SOLVE A PLATE TO BRING ITS CULTURE INTO THE LARDER.", HORIZONTAL_ALIGNMENT_CENTER, w, 8, DIM)


func _draw_detail(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_small_back("detail_back", "< CODEX", 10.0, 12.0)
	draw_string(font_display, Vector2(92.0, 34.0), "STRAIN FILE", HORIZONTAL_ALIGNMENT_LEFT, w - 102.0, 20, GOLD)
	draw_string(font_mono, Vector2(92.0, 50.0), "LARDER CULTURE  /  " + str(codex_detail + 1) + " OF 8", HORIZONTAL_ALIGNMENT_LEFT, w - 102.0, 8, MUTED)
	if codex_detail < 0 or codex_detail >= strains.size():
		return
	var s: Dictionary = strains[codex_detail]
	var seen := bool(progress["seen"].get(str(s.get("id", "")), false))
	var top := 72.0
	_panel(Rect2(12.0, top, w - 24.0, h - 160.0), Color(PANEL, 0.94), LINE, 1.0)
	var dside := minf(190.0, w - 100.0)
	var diag := Rect2((w - dside) * 0.5, top + 14.0, dside, dside)
	_draw_footprint(s, diag, dside / 5.0)
	var name_txt := str(s.get("name", ""))
	var name_size := 21 if name_txt.length() <= 16 else 18
	draw_string(font_display, Vector2(16.0, diag.position.y + dside + 28.0), name_txt, HORIZONTAL_ALIGNMENT_CENTER, w - 32.0, name_size, GOLD)
	draw_string(font_mono, Vector2(16.0, diag.position.y + dside + 45.0), str(s.get("lab", "")).to_upper() + "  /  " + ("IN THE LARDER" if seen else "NOT YET SEEN"), HORIZONTAL_ALIGNMENT_CENTER, w - 32.0, 8, MINT if seen else DIM)
	var note := str(s.get("note", ""))
	var ny := diag.position.y + dside + 66.0
	_draw_wrapped(note, Vector2(26.0, ny), font_body, 11, TEXT, w - 52.0, 16.0)
	# Footprint cell count and short strategy line.
	var fp: Array = s.get("footprint", [])
	draw_string(font_mono, Vector2(26.0, h - 108.0), "FOOTPRINT CELLS: %d" % fp.size(), HORIZONTAL_ALIGNMENT_LEFT, w - 52.0, 9, COPPER_HI)
	draw_string(font_mono, Vector2(26.0, h - 92.0), "DROPS MUST TOUCH A BLOOM TO LAND.", HORIZONTAL_ALIGNMENT_LEFT, w - 52.0, 8, MUTED)
	var bw := minf(w - 72.0, 260.0)
	var bx := (w - bw) * 0.5
	_button("detail_back2", Rect2(bx, h - 68.0, bw, 36.0), "BACK TO CODEX", "primary", 11, true)


# ------------------------------------------------------------------ settings
func _draw_settings(w: float, h: float) -> void:
	_draw_bg(w, h)
	_draw_header(w, "SETTINGS", "QUIET BY DESIGN", 22)
	var top := 84.0
	var pw := w - 32.0
	var x := 16.0
	_panel(Rect2(x, top, pw, 62.0), PANEL, LINE, 1.0)
	draw_string(font_bold, Vector2(x + 14.0, top + 26.0), "SOUND", HORIZONTAL_ALIGNMENT_LEFT, 120.0, 12, TEXT)
	draw_string(font_body, Vector2(x + 14.0, top + 44.0), "Runtime tones for drops, blooms and clears.", HORIZONTAL_ALIGNMENT_LEFT, pw - 110.0, 8, MUTED)
	_button("sound", Rect2(x + pw - 86.0, top + 16.0, 72.0, 28.0), "ON" if _sound_on() else "OFF", "primary" if _sound_on() else "secondary", 10, true)
	var top2 := top + 74.0
	_panel(Rect2(x, top2, pw, 62.0), PANEL, LINE, 1.0)
	draw_string(font_bold, Vector2(x + 14.0, top2 + 26.0), "ERASE PROGRESS", HORIZONTAL_ALIGNMENT_LEFT, 150.0, 12, TEXT)
	draw_string(font_body, Vector2(x + 14.0, top2 + 44.0), "Two taps within three seconds. Gone for good.", HORIZONTAL_ALIGNMENT_LEFT, pw - 110.0, 8, MUTED)
	_button("erase", Rect2(x + pw - 86.0, top2 + 16.0, 72.0, 28.0), "CONFIRM" if reset_armed_t > 0.0 else "ERASE", "danger" if reset_armed_t > 0.0 else "secondary", 9, true)
	var top3 := top2 + 82.0
	_panel(Rect2(x, top3, pw, minf(170.0, h - top3 - 92.0)), PANEL, LINE, 1.0)
	var tx := x + 14.0
	var ty := top3 + 22.0
	draw_string(font_mono, Vector2(tx, ty), "LOCAL SAVE", HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 9, MINT)
	ty += 15.0
	ty = ty + _draw_wrapped("Progress lives in one local file on this device. No account, no network, no analytics, no ads and no in-app purchases.", Vector2(tx, ty), font_body, 9, Color(TEXT, 0.85), pw - 28.0, 13.0) + 12.0
	draw_string(font_mono, Vector2(tx, ty), "FICTION", HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 9, MINT)
	ty += 15.0
	_draw_wrapped("Every culture, bench, dish and kitchen rule here is original fiction. The Dish is a puzzle, not advice about food, health or medicine.", Vector2(tx, ty), font_body, 9, Color(TEXT, 0.85), pw - 28.0, 13.0)
	draw_string(font_mono, Vector2(0, h - 96.0), "COMPILE ERRORS: THE DISH  /  VERSION 1.0", HORIZONTAL_ALIGNMENT_CENTER, w, 8, DIM)
	var bw := minf(w - 80.0, 240.0)
	_button("back_settings", Rect2((w - bw) * 0.5, h - 68.0, bw, 38.0), "TITLE", "primary", 13, true)