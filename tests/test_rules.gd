extends SceneTree
## Rules, content and invariant tests for Compile Errors: The Dish.
## Run: godot --headless --path . --script tests/test_rules.gd

const E = preload("res://scripts/engine.gd")
const DATA_PATH := "res://data/levels.json"

var checks := 0
var fails := 0


func check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		if fails <= 40:
			printerr("FAIL ", label)


func _finish() -> void:
	if fails == 0:
		print("RULES PASS %d checks, 0 fails" % checks)
		quit(0)
	else:
		printerr("RULES FAIL %d checks, %d fails" % [checks, fails])
		quit(1)


func _asc(s: String, label: String) -> void:
	var ok := true
	for i in range(s.length()):
		if s.unicode_at(i) > 127:
			ok = false
	check(ok, "ASCII " + label)


# Independent brute-force minimum-drop BFS used for small 4x4 boards.
func _bfs_step(grid: Array, strain: Dictionary, n: int, idx: int) -> Array:
	if idx < 0 or idx >= n * n:
		return []
	var v: int = int(grid[idx])
	if v == 2 or v == 3:
		return []
	var fp: Array = E.footprint_cells(strain, n, idx)
	var hit := false
	for j in fp:
		if int(grid[int(j)]) == 1:
			hit = true
	if not hit:
		return []
	var g: Array = grid.duplicate()
	for j in fp:
		if int(g[int(j)]) != 2:
			g[int(j)] = 3
	if E.bacteria_count(g) == 0:
		return [g, true]
	var out: Array = g.duplicate()
	for i in range(n * n):
		if int(g[i]) != 0:
			continue
		var r: int = i / n
		var c: int = i % n
		var touch := false
		if r > 0 and int(g[i - n]) == 1:
			touch = true
		if r + 1 < n and int(g[i + n]) == 1:
			touch = true
		if c > 0 and int(g[i - 1]) == 1:
			touch = true
		if c + 1 < n and int(g[i + 1]) == 1:
			touch = true
		if touch:
			out[i] = 1
	return [out, false]


func _bfs_min(level: Dictionary, strain: Dictionary, cap_depth: int) -> int:
	var n: int = int(level.get("size", 4))
	var start: Array = E.initial_grid(level)
	var start_key: String = E.encode_cells(start)
	var frontier: Dictionary = {start_key: start}
	var seen: Dictionary = {start_key: true}
	for depth in range(1, cap_depth + 1):
		var nxt: Dictionary = {}
		for key in frontier.keys():
			var s: Array = frontier[key]
			for i in range(n * n):
				var res: Array = _bfs_step(s, strain, n, i)
				if res.is_empty():
					continue
				if bool(res[1]):
					return depth
				var g: Array = res[0]
				var gk: String = E.encode_cells(g)
				if not seen.has(gk):
					seen[gk] = true
					nxt[gk] = g
		if nxt.is_empty():
			break
		frontier = nxt
	return -1


func _validate_level(lv: Dictionary, strain: Dictionary, label: String, expect_chapter: int) -> void:
	var n: int = int(lv.get("size", 0))
	var cells := str(lv.get("cells", ""))
	var par: int = int(lv.get("par", -1))
	var budget: int = int(lv.get("budget", -1))
	var sol: Array = lv.get("solution", [])
	check(n >= 4 and n <= 6, label + " size 4..6")
	check(cells.length() == n * n, label + " cell string length " + str(cells.length()) + " expected " + str(n * n))
	check(par >= 1 and par <= 4, label + " par range")
	check(budget == par + 4, label + " budget par+4")
	check(sol.size() == par, label + " solution length " + str(sol.size()) + " equals par " + str(par))
	if expect_chapter >= 0:
		check(int(lv.get("chapter", -1)) == expect_chapter, label + " chapter")
	var grid: Array = E.initial_grid(lv)
	check(grid.size() == n * n, label + " grid length")
	check(E.bacteria_count(grid) >= 2, label + " at least 2 bacteria")
	var total_killed := 0
	var total_born := 0
	for step_i in range(sol.size()):
		var idx: int = int(sol[step_i])
		check(idx >= 0 and idx < n * n, label + " move in range " + str(step_i))
		var before: int = E.bacteria_count(grid)
		var legal: bool = E.is_legal_drop(grid, strain, n, idx)
		check(legal, label + " legal stored move " + str(step_i))
		var res: Dictionary = E.apply_drop(grid, strain, n, idx)
		check(bool(res["ok"]), label + " apply ok " + str(step_i))
		var after_grid: Array = res["grid"]
		check(after_grid.size() == n * n, label + " grid bounds after drop " + str(step_i))
		var bounded := true
		for v in after_grid:
			var iv: int = int(v)
			if iv < 0 or iv > 3:
				bounded = false
		check(bounded, label + " cell values bounded " + str(step_i))
		var after: int = E.bacteria_count(after_grid)
		var born: int = int(res["born"])
		var killed: int = int(res["killed"])
		check(killed >= 1, label + " legal drop kills " + str(step_i))
		check(born >= 0, label + " born non-negative " + str(step_i))
		check(after - born <= before, label + " drop never increases bacteria immediately " + str(step_i))
		check(after == before - killed + born, label + " count conservation " + str(step_i))
		check(after <= before or not bool(res["cleared"]), label + " cleared count zero " + str(step_i))
		var cleared: bool = bool(res["cleared"])
		if step_i < sol.size() - 1:
			check(not cleared, label + " no early clear " + str(step_i))
		else:
			check(cleared, label + " final drop clears")
		total_killed += killed
		total_born += born
		grid = after_grid
	check(E.is_cleared(grid) and E.bacteria_count(grid) == 0, label + " ends cleared")
	check(sol.size() <= budget, label + " cleared within budget")
	# Determinism: replay from scratch twice and compare.
	var run1: Dictionary = E.replay_solution(lv, strain)
	var run2: Dictionary = E.replay_solution(lv, strain)
	check(bool(run1["ok"]) and bool(run2["ok"]), label + " replay ok")
	check(E.encode_cells(run1["grid"]) == E.encode_cells(run2["grid"]), label + " replay deterministic")
	# Completed state is idempotent and ignores drops.
	var done_grid: Array = run1["grid"]
	var idem: Dictionary = E.apply_drop(done_grid, strain, n, 0)
	check(bool(idem["cleared"]) and not bool(idem["ok"]), label + " completed state reports cleared")
	check(E.encode_cells(idem["grid"]) == E.encode_cells(done_grid), label + " completed state idempotent")
	var idem2: Dictionary = E.apply_drop(idem["grid"], strain, n, n * n - 1)
	check(E.encode_cells(idem2["grid"]) == E.encode_cells(done_grid), label + " second completed apply idempotent")
	# No-op turns leave the grid untouched.
	var before_key: String = E.encode_cells(E.initial_grid(lv))
	var noop_idx: int = -1
	for i in range(n * n):
		if int(grid[i]) == 2:
			noop_idx = i
			break
	if noop_idx >= 0:
		var wall_res: Dictionary = E.apply_drop(E.initial_grid(lv), strain, n, noop_idx)
		check(not bool(wall_res["ok"]), label + " wall drop is no-op")
		check(E.encode_cells(wall_res["grid"]) == before_key, label + " wall no-op keeps grid")
	var out_res: Dictionary = E.apply_drop(E.initial_grid(lv), strain, n, -1)
	check(not bool(out_res["ok"]) and E.encode_cells(out_res["grid"]) == before_key, label + " out of range no-op")
	var anti: int = -1
	for i in range(n * n):
		if int(grid[i]) == 3:
			anti = i
			break
	if anti >= 0:
		# Index is only known valid on the final grid.
		var inh_done: Dictionary = E.apply_drop(grid, strain, n, anti)
		check(not bool(inh_done["ok"]), label + " inhibited drop no-op")
	check(total_killed >= 2, label + " kills recorded " + str(total_killed))
	# Ratings.
	check(E.rating_for(par, par) == E.RATING_CLEAN, label + " rating clean at par")
	check(E.rating_for(par + 1, par) == E.RATING_STEADY, label + " rating steady par+1")
	check(E.rating_for(par + 3, par) == E.RATING_FULL, label + " rating full par+3")
	check(E.rating_rank(E.RATING_CLEAN) > E.rating_rank(E.RATING_STEADY), label + " rank clean > steady")
	check(E.rating_rank(E.RATING_STEADY) > E.rating_rank(E.RATING_FULL), label + " rank steady > full")


func _initialize() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	check(f != null, "data file opens")
	if f == null:
		_finish()
		return
	var parsed = JSON.parse_string(f.get_as_text())
	check(typeof(parsed) == TYPE_DICTIONARY, "data parses")
	var data: Dictionary = parsed
	var strains: Array = data.get("strains", [])
	var chapters: Array = data.get("chapters", [])
	var levels: Array = data.get("levels", [])
	var daily: Array = data.get("daily", [])

	check(strains.size() == 8, "8 strains in codex")
	check(chapters.size() == 6, "6 chapters")
	check(levels.size() == 90, "90 campaign plates")
	check(daily.size() == 366, "366 daily dishes")

	var strain_by_id: Dictionary = {}
	for s0 in strains:
		var s: Dictionary = s0
		var sid := str(s.get("id", ""))
		check(sid != "" and not strain_by_id.has(sid), "strain id unique " + sid)
		strain_by_id[sid] = s
		check(str(s.get("name", "")).length() >= 6, "strain name " + sid)
		_asc(str(s.get("name", "")), "strain name " + sid)
		_asc(str(s.get("note", "")), "strain note " + sid)
		var fp: Array = s.get("footprint", [])
		check(fp.size() >= 3 and fp.size() <= 9, "strain footprint size " + sid)
		var seen_off: Dictionary = {}
		var has_center := false
		for pair in fp:
			var dr: int = int(pair[0])
			var dc: int = int(pair[1])
			check(dr >= -1 and dr <= 1 and dc >= -1 and dc <= 1, "strain offset bounded " + sid)
			var key := str(dr) + "," + str(dc)
			check(not seen_off.has(key), "strain offset unique " + sid + " " + key)
			seen_off[key] = true
			if dr == 0 and dc == 0:
				has_center = true
		check(has_center, "strain contains centre " + sid)

	var chapter_names: Dictionary = {}
	for ci in range(chapters.size()):
		var ch: Dictionary = chapters[ci]
		check(int(ch.get("id", -1)) == ci, "chapter id " + str(ci))
		check(str(ch.get("name", "")) != "", "chapter name " + str(ci))
		_asc(str(ch.get("name", "")), "chapter name " + str(ci))
		chapter_names[str(ch.get("name", ""))] = true

	# Engine helper boundaries with explicit input lengths.
	check(E.footprint_cells(strain_by_id["pin"], 5, 12).size() == 5, "pin footprint 5 on 5x5 interior")
	check(E.footprint_cells(strain_by_id["pin"], 5, 0).size() == 3, "pin footprint 3 on 5x5 corner index 0")
	check(E.footprint_cells(strain_by_id["tile"], 6, 0).size() == 4, "tile footprint 4 at corner index 0")
	check(E.footprint_cells(strain_by_id["hook"], 5, 0).size() == 1, "hook footprint 1 at top-left corner index 0")
	check(E.footprint_cells(strain_by_id["pin"], 5, 999).size() == 0, "footprint out of range empty")
	check(E.rating_for(3, 3) == E.RATING_CLEAN, "rating boundary equal")
	check(E.rating_for(5, 3) == E.RATING_STEADY, "rating boundary par+2")

	# Campaign levels.
	var par_hist: Dictionary = {}
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		check(int(lv.get("id", -1)) == i, "level id " + str(i))
		var ci: int = i / 15
		check(int(lv.get("chapter", -1)) == ci, "level chapter " + str(i))
		check(int(lv.get("slot", -1)) == i % 15 + 1, "level slot " + str(i))
		var sid := str(lv.get("strain", ""))
		check(strain_by_id.has(sid), "level strain known " + str(i) + " " + sid)
		if not strain_by_id.has(sid):
			continue
		_validate_level(lv, strain_by_id[sid], "campaign " + str(i), ci)
		var par: int = int(lv.get("par", 0))
		par_hist[par] = int(par_hist.get(par, 0)) + 1
	check(par_hist.get(1, 0) == 3, "par 1 count 3")
	check(par_hist.get(2, 0) == 26, "par 2 count 26")
	check(par_hist.get(3, 0) == 43, "par 3 count 43")
	check(par_hist.get(4, 0) == 18, "par 4 count 18")
	# Every strain appears in campaign.
	for sid in strain_by_id.keys():
		var found := false
		for lv0 in levels:
			if str((lv0 as Dictionary).get("strain", "")) == str(sid):
				found = true
		check(found, "strain appears in campaign " + str(sid))

	# Independent brute-force BFS on every 4x4 board matches stored par.
	for i in range(15):
		var lv: Dictionary = levels[i]
		var sid := str(lv.get("strain", "pin"))
		var bm: int = _bfs_min(lv, strain_by_id[sid], 4)
		check(bm == int(lv.get("par", -1)), "independent BFS par level " + str(i) + " stored " + str(lv.get("par", -1)) + " bfs " + str(bm))

	# Daily dishes: unique keys, every stored solution clears in par drops.
	var keys: Dictionary = {}
	for di in range(daily.size()):
		var dv: Dictionary = daily[di]
		var key := str(dv.get("key", ""))
		check(key.length() == 5 and key.substr(2, 1) == "-", "daily key format " + str(di))
		check(not keys.has(key), "daily key unique " + key)
		keys[key] = true
		var dsid := str(dv.get("strain", ""))
		check(strain_by_id.has(dsid), "daily strain known " + key)
		if not strain_by_id.has(dsid):
			continue
		_validate_level(dv, strain_by_id[dsid], "daily " + key, -1)
	check(keys.has("02-29") and keys.has("01-01") and keys.has("12-31"), "daily calendar endpoints and leap key")
	# Daily level uses chapter 0 in validation only as a neutral value; verify no chapter field needed.
	check(E.first_unsolved(levels, {}) == 0, "first unsolved empty progress is 0")
	check(E.first_unsolved(levels, {"0": true, "1": true}) == 2, "first unsolved skips solved")
	check(E.first_unsolved_in_chapter(levels, {"15": true}, 1) == 16, "first unsolved in chapter")
	check(E.count_solved(levels, {"0": true, "14": true, "89": true}) == 3, "count solved")
	check(E.level_by_id(levels, 42) == 42, "level by id")
	_finish()